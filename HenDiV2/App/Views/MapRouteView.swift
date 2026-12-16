import CoreLocation
import MapKit
import SwiftUI

struct MapRouteView: View {
    @ObservedObject var viewModel: HenDiViewModel
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var selectedPeriodFilter: DayPeriod? = nil
    @State private var streetPolylines: [MKPolyline] = []

    private var displayedItems: [ItineraryItem] {
        guard let plan = viewModel.activePlan else { return [] }
        if let filter = selectedPeriodFilter {
            return plan.items(for: filter)
        }
        return plan.items.sorted { $0.startTime < $1.startTime }
    }

    private var selectedItem: ItineraryItem? {
        if let focusedID = viewModel.focusedMapItemID,
           let match = displayedItems.first(where: { $0.id == focusedID }) {
            return match
        }
        return displayedItems.first
    }

    private var fallbackRouteCoordinates: [CLLocationCoordinate2D] {
        var coords: [CLLocationCoordinate2D] = []
        if let gps = viewModel.locationService.currentLocation?.coordinate,
           selectedPeriodFilter == nil,
           let plan = viewModel.activePlan,
           CLLocation(latitude: gps.latitude, longitude: gps.longitude)
               .distance(from: CLLocation(latitude: plan.centerLatitude, longitude: plan.centerLongitude)) <= Double(plan.radiusKm * 1_500) {
            coords.append(gps)
        }
        coords.append(contentsOf: displayedItems.map { $0.place.coordinate })
        return coords
    }

    private var routeTaskKey: String {
        let ids = displayedItems.map(\.id).joined(separator: "|")
        return "\(viewModel.activePlan?.id ?? "")-\(selectedPeriodFilter?.rawValue ?? "all")-\(ids)"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if let plan = viewModel.activePlan, !plan.items.isEmpty {
                    Map(position: $cameraPosition) {
                        UserAnnotation()

                        // Vòng ranh giới bán kính bằng đường nét đứt trong suốt (không bao giờ tô nền đen như MapCircle)
                        MapPolyline(
                            coordinates: Self.radiusRingCoordinates(
                                center: plan.centerCoordinate,
                                radiusMeters: Double(plan.radiusKm * 1_000)
                            )
                        )
                        .stroke(
                            HenDiTheme.brandRose.opacity(0.42),
                            style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [7, 6])
                        )

                        // Ưu tiên vẽ tuyến đường thực tế bám theo mặt phố từ MKDirections; dự phòng đường nối trực tiếp khi offline
                        if !streetPolylines.isEmpty {
                            ForEach(Array(streetPolylines.enumerated()), id: \.offset) { _, polyline in
                                MapPolyline(polyline)
                                    .stroke(
                                        HenDiTheme.brandRose,
                                        style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round)
                                    )
                            }
                        } else if fallbackRouteCoordinates.count >= 2 {
                            MapPolyline(coordinates: fallbackRouteCoordinates)
                                .stroke(
                                    HenDiTheme.brandRose,
                                    style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                                )
                        }

                        ForEach(Array(displayedItems.enumerated()), id: \.element.id) { idx, item in
                            Annotation(item.place.name, coordinate: item.place.coordinate, anchor: .bottom) {
                                Button {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                                        viewModel.focusedMapItemID = item.id
                                        focusCamera(on: item.place.coordinate)
                                    }
                                } label: {
                                    stopPinView(index: idx + 1, item: item, isSelected: selectedItem?.id == item.id)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .mapControls {
                        MapCompass()
                    }
                    .safeAreaInset(edge: .top, spacing: 0) {
                        floatingTopBar(plan: plan)
                            .padding(.horizontal, 14)
                            .padding(.top, 6)
                    }
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        if let current = selectedItem {
                            selectedStopCard(current, allItems: displayedItems)
                                .padding(.horizontal, 14)
                                .padding(.bottom, 8)
                        }
                    }
                    .onAppear {
                        syncInitialCamera(plan: plan)
                    }
                    .onChange(of: viewModel.focusedMapItemID) { _, newID in
                        if let newID,
                           let target = plan.items.first(where: { $0.id == newID }) {
                            focusCamera(on: target.place.coordinate)
                        }
                    }
                    .task(id: routeTaskKey) {
                        await loadStreetPolylines(transport: plan.transport)
                    }
                } else {
                    ZStack {
                        LiquidAmbientBackground()
                        VStack(spacing: 14) {
                            Image(systemName: "map.circle.fill")
                                .font(.system(size: 56))
                                .foregroundStyle(HenDiTheme.heroGradient)
                            Text("Chưa có tuyến đường để hiển thị")
                                .font(.title3.weight(.bold))
                            Text("Hãy tạo lịch trình tại Trang chủ để xem bản đồ lộ trình và mở chỉ đường Google Maps / Apple Maps.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                            Button {
                                viewModel.selectedTab = .home
                            } label: {
                                Text("Tạo lịch trình ngay")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 12)
                                    .background(HenDiTheme.heroGradient, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(26)
                        .liquidGlassCard()
                        .padding(20)
                    }
                }
            }
            .navigationTitle("Bản đồ lộ trình")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - Vòng Bán Kính Nét Đứt Không Tô Đen

    private static func radiusRingCoordinates(
        center: CLLocationCoordinate2D,
        radiusMeters: Double,
        segments: Int = 72
    ) -> [CLLocationCoordinate2D] {
        guard radiusMeters > 0, segments >= 12 else { return [] }
        let earthRadius = 6_378_137.0
        let latRad = center.latitude * .pi / 180.0
        let lonRad = center.longitude * .pi / 180.0
        let angularDist = radiusMeters / earthRadius

        return (0...segments).map { step in
            let bearing = (Double(step) / Double(segments)) * 2.0 * .pi
            let sinLat = sin(latRad) * cos(angularDist) + cos(latRad) * sin(angularDist) * cos(bearing)
            let destLat = asin(min(1.0, max(-1.0, sinLat)))
            let y = sin(bearing) * sin(angularDist) * cos(latRad)
            let x = cos(angularDist) - sin(latRad) * sin(destLat)
            let destLon = lonRad + atan2(y, x)
            return CLLocationCoordinate2D(
                latitude: destLat * 180.0 / .pi,
                longitude: destLon * 180.0 / .pi
            )
        }
    }

    // MARK: - Tải Tuyến Đường Thực Tế Theo Phố Bằng MKDirections

    private func loadStreetPolylines(transport: TransportMode) async {
        let coords = fallbackRouteCoordinates
        guard coords.count >= 2 else {
            streetPolylines = []
            return
        }
        var built: [MKPolyline] = []
        let mkType: MKDirectionsTransportType = switch transport {
        case .walking: .walking
        case .transit: .automobile
        case .car, .motorbike: .automobile
        }

        for idx in 0..<(coords.count - 1) {
            if Task.isCancelled { return }
            let req = MKDirections.Request()
            req.source = MKMapItem(placemark: MKPlacemark(coordinate: coords[idx]))
            req.destination = MKMapItem(placemark: MKPlacemark(coordinate: coords[idx + 1]))
            req.transportType = mkType
            if let resp = try? await MKDirections(request: req).calculate(),
               let poly = resp.routes.first?.polyline {
                built.append(poly)
            }
        }
        if !Task.isCancelled {
            streetPolylines = built
        }
    }

    // MARK: - Pin Đánh Số Thứ Tự Trên Bản Đồ

    private func stopPinView(index: Int, item: ItineraryItem, isSelected: Bool) -> some View {
        let color = HenDiTheme.periodColor(item.period)
        return VStack(spacing: 2) {
            HStack(spacing: 4) {
                Text("\(index)")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(color, in: Circle())

                Text(item.role.emoji)
                    .font(.caption)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(isSelected ? HenDiTheme.brandRose : color.opacity(0.55), lineWidth: isSelected ? 2.2 : 1)
            }
            .shadow(color: .black.opacity(0.22), radius: 6, x: 0, y: 3)
            .scaleEffect(isSelected ? 1.12 : 1.0)

            Image(systemName: "arrowtriangle.down.fill")
                .font(.system(size: 9))
                .foregroundStyle(isSelected ? HenDiTheme.brandRose : color)
        }
    }

    // MARK: - Thanh Điều Khiển Nổi Phía Trên

    private func floatingTopBar(plan: ItineraryPlan) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.areaTitle)
                        .font(.subheadline.weight(.bold))
                    Text("\(displayedItems.count) điểm · \(String(format: "%.1f", plan.totalDistanceKm)) km · ~\(plan.totalTravelMinutes) phút (\(plan.transport.title))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    viewModel.locationService.requestPermissionAndLocate()
                    fitAllStops(plan: plan)
                } label: {
                    Image(systemName: "scope")
                        .font(.subheadline.weight(.bold))
                        .padding(9)
                        .background(.thinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Căn giữa toàn tuyến")

                Button {
                    viewModel.navigateFullPlanInGoogleMaps()
                } label: {
                    Label("Google Maps", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(HenDiTheme.heroGradient, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    GlassSelectionPill(
                        title: "Cả ngày",
                        isSelected: selectedPeriodFilter == nil
                    ) {
                        selectedPeriodFilter = nil
                        fitAllStops(plan: plan)
                    }

                    ForEach(DayPeriod.allCases) { period in
                        if !plan.items(for: period).isEmpty {
                            GlassSelectionPill(
                                title: period.shortTitle,
                                icon: period.icon,
                                isSelected: selectedPeriodFilter == period
                            ) {
                                selectedPeriodFilter = period
                                fitAllStops(plan: plan)
                            }
                        }
                    }
                }
            }
        }
        .padding(12)
        .liquidGlassCard(cornerRadius: 20)
    }

    // MARK: - Thẻ Điểm Dừng Đang Chọn Phía Dưới

    private func selectedStopCard(_ item: ItineraryItem, allItems: [ItineraryItem]) -> some View {
        let currentIdx = allItems.firstIndex(where: { $0.id == item.id }) ?? 0

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Điểm \(currentIdx + 1)/\(allItems.count) · \(item.period.shortTitle) (\(HenDiFormat.timeRange(start: item.startTime, end: item.endTime)))")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(HenDiTheme.brandRose)

                Spacer()

                HStack(spacing: 6) {
                    Button {
                        let prev = max(0, currentIdx - 1)
                        viewModel.focusedMapItemID = allItems[prev].id
                    } label: {
                        Image(systemName: "chevron.left.circle.fill")
                            .font(.title3)
                    }
                    .disabled(currentIdx == 0)

                    Button {
                        let next = min(allItems.count - 1, currentIdx + 1)
                        viewModel.focusedMapItemID = allItems[next].id
                    } label: {
                        Image(systemName: "chevron.right.circle.fill")
                            .font(.title3)
                    }
                    .disabled(currentIdx >= allItems.count - 1)
                }
                .buttonStyle(.plain)
            }

            Text("\(item.role.emoji) \(item.place.name)")
                .font(.headline.weight(.bold))
                .lineLimit(1)

            Text(item.place.address)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            HStack(spacing: 10) {
                Label("\(String(format: "%.1f", item.distanceFromPreviousKm)) km · ~\(item.travelMinutesFromPrevious) phút", systemImage: "scooter")
                    .font(.caption.weight(.semibold))
                Text("·")
                Text(HenDiFormat.vnd(item.estimatedCostTotalVND))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(HenDiTheme.brandRose)
            }

            HStack(spacing: 10) {
                Button {
                    viewModel.navigateToPlace(item.place, overrideApp: .googleMaps)
                } label: {
                    Label("Chỉ đường Google Maps", systemImage: "location.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(HenDiTheme.heroGradient, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.navigateToPlace(item.place, overrideApp: .appleMaps)
                } label: {
                    Label("Apple Maps", systemImage: "map.fill")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(.thinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 22)
    }

    // MARK: - Điều Khiển Camera Bản Đồ (Căn Vừa Khít Các Điểm Dừng Không Bị Chụm)

    private func syncInitialCamera(plan: ItineraryPlan) {
        if let focusedID = viewModel.focusedMapItemID,
           let item = plan.items.first(where: { $0.id == focusedID }) {
            focusCamera(on: item.place.coordinate)
        } else {
            fitAllStops(plan: plan)
        }
    }

    private func focusCamera(on coordinate: CLLocationCoordinate2D) {
        withAnimation(.easeInOut(duration: 0.35)) {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: coordinate,
                    latitudinalMeters: 950,
                    longitudinalMeters: 950
                )
            )
        }
    }

    private func fitAllStops(plan: ItineraryPlan) {
        let coords = displayedItems.map(\.place.coordinate)
        guard !coords.isEmpty else { return }

        if coords.count == 1 {
            focusCamera(on: coords[0])
            return
        }

        let lats = coords.map(\.latitude)
        let lons = coords.map(\.longitude)
        guard let minLat = lats.min(), let maxLat = lats.max(),
              let minLon = lons.min(), let maxLon = lons.max() else { return }

        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2.0,
            longitude: (minLon + maxLon) / 2.0
        )
        let latDelta = max(0.012, (maxLat - minLat) * 1.55)
        let lonDelta = max(0.012, (maxLon - minLon) * 1.55)

        withAnimation(.easeInOut(duration: 0.4)) {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: center,
                    span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
                )
            )
        }
    }
}
