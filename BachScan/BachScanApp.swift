import SwiftUI
import UIKit
import PhotosUI
import VisionKit
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
import PDFKit
import UniformTypeIdentifiers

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
                try? await Task.sleep(nanoseconds: 1_650_000_000)
                withAnimation(.easeOut(duration: 0.38)) {
                    showSplash = false
                }
            }
        }
    }
}

struct BachScanSplashView: View {
    @State private var appeared = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.white,
                    Color(red: 0.95, green: 0.99, blue: 0.99),
                    Color.white
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            Circle()
                .fill(Color.teal.opacity(0.08))
                .frame(width: 430, height: 430)
                .blur(radius: 2)
                .offset(y: -135)

            VStack(spacing: 22) {
                ZStack {
                    RoundedRectangle(cornerRadius: 42, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.black, Color(red: 0.02, green: 0.18, blue: 0.19)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 176, height: 176)
                        .shadow(color: Color.teal.opacity(0.35), radius: 24, y: 10)

                    RoundedRectangle(cornerRadius: 42, style: .continuous)
                        .stroke(Color.teal.opacity(0.8), lineWidth: 2)
                        .frame(width: 176, height: 176)

                    Image(systemName: "doc.viewfinder.fill")
                        .font(.system(size: 76, weight: .medium))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, .teal],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
                .scaleEffect(appeared ? 1 : 0.88)
                .opacity(appeared ? 1 : 0)

                VStack(spacing: 9) {
                    HStack(spacing: 0) {
                        Text("Bách ")
                            .foregroundStyle(Color.primary)
                        Text("Scan")
                            .foregroundStyle(Color.teal)
                    }
                    .font(.system(size: 38, weight: .bold, design: .rounded))

                    Text("Scan ảnh sang PDF và giải nén PDF sang Ảnh")
                        .font(.system(size: 15, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
                .offset(y: appeared ? 0 : 12)
                .opacity(appeared ? 1 : 0)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.65, dampingFraction: 0.82)) {
                appeared = true
            }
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
                Color(.systemGroupedBackground).ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        header

                        VStack(spacing: 12) {
                            ActionCard(
                                title: "Quét giấy tờ",
                                subtitle: "Chụp tự nhận viền · cân thẳng · lọc màu",
                                icon: "doc.viewfinder",
                                tint: .teal
                            ) {
                                showCameraScanner = true
                            }

                            PhotosPicker(
                                selection: $importItems,
                                maxSelectionCount: 30,
                                matching: .images
                            ) {
                                ActionCardLabel(
                                    title: "Chọn ảnh để scan",
                                    subtitle: "Kéo 4 góc · sửa méo · xuất PDF/JPG",
                                    icon: "photo.on.rectangle.angled",
                                    tint: .blue
                                )
                            }
                            .buttonStyle(.plain)

                            ActionCard(
                                title: "Ảnh → PDF",
                                subtitle: "Ghép nhiều ảnh thành một file PDF",
                                icon: "photo.stack.fill",
                                tint: .indigo
                            ) {
                                showImageToPDF = true
                            }

                            ActionCard(
                                title: "PDF → JPG",
                                subtitle: "Tách từng trang PDF thành ảnh JPG",
                                icon: "doc.richtext.fill",
                                tint: .orange
                            ) {
                                showPDFToJPG = true
                            }
                        }

                        privacyCard
                    }
                    .padding(16)
                    .padding(.bottom, 30)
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
        HStack(alignment: .center, spacing: 14) {
            Image("BachScanLogo")
                .resizable()
                .scaledToFill()
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.teal.opacity(0.24), lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text("Bách Scan")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text("Scan giấy tờ nhanh · gọn · offline")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private var privacyCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lock.shield.fill")
                .font(.title3)
                .foregroundStyle(.green)
            VStack(alignment: .leading, spacing: 4) {
                Text("Xử lý ngay trên iPhone")
                    .font(.subheadline.bold())
                Text("Ảnh và PDF không cần tải lên máy chủ. File chỉ được tạo khi bạn chủ động xuất hoặc chia sẻ.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct ActionCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ActionCardLabel(title: title, subtitle: subtitle, icon: icon, tint: tint)
        }
        .buttonStyle(.plain)
    }
}

struct ActionCardLabel: View {
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(tint.opacity(0.14))
                    .frame(width: 52, height: 52)
                Image(systemName: icon)
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.subheadline.bold())
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.black.opacity(0.04), lineWidth: 1)
        }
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
