import UIKit
import MetalKit

final class CinematicShaderView: MTKView, MTKViewDelegate {
    private var commandQueue: MTLCommandQueue?
    private var pipelineState: MTLRenderPipelineState?
    private var startTime = CACurrentMediaTime()
    private var themeID: UInt32 = 4

    init() {
        let device = MTLCreateSystemDefaultDevice()
        super.init(frame: .zero, device: device)
        commonInit()
    }

    required init(coder: NSCoder) {
        super.init(coder: coder)
        if device == nil { device = MTLCreateSystemDefaultDevice() }
        commonInit()
    }

    private func commonInit() {
        isUserInteractionEnabled = false
        isOpaque = false
        backgroundColor = .clear
        framebufferOnly = true
        enableSetNeedsDisplay = false
        isPaused = false
        preferredFramesPerSecond = UIAccessibility.isReduceMotionEnabled ? 20 : 30
        contentScaleFactor = min(UIScreen.main.scale, 1.5)
        colorPixelFormat = .bgra8Unorm
        clearColor = MTLClearColorMake(0, 0, 0, 0)

        guard let device else { return }
        commandQueue = device.makeCommandQueue()
        guard let library = device.makeDefaultLibrary(),
              let vertex = library.makeFunction(name: "cinematicVertex"),
              let fragment = library.makeFunction(name: "cinematicFragment") else { return }

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertex
        descriptor.fragmentFunction = fragment
        descriptor.colorAttachments[0].pixelFormat = colorPixelFormat
        descriptor.colorAttachments[0].isBlendingEnabled = true
        descriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        descriptor.colorAttachments[0].sourceAlphaBlendFactor = .one
        descriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        pipelineState = try? device.makeRenderPipelineState(descriptor: descriptor)
        delegate = self
    }

    func apply(theme: String) {
        switch theme.lowercased() {
        case "coral": themeID = 1
        case "arctic", "sapphire": themeID = 2
        case "emerald": themeID = 3
        case "glass": themeID = 4
        case "midnight", "graphite": themeID = 5
        default: themeID = 6
        }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let drawable = currentDrawable,
              let descriptor = currentRenderPassDescriptor,
              let commandQueue,
              let pipelineState,
              let buffer = commandQueue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: descriptor) else { return }

        var time = Float(CACurrentMediaTime() - startTime)
        var theme = themeID
        var resolution = SIMD2<Float>(Float(drawableSize.width), Float(drawableSize.height))

        encoder.setRenderPipelineState(pipelineState)
        encoder.setFragmentBytes(&time, length: MemoryLayout<Float>.size, index: 0)
        encoder.setFragmentBytes(&theme, length: MemoryLayout<UInt32>.size, index: 1)
        encoder.setFragmentBytes(&resolution, length: MemoryLayout<SIMD2<Float>>.size, index: 2)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        buffer.present(drawable)
        buffer.commit()
    }
}

final class CinematicFXOverlayView: UIView {
    private let fireEmitter = CAEmitterLayer()
    private let emberEmitter = CAEmitterLayer()
    private let snowEmitter = CAEmitterLayer()
    private let sparkleEmitter = CAEmitterLayer()
    private let fireflyEmitter = CAEmitterLayer()
    private let leftGrass = CALayer()
    private let rightGrass = CALayer()
    private var leftBlades: [CAShapeLayer] = []
    private var rightBlades: [CAShapeLayer] = []

    private lazy var softParticle = makeParticle(size: 18, alpha: 0.92)
    private lazy var tinyParticle = makeParticle(size: 9, alpha: 1.0)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true
        configure()
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        for emitter in [fireEmitter, emberEmitter, snowEmitter, sparkleEmitter] {
            emitter.frame = bounds
        }

        fireEmitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.height + 2)
        fireEmitter.emitterSize = CGSize(width: bounds.width * 1.08, height: 2)

        emberEmitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.height - 12)
        emberEmitter.emitterSize = CGSize(width: bounds.width * 1.08, height: 8)

        snowEmitter.emitterPosition = CGPoint(x: bounds.midX, y: -4)
        snowEmitter.emitterSize = CGSize(width: bounds.width * 1.04, height: 2)

        sparkleEmitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.height * 0.36)
        sparkleEmitter.emitterSize = CGSize(width: bounds.width * 0.94, height: bounds.height * 0.64)

        fireflyEmitter.frame = bounds
        fireflyEmitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.height * 0.58)
        fireflyEmitter.emitterSize = CGSize(width: bounds.width * 0.90, height: bounds.height * 0.34)

        let grassHeight = bounds.height * 0.28
        leftGrass.frame = CGRect(x: 0, y: bounds.height - grassHeight, width: 34, height: grassHeight)
        rightGrass.frame = CGRect(x: bounds.width - 34, y: bounds.height - grassHeight, width: 34, height: grassHeight)
        layoutGrass(leftBlades, in: leftGrass.bounds, mirrored: false)
        layoutGrass(rightBlades, in: rightGrass.bounds, mirrored: true)
    }

    func apply(theme: String) {
        fireEmitter.birthRate = 0
        emberEmitter.birthRate = 0
        snowEmitter.birthRate = 0
        sparkleEmitter.birthRate = 0
        fireflyEmitter.birthRate = 0
        leftGrass.opacity = 0
        rightGrass.opacity = 0

        switch theme.lowercased() {
        case "coral":
            fireEmitter.birthRate = 0.72
            emberEmitter.birthRate = 0.72
            sparkleEmitter.birthRate = 0.08
        case "arctic", "sapphire":
            snowEmitter.birthRate = theme.lowercased() == "arctic" ? 0.68 : 0.42
            sparkleEmitter.birthRate = 0.20
        case "emerald":
            fireflyEmitter.birthRate = 0.64
            sparkleEmitter.birthRate = 0.12
            leftGrass.opacity = 0.48
            rightGrass.opacity = 0.48
        case "lavender", "champagne", "rose", "pearl":
            sparkleEmitter.birthRate = 0.24
        case "midnight", "graphite":
            sparkleEmitter.birthRate = 0.14
        default:
            sparkleEmitter.birthRate = 0.10
        }
    }

    private func configure() {
        fireEmitter.emitterShape = .line
        emberEmitter.emitterShape = .line
        snowEmitter.emitterShape = .line
        sparkleEmitter.emitterShape = .rectangle
        sparkleEmitter.emitterMode = .volume
        fireflyEmitter.emitterShape = .rectangle
        fireflyEmitter.emitterMode = .volume

        for emitter in [fireEmitter, emberEmitter, snowEmitter, sparkleEmitter, fireflyEmitter] {
            emitter.renderMode = .additive
            emitter.birthRate = 0
            layer.addSublayer(emitter)
        }

        fireEmitter.emitterCells = [makeFireCell()]
        emberEmitter.emitterCells = [makeEmberCell()]
        snowEmitter.emitterCells = [makeSnowCell()]
        sparkleEmitter.emitterCells = [makeSparkleCell()]
        fireflyEmitter.emitterCells = [makeFireflyCell()]

        configureGrass(container: leftGrass, into: &leftBlades)
        configureGrass(container: rightGrass, into: &rightBlades)
        layer.addSublayer(leftGrass)
        layer.addSublayer(rightGrass)
    }

    private func makeFireCell() -> CAEmitterCell {
        let c = CAEmitterCell()
        c.contents = softParticle.cgImage
        c.birthRate = 15
        c.lifetime = 1.0
        c.lifetimeRange = 0.35
        c.velocity = 92
        c.velocityRange = 30
        c.emissionLongitude = -.pi / 2
        c.emissionRange = .pi / 8
        c.scale = 0.44
        c.scaleRange = 0.20
        c.scaleSpeed = -0.22
        c.alphaSpeed = -0.82
        c.color = UIColor(red: 1.0, green: 0.30, blue: 0.08, alpha: 0.62).cgColor
        return c
    }

    private func makeEmberCell() -> CAEmitterCell {
        let c = CAEmitterCell()
        c.contents = tinyParticle.cgImage
        c.birthRate = 7
        c.lifetime = 4.1
        c.lifetimeRange = 1.6
        c.velocity = 52
        c.velocityRange = 32
        c.emissionLongitude = -.pi / 2
        c.emissionRange = .pi / 2.5
        c.scale = 0.30
        c.scaleRange = 0.22
        c.alphaSpeed = -0.18
        c.yAcceleration = -2.5
        c.color = UIColor(red: 1.0, green: 0.76, blue: 0.28, alpha: 0.86).cgColor
        return c
    }

    private func makeSnowCell() -> CAEmitterCell {
        let c = CAEmitterCell()
        c.contents = tinyParticle.cgImage
        c.birthRate = 10
        c.lifetime = 9.0
        c.lifetimeRange = 3.0
        c.velocity = 31
        c.velocityRange = 15
        c.emissionLongitude = .pi / 2
        c.emissionRange = .pi / 8
        c.scale = 0.22
        c.scaleRange = 0.16
        c.alphaSpeed = -0.03
        c.yAcceleration = 7.5
        c.xAcceleration = 1.1
        c.spin = 0.26
        c.spinRange = 0.52
        c.color = UIColor.white.withAlphaComponent(0.72).cgColor
        return c
    }

    private func makeSparkleCell() -> CAEmitterCell {
        let c = CAEmitterCell()
        c.contents = tinyParticle.cgImage
        c.birthRate = 2.8
        c.lifetime = 6.6
        c.lifetimeRange = 2.8
        c.velocity = 4
        c.velocityRange = 3
        c.emissionRange = .pi * 2
        c.scale = 0.16
        c.scaleRange = 0.12
        c.alphaRange = 0.46
        c.alphaSpeed = -0.05
        c.color = UIColor.white.withAlphaComponent(0.58).cgColor
        return c
    }

    private func makeFireflyCell() -> CAEmitterCell {
        let c = CAEmitterCell()
        c.contents = tinyParticle.cgImage
        c.birthRate = 2.5
        c.lifetime = 9.5
        c.lifetimeRange = 3.8
        c.velocity = 7
        c.velocityRange = 6
        c.emissionRange = .pi * 2
        c.scale = 0.25
        c.scaleRange = 0.16
        c.alphaRange = 0.42
        c.alphaSpeed = -0.025
        c.color = UIColor(red: 0.82, green: 1.0, blue: 0.35, alpha: 0.82).cgColor
        return c
    }

    private func configureGrass(container: CALayer, into blades: inout [CAShapeLayer]) {
        container.opacity = 0
        for i in 0..<14 {
            let blade = CAShapeLayer()
            blade.fillColor = UIColor.clear.cgColor
            blade.strokeColor = UIColor(red: 0.25, green: 0.66, blue: 0.40, alpha: 0.40).cgColor
            blade.lineCap = .round
            blade.lineWidth = i % 4 == 0 ? 1.35 : 0.85
            container.addSublayer(blade)
            blades.append(blade)

            let sway = CAKeyframeAnimation(keyPath: "transform.rotation.z")
            let amount = CGFloat(0.028 + Double(i % 5) * 0.006)
            sway.values = [-amount, amount * 0.4, amount, -amount * 0.35, -amount]
            sway.keyTimes = [0.0, 0.27, 0.54, 0.79, 1.0]
            sway.duration = 2.7 + CFTimeInterval(i % 6) * 0.24
            sway.repeatCount = .infinity
            sway.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 4)
            blade.add(sway, forKey: "grass.sway")
        }
    }

    private func layoutGrass(_ blades: [CAShapeLayer], in rect: CGRect, mirrored: Bool) {
        guard rect.width > 0 else { return }
        for (i, blade) in blades.enumerated() {
            let ratio = CGFloat(i) / CGFloat(max(1, blades.count - 1))
            let height = rect.height * (0.18 + CGFloat((i * 31) % 51) / 100.0 * 0.28)
            let width: CGFloat = 10
            blade.bounds = CGRect(x: 0, y: 0, width: width, height: height)
            blade.anchorPoint = CGPoint(x: 0.5, y: 1)
            blade.position = CGPoint(x: ratio * rect.width, y: rect.height)
            let sign: CGFloat = mirrored ? -1 : 1
            let bend = sign * CGFloat((i % 3) - 1) * 2.0
            let path = UIBezierPath()
            path.move(to: CGPoint(x: width/2, y: height))
            path.addCurve(to: CGPoint(x: width/2 + bend, y: 0),
                          controlPoint1: CGPoint(x: width/2 - bend * 0.45, y: height * 0.62),
                          controlPoint2: CGPoint(x: width/2 + bend * 0.76, y: height * 0.25))
            blade.path = path.cgPath
        }
    }

    private func makeParticle(size: CGFloat, alpha: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let colors = [
                UIColor.white.withAlphaComponent(alpha).cgColor,
                UIColor.white.withAlphaComponent(alpha * 0.22).cgColor,
                UIColor.clear.cgColor
            ] as CFArray
            let locations: [CGFloat] = [0.0, 0.30, 1.0]
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) else { return }
            cg.drawRadialGradient(gradient,
                                  startCenter: CGPoint(x: size/2, y: size/2),
                                  startRadius: 0,
                                  endCenter: CGPoint(x: size/2, y: size/2),
                                  endRadius: size/2,
                                  options: [])
        }
    }
}
