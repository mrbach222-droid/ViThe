import CoreImage
import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import Vision

@MainActor
final class EffectStore: ObservableObject {
    @Published private(set) var presets: [EffectPreset] = []
    @Published private(set) var loadError: String?

    private let file: URL

    init() {
        let root = URL.applicationSupportDirectory.appendingPathComponent("BachCamera", isDirectory: true)
        file = root.appendingPathComponent("Effects.json")
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            presets = try JSONDecoder().decode([EffectPreset].self, from: Data(contentsOf: file))
        } catch {
            loadError = "Không đọc được thư viện hiệu ứng đã lưu."
        }
    }

    @discardableResult
    func save(_ preset: EffectPreset, asCopy: Bool = false) throws -> EffectPreset {
        var saved = preset
        saved.normalize()
        if asCopy { saved.id = UUID() }
        var updated = presets
        if let index = updated.firstIndex(where: { $0.id == saved.id }) {
            updated[index] = saved
        } else {
            updated.append(saved)
        }
        try write(updated)
        return saved
    }

    func remove(_ id: UUID) throws {
        try write(presets.filter { $0.id != id })
    }

    private func write(_ updated: [EffectPreset]) throws {
        if let loadError {
            throw NSError(domain: "BachCamera.Effects", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: loadError])
        }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try JSONEncoder().encode(updated).write(to: file, options: .atomic)
        presets = updated
    }
}

extension UTType {
    static let bachEffect = UTType(exportedAs: "vn.bach.camera.effect", conformingTo: .json)
}

struct EffectDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.bachEffect] }
    let data: Data

    init(preset: EffectPreset) throws {
        data = try JSONEncoder().encode(EffectPackage(preset))
        guard data.count <= 32 * 1024 * 1024 else { throw EffectError.oversizedFile }
    }

    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        _ = try EffectPackage.decode(bytes)
        data = bytes
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

enum AssetImport {
    static func readFile(_ url: URL) throws -> Data {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        let size = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard size.isRegularFile == true else { throw CocoaError(.fileReadUnknown) }
        guard let byteCount = size.fileSize, byteCount <= 32 * 1024 * 1024 else {
            throw EffectError.oversizedFile
        }
        let bytes = try Data(contentsOf: url)
        guard bytes.count <= 32 * 1024 * 1024 else { throw EffectError.oversizedFile }
        return bytes
    }

    static func prepareImage(_ data: Data, removeBackground: Bool = false) throws -> Data {
        guard data.count <= 32 * 1024 * 1024 else { throw EffectError.oversizedFile }
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 768
        ] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else {
            throw EffectError.invalidImage
        }
        guard removeBackground else {
            guard let encoded = UIImage(cgImage: image).pngData() else { throw EffectError.invalidImage }
            return encoded
        }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        try handler.perform([request])
        guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
            throw NSError(domain: "BachCamera.Image", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy chủ thể để tách nền."])
        }
        let mask = try observation.generateScaledMaskForImage(forInstances: observation.allInstances,
                                                                from: handler)
        let input = CIImage(cgImage: image)
        let background = CIImage(color: .clear).cropped(to: input.extent)
        let output = input.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: background,
            kCIInputMaskImageKey: CIImage(cvPixelBuffer: mask)
        ]).cropped(to: input.extent)
        guard let cutout = CIContext().createCGImage(output, from: input.extent),
              let encoded = UIImage(cgImage: cutout).pngData() else {
            throw EffectError.invalidImage
        }
        return encoded
    }
}
