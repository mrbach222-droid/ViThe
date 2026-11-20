import CoreImage
import Metal
import UIKit

final class EffectRenderer {
    static let size = CGSize(width: 720, height: 1280)
    let context: CIContext
    private let format: UIGraphicsImageRendererFormat
    private var images: [UUID: (Data, UIImage)] = [:]

    init() {
        if let gpu = MTLCreateSystemDefaultDevice() {
            context = CIContext(mtlDevice: gpu, options: [.cacheIntermediates: false])
        } else {
            context = CIContext(options: [.cacheIntermediates: false])
        }
        format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
    }

    func setPreset(_ preset: EffectPreset) {
        let imageIDs = Set(preset.layers.filter { $0.image != nil }.map(\.id))
        images = images.filter { imageIDs.contains($0.key) }
        for layer in preset.layers {
            guard let data = layer.image, images[layer.id]?.0 != data else { continue }
            if let image = UIImage(data: data) {
                images[layer.id] = (data, image)
            } else {
                images[layer.id] = nil
            }
        }
    }

    func render(_ buffer: CVPixelBuffer?, tracking: TrackedGeometry, preset: EffectPreset,
                time: Double, compare: Bool) -> CGImage? {
        let size = Self.size
        let bounds = CGRect(origin: .zero, size: size)
        var background: CGImage?
        var geometry = tracking
        if let buffer {
            let input = CIImage(cvPixelBuffer: buffer)
            let scale = max(size.width / input.extent.width, size.height / input.extent.height)
            let scaled = input.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            let offset = CGPoint(x: (size.width - scaled.extent.width) / 2,
                                 y: (size.height - scaled.extent.height) / 2)
            let frame = scaled.transformed(by: CGAffineTransform(translationX: offset.x, y: offset.y))
                .cropped(to: bounds)
            geometry = transform(tracking, width: scaled.extent.width, height: scaled.extent.height,
                                 offset: offset, size: size)
            let retouched = compare ? frame : smooth(frame, face: geometry.face, strength: preset.beauty)
            background = context.createCGImage(compare ? retouched : applyLook(preset.look, to: retouched),
                                              from: bounds)
            guard background != nil else { return nil }
        }
        if let background, compare || !preset.layers.contains(where: { $0.visible && $0.opacity > 0 }) {
            return background
        }
        return UIGraphicsImageRenderer(size: size, format: format).image { canvas in
            if let background {
                UIImage(cgImage: background).draw(in: bounds)
            } else {
                drawSample(in: canvas.cgContext, size: size)
            }
            guard !compare else { return }
            for layer in preset.layers where layer.visible && layer.opacity > 0 {
                draw(layer, in: canvas.cgContext, size: size, geometry: geometry, time: time)
            }
        }.cgImage
    }

    private func transform(_ geometry: TrackedGeometry, width: CGFloat, height: CGFloat,
                           offset: CGPoint, size: CGSize) -> TrackedGeometry {
        func point(_ p: CGPoint) -> CGPoint {
            CGPoint(x: (p.x * width + offset.x) / size.width,
                    y: (p.y * height + offset.y) / size.height)
        }
        let face = geometry.face.map { face -> FaceGeometry in
            let box = CGRect(origin: point(face.box.origin),
                             size: CGSize(width: face.box.width * width / size.width,
                                          height: face.box.height * height / size.height))
            return FaceGeometry(box: box, roll: face.roll, nose: point(face.nose),
                                leftEye: point(face.leftEye), rightEye: point(face.rightEye),
                                mouth: point(face.mouth))
        }
        return TrackedGeometry(face: face, shoulders: geometry.shoulders.map(point))
    }

    private func smooth(_ input: CIImage, face: FaceGeometry?, strength: Double) -> CIImage {
        guard let face, strength > 0.002 else { return input }
        let frame = input.extent
        let width = face.box.width * frame.width
        let height = face.box.height * frame.height
        func mask(at point: CGPoint, radiusX: CGFloat, radiusY: CGFloat, invert: Bool = false) -> CIImage {
            let white = CIColor(red: strength * 0.85, green: strength * 0.85, blue: strength * 0.85)
            let radial = CIFilter(name: "CIRadialGradient", parameters: [
                "inputCenter": CIVector(x: 0, y: 0), "inputRadius0": 0.57, "inputRadius1": 1,
                "inputColor0": invert ? CIColor.black : white,
                "inputColor1": invert ? CIColor.white : CIColor.black
            ])?.outputImage ?? CIImage(color: .black)
            let transform = CGAffineTransform(translationX: point.x * frame.width,
                                              y: (1 - point.y) * frame.height)
                .rotated(by: -face.roll).scaledBy(x: radiusX, y: radiusY)
            return radial.transformed(by: transform).cropped(to: frame)
        }
        var skin = mask(at: face.faceCenter, radiusX: width * 0.53, radiusY: height * 0.53)
        let exclusions: [(CGPoint, CGFloat, CGFloat)] = [
            (CGPoint(x: face.leftEye.x, y: face.leftEye.y - face.box.height * 0.03), 0.30, 0.20),
            (CGPoint(x: face.rightEye.x, y: face.rightEye.y - face.box.height * 0.03), 0.30, 0.20),
            (face.mouth, 0.30, 0.13)
        ]
        for (point, radiusX, radiusY) in exclusions {
            skin = skin.applyingFilter("CIMultiplyCompositing", parameters: [
                kCIInputBackgroundImageKey: mask(at: point, radiusX: width * radiusX,
                                                radiusY: height * radiusY, invert: true)
            ])
        }
        let softened = input.applyingFilter("CINoiseReduction", parameters: [
            "inputNoiseLevel": 0.035 + strength * 0.06, "inputSharpness": 0.28
        ]).clampedToExtent().applyingGaussianBlur(sigma: 1.25 + strength * 3.75).cropped(to: frame)
        return softened.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: input, kCIInputMaskImageKey: skin
        ]).cropped(to: frame)
    }

    private func applyLook(_ look: Look, to image: CIImage) -> CIImage {
        guard look != .original else { return image }
        var saturation = 1.0
        var contrast = 1.0
        var brightness = 0.0
        var temperature = 6500.0
        var tint = 0.0
        switch look {
        case .original: break
        case .golden: (saturation, contrast, brightness, temperature, tint) = (1.12, 1.02, 0.02, 7600, 8)
        case .pastel: (saturation, contrast, brightness, temperature, tint) = (0.76, 0.87, 0.06, 7100, 12)
        case .film: (saturation, contrast, brightness, temperature, tint) = (0.82, 1.13, 0.01, 7300, -4)
        case .noir: (saturation, contrast, brightness, temperature, tint) = (0, 1.24, -0.01, 6500, 0)
        case .cool: (saturation, contrast, brightness, temperature, tint) = (0.92, 1.08, 0.01, 4900, 0)
        case .blackGold: (saturation, contrast, brightness, temperature, tint) = (0.62, 1.32, -0.045, 8150, 5)
        case .rose: (saturation, contrast, brightness, temperature, tint) = (0.92, 0.96, 0.025, 6900, 22)
        }
        return image.applyingFilter("CITemperatureAndTint", parameters: [
            "inputNeutral": CIVector(x: temperature, y: tint), "inputTargetNeutral": CIVector(x: 6500, y: 0)
        ]).applyingFilter("CIColorControls", parameters: [
            kCIInputSaturationKey: saturation, kCIInputBrightnessKey: brightness,
            kCIInputContrastKey: contrast
        ]).cropped(to: image.extent)
    }

    private func draw(_ layer: EffectLayer, in context: CGContext, size: CGSize,
                      geometry: TrackedGeometry, time: Double) {
        let face = geometry.face
        var target = CGPoint(x: 0.5, y: 0.5)
        var trackingScale: CGFloat = 1
        var trackingRoll: CGFloat = 0
        switch layer.anchor {
        case .screen: break
        case .head:
            guard let face else { return }
            target = face.top
            trackingScale = (face.box.width / 0.38).clampedForTracking
            trackingRoll = face.roll
        case .face:
            guard let face else { return }
            target = face.point(layer.facePoint)
            trackingScale = (face.box.width / 0.38).clampedForTracking
            trackingRoll = face.roll
        case .around:
            guard let center = geometry.shoulders ?? face.map({
                CGPoint(x: $0.box.midX, y: $0.box.maxY + $0.box.height * 0.16)
            }) else { return }
            target = center
            trackingScale = face.map { ($0.box.width / 0.38).clampedForTracking } ?? 1
        }

        let width = size.width
        let height = size.height
        let count = max(layer.copies, 1)
        let tint = UIColor(effectHex: layer.color)
        let offsetX = CGFloat(layer.x) * width
        let offsetY = CGFloat(layer.y) * height
        let baseX = target.x * width + (offsetX * cos(trackingRoll) - offsetY * sin(trackingRoll)) * trackingScale
        let baseY = target.y * height + (offsetX * sin(trackingRoll) + offsetY * cos(trackingRoll)) * trackingScale
        for index in 0..<count {
            let separation = CGFloat(index) / CGFloat(count)
            let phase = CGFloat(time * layer.speed) * 2.1 + separation * 2 * .pi
            var x = baseX
            var y = baseY
            var angle = CGFloat(layer.angle) * .pi / 180 + trackingRoll
            var scale = CGFloat(layer.scale) * width * trackingScale
            var alpha = CGFloat(layer.opacity)
            if count > 1, ![Motion.orbit, .fall].contains(layer.motion) {
                x += cos(separation * 2 * .pi) * width * 0.20 * trackingScale
                y += sin(separation * 2 * .pi) * width * 0.13 * trackingScale
            }
            switch layer.motion {
            case .still: break
            case .float: y += sin(phase) * width * 0.075 * trackingScale
            case .orbit:
                x += cos(phase) * width * 0.30 * trackingScale
                y += sin(phase) * width * 0.125 * trackingScale
                scale *= 0.90 + (sin(phase) + 1) * 0.12
            case .sway: angle += sin(phase) * 0.22
            case .fall:
                let progress = (CGFloat(time * layer.speed) * 0.19 + separation).truncatingRemainder(dividingBy: 1)
                let column = (CGFloat(index) * 0.61803 + 0.31).truncatingRemainder(dividingBy: 1)
                let spread = layer.anchor == .screen ? width : width * 0.60 * trackingScale
                let travel = layer.anchor == .screen ? height : height * 0.52 * trackingScale
                x += (column - 0.5) * spread + sin(phase) * 22
                y += (progress - 0.5) * travel
                angle += sin(phase) * 0.36
            case .spin: angle += phase
            case .pulse:
                scale *= 0.88 + (sin(phase) + 1) * 0.12
                alpha *= 0.55 + (sin(phase) + 1) * 0.225
            }
            context.saveGState()
            context.translateBy(x: x, y: y)
            context.rotate(by: angle)
            context.setAlpha(alpha)
            drawContent(layer, tint: tint, scale: scale, size: size, phase: phase, in: context)
            context.restoreGState()
        }
    }

    private func drawContent(_ layer: EffectLayer, tint: UIColor, scale: CGFloat, size: CGSize,
                             phase: CGFloat, in context: CGContext) {
        let area = CGRect(x: -scale / 2, y: -scale / 2, width: scale, height: scale)
        switch layer.kind {
        case .image:
            guard let image = images[layer.id]?.1, image.size.width > 0, image.size.height > 0 else { return }
            let factor = min(area.width / image.size.width, area.height / image.size.height)
            let w = image.size.width * factor
            let h = image.size.height * factor
            image.draw(in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        case .text, .glyph:
            let fontSize = layer.kind == .text ? scale * 0.36 : scale * 0.86
            let font = UIFont.systemFont(ofSize: fontSize, weight: .semibold)
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: tint]
            let text = layer.content as NSString
            let metrics = text.size(withAttributes: attributes)
            let limit = layer.kind == .text ? scale * 1.45 : scale * 1.2
            let shrink = metrics.width > limit ? limit / metrics.width : 1
            context.scaleBy(x: shrink, y: shrink)
            text.draw(at: CGPoint(x: -metrics.width / 2, y: -metrics.height / 2), withAttributes: attributes)
        case .bird:
            drawBird(in: context, scale: scale, tint: tint, phase: phase)
        case .frame:
            let ratio = size.height / size.width
            let width = scale * 0.91
            let height = scale * ratio * 0.95
            let outline = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
            context.setLineWidth(max(2, scale * (layer.content == "film" ? 0.018 : 0.008)))
            if layer.content == "neon" {
                context.setShadow(offset: .zero, blur: 10, color: tint.cgColor)
            }
            context.setStrokeColor(tint.cgColor)
            context.addPath(CGPath(roundedRect: outline, cornerWidth: 25, cornerHeight: 25, transform: nil))
            context.strokePath()
        case .grain:
            context.setFillColor(tint.withAlphaComponent(0.32).cgColor)
            let width = scale
            let height = scale * size.height / size.width
            for _ in 0..<1700 {
                context.fill(CGRect(x: CGFloat.random(in: -width / 2...width / 2),
                                    y: CGFloat.random(in: -height / 2...height / 2),
                                    width: 2, height: 2))
            }
        case .leak:
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                      colors: [tint.cgColor, tint.withAlphaComponent(0).cgColor] as CFArray,
                                      locations: [0, 1]) {
                context.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0,
                                           endCenter: .zero, endRadius: scale, options: [])
            }
        }
    }

    private func drawBird(in context: CGContext, scale: CGFloat, tint: UIColor, phase: CGFloat) {
        context.scaleBy(x: scale, y: scale)
        let flap = 0.23 + 0.60 * (sin(phase * 5.5) + 1) / 2
        context.setFillColor(tint.withAlphaComponent(0.83).cgColor)
        context.move(to: CGPoint(x: -0.05, y: 0.08))
        context.addQuadCurve(to: CGPoint(x: -0.42, y: -flap),
                             control: CGPoint(x: -0.47, y: -flap * 0.39))
        context.addQuadCurve(to: CGPoint(x: 0.15, y: -0.08),
                             control: CGPoint(x: 0.03, y: -flap * 0.91))
        context.closePath()
        context.fillPath()
        context.setFillColor(tint.cgColor)
        context.fillEllipse(in: CGRect(x: -0.35, y: -0.08, width: 0.69, height: 0.31))
        context.fillEllipse(in: CGRect(x: 0.14, y: -0.21, width: 0.30, height: 0.28))
        context.move(to: CGPoint(x: -0.28, y: 0.00))
        context.addLine(to: CGPoint(x: -0.57, y: -0.10))
        context.addLine(to: CGPoint(x: -0.42, y: 0.16))
        context.closePath()
        context.fillPath()
        context.setFillColor(UIColor(effectHex: "FFD689").cgColor)
        context.move(to: CGPoint(x: 0.40, y: -0.12))
        context.addLine(to: CGPoint(x: 0.55, y: -0.05))
        context.addLine(to: CGPoint(x: 0.40, y: -0.01))
        context.closePath()
        context.fillPath()
        context.setFillColor(UIColor(effectHex: "482342").cgColor)
        context.fillEllipse(in: CGRect(x: 0.31, y: -0.128, width: 0.049, height: 0.049))
    }

    private func drawSample(in context: CGContext, size: CGSize) {
        let shade = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [UIColor(effectHex: "322A4C").cgColor,
                                        UIColor(effectHex: "17111F").cgColor] as CFArray, locations: [0, 1])
        if let shade {
            context.drawLinearGradient(shade, start: .zero, end: CGPoint(x: size.width, y: size.height),
                                       options: [])
        }
        let box = TrackedGeometry.demo.face?.box ?? .zero
        let face = CGRect(x: box.minX * size.width, y: box.minY * size.height,
                          width: box.width * size.width, height: box.height * size.height)
        context.setFillColor(UIColor(effectHex: "5D4872").cgColor)
        context.fillEllipse(in: CGRect(x: 92, y: 765, width: 536, height: 550))
        context.setFillColor(UIColor(effectHex: "B88789").cgColor)
        context.fillEllipse(in: face)
        context.setFillColor(UIColor(effectHex: "302033").cgColor)
        context.fillEllipse(in: CGRect(x: face.minX - 7, y: face.minY - 43, width: face.width + 14, height: 160))
        context.setFillColor(UIColor(effectHex: "553346").cgColor)
        for x in [0.42, 0.58] {
            context.fillEllipse(in: CGRect(x: x * size.width - 8, y: 0.43 * size.height, width: 16, height: 16))
        }
        context.fillEllipse(in: CGRect(x: size.width / 2 - 25, y: 0.53 * size.height, width: 50, height: 9))
    }
}

extension UIColor {
    convenience init(effectHex: String) {
        let value = UInt64(effectHex, radix: 16) ?? 0xFFFFFF
        self.init(red: CGFloat((value >> 16) & 255) / 255, green: CGFloat((value >> 8) & 255) / 255,
                  blue: CGFloat(value & 255) / 255, alpha: 1)
    }
}

private extension CGFloat {
    var clampedForTracking: CGFloat { Swift.max(0.36, Swift.min(self, 2.5)) }
}
