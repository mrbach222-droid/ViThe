import SwiftUI
import UIKit
import Vision
import CoreImage

struct NormalizedQuad: Equatable {
    var topLeft: CGPoint
    var topRight: CGPoint
    var bottomRight: CGPoint
    var bottomLeft: CGPoint

    static let inset = NormalizedQuad(
        topLeft: CGPoint(x: 0.04, y: 0.04),
        topRight: CGPoint(x: 0.96, y: 0.04),
        bottomRight: CGPoint(x: 0.96, y: 0.96),
        bottomLeft: CGPoint(x: 0.04, y: 0.96)
    )
}

enum RectangleDetector {
    static func detect(in image: UIImage) async -> NormalizedQuad? {
        let normalized = image.normalizedUp()
        guard let cg = normalized.cgImage else { return nil }

        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNDetectRectanglesRequest()
                request.maximumObservations = 1
                request.minimumConfidence = 0.55
                request.minimumAspectRatio = 0.25
                request.quadratureTolerance = 35

                let handler = VNImageRequestHandler(cgImage: cg, orientation: .up)
                do {
                    try handler.perform([request])
                    guard let rectangle = request.results?.first else {
                        continuation.resume(returning: nil)
                        return
                    }

                    let q = NormalizedQuad(
                        topLeft: CGPoint(x: rectangle.topLeft.x, y: 1 - rectangle.topLeft.y),
                        topRight: CGPoint(x: rectangle.topRight.x, y: 1 - rectangle.topRight.y),
                        bottomRight: CGPoint(x: rectangle.bottomRight.x, y: 1 - rectangle.bottomRight.y),
                        bottomLeft: CGPoint(x: rectangle.bottomLeft.x, y: 1 - rectangle.bottomLeft.y)
                    )
                    continuation.resume(returning: q)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}

enum ScanImageProcessor {
    private static let context = CIContext(options: [.useSoftwareRenderer: false])

    static func perspectiveCorrect(_ image: UIImage, quad: NormalizedQuad) -> UIImage {
        let source = image.normalizedUp()
        guard let ci = CIImage(image: source) else { return source }

        let w = ci.extent.width
        let h = ci.extent.height

        let filter = CIFilter(name: "CIPerspectiveCorrection")!
        filter.setValue(ci, forKey: kCIInputImageKey)
        filter.setValue(CIVector(x: quad.topLeft.x * w, y: (1 - quad.topLeft.y) * h), forKey: "inputTopLeft")
        filter.setValue(CIVector(x: quad.topRight.x * w, y: (1 - quad.topRight.y) * h), forKey: "inputTopRight")
        filter.setValue(CIVector(x: quad.bottomRight.x * w, y: (1 - quad.bottomRight.y) * h), forKey: "inputBottomRight")
        filter.setValue(CIVector(x: quad.bottomLeft.x * w, y: (1 - quad.bottomLeft.y) * h), forKey: "inputBottomLeft")

        guard let output = filter.outputImage,
              let cg = context.createCGImage(output, from: output.extent) else {
            return source
        }

        return UIImage(cgImage: cg, scale: source.scale, orientation: .up)
    }

    static func apply(_ filter: ScanFilter, to image: UIImage) -> UIImage {
        let source = image.normalizedUp()
        guard filter != .original, var current = CIImage(image: source) else { return source }

        func run(_ name: String, values: [String: Any]) {
            guard let f = CIFilter(name: name) else { return }
            f.setValue(current, forKey: kCIInputImageKey)
            for (key, value) in values {
                f.setValue(value, forKey: key)
            }
            if let out = f.outputImage { current = out }
        }

        switch filter {
        case .original:
            return source

        case .lighten:
            run("CIExposureAdjust", values: [kCIInputEVKey: 0.55])
            run("CIColorControls", values: [
                kCIInputContrastKey: 1.07,
                kCIInputSaturationKey: 0.88,
                kCIInputBrightnessKey: 0.02
            ])
            run("CISharpenLuminance", values: [kCIInputSharpnessKey: 0.35])

        case .magicColor:
            run("CIColorControls", values: [
                kCIInputContrastKey: 1.18,
                kCIInputSaturationKey: 1.16,
                kCIInputBrightnessKey: 0.025
            ])
            run("CIVibrance", values: ["inputAmount": 0.35])
            run("CISharpenLuminance", values: [kCIInputSharpnessKey: 0.45])

        case .blackWhite:
            run("CIColorControls", values: [
                kCIInputContrastKey: 1.38,
                kCIInputSaturationKey: 0.0,
                kCIInputBrightnessKey: 0.05
            ])
            run("CIExposureAdjust", values: [kCIInputEVKey: 0.18])
            run("CISharpenLuminance", values: [kCIInputSharpnessKey: 0.55])

        case .noShadow:
            run("CIHighlightShadowAdjust", values: [
                "inputShadowAmount": 1.0,
                "inputHighlightAmount": 0.75
            ])
            run("CIExposureAdjust", values: [kCIInputEVKey: 0.28])
            run("CIColorControls", values: [
                kCIInputContrastKey: 1.11,
                kCIInputSaturationKey: 0.72,
                kCIInputBrightnessKey: 0.03
            ])
            run("CISharpenLuminance", values: [kCIInputSharpnessKey: 0.45])
        }

        guard let cg = context.createCGImage(current, from: current.extent) else { return source }
        return UIImage(cgImage: cg, scale: source.scale, orientation: .up)
    }

    static func rotate(_ image: UIImage, clockwise: Bool) -> UIImage {
        let source = image.normalizedUp()
        let newSize = CGSize(width: source.size.height, height: source.size.width)
        let format = UIGraphicsImageRendererFormat()
        format.scale = source.scale

        return UIGraphicsImageRenderer(size: newSize, format: format).image { ctx in
            ctx.cgContext.translateBy(x: newSize.width / 2, y: newSize.height / 2)
            ctx.cgContext.rotate(by: clockwise ? .pi / 2 : -.pi / 2)
            source.draw(
                in: CGRect(
                    x: -source.size.width / 2,
                    y: -source.size.height / 2,
                    width: source.size.width,
                    height: source.size.height
                )
            )
        }
    }
}

enum ScanFilter: String, CaseIterable, Identifiable {
    case original = "Original"
    case lighten = "Lighten"
    case magicColor = "Magic Color"
    case blackWhite = "B&W"
    case noShadow = "No Shadow"

    var id: String { rawValue }
}

struct ImportedScanFlow: View {
    @Environment(\.dismiss) private var dismiss

    let images: [UIImage]

    @State private var index = 0
    @State private var cropped: [UIImage] = []
    @State private var editing = false

    var body: some View {
        Group {
            if editing {
                ScanEditorView(
                    images: cropped,
                    title: "Bản scan",
                    onClose: { dismiss() }
                )
            } else {
                CropPageView(
                    image: images[index],
                    pageNumber: index + 1,
                    pageCount: images.count,
                    onCancel: { dismiss() },
                    onDone: { result in
                        cropped.append(result)
                        if index + 1 < images.count {
                            index += 1
                        } else {
                            editing = true
                        }
                    }
                )
                .id(index)
            }
        }
    }
}

struct CropPageView: View {
    @State private var image: UIImage
    @State private var quad: NormalizedQuad = .inset
    @State private var detecting = false

    let pageNumber: Int
    let pageCount: Int
    let onCancel: () -> Void
    let onDone: (UIImage) -> Void

    init(
        image: UIImage,
        pageNumber: Int,
        pageCount: Int,
        onCancel: @escaping () -> Void,
        onDone: @escaping (UIImage) -> Void
    ) {
        _image = State(initialValue: image.normalizedUp())
        self.pageNumber = pageNumber
        self.pageCount = pageCount
        self.onCancel = onCancel
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ZStack {
                    Color.black.opacity(0.94)

                    GeometryReader { geo in
                        let frame = aspectFitRect(imageSize: image.size, in: geo.size)

                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: frame.width, height: frame.height)
                            .position(x: frame.midX, y: frame.midY)

                        QuadOverlay(quad: $quad, image: image, imageFrame: frame)
                    }
                }

                HStack(spacing: 0) {
                    cropTool(
                        title: detecting ? "Đang dò…" : "Auto",
                        icon: "viewfinder",
                        action: { autoDetect() }
                    )

                    cropTool(
                        title: "Left",
                        icon: "rotate.left",
                        action: {
                            image = ScanImageProcessor.rotate(image, clockwise: false)
                            quad = .inset
                            autoDetect()
                        }
                    )

                    cropTool(
                        title: "Right",
                        icon: "rotate.right",
                        action: {
                            image = ScanImageProcessor.rotate(image, clockwise: true)
                            quad = .inset
                            autoDetect()
                        }
                    )

                    Button {
                        let cropped = ScanImageProcessor.perspectiveCorrect(image, quad: quad)
                        onDone(cropped)
                    } label: {
                        Image(systemName: "arrow.right")
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                            .frame(width: 74, height: 56)
                            .background(Color.teal, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .padding(.trailing, 10)
                }
                .frame(height: 82)
                .background(.background)
            }
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle(pageCount > 1 ? "Căn trang \(pageNumber)/\(pageCount)" : "Căn mép giấy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: onCancel) {
                        Image(systemName: "xmark")
                    }
                }
            }
            .task {
                autoDetect()
            }
        }
    }

    private func cropTool(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.title3)
                Text(title)
                    .font(.caption)
            }
            .frame(maxWidth: .infinity)
            .foregroundStyle(.primary)
        }
        .disabled(detecting && title.hasPrefix("Đang"))
    }

    private func autoDetect() {
        guard !detecting else { return }
        detecting = true
        let target = image

        Task {
            let result = await RectangleDetector.detect(in: target)
            await MainActor.run {
                if let result { quad = result }
                detecting = false
            }
        }
    }

    private func aspectFitRect(imageSize: CGSize, in container: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else {
            return CGRect(origin: .zero, size: container)
        }

        let imageRatio = imageSize.width / imageSize.height
        let containerRatio = container.width / container.height

        if imageRatio > containerRatio {
            let width = container.width
            let height = width / imageRatio
            return CGRect(x: 0, y: (container.height - height) / 2, width: width, height: height)
        } else {
            let height = container.height
            let width = height * imageRatio
            return CGRect(x: (container.width - width) / 2, y: 0, width: width, height: height)
        }
    }
}

struct QuadOverlay: View {
    @Binding var quad: NormalizedQuad
    let image: UIImage
    let imageFrame: CGRect

    @State private var magnifierPoint: CGPoint?
    @State private var magnifierLocation: CGPoint?

    var body: some View {
        ZStack {
            Path { path in
                path.move(to: display(quad.topLeft))
                path.addLine(to: display(quad.topRight))
                path.addLine(to: display(quad.bottomRight))
                path.addLine(to: display(quad.bottomLeft))
                path.closeSubpath()
            }
            .fill(Color.teal.opacity(0.12))

            Path { path in
                path.move(to: display(quad.topLeft))
                path.addLine(to: display(quad.topRight))
                path.addLine(to: display(quad.bottomRight))
                path.addLine(to: display(quad.bottomLeft))
                path.closeSubpath()
            }
            .stroke(Color.teal, style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))

            handle(point: quad.topLeft) { quad.topLeft = normalized($0) }
            handle(point: quad.topRight) { quad.topRight = normalized($0) }
            handle(point: quad.bottomRight) { quad.bottomRight = normalized($0) }
            handle(point: quad.bottomLeft) { quad.bottomLeft = normalized($0) }

            if let magnifierPoint, let magnifierLocation {
                MagnifierBubble(image: image, normalizedPoint: magnifierPoint)
                    .position(magnifierBubblePosition(for: magnifierLocation))
                    .allowsHitTesting(false)
                    .transition(.scale.combined(with: .opacity))
                    .zIndex(20)
            }
        }
        .animation(.easeOut(duration: 0.12), value: magnifierPoint != nil)
    }

    private func handle(point: CGPoint, update: @escaping (CGPoint) -> Void) -> some View {
        Circle()
            .fill(.white)
            .overlay(Circle().stroke(Color.teal, lineWidth: 3))
            .frame(width: 26, height: 26)
            .position(display(point))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let p = clampedDisplay(value.location)
                        let n = normalized(p)
                        update(p)
                        magnifierPoint = n
                        magnifierLocation = p
                    }
                    .onEnded { _ in
                        magnifierPoint = nil
                        magnifierLocation = nil
                    }
            )
    }

    private func display(_ p: CGPoint) -> CGPoint {
        CGPoint(
            x: imageFrame.minX + p.x * imageFrame.width,
            y: imageFrame.minY + p.y * imageFrame.height
        )
    }

    private func clampedDisplay(_ p: CGPoint) -> CGPoint {
        CGPoint(
            x: min(imageFrame.maxX, max(imageFrame.minX, p.x)),
            y: min(imageFrame.maxY, max(imageFrame.minY, p.y))
        )
    }

    private func normalized(_ p: CGPoint) -> CGPoint {
        CGPoint(
            x: min(1, max(0, (p.x - imageFrame.minX) / max(imageFrame.width, 1))),
            y: min(1, max(0, (p.y - imageFrame.minY) / max(imageFrame.height, 1)))
        )
    }

    private func magnifierBubblePosition(for point: CGPoint) -> CGPoint {
        let radius: CGFloat = 60
        let x = min(imageFrame.maxX - radius, max(imageFrame.minX + radius, point.x))
        let above = point.y - 105
        let y: CGFloat
        if above - radius > imageFrame.minY {
            y = above
        } else {
            y = min(imageFrame.maxY - radius, point.y + 105)
        }
        return CGPoint(x: x, y: y)
    }
}

struct MagnifierBubble: View {
    let image: UIImage
    let normalizedPoint: CGPoint

    var body: some View {
        ZStack {
            Circle()
                .fill(.white)

            if let crop = cropImage() {
                Image(uiImage: crop)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 112, height: 112)
                    .clipShape(Circle())
            }

            Circle()
                .stroke(Color.white, lineWidth: 5)

            Circle()
                .stroke(Color.teal, lineWidth: 3)

            Rectangle()
                .fill(Color.teal)
                .frame(width: 24, height: 1.5)

            Rectangle()
                .fill(Color.teal)
                .frame(width: 1.5, height: 24)
        }
        .frame(width: 118, height: 118)
        .shadow(color: .black.opacity(0.34), radius: 12, x: 0, y: 5)
    }

    private func cropImage() -> UIImage? {
        let source = image.normalizedUp()
        guard let cg = source.cgImage else { return nil }

        let width = CGFloat(cg.width)
        let height = CGFloat(cg.height)
        let cropSide = max(90, min(width, height) * 0.16)

        var x = normalizedPoint.x * width - cropSide / 2
        var y = normalizedPoint.y * height - cropSide / 2
        x = min(max(0, x), max(0, width - cropSide))
        y = min(max(0, y), max(0, height - cropSide))

        let rect = CGRect(x: x, y: y, width: cropSide, height: cropSide).integral
        guard let cut = cg.cropping(to: rect) else { return nil }
        return UIImage(cgImage: cut, scale: 1, orientation: .up)
    }
}

struct ScanPage: Identifiable {
    let id = UUID()
    var image: UIImage
    var filter: ScanFilter = .original
}

struct ScanEditorView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var pages: [ScanPage]
    @State private var selected = 0
    @State private var shareItems: [Any] = []
    @State private var showShare = false
    @State private var exporting = false

    let title: String
    var onClose: (() -> Void)? = nil

    init(images: [UIImage], title: String, onClose: (() -> Void)? = nil) {
        _pages = State(initialValue: images.map { ScanPage(image: $0.normalizedUp()) })
        self.title = title
        self.onClose = onClose
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                preview
                filterStrip
                pageStrip
                bottomBar
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        close()
                    } label: {
                        Image(systemName: "xmark")
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Menu {
                            Button("Nhẹ · gửi Zalo/Mail") { exportPDF(.light) }
                            Button("Chuẩn · khuyên dùng") { exportPDF(.standard) }
                            Button("Rõ nét · file lớn hơn") { exportPDF(.sharp) }
                        } label: {
                            Label("Xuất PDF", systemImage: "doc.fill")
                        }

                        Button {
                            exportJPG()
                        } label: {
                            Label("Xuất JPG", systemImage: "photo.fill")
                        }
                    } label: {
                        Text(exporting ? "Đang xuất…" : "Xuất")
                            .bold()
                    }
                    .disabled(pages.isEmpty || exporting)
                }
            }
            .sheet(isPresented: $showShare) {
                ShareSheet(items: shareItems)
            }
        }
    }

    private var preview: some View {
        GeometryReader { geo in
            ZStack {
                Color(white: 0.12)

                if pages.indices.contains(selected) {
                    Image(uiImage: rendered(pages[selected]))
                        .resizable()
                        .scaledToFit()
                        .padding(12)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var filterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(ScanFilter.allCases) { filter in
                    Button {
                        guard pages.indices.contains(selected) else { return }
                        pages[selected].filter = filter
                    } label: {
                        VStack(spacing: 5) {
                            if pages.indices.contains(selected) {
                                Image(uiImage: ScanImageProcessor.apply(filter, to: pages[selected].image))
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 72, height: 58)
                                    .clipped()
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 7)
                                            .stroke(
                                                pages[selected].filter == filter ? Color.teal : Color.clear,
                                                lineWidth: 3
                                            )
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                            }

                            Text(filter.rawValue)
                                .font(.caption2)
                                .foregroundStyle(.primary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .background(.background)
    }

    private var pageStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 9) {
                ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                    Button {
                        selected = index
                    } label: {
                        ZStack(alignment: .bottomTrailing) {
                            Image(uiImage: rendered(page))
                                .resizable()
                                .scaledToFill()
                                .frame(width: 52, height: 68)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(selected == index ? Color.teal : Color.gray.opacity(0.25), lineWidth: 2)
                                }

                            Text("\(index + 1)")
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                                .padding(4)
                                .background(.black.opacity(0.55), in: Circle())
                                .offset(x: 4, y: 4)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(.background)
    }

    private var bottomBar: some View {
        HStack(spacing: 8) {
            Button {
                rotateSelected(clockwise: false)
            } label: {
                editorTool("Left", "rotate.left")
            }

            Button {
                rotateSelected(clockwise: true)
            } label: {
                editorTool("Right", "rotate.right")
            }

            Button(role: .destructive) {
                deleteSelected()
            } label: {
                editorTool("Xóa", "trash")
            }
            .disabled(pages.count <= 1)

            Menu {
                Menu("PDF") {
                    Button("Nhẹ") { exportPDF(.light) }
                    Button("Chuẩn") { exportPDF(.standard) }
                    Button("Rõ nét") { exportPDF(.sharp) }
                }
                Button("JPG") { exportJPG() }
            } label: {
                Label("Hoàn tất", systemImage: "checkmark")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Color.teal, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
        }
        .padding(10)
        .background(.background)
    }

    private func editorTool(_ title: String, _ icon: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: icon)
                .font(.title3)
            Text(title)
                .font(.caption2)
        }
        .frame(width: 62, height: 48)
    }

    private func rendered(_ page: ScanPage) -> UIImage {
        ScanImageProcessor.apply(page.filter, to: page.image)
    }

    private func rotateSelected(clockwise: Bool) {
        guard pages.indices.contains(selected) else { return }
        pages[selected].image = ScanImageProcessor.rotate(pages[selected].image, clockwise: clockwise)
    }

    private func deleteSelected() {
        guard pages.count > 1, pages.indices.contains(selected) else { return }
        pages.remove(at: selected)
        selected = min(selected, pages.count - 1)
    }

    private func exportPDF(_ quality: PDFExportQuality = .standard) {
        exporting = true
        let images = pages.map(rendered)
        DispatchQueue.global(qos: .userInitiated).async {
            let url = try? FileMaker.pdf(from: images, name: "BachScan", quality: quality)
            DispatchQueue.main.async {
                exporting = false
                if let url {
                    shareItems = [url]
                    showShare = true
                }
            }
        }
    }

    private func exportJPG() {
        exporting = true
        let images = pages.map(rendered)
        DispatchQueue.global(qos: .userInitiated).async {
            let urls = FileMaker.jpgs(from: images, quality: 0.95, prefix: "BachScan")
            DispatchQueue.main.async {
                exporting = false
                shareItems = urls
                showShare = !urls.isEmpty
            }
        }
    }

    private func close() {
        if let onClose { onClose() }
        else { dismiss() }
    }
}
