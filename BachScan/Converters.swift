import SwiftUI
import UIKit
import PhotosUI
import PDFKit
import UniformTypeIdentifiers

struct ImageToPDFView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var images: [UIImage] = []
    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var exporting = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

                VStack(spacing: 14) {
                    if images.isEmpty {
                        VStack(spacing: 16) {
                            Image(systemName: "photo.stack.fill")
                                .font(.system(size: 56))
                                .foregroundStyle(.indigo)

                            Text("Ghép ảnh thành PDF")
                                .font(.title2.bold())

                            Text("Chọn nhiều ảnh. Thứ tự ảnh đang chọn sẽ là thứ tự trang trong PDF.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)

                            PhotosPicker(selection: $pickerItems, maxSelectionCount: 50, matching: .images) {
                                Label("Chọn ảnh", systemImage: "photo.on.rectangle.angled")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 50)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.indigo)
                        }
                        .padding(24)
                        .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .padding(16)
                    } else {
                        ScrollView {
                            LazyVGrid(columns: [
                                GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10)
                            ], spacing: 10) {
                                ForEach(Array(images.enumerated()), id: \.offset) { index, image in
                                    ZStack(alignment: .bottomTrailing) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(height: 145)
                                            .clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 10))

                                        Text("\(index + 1)")
                                            .font(.caption.bold())
                                            .foregroundStyle(.white)
                                            .padding(6)
                                            .background(.black.opacity(0.6), in: Circle())
                                            .padding(6)
                                    }
                                }
                            }
                            .padding(12)
                        }

                        VStack(spacing: 10) {
                            HStack {
                                PhotosPicker(selection: $pickerItems, maxSelectionCount: 50, matching: .images) {
                                    Label("Chọn lại", systemImage: "photo")
                                }
                                .buttonStyle(.bordered)

                                Button(role: .destructive) {
                                    images = []
                                    pickerItems = []
                                } label: {
                                    Label("Xóa", systemImage: "trash")
                                }
                                .buttonStyle(.bordered)
                            }

                            Button {
                                export()
                            } label: {
                                Label(exporting ? "Đang tạo PDF…" : "Tạo & chia sẻ PDF", systemImage: "doc.fill")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 50)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.indigo)
                            .disabled(exporting)
                        }
                        .padding(12)
                        .background(.background)
                    }
                }
            }
            .navigationTitle("Ảnh → PDF")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                }
            }
            .onChange(of: pickerItems) { items in
                guard !items.isEmpty else { return }
                Task {
                    let loaded = await ImageLoader.load(items)
                    await MainActor.run {
                        images = loaded
                    }
                }
            }
            .sheet(isPresented: $showShare) {
                ShareSheet(items: shareItems)
            }
        }
    }

    private func export() {
        exporting = true
        let source = images
        DispatchQueue.global(qos: .userInitiated).async {
            let url = try? FileMaker.pdf(from: source, name: "BachScan-Images")
            DispatchQueue.main.async {
                exporting = false
                if let url {
                    shareItems = [url]
                    showShare = true
                }
            }
        }
    }
}

enum JPGQuality: String, CaseIterable, Identifiable {
    case fast = "Nhanh"
    case standard = "Chuẩn"
    case sharp = "Rõ nét"

    var id: String { rawValue }

    var pixelWidth: CGFloat {
        switch self {
        case .fast: return 1200
        case .standard: return 2000
        case .sharp: return 3000
        }
    }

    var jpegQuality: CGFloat {
        switch self {
        case .fast: return 0.78
        case .standard: return 0.90
        case .sharp: return 0.96
        }
    }
}

struct PDFToJPGView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var showImporter = false
    @State private var document: PDFDocument?
    @State private var fileName = "PDF"
    @State private var thumbnails: [UIImage] = []
    @State private var selectedPages: Set<Int> = []
    @State private var quality: JPGQuality = .standard
    @State private var showShare = false
    @State private var shareItems: [Any] = []
    @State private var exporting = false
    @State private var message = ""

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemGroupedBackground).ignoresSafeArea()

                if let document {
                    VStack(spacing: 0) {
                        controlBar(pageCount: document.pageCount)

                        ScrollView {
                            LazyVGrid(columns: [
                                GridItem(.flexible(), spacing: 12),
                                GridItem(.flexible(), spacing: 12)
                            ], spacing: 12) {
                                ForEach(0..<document.pageCount, id: \.self) { index in
                                    pageCell(index)
                                }
                            }
                            .padding(12)
                        }

                        exportBar
                    }
                } else {
                    emptyState
                }
            }
            .navigationTitle("PDF → JPG")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.pdf],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        loadPDF(url)
                    }
                case .failure(let error):
                    message = error.localizedDescription
                }
            }
            .sheet(isPresented: $showShare) {
                ShareSheet(items: shareItems)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.richtext.fill")
                .font(.system(size: 58))
                .foregroundStyle(.orange)

            Text("Chuyển PDF thành JPG")
                .font(.title2.bold())

            Text("Chọn PDF → chọn trang cần lấy → chọn chất lượng → xuất JPG.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button {
                showImporter = true
            } label: {
                Label("Chọn file PDF", systemImage: "folder.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)

            if !message.isEmpty {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .padding(24)
        .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(16)
    }

    private func controlBar(pageCount: Int) -> some View {
        VStack(spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(fileName)
                        .font(.subheadline.bold())
                        .lineLimit(1)
                    Text("\(pageCount) trang · đã chọn \(selectedPages.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(selectedPages.count == pageCount ? "Bỏ chọn" : "Chọn tất cả") {
                    if selectedPages.count == pageCount {
                        selectedPages.removeAll()
                    } else {
                        selectedPages = Set(0..<pageCount)
                    }
                }
                .font(.caption.bold())
            }

            Picker("Chất lượng", selection: $quality) {
                ForEach(JPGQuality.allCases) { q in
                    Text(q.rawValue).tag(q)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding(12)
        .background(.background)
    }

    private func pageCell(_ index: Int) -> some View {
        Button {
            if selectedPages.contains(index) {
                selectedPages.remove(index)
            } else {
                selectedPages.insert(index)
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 6) {
                    if thumbnails.indices.contains(index) {
                        Image(uiImage: thumbnails[index])
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .background(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    Text("Trang \(index + 1)")
                        .font(.caption.bold())
                        .foregroundStyle(.primary)
                }
                .padding(8)
                .background(.background, in: RoundedRectangle(cornerRadius: 12))

                Image(systemName: selectedPages.contains(index) ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(selectedPages.contains(index) ? Color.orange : Color.gray)
                    .padding(10)
            }
        }
        .buttonStyle(.plain)
    }

    private var exportBar: some View {
        VStack(spacing: 8) {
            if !message.isEmpty {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Button {
                    reset()
                } label: {
                    Label("PDF khác", systemImage: "arrow.triangle.2.circlepath")
                        .frame(height: 46)
                }
                .buttonStyle(.bordered)

                Button {
                    exportSelected()
                } label: {
                    Label(exporting ? "Đang xuất…" : "Xuất JPG", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .disabled(selectedPages.isEmpty || exporting)
            }
        }
        .padding(12)
        .background(.background)
    }

    private func loadPDF(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let data = try Data(contentsOf: url)
            guard let doc = PDFDocument(data: data) else {
                message = "Không đọc được file PDF."
                return
            }

            document = doc
            fileName = url.deletingPathExtension().lastPathComponent
            selectedPages = Set(0..<doc.pageCount)
            thumbnails = (0..<doc.pageCount).compactMap { index in
                guard let page = doc.page(at: index) else { return nil }
                return page.thumbnail(of: CGSize(width: 320, height: 440), for: .mediaBox)
            }
            message = ""
        } catch {
            message = error.localizedDescription
        }
    }

    private func exportSelected() {
        guard let document else { return }

        exporting = true
        message = "Đang chuyển \(selectedPages.count) trang…"

        let indexes = selectedPages.sorted()
        let quality = quality
        let prefix = fileName.replacingOccurrences(of: "/", with: "-")

        DispatchQueue.global(qos: .userInitiated).async {
            var urls: [URL] = []

            for index in indexes {
                autoreleasepool {
                    guard let page = document.page(at: index),
                          let image = render(page: page, pixelWidth: quality.pixelWidth),
                          let data = image.jpegData(compressionQuality: quality.jpegQuality) else {
                        return
                    }

                    let url = FileManager.default.temporaryDirectory
                        .appendingPathComponent(String(format: "%@_%03d.jpg", prefix, index + 1))

                    do {
                        try data.write(to: url, options: .atomic)
                        urls.append(url)
                    } catch {}
                }
            }

            DispatchQueue.main.async {
                exporting = false
                if urls.isEmpty {
                    message = "Không tạo được ảnh JPG."
                } else {
                    message = "Đã tạo \(urls.count) ảnh JPG."
                    shareItems = urls
                    showShare = true
                }
            }
        }
    }

    private func reset() {
        document = nil
        thumbnails = []
        selectedPages = []
        message = ""
        showImporter = true
    }

    private func render(page: PDFPage, pixelWidth: CGFloat) -> UIImage? {
        let bounds = page.bounds(for: .mediaBox)
        guard bounds.width > 0, bounds.height > 0 else { return nil }

        let scale = pixelWidth / bounds.width
        let size = CGSize(width: pixelWidth, height: bounds.height * scale)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true

        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            ctx.cgContext.saveGState()
            ctx.cgContext.translateBy(x: 0, y: size.height)
            ctx.cgContext.scaleBy(x: scale, y: -scale)
            page.draw(with: .mediaBox, to: ctx.cgContext)
            ctx.cgContext.restoreGState()
        }
    }
}
