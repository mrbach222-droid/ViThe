import CoreLocation
import MapKit
import SwiftUI

struct MapRouteView: View {
    @ObservedObject var viewModel: HenDiViewModel
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var selectedPeriodFilter: DayPeriod? = nil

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

    private var routeCoordinates: [CLLocationCoordinate2D] {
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

    var body: some View {
        NavigationStack {
            ZStack {
                if let plan = viewModel.activePlan, !plan.items.isEmpty {
                    Map(position: $cameraPosition) {
                        UserAnnotation()

                        MapCircle(
                            center: plan.centerCoordinate,
                            radius: CLLocationDistance(plan.radiusKm * 1_000)
                        )
                        .stroke(HenDiTheme.brandRose.opacity(0.32), lineWidth: 1.5)

                        if routeCoordinates.count >= 2 {
                            MapPolyline(coordinates: routeCoordinates)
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
                    .onAppear {
                        syncInitialCamera(plan: plan)
                    }
                    .onChange(of: viewModel.focusedMapItemID) { _, newID in
                        if let newID,
                           let target = plan.items.first(where: { $0.id == newID }) {
                            focusCamera(on: target.place.coordinate)
                        }
                    }

                    VStack {
                        floatingTopBar(plan: plan)
                        Spacer()
                        if let current = selectedItem {
                            selectedStopCard(current, allItems: displayedItems)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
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
                                if let first = plan.items(for: period).first {
                                    viewModel.focusedMapItemID = first.id
                                    focusCamera(on: first.place.coordinate)
                                }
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

    // MARK: - Điều Khiển Camera Bản Đồ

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
                    latitudinalMeters: 1_800,
                    longitudinalMeters: 1_800
                )
            )
        }
    }

    private func fitAllStops(plan: ItineraryPlan) {
        let spanMeters = max(2_500, Double(plan.radiusKm) * 1_800)
        withAnimation(.easeInOut(duration: 0.4)) {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: plan.centerCoordinate,
                    latitudinalMeters: spanMeters,
                    longitudinalMeters: spanMeters
                )
            )
        }
    }
}
