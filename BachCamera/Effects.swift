import Foundation

enum Anchor: String, Codable, CaseIterable, Identifiable {
    case head, face, around, screen

    var id: Self { self }

    var label: String {
        switch self {
        case .head: "Đỉnh đầu"
        case .face: "Khuôn mặt"
        case .around: "Quanh người"
        case .screen: "Màn hình"
        }
    }

    var icon: String {
        switch self {
        case .head: "crown"
        case .face: "face.smiling"
        case .around: "person.crop.circle"
        case .screen: "viewfinder"
        }
    }
}

enum FacePoint: String, Codable, CaseIterable, Identifiable {
    case center, forehead, leftCheek, rightCheek, nose, mouth, eyes
    var id: Self { self }

    var label: String {
        switch self {
        case .center: "Giữa mặt"
        case .forehead: "Trán"
        case .leftCheek: "Má trái (trên ảnh)"
        case .rightCheek: "Má phải (trên ảnh)"
        case .nose: "Mũi"
        case .mouth: "Miệng"
        case .eyes: "Giữa hai mắt"
        }
    }
}

enum Motion: String, Codable, CaseIterable, Identifiable {
    case still, float, orbit, sway, fall, spin, pulse
    var id: Self { self }

    var label: String {
        switch self {
        case .still: "Đứng yên"
        case .float: "Lơ lửng"
        case .orbit: "Bay vòng"
        case .sway: "Lắc lư"
        case .fall: "Rơi"
        case .spin: "Xoay"
        case .pulse: "Nhấp nhô"
        }
    }
}

enum Look: String, Codable, CaseIterable, Identifiable {
    case original, golden, pastel, film, noir, cool, blackGold, rose
    var id: Self { self }

    var label: String {
        switch self {
        case .original: "Gốc"
        case .golden: "Nắng chiều"
        case .pastel: "Pastel"
        case .film: "Film"
        case .noir: "Đen trắng"
        case .cool: "Đêm xanh"
        case .blackGold: "Đen vàng"
        case .rose: "Hồng sương"
        }
    }
}

enum LayerKind: String, Codable {
    case glyph, bird, image, text, frame, grain, leak
}

struct EffectLayer: Codable, Equatable, Identifiable {
    var id = UUID()
    var name: String
    var kind: LayerKind
    var content = ""
    var image: Data?
    var anchor: Anchor = .screen
    var facePoint: FacePoint = .center
    var motion: Motion = .still
    var x = 0.0
    var y = 0.0
    var scale = 0.22
    var angle = 0.0
    var opacity = 1.0
    var speed = 1.0
    var copies = 1
    var visible = true
    var color = "FFFFFF"

    func duplicated() -> Self {
        var copy = self
        copy.id = UUID()
        copy.name += " · bản sao"
        return copy
    }

    mutating func normalize() {
        name = String(name.prefix(96))
        content = String(content.prefix(160))
        x = x.clamped(-1...1)
        y = y.clamped(-1...1)
        scale = scale.clamped(0.03...1.5)
        angle = angle.clamped(-180...180)
        opacity = opacity.clamped(0...1)
        speed = speed.clamped(0.1...4)
        copies = min(max(copies, 1), 15)
    }
}

struct EffectPreset: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = "Hiệu ứng mới"
    var look: Look = .original
    var beauty = 0.0
    var layers: [EffectLayer] = []

    mutating func normalize() {
        name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(96))
        if name.isEmpty { name = "Hiệu ứng mới" }
        beauty = beauty.clamped(0...1)
        var seen = Set<UUID>()
        for index in layers.indices {
            layers[index].normalize()
            if !seen.insert(layers[index].id).inserted {
                layers[index].id = UUID()
                seen.insert(layers[index].id)
            }
        }
    }
}

extension Double {
    func clamped(_ range: ClosedRange<Double>) -> Double {
        Swift.max(range.lowerBound, Swift.min(self, range.upperBound))
    }
}

struct LayerTemplate: Identifiable {
    let layer: EffectLayer
    let icon: String

    var id: String { layer.name }

    func makeLayer() -> EffectLayer {
        var result = layer
        result.id = UUID()
        return result
    }

    static let catalog: [Self] = [
        .init(layer: .init(name: "Chim Hồng", kind: .bird, anchor: .head,
                           motion: .orbit, scale: 0.16, copies: 5, color: "F16FB7"), icon: "bird"),
        glyph("Tai mèo", "🐱", .head, .still, 0.18, y: -0.06),
        glyph("Vương miện", "👑", .head, .still, 0.25),
        glyph("Nơ đào", "🎀", .head, .sway, 0.22),
        glyph("Hào quang", "💫", .head, .float, 0.27),
        glyph("Hoa trên tóc", "🌸", .head, .sway, 0.15, x: 0.13),
        glyph("Sao trên má", "✦", .face, .pulse, 0.11, point: .leftCheek, color: "FFE19A"),
        glyph("Tim trên má", "♥", .face, .still, 0.10, point: .rightCheek, color: "FF83A7"),
        glyph("Má hồng", "●", .face, .still, 0.11, point: .leftCheek, color: "F07491",
              opacity: 0.33),
        glyph("Kính đen", "🕶️", .face, .still, 0.30, point: .eyes),
        glyph("Mũi hề", "🔴", .face, .still, 0.09, point: .nose),
        glyph("Ria mép", "〰", .face, .still, 0.13, point: .mouth, y: -0.028, color: "392829"),
        glyph("Mèo Thần Tài", "🐱", .around, .sway, 0.23, x: -0.23),
        glyph("Bướm bay", "🦋", .around, .orbit, 0.15, copies: 5),
        glyph("Tim bay", "♥", .around, .float, 0.11, copies: 6, color: "FF82A5"),
        glyph("Bong bóng", "🫧", .around, .float, 0.12, copies: 5),
        glyph("Hoa rơi", "🌸", .screen, .fall, 0.105, copies: 11),
        glyph("Tuyết rơi", "❄", .screen, .fall, 0.065, copies: 15, color: "ECFAFF"),
        glyph("Lá thu", "🍁", .screen, .fall, 0.10, copies: 9),
        glyph("Mưa sao", "✦", .screen, .fall, 0.08, copies: 10, color: "FFE9AF"),
        glyph("Tiền vàng", "🪙", .around, .orbit, 0.115, copies: 7),
        glyph("Đom đóm", "·", .around, .pulse, 0.105, copies: 12, color: "FFE29B"),
        .init(layer: .init(name: "Khung phim", kind: .frame, content: "film", scale: 1, opacity: 0.88,
                           color: "FFF0D8"), icon: "film"),
        .init(layer: .init(name: "Khung neon", kind: .frame, content: "neon", scale: 1, opacity: 0.9,
                           color: "FF9DD4"), icon: "rectangle.dashed"),
        .init(layer: .init(name: "Nhiễu phim", kind: .grain, scale: 1, opacity: 0.32), icon: "circle.dotted"),
        .init(layer: .init(name: "Lóe sáng", kind: .leak, x: -0.39, y: -0.21, scale: 0.66,
                           opacity: 0.62, color: "FF7E54"), icon: "sun.max"),
        .init(layer: .init(name: "Chữ ký", kind: .text, content: "Bách", y: 0.32,
                           scale: 0.43, color: "FFF0D8"), icon: "textformat"),
        .init(layer: .init(name: "Vệt sáng", kind: .leak, anchor: .around, motion: .sway,
                           x: 0.25, scale: 0.54, opacity: 0.55, color: "A381FF"), icon: "sparkle")
    ]

    static func glyph(_ name: String, _ content: String, _ anchor: Anchor, _ motion: Motion,
                      _ scale: Double, point: FacePoint = .center, x: Double = 0, y: Double = 0,
                      copies: Int = 1, color: String = "FFFFFF", opacity: Double = 1) -> Self {
        .init(layer: .init(name: name, kind: .glyph, content: content, anchor: anchor,
                           facePoint: point, motion: motion, x: x, y: y, scale: scale,
                           opacity: opacity, copies: copies, color: color), icon: "sparkle")
    }
}

extension EffectPreset {
    static let samples: [Self] = [
        .init(name: "Gốc"),
        .init(name: "Chim Hồng", look: .rose, beauty: 0.30, layers: [LayerTemplate.catalog[0].layer]),
        .init(name: "Nắng Film", look: .film, beauty: 0.20,
              layers: LayerTemplate.catalog.filter { ["Nhiễu phim", "Lóe sáng"].contains($0.id) }.map(\.layer)),
        .init(name: "Đêm Sao", look: .cool, beauty: 0.15,
              layers: LayerTemplate.catalog.filter { ["Hào quang", "Sao trên má", "Đom đóm", "Khung neon"].contains($0.id) }.map(\.layer))
    ]
}

struct EffectPackage: Codable {
    let version: Int
    let preset: EffectPreset

    init(_ preset: EffectPreset) {
        self.version = 1
        self.preset = preset
    }

    static func decode(_ data: Data) throws -> EffectPreset {
        guard data.count <= 32 * 1024 * 1024 else { throw EffectError.oversizedFile }
        let package = try JSONDecoder().decode(Self.self, from: data)
        guard package.version == 1 else { throw EffectError.unsupportedVersion }
        var result = package.preset
        result.normalize()
        return result
    }
}

enum EffectError: LocalizedError {
    case unsupportedVersion, oversizedFile, invalidImage, cameraUnavailable, videoFailed, photosDenied

    var errorDescription: String? {
        switch self {
        case .unsupportedVersion: "Phiên bản tệp hiệu ứng này chưa được hỗ trợ."
        case .oversizedFile: "Tệp quá lớn. Hãy dùng tệp dưới 32 MB."
        case .invalidImage: "Không đọc được ảnh này."
        case .cameraUnavailable: "Không mở được camera. Hãy kiểm tra quyền camera."
        case .videoFailed: "Không thể lưu clip vừa quay."
        case .photosDenied: "Hãy cho phép Bách Camera thêm ảnh và clip trong Cài đặt."
        }
    }
}
