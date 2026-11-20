import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

@MainActor
struct EffectStudio: View {
    private enum AddAction { case files, drawing }

    @Binding var preset: EffectPreset
    @ObservedObject var store: EffectStore
    let frames: CameraFrames
    let status: CameraStatus

    @Environment(\.dismiss) private var dismiss
    @State private var selectedID: UUID?
    @State private var deletedLayers: [(Int, EffectLayer)] = []
    @State private var deletedPreset: EffectPreset?
    @State private var proposedDeletion: EffectPreset?
    @State private var showAdd = false
    @State private var addAction: AddAction?
    @State private var showLibrary = false
    @State private var showDrawing = false
    @State private var showFiles = false
    @State private var showExport = false
    @State private var picker: PhotosPickerItem?
    @State private var export: EffectDocument?
    @State private var removeBackground = false
    @State private var processing = false
    @State private var error: String?
    @State private var savedPreset: EffectPreset?
    @State private var dragOrigin: CGPoint?

    private var selected: EffectLayer? { preset.layers.first { $0.id == selectedID } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    preview
                    settings
                    layers
                    if let selected { LayerControls(layer: binding(for: selected)) }
                }
                .padding(16)
            }
            .background(Palette.background)
            .navigationTitle("Xưởng hiệu ứng")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Xong") { dismiss() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { showLibrary = true } label: { Image(systemName: "folder") }
                        .accessibilityLabel("Hiệu ứng đã lưu")
                    Button(savedPreset == preset ? "Đã lưu" : "Lưu") { save() }
                        .disabled(savedPreset == preset)
                        .fontWeight(.semibold)
                }
            }
        }
        .onAppear { selectedID = preset.layers.last?.id }
        .onChange(of: picker) { _, item in
            if let item { Task { await importPhoto(item) } }
        }
        .sheet(isPresented: $showAdd, onDismiss: continueAdding) {
            addSheet
                .presentationDetents([.large])
        }
        .sheet(isPresented: $showLibrary) { librarySheet }
        .sheet(isPresented: $showDrawing) {
            DrawingSheet { data in
                add(.init(name: "Nét vẽ tay", kind: .image, image: data))
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.bachEffect, .image]) { result in
            switch result {
            case .success(let url): Task { await importFile(url) }
            case .failure(let error): self.error = error.localizedDescription
            }
        }
        .fileExporter(isPresented: $showExport, document: export, contentType: .bachEffect,
                      defaultFilename: preset.name.replacingOccurrences(of: "/", with: "-")) { result in
            if case .failure(let error) = result { self.error = error.localizedDescription }
            export = nil
        }
        .alert("Xưởng hiệu ứng", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(error ?? "")
        }
    }

    private var preview: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                CameraSurface(frames: frames)
                    .overlay(alignment: .topLeading) {
                        if status == .sample {
                            Text("KHUNG MẪU")
                                .font(.caption2.weight(.semibold))
                                .tracking(1.3)
                                .padding(10)
                        }
                    }
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 5)
                        .onChanged { value in
                            guard let index = preset.layers.firstIndex(where: { $0.id == selectedID }) else {
                                return
                            }
                            if dragOrigin == nil {
                                dragOrigin = CGPoint(x: preset.layers[index].x, y: preset.layers[index].y)
                            }
                            guard let start = dragOrigin else { return }
                            preset.layers[index].x = Double(start.x + value.translation.width / proxy.size.width)
                                .clamped(-1...1)
                            preset.layers[index].y = Double(start.y + value.translation.height / proxy.size.height)
                                .clamped(-1...1)
                        }
                        .onEnded { _ in dragOrigin = nil }
                    )
            }
            .frame(width: 171, height: 304)
            .clipShape(.rect(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Palette.border))
            Text(selected.map { "Kéo trên camera để di chuyển \($0.name)" } ?? "Thêm một lớp để bắt đầu")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Tên hiệu ứng", text: $preset.name)
                .font(.headline)
                .accessibilityLabel("Tên hiệu ứng")
            Divider()
            Picker("Tông màu", selection: $preset.look) {
                ForEach(Look.allCases) { Text($0.label).tag($0) }
            }
            ValueSlider(title: "Mịn da", value: $preset.beauty, range: 0...1, percent: true)
            HStack {
                Button { replace(with: EffectPreset()) } label: { Label("Tạo mới", systemImage: "plus.square") }
                Spacer()
                Button { exportPreset() } label: { Label("Xuất .bachfx", systemImage: "square.and.arrow.up") }
            }
            .font(.caption.weight(.semibold))
        }
        .padding(14)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 16))
    }

    private var layers: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Lớp hiệu ứng").font(.headline)
                Text("\(preset.layers.count)").font(.caption.monospacedDigit()).foregroundStyle(Palette.secondary)
                Spacer()
                if !deletedLayers.isEmpty {
                    Button("Hoàn tác xóa", systemImage: "arrow.uturn.backward") { undoLayer() }
                        .labelStyle(.iconOnly)
                }
                Button("Thêm", systemImage: "plus") { showAdd = true }
                    .buttonStyle(.borderedProminent)
                    .disabled(processing)
            }
            if preset.layers.filter(\.visible).reduce(0, { $0 + $1.copies }) > 35 {
                Text("Nhiều lớp đang bật có thể làm khung hình chậm khi quay.")
                    .font(.caption)
                    .foregroundStyle(Palette.secondary)
            }
            if processing {
                ProgressView("Đang nhập tài nguyên…").font(.caption)
            }
            if preset.layers.isEmpty {
                Text("Thêm ảnh, nét vẽ hoặc chọn một lớp có sẵn.")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondary)
            }
            ForEach(Array(preset.layers.reversed())) { layer in
                layerRow(layer)
            }
        }
    }

    private func layerRow(_ layer: EffectLayer) -> some View {
        HStack(spacing: 6) {
            Button {
                dragOrigin = nil
                selectedID = layer.id
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: layer.anchor.icon)
                        .foregroundStyle(selectedID == layer.id ? Palette.accent : Palette.secondary)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(layer.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(layer.anchor.label).font(.caption).foregroundStyle(Palette.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                if let index = preset.layers.firstIndex(where: { $0.id == layer.id }) {
                    preset.layers[index].visible.toggle()
                }
            } label: {
                Image(systemName: layer.visible ? "eye" : "eye.slash")
                    .frame(width: 40, height: 44)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.secondary)
            .accessibilityLabel(layer.visible ? "Ẩn \(layer.name)" : "Hiện \(layer.name)")
            Menu {
                Button("Đưa lên trên", systemImage: "arrow.up") { move(layer.id, step: 1) }
                    .disabled(preset.layers.last?.id == layer.id)
                Button("Đưa xuống dưới", systemImage: "arrow.down") { move(layer.id, step: -1) }
                    .disabled(preset.layers.first?.id == layer.id)
                Button("Nhân bản", systemImage: "plus.square.on.square") { add(layer.duplicated()) }
                Button("Xóa lớp", systemImage: "trash", role: .destructive) { deleteLayer(layer.id) }
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 36, height: 44)
                    .foregroundStyle(Palette.secondary)
            }
            .accessibilityLabel("Tùy chọn \(layer.name)")
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 3)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(
            selectedID == layer.id ? Palette.accent.opacity(0.64) : Palette.border
        ))
    }

    private var addSheet: some View {
        NavigationStack {
            List {
                Section("Tài nguyên của Bách") {
                    PhotosPicker(selection: $picker, matching: .images) {
                        Label("Ảnh từ thư viện", systemImage: "photo.on.rectangle")
                    }
                    Button("Ảnh hoặc .bachfx từ Files", systemImage: "folder") {
                        addAction = .files
                        showAdd = false
                    }
                    Button("Vẽ tay", systemImage: "paintbrush.pointed") {
                        addAction = .drawing
                        showAdd = false
                    }
                    Button("Thêm chữ", systemImage: "textformat") {
                        add(.init(name: "Chữ", kind: .text, content: "Gõ chữ của Bách", scale: 0.45))
                    }
                    Toggle("Tách nền khi nhập ảnh", isOn: $removeBackground)
                }
                Section("Mẫu có sẵn") {
                    ForEach(LayerTemplate.catalog) { template in
                        Button {
                            add(template.makeLayer())
                        } label: {
                            HStack {
                                Label(template.layer.name, systemImage: template.icon)
                                Spacer()
                                Text(template.layer.anchor.label)
                                    .font(.caption)
                                    .foregroundStyle(Palette.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Thêm lớp")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Đóng") { showAdd = false } } }
        }
    }

    private var librarySheet: some View {
        NavigationStack {
            List {
                if let deletedPreset {
                    Button("Khôi phục \(deletedPreset.name)", systemImage: "arrow.uturn.backward") {
                        do {
                            try store.save(deletedPreset)
                            self.deletedPreset = nil
                        } catch {
                            showError(error)
                        }
                    }
                }
                if store.presets.isEmpty {
                    Text(store.loadError ?? "Chưa có hiệu ứng tự lưu.").foregroundStyle(Palette.secondary)
                }
                ForEach(store.presets) { item in
                    HStack {
                        Button(item.name) {
                            replace(with: item, saved: true)
                            showLibrary = false
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .buttonStyle(.borderless)
                        Menu {
                            Button("Nhân bản", systemImage: "plus.square.on.square") {
                                var copy = item
                                copy.name += " · bản sao"
                                do { try store.save(copy, asCopy: true) }
                                catch { showError(error) }
                            }
                            Button("Xóa hiệu ứng", systemImage: "trash", role: .destructive) {
                                proposedDeletion = item
                            }
                        } label: {
                            Image(systemName: "ellipsis").padding(8)
                        }
                        .accessibilityLabel("Tùy chọn \(item.name)")
                    }
                }
            }
            .navigationTitle("Hiệu ứng của Bách")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Đóng") { showLibrary = false } } }
            .alert("Xóa hiệu ứng đã lưu?", isPresented: Binding(
                get: { proposedDeletion != nil },
                set: { if !$0 { proposedDeletion = nil } }
            ), presenting: proposedDeletion) { item in
                Button("Xóa", role: .destructive) { deletePreset(item) }
                Button("Hủy", role: .cancel) {}
            } message: { item in
                Text(item.name)
            }
        }
    }

    private func binding(for layer: EffectLayer) -> Binding<EffectLayer> {
        Binding(
            get: { preset.layers.first { $0.id == layer.id } ?? layer },
            set: { updated in
                if let index = preset.layers.firstIndex(where: { $0.id == layer.id }) {
                    preset.layers[index] = updated
                }
            }
        )
    }

    private func add(_ layer: EffectLayer) {
        preset.layers.append(layer)
        selectedID = layer.id
        dragOrigin = nil
        showAdd = false
    }

    private func move(_ id: UUID, step: Int) {
        guard let index = preset.layers.firstIndex(where: { $0.id == id }),
              preset.layers.indices.contains(index + step) else { return }
        preset.layers.swapAt(index, index + step)
    }

    private func deleteLayer(_ id: UUID) {
        guard let index = preset.layers.firstIndex(where: { $0.id == id }) else { return }
        let layer = preset.layers.remove(at: index)
        deletedLayers.append((index, layer))
        if selectedID == id { selectedID = preset.layers.last?.id }
        dragOrigin = nil
    }

    private func undoLayer() {
        guard let (index, layer) = deletedLayers.popLast() else { return }
        preset.layers.insert(layer, at: min(index, preset.layers.count))
        selectedID = layer.id
    }

    private func deletePreset(_ item: EffectPreset) {
        do {
            try store.remove(item.id)
            deletedPreset = item
            if preset.id == item.id { replace(with: EffectPreset.samples[0]) }
        } catch {
            showError(error)
        }
    }

    private func replace(with item: EffectPreset, saved: Bool = false) {
        preset = item
        savedPreset = saved ? item : nil
        selectedID = item.layers.last?.id
        deletedLayers = []
        dragOrigin = nil
    }

    private func save() {
        do {
            let sample = EffectPreset.samples.contains { $0.id == preset.id }
            let saved = try store.save(preset, asCopy: sample)
            preset = saved
            savedPreset = saved
        } catch {
            showError(error)
        }
    }

    private func exportPreset() {
        do {
            export = try EffectDocument(preset: preset)
            showExport = true
        } catch {
            showError(error)
        }
    }

    private func importPhoto(_ item: PhotosPickerItem) async {
        guard !processing else { return }
        processing = true
        showAdd = false
        defer {
            picker = nil
            processing = false
        }
        do {
            guard let bytes = try await item.loadTransferable(type: Data.self) else { throw EffectError.invalidImage }
            let cutout = removeBackground
            let data = try await Task.detached(priority: .userInitiated) {
                try AssetImport.prepareImage(bytes, removeBackground: cutout)
            }.value
            add(.init(name: "Ảnh thư viện", kind: .image, image: data))
        } catch {
            showError(error)
        }
    }

    private func importFile(_ url: URL) async {
        guard !processing else { return }
        processing = true
        defer { processing = false }
        do {
            let cutout = removeBackground
            let ext = url.pathExtension.lowercased()
            if ext == "bachfx" {
                var imported = try await Task.detached(priority: .userInitiated) {
                    var preset = try EffectPackage.decode(AssetImport.readFile(url))
                    var prepared: [Data: Data] = [:]
                    var byteCount = 0
                    for index in preset.layers.indices {
                        guard preset.layers[index].kind == .image else {
                            preset.layers[index].image = nil
                            continue
                        }
                        guard let original = preset.layers[index].image else {
                            throw EffectError.invalidImage
                        }
                        if let cached = prepared[original] {
                            preset.layers[index].image = cached
                        } else {
                            let image = try AssetImport.prepareImage(original)
                            byteCount += image.count
                            guard byteCount <= 32 * 1024 * 1024 else { throw EffectError.oversizedFile }
                            prepared[original] = image
                            preset.layers[index].image = image
                        }
                    }
                    return preset
                }.value
                imported.id = UUID()
                replace(with: imported)
            } else {
                let data = try await Task.detached(priority: .userInitiated) {
                    try AssetImport.prepareImage(AssetImport.readFile(url), removeBackground: cutout)
                }.value
                let name = url.deletingPathExtension().lastPathComponent
                add(.init(name: String(name.prefix(96)), kind: .image, image: data))
            }
        } catch {
            showError(error)
        }
    }

    private func continueAdding() {
        switch addAction {
        case .files: showFiles = true
        case .drawing: showDrawing = true
        case nil: break
        }
        addAction = nil
    }

    private func showError(_ error: Error) { self.error = error.localizedDescription }
}

struct LayerControls: View {
    @Binding var layer: EffectLayer
    static let colors = ["FFFFFF", "FFF0D8", "FFE19A", "FF8059", "F16FB7", "A381FF", "79DFF2", "6ADE9C", "301E32"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Chỉnh lớp").font(.headline)
            TextField("Tên lớp", text: $layer.name)
                .textFieldStyle(.roundedBorder)
            if layer.kind == .text {
                TextField("Nội dung chữ", text: $layer.content)
                    .textFieldStyle(.roundedBorder)
            }
            Picker("Gắn vào", selection: $layer.anchor) {
                ForEach(Anchor.allCases) { Label($0.label, systemImage: $0.icon).tag($0) }
            }
            if layer.anchor == .face {
                Picker("Điểm bám", selection: $layer.facePoint) {
                    ForEach(FacePoint.allCases) { Text($0.label).tag($0) }
                }
            }
            Picker("Chuyển động", selection: $layer.motion) {
                ForEach(Motion.allCases) { Text($0.label).tag($0) }
            }
            if layer.motion != .still {
                ValueSlider(title: "Tốc độ", value: $layer.speed, range: 0.1...4, percent: true)
            }
            Stepper("Số bản sao: \(layer.copies)", value: $layer.copies, in: 1...15)
                .font(.subheadline)
            ValueSlider(title: "Vị trí ngang", value: $layer.x, range: -1...1, percent: true)
            ValueSlider(title: "Vị trí dọc", value: $layer.y, range: -1...1, percent: true)
            ValueSlider(title: "Kích thước", value: $layer.scale, range: 0.03...1.5, percent: true)
            ValueSlider(title: "Góc xoay", value: $layer.angle, range: -180...180)
            ValueSlider(title: "Độ hiển thị", value: $layer.opacity, range: 0...1, percent: true)
            if layer.kind != .image {
                InkPalette(ink: $layer.color)
            }
        }
        .padding(14)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct ValueSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var percent = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                Spacer()
                Text(percent ? "\(Int(value * 100))%" : "\(Int(value))°").monospacedDigit()
                    .foregroundStyle(Palette.secondary)
            }
            .font(.caption.weight(.medium))
            Slider(value: $value, in: range).accessibilityLabel(title)
        }
    }
}

struct InkPalette: View {
    @Binding var ink: String

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 4) {
                ForEach(LayerControls.colors, id: \.self) { hex in
                    Button {
                        ink = hex
                    } label: {
                        Circle().fill(Color(uiColor: UIColor(effectHex: hex)))
                            .frame(width: 23, height: 23)
                            .overlay {
                                if ink == hex { Circle().stroke(.white, lineWidth: 2).padding(-3) }
                            }
                            .frame(width: 32, height: 38)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Màu \(hex)")
                }
            }
            .padding(.horizontal, 3)
        }
        .scrollIndicators(.hidden)
    }
}
