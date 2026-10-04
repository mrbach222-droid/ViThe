import SwiftUI
import UIKit
import PhotosUI
import VisionKit
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
import PDFKit
import UniformTypeIdentifiers

enum BachScanTheme {
    static let accent = Color(red: 0.08, green: 0.72, blue: 0.78)
    static let accent2 = Color(red: 0.18, green: 0.86, blue: 0.78)
    static let navy = Color(red: 0.06, green: 0.12, blue: 0.18)
    static let muted = Color(red: 0.43, green: 0.47, blue: 0.52)
    static let canvas = Color(red: 0.965, green: 0.982, blue: 0.988)
}

struct BachScanMark: View {
    var size: CGFloat = 72

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white, Color(red: 0.92, green: 0.995, blue: 1.0)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [BachScanTheme.accent.opacity(0.42), BachScanTheme.accent2.opacity(0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )

            Image(systemName: "viewfinder")
                .font(.system(size: size * 0.50, weight: .medium))
                .foregroundStyle(BachScanTheme.accent.opacity(0.78))

            Text("B")
                .font(.system(size: size * 0.34, weight: .heavy, design: .rounded))
                .foregroundStyle(BachScanTheme.navy)

            Capsule()
                .fill(
                    LinearGradient(
                        colors: [BachScanTheme.accent2, BachScanTheme.accent],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: size * 0.52, height: max(2, size * 0.026))
                .offset(y: size * 0.12)
                .shadow(color: BachScanTheme.accent.opacity(0.35), radius: 4)
        }
        .frame(width: size, height: size)
        .shadow(color: BachScanTheme.accent.opacity(0.14), radius: size * 0.18, x: 0, y: size * 0.08)
    }
}

@main
struct BachScanApp: App {
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                HomeView()
                    .preferredColorScheme(.light)

                if showSplash {
                    BachScanSplashView()
                        .transition(.opacity)
                        .zIndex(100)
                }
            }
            .task {
                try? await Task.sleep(nanoseconds: 1_550_000_000)
                withAnimation(.easeOut(duration: 0.34)) {
                    showSplash = false
                }
            }
        }
    }
}

struct BachScanSplashView: View {
    @State private var appeared = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.white,
                    BachScanTheme.canvas,
                    Color(red: 0.93, green: 0.99, blue: 0.99)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Circle()
                .fill(BachScanTheme.accent.opacity(0.07))
                .frame(width: 470, height: 470)
                .blur(radius: 3)
                .offset(y: -105)
                .scaleEffect(pulse ? 1.05 : 0.96)

            Circle()
                .fill(BachScanTheme.accent2.opacity(0.08))
                .frame(width: 240, height: 240)
                .blur(radius: 36)
                .offset(x: 155, y: -280)

            VStack(spacing: 0) {
                Spacer()

                BachScanMark(size: 148)
                    .scaleEffect(appeared ? 1 : 0.82)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 18)

                HStack(spacing: 0) {
                    Text("Bách ")
                        .foregroundStyle(BachScanTheme.navy)
                    Text("Scan")
                        .foregroundStyle(
                            LinearGradient(
                                colors: [BachScanTheme.accent, BachScanTheme.accent2],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                }
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .padding(.top, 28)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 10)

                Text("Scan ảnh sang PDF và giải nén PDF sang Ảnh")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(BachScanTheme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 34)
                    .padding(.top, 10)
                    .opacity(appeared ? 1 : 0)

                HStack(spacing: 8) {
                    SplashChip(title: "PRIVATE", icon: "lock.fill")
                    SplashChip(title: "OFFLINE", icon: "iphone")
                }
                .padding(.top, 18)
                .opacity(appeared ? 1 : 0)

                Spacer()

                Text("Nhanh · Gọn · Riêng tư")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(BachScanTheme.muted.opacity(0.72))
                    .padding(.bottom, 24)
                    .opacity(appeared ? 1 : 0)
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            withAnimation(.spring(response: 0.58, dampingFraction: 0.82)) {
                appeared = true
            }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

struct SplashChip: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(0.7)
        }
        .foregroundStyle(BachScanTheme.accent)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(BachScanTheme.accent.opacity(0.08), in: Capsule())
        .overlay {
            Capsule().stroke(BachScanTheme.accent.opacity(0.14), lineWidth: 1)
        }
    }
}

struct ScanBatch: Identifiable {
    let id = UUID()
    let images: [UIImage]
}

struct HomeView: View {
    @State private var showCameraScanner = false
    @State private var cameraBatch: ScanBatch?
    @State private var importItems: [PhotosPickerItem] = []
    @State private var importBatch: ScanBatch?
    @State private var showImageToPDF = false
    @State private var showPDFToJPG = false

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color.white, BachScanTheme.canvas, Color(red: 0.95, green: 0.99, blue: 0.99)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                Circle()
                    .fill(BachScanTheme.accent.opacity(0.055))
                    .frame(width: 340, height: 340)
                    .blur(radius: 2)
                    .offset(x: 155, y: -330)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        header
                        featureChips
                        quickHero

                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(title: "Scan tài liệu", subtitle: "Chọn cách bắt đầu")

                            MainActionCard(
                                title: "Quét giấy tờ",
                                subtitle: "Camera tự nhận viền · cân thẳng · lọc màu",
                                icon: "doc.viewfinder.fill",
                                accent: BachScanTheme.accent
                            ) {
                                showCameraScanner = true
                            }

                            PhotosPicker(
                                selection: $importItems,
                                maxSelectionCount: 30,
                                matching: .images
                            ) {
                                MainActionCardLabel(
                                    title: "Chọn ảnh để scan",
                                    subtitle: "Kéo 4 góc · sửa méo · xuất PDF/JPG",
                                    icon: "photo.on.rectangle.angled",
                                    accent: Color(red: 0.22, green: 0.48, blue: 0.96)
                                )
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }

                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(title: "Chuyển đổi", subtitle: "Xử lý nhanh ngay trên máy")

                            HStack(spacing: 12) {
                                CompactActionCard(
                                    title: "Ảnh → PDF",
                                    subtitle: "Ghép nhiều ảnh",
                                    icon: "photo.stack.fill",
                                    accent: Color(red: 0.43, green: 0.38, blue: 0.93)
                                ) {
                                    showImageToPDF = true
                                }

                                CompactActionCard(
                                    title: "PDF → JPG",
                                    subtitle: "Tách từng trang",
                                    icon: "doc.richtext.fill",
                                    accent: Color(red: 1.0, green: 0.56, blue: 0.12)
                                ) {
                                    showPDFToJPG = true
                                }
                            }
                        }

                        privacyCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 34)
                }
            }
            .navigationBarHidden(true)
        }
        .sheet(isPresented: $showCameraScanner) {
            DocumentCameraView { images in
                showCameraScanner = false
                if !images.isEmpty {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        cameraBatch = ScanBatch(images: images)
                    }
                }
            } onCancel: {
                showCameraScanner = false
            }
            .ignoresSafeArea()
        }
        .fullScreenCover(item: $cameraBatch) { batch in
            ScanEditorView(images: batch.images, title: "Bản scan")
        }
        .fullScreenCover(item: $importBatch) { batch in
            ImportedScanFlow(images: batch.images)
        }
        .fullScreenCover(isPresented: $showImageToPDF) {
            ImageToPDFView()
        }
        .fullScreenCover(isPresented: $showPDFToJPG) {
            PDFToJPGView()
        }
        .onChange(of: importItems) { items in
            guard !items.isEmpty else { return }
            Task {
                let images = await ImageLoader.load(items)
                await MainActor.run {
                    importItems = []
                    if !images.isEmpty {
                        importBatch = ScanBatch(images: images)
                    }
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            BachScanMark(size: 64)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 0) {
                    Text("Bách ")
                        .foregroundStyle(BachScanTheme.navy)
                    Text("Scan")
                        .foregroundStyle(BachScanTheme.accent)
                }
                .font(.system(size: 29, weight: .bold, design: .rounded))

                Text("Scan giấy tờ nhanh · gọn · offline")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(BachScanTheme.muted)
            }

            Spacer()
        }
        .padding(.top, 4)
    }

    private var featureChips: some View {
        HStack(spacing: 8) {
            FeatureChip(icon: "bolt.fill", title: "Nhanh chóng")
            FeatureChip(icon: "lock.shield.fill", title: "Bảo mật")
            FeatureChip(icon: "wifi.slash", title: "Offline")
            Spacer(minLength: 0)
        }
    }

    private var quickHero: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(BachScanTheme.accent.opacity(0.12))
                    .frame(width: 52, height: 52)
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(BachScanTheme.accent)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Scan nhanh. File gọn.")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(BachScanTheme.navy)
                Text("Tự nhận viền, chỉnh phối cảnh và nén PDF trước khi chia sẻ.")
                    .font(.caption)
                    .foregroundStyle(BachScanTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [Color.white.opacity(0.96), BachScanTheme.accent.opacity(0.055)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.9), lineWidth: 1)
        }
        .shadow(color: BachScanTheme.navy.opacity(0.05), radius: 18, x: 0, y: 8)
    }

    private var privacyCard: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.12))
                    .frame(width: 42, height: 42)
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.green)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Xử lý ngay trên iPhone")
                    .font(.subheadline.bold())
                    .foregroundStyle(BachScanTheme.navy)
                Text("Ảnh và PDF không cần tải lên máy chủ.")
                    .font(.caption)
                    .foregroundStyle(BachScanTheme.muted)
            }

            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.title3)
                .foregroundStyle(BachScanTheme.accent.opacity(0.8))
        }
        .padding(15)
        .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: BachScanTheme.navy.opacity(0.045), radius: 14, x: 0, y: 7)
    }
}

struct SectionTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(BachScanTheme.navy)
            Spacer()
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(BachScanTheme.muted.opacity(0.82))
        }
    }
}

struct FeatureChip: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
            Text(title)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(BachScanTheme.accent)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(BachScanTheme.accent.opacity(0.075), in: Capsule())
    }
}

struct MainActionCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            MainActionCardLabel(title: title, subtitle: subtitle, icon: icon, accent: accent)
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}

struct MainActionCardLabel: View {
    let title: String
    let subtitle: String
    let icon: String
    let accent: Color

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.18), accent.opacity(0.07)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 58, height: 58)

                Image(systemName: icon)
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(BachScanTheme.navy)
                Text(subtitle)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(BachScanTheme.muted)
                    .lineLimit(2)
            }

            Spacer()

            ZStack {
                Circle()
                    .fill(accent.opacity(0.09))
                    .frame(width: 34, height: 34)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(accent)
            }
        }
        .padding(15)
        .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white, lineWidth: 1)
        }
        .shadow(color: BachScanTheme.navy.opacity(0.055), radius: 16, x: 0, y: 8)
        .contentShape(Rectangle())
    }
}

struct CompactActionCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(accent.opacity(0.13))
                            .frame(width: 44, height: 44)
                        Image(systemName: icon)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(accent)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(accent.opacity(0.8))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(BachScanTheme.navy)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(BachScanTheme.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(15)
            .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white, lineWidth: 1)
            }
            .shadow(color: BachScanTheme.navy.opacity(0.05), radius: 14, x: 0, y: 7)
        }
        .buttonStyle(PressScaleButtonStyle())
    }
}

struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct DocumentCameraView: UIViewControllerRepresentable {
    let onComplete: ([UIImage]) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onComplete: onComplete, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onComplete: ([UIImage]) -> Void
        let onCancel: () -> Void

        init(onComplete: @escaping ([UIImage]) -> Void, onCancel: @escaping () -> Void) {
            self.onComplete = onComplete
            self.onCancel = onCancel
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            var images: [UIImage] = []
            for i in 0..<scan.pageCount {
                images.append(scan.imageOfPage(at: i).normalizedUp())
            }
            onComplete(images)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onCancel()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            onCancel()
        }
    }
}

enum ImageLoader {
    static func load(_ items: [PhotosPickerItem]) async -> [UIImage] {
        var result: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                result.append(image.normalizedUp())
            }
        }
        return result
    }
}

extension UIImage {
    func normalizedUp() -> UIImage {
        if imageOrientation == .up { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

enum PDFExportQuality: String, CaseIterable, Identifiable {
    case light = "Nhẹ"
    case standard = "Chuẩn"
    case sharp = "Rõ nét"

    var id: String { rawValue }

    var maxLongEdge: CGFloat {
        switch self {
        case .light: return 1350
        case .standard: return 1800
        case .sharp: return 2600
        }
    }

    var jpegQuality: CGFloat {
        switch self {
        case .light: return 0.58
        case .standard: return 0.74
        case .sharp: return 0.90
        }
    }
}

enum FileMaker {
    static func pdf(
        from images: [UIImage],
        name: String = "BachScan",
        quality: PDFExportQuality = .standard
    ) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(name)-\(Int(Date().timeIntervalSince1970)).pdf")

        let a4 = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: a4)

        try renderer.writePDF(to: url) { ctx in
            for original in images {
                autoreleasepool {
                    let image = pdfReadyImage(original, quality: quality)

                    ctx.beginPage()
                    UIColor.white.setFill()
                    ctx.fill(a4)

                    let inset = a4.insetBy(dx: 18, dy: 18)
                    let ratio = min(inset.width / image.size.width, inset.height / image.size.height)
                    let target = CGSize(width: image.size.width * ratio, height: image.size.height * ratio)
                    let rect = CGRect(
                        x: a4.midX - target.width / 2,
                        y: a4.midY - target.height / 2,
                        width: target.width,
                        height: target.height
                    )
                    image.draw(in: rect)
                }
            }
        }

        return url
    }

    private static func pdfReadyImage(_ image: UIImage, quality: PDFExportQuality) -> UIImage {
        let source = image.normalizedUp()
        let width = source.size.width * source.scale
        let height = source.size.height * source.scale
        let longEdge = max(width, height)
        let scale = min(1, quality.maxLongEdge / max(longEdge, 1))
        let pixelSize = CGSize(
            width: max(1, floor(width * scale)),
            height: max(1, floor(height * scale))
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true

        let resized = UIGraphicsImageRenderer(size: pixelSize, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: pixelSize))
            source.draw(in: CGRect(origin: .zero, size: pixelSize))
        }

        guard let jpeg = resized.jpegData(compressionQuality: quality.jpegQuality),
              let compressed = UIImage(data: jpeg) else {
            return resized
        }
        return compressed
    }

    static func jpgs(from images: [UIImage], quality: CGFloat = 0.94, prefix: String = "BachScan") -> [URL] {
        var urls: [URL] = []
        for (index, image) in images.enumerated() {
            guard let data = image.jpegData(compressionQuality: quality) else { continue }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(String(format: "%@_%03d.jpg", prefix, index + 1))
            do {
                try data.write(to: url, options: .atomic)
                urls.append(url)
            } catch {}
        }
        return urls
    }
}
