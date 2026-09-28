import UIKit
import QuartzCore

struct PremiumThemePalette {
    let top: UIColor
    let middle: UIColor
    let bottom: UIColor
    let glowPrimary: UIColor
    let glowSecondary: UIColor
    let highlight: UIColor
    let prefersLightStatusBar: Bool

    static func named(_ rawTheme: String) -> PremiumThemePalette {
        switch rawTheme.lowercased() {
        case "midnight":
            return .init(top: UIColor(hex: 0x030911), middle: UIColor(hex: 0x0A2744), bottom: UIColor(hex: 0x01070D), glowPrimary: UIColor(hex: 0x20D7FF), glowSecondary: UIColor(hex: 0x59F0DF), highlight: UIColor(hex: 0xC9FBFF), prefersLightStatusBar: true)
        case "pearl":
            return .init(top: UIColor(hex: 0xFCFEFF), middle: UIColor(hex: 0xEAF4F7), bottom: UIColor(hex: 0xD9EAEE), glowPrimary: UIColor(hex: 0x44C6C4), glowSecondary: UIColor(hex: 0x94C5D6), highlight: UIColor(hex: 0xFFFFFF), prefersLightStatusBar: false)
        case "rose":
            return .init(top: UIColor(hex: 0xFFF8F4), middle: UIColor(hex: 0xF4DED6), bottom: UIColor(hex: 0xDFAEA2), glowPrimary: UIColor(hex: 0xD6756A), glowSecondary: UIColor(hex: 0xF5B28F), highlight: UIColor(hex: 0xFFF2EA), prefersLightStatusBar: false)
        case "sapphire":
            return .init(top: UIColor(hex: 0xE9F9FF), middle: UIColor(hex: 0x59B3EC), bottom: UIColor(hex: 0x082C67), glowPrimary: UIColor(hex: 0x23CCFF), glowSecondary: UIColor(hex: 0x72F5FF), highlight: UIColor(hex: 0xECFEFF), prefersLightStatusBar: false)
        case "emerald":
            return .init(top: UIColor(hex: 0x031812), middle: UIColor(hex: 0x0B5637), bottom: UIColor(hex: 0x010C09), glowPrimary: UIColor(hex: 0x25E5A2), glowSecondary: UIColor(hex: 0xD2C16B), highlight: UIColor(hex: 0xD9FFE8), prefersLightStatusBar: true)
        case "lavender":
            return .init(top: UIColor(hex: 0xF5F0FF), middle: UIColor(hex: 0xCBB8EE), bottom: UIColor(hex: 0x5C4B83), glowPrimary: UIColor(hex: 0xA56DFF), glowSecondary: UIColor(hex: 0xE8A6FF), highlight: UIColor(hex: 0xFFF3FF), prefersLightStatusBar: false)
        case "coral":
            return .init(top: UIColor(hex: 0xFFF0E1), middle: UIColor(hex: 0xF58E60), bottom: UIColor(hex: 0x8E261F), glowPrimary: UIColor(hex: 0xFF5A32), glowSecondary: UIColor(hex: 0xFFCB6A), highlight: UIColor(hex: 0xFFF1D8), prefersLightStatusBar: false)
        case "graphite":
            return .init(top: UIColor(hex: 0x060C0E), middle: UIColor(hex: 0x17343A), bottom: UIColor(hex: 0x020607), glowPrimary: UIColor(hex: 0x22D8CA), glowSecondary: UIColor(hex: 0x7FF5EC), highlight: UIColor(hex: 0xD2FFFA), prefersLightStatusBar: true)
        case "arctic":
            return .init(top: UIColor(hex: 0xFCFEFF), middle: UIColor(hex: 0xDAF2FF), bottom: UIColor(hex: 0x85C9EF), glowPrimary: UIColor(hex: 0x39BDF0), glowSecondary: UIColor(hex: 0x78F1F7), highlight: UIColor(hex: 0xFFFFFF), prefersLightStatusBar: false)
        case "champagne":
            return .init(top: UIColor(hex: 0xFFF9ED), middle: UIColor(hex: 0xE9CF98), bottom: UIColor(hex: 0x8E5B2B), glowPrimary: UIColor(hex: 0xC99242), glowSecondary: UIColor(hex: 0xF3CB72), highlight: UIColor(hex: 0xFFF8E3), prefersLightStatusBar: false)
        default:
            return .init(top: UIColor(hex: 0xEDF8F5), middle: UIColor(hex: 0xBDE8DE), bottom: UIColor(hex: 0x4A8E82), glowPrimary: UIColor(hex: 0x48CDB9), glowSecondary: UIColor(hex: 0xA0F5E6), highlight: UIColor(hex: 0xF5FFFC), prefersLightStatusBar: false)
        }
    }
}

final class PremiumAmbientView: UIView {
    private let baseGradient = CAGradientLayer()
    private let primaryGlow = CAGradientLayer()
    private let secondaryGlow = CAGradientLayer()
    private let tertiaryGlow = CAGradientLayer()
    private let horizonGlow = CAGradientLayer()
    private let causticSweep = CAGradientLayer()
    private let auroraBandA = CAGradientLayer()
    private let auroraBandB = CAGradientLayer()
    private let nearOrb = CAGradientLayer()
    private let farOrb = CAGradientLayer()
    private let softSheen = CAGradientLayer()

    private let fireEmitter = CAEmitterLayer()
    private let emberEmitter = CAEmitterLayer()
    private let snowEmitter = CAEmitterLayer()
    private let mistEmitter = CAEmitterLayer()
    private let fireflyEmitter = CAEmitterLayer()
    private let sparkleEmitter = CAEmitterLayer()

    private let grassContainer = CALayer()
    private var grassBlades: [CAShapeLayer] = []

    private lazy var softDot = particleImage(size: 18, coreAlpha: 0.85, blurAlpha: 0.12)
    private lazy var tinyDot = particleImage(size: 10, coreAlpha: 1.0, blurAlpha: 0.18)
    private lazy var mistDot = particleImage(size: 46, coreAlpha: 0.18, blurAlpha: 0.08)

    private var currentTheme = "glass"

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true
        configureLayers()
        configureEmitters()
        configureGrass()
        apply(theme: "glass", animated: false)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true
        configureLayers()
        configureEmitters()
        configureGrass()
        apply(theme: "glass", animated: false)
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        baseGradient.frame = bounds
        let expanded = bounds.insetBy(dx: -bounds.width * 0.42, dy: -bounds.height * 0.20)
        primaryGlow.frame = expanded
        secondaryGlow.frame = expanded.offsetBy(dx: bounds.width * 0.10, dy: bounds.height * 0.05)
        tertiaryGlow.frame = expanded.offsetBy(dx: -bounds.width * 0.06, dy: bounds.height * 0.16)
        softSheen.frame = expanded

        horizonGlow.frame = CGRect(x: -bounds.width * 0.18,
                                   y: bounds.height * 0.43,
                                   width: bounds.width * 1.38,
                                   height: bounds.height * 0.48)

        causticSweep.frame = CGRect(x: -bounds.width * 0.85,
                                    y: -bounds.height * 0.08,
                                    width: bounds.width * 2.35,
                                    height: bounds.height * 1.18)

        auroraBandA.frame = CGRect(x: -bounds.width * 0.42,
                                   y: bounds.height * 0.11,
                                   width: bounds.width * 1.84,
                                   height: bounds.height * 0.35)
        auroraBandB.frame = CGRect(x: -bounds.width * 0.48,
                                   y: bounds.height * 0.20,
                                   width: bounds.width * 1.96,
                                   height: bounds.height * 0.31)

        let nearSize = max(bounds.width, bounds.height * 0.31)
        nearOrb.frame = CGRect(x: bounds.width * 0.58,
                               y: bounds.height * 0.13,
                               width: nearSize * 0.55,
                               height: nearSize * 0.55)
        nearOrb.cornerRadius = nearOrb.bounds.width / 2

        let farSize = max(bounds.width, bounds.height * 0.20)
        farOrb.frame = CGRect(x: -farSize * 0.22,
                              y: bounds.height * 0.61,
                              width: farSize * 0.39,
                              height: farSize * 0.39)
        farOrb.cornerRadius = farOrb.bounds.width / 2

        layoutEmitter(fireEmitter, atY: bounds.height + 6, height: 2)
        layoutEmitter(emberEmitter, atY: bounds.height - 34, height: 8)
        layoutEmitter(snowEmitter, atY: -4, height: 2)
        layoutEmitter(mistEmitter, atY: bounds.height * 0.58, height: 2)

        fireflyEmitter.frame = bounds
        fireflyEmitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.height * 0.59)
        fireflyEmitter.emitterSize = CGSize(width: bounds.width * 0.90, height: bounds.height * 0.34)

        sparkleEmitter.frame = bounds
        sparkleEmitter.emitterPosition = CGPoint(x: bounds.midX, y: bounds.height * 0.34)
        sparkleEmitter.emitterSize = CGSize(width: bounds.width * 0.92, height: bounds.height * 0.60)

        grassContainer.frame = CGRect(x: 0, y: bounds.height * 0.70, width: bounds.width, height: bounds.height * 0.30)
        layoutGrass()
    }

    func apply(theme: String, animated: Bool = true) {
        currentTheme = theme.lowercased()
        let palette = PremiumThemePalette.named(currentTheme)
        let darkTheme = palette.prefersLightStatusBar

        let updates = {
            self.baseGradient.colors = [palette.top.cgColor, palette.middle.cgColor, palette.bottom.cgColor]
            self.primaryGlow.colors = [
                palette.glowPrimary.withAlphaComponent(darkTheme ? 0.48 : 0.35).cgColor,
                palette.glowPrimary.withAlphaComponent(0.09).cgColor,
                UIColor.clear.cgColor
            ]
            self.secondaryGlow.colors = [
                palette.glowSecondary.withAlphaComponent(darkTheme ? 0.31 : 0.24).cgColor,
                palette.glowSecondary.withAlphaComponent(0.055).cgColor,
                UIColor.clear.cgColor
            ]
            self.tertiaryGlow.colors = [
                palette.highlight.withAlphaComponent(darkTheme ? 0.12 : 0.20).cgColor,
                palette.glowPrimary.withAlphaComponent(0.045).cgColor,
                UIColor.clear.cgColor
            ]
            self.horizonGlow.colors = [
                UIColor.clear.cgColor,
                palette.highlight.withAlphaComponent(darkTheme ? 0.045 : 0.13).cgColor,
                palette.glowSecondary.withAlphaComponent(darkTheme ? 0.10 : 0.09).cgColor,
                UIColor.clear.cgColor
            ]
            self.causticSweep.colors = [
                UIColor.clear.cgColor,
                palette.highlight.withAlphaComponent(darkTheme ? 0.03 : 0.10).cgColor,
                palette.glowPrimary.withAlphaComponent(darkTheme ? 0.075 : 0.075).cgColor,
                palette.highlight.withAlphaComponent(darkTheme ? 0.025 : 0.065).cgColor,
                UIColor.clear.cgColor
            ]
            self.nearOrb.colors = [
                palette.highlight.withAlphaComponent(darkTheme ? 0.24 : 0.36).cgColor,
                palette.glowSecondary.withAlphaComponent(darkTheme ? 0.11 : 0.15).cgColor,
                palette.glowPrimary.withAlphaComponent(0.035).cgColor,
                UIColor.clear.cgColor
            ]
            self.nearOrb.borderColor = palette.highlight.withAlphaComponent(darkTheme ? 0.17 : 0.31).cgColor
            self.farOrb.colors = [
                palette.highlight.withAlphaComponent(darkTheme ? 0.13 : 0.24).cgColor,
                palette.glowPrimary.withAlphaComponent(0.055).cgColor,
                UIColor.clear.cgColor
            ]
            self.farOrb.borderColor = palette.glowSecondary.withAlphaComponent(darkTheme ? 0.11 : 0.19).cgColor
            self.softSheen.colors = [
                palette.highlight.withAlphaComponent(darkTheme ? 0.10 : 0.18).cgColor,
                UIColor.white.withAlphaComponent(darkTheme ? 0.012 : 0.035).cgColor,
                UIColor.clear.cgColor
            ]
        }

        CATransaction.begin()
        if animated {
            CATransaction.setAnimationDuration(0.46)
            CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeInEaseOut))
        } else {
            CATransaction.setDisableActions(true)
        }
        updates()
        CATransaction.commit()

        configureScene(for: currentTheme, palette: palette)
    }

    private func configureLayers() {
        baseGradient.startPoint = CGPoint(x: 0.10, y: 0.0)
        baseGradient.endPoint = CGPoint(x: 0.92, y: 1.0)
        baseGradient.locations = [0.0, 0.56, 1.0]
        layer.addSublayer(baseGradient)

        primaryGlow.type = .radial
        primaryGlow.startPoint = CGPoint(x: 0.82, y: 0.05)
        primaryGlow.endPoint = CGPoint(x: 0.18, y: 0.90)
        layer.addSublayer(primaryGlow)

        secondaryGlow.type = .radial
        secondaryGlow.startPoint = CGPoint(x: 0.06, y: 0.66)
        secondaryGlow.endPoint = CGPoint(x: 0.88, y: 0.20)
        layer.addSublayer(secondaryGlow)

        tertiaryGlow.type = .radial
        tertiaryGlow.startPoint = CGPoint(x: 0.44, y: 0.30)
        tertiaryGlow.endPoint = CGPoint(x: 0.78, y: 0.90)
        layer.addSublayer(tertiaryGlow)

        horizonGlow.startPoint = CGPoint(x: 0.0, y: 0.52)
        horizonGlow.endPoint = CGPoint(x: 1.0, y: 0.48)
        horizonGlow.locations = [0.0, 0.34, 0.62, 1.0]
        layer.addSublayer(horizonGlow)

        causticSweep.startPoint = CGPoint(x: 0.08, y: 0.10)
        causticSweep.endPoint = CGPoint(x: 0.94, y: 0.86)
        causticSweep.locations = [0.0, 0.36, 0.49, 0.63, 1.0]
        layer.addSublayer(causticSweep)

        configureAurora(auroraBandA, rotation: -0.20, duration: 11.4)
        configureAurora(auroraBandB, rotation: 0.14, duration: 14.2)
        layer.addSublayer(auroraBandA)
        layer.addSublayer(auroraBandB)

        grassContainer.opacity = 0
        layer.addSublayer(grassContainer)

        layer.addSublayer(mistEmitter)
        layer.addSublayer(fireflyEmitter)
        layer.addSublayer(fireEmitter)
        layer.addSublayer(emberEmitter)
        layer.addSublayer(snowEmitter)
        layer.addSublayer(sparkleEmitter)

        nearOrb.type = .radial
        nearOrb.startPoint = CGPoint(x: 0.28, y: 0.22)
        nearOrb.endPoint = CGPoint(x: 0.78, y: 0.80)
        nearOrb.borderWidth = 0.8
        layer.addSublayer(nearOrb)

        farOrb.type = .radial
        farOrb.startPoint = CGPoint(x: 0.33, y: 0.27)
        farOrb.endPoint = CGPoint(x: 0.78, y: 0.80)
        farOrb.borderWidth = 0.7
        layer.addSublayer(farOrb)

        softSheen.type = .radial
        softSheen.startPoint = CGPoint(x: 0.24, y: 0.08)
        softSheen.endPoint = CGPoint(x: 0.88, y: 0.82)
        layer.addSublayer(softSheen)

        addDriftAnimation(to: primaryGlow, key: "premium.primary", x: 30, y: 20, duration: 11.0)
        addDriftAnimation(to: secondaryGlow, key: "premium.secondary", x: -22, y: 27, duration: 13.4)
        addDriftAnimation(to: tertiaryGlow, key: "premium.tertiary", x: 15, y: -18, duration: 16.2)
        addDriftAnimation(to: nearOrb, key: "premium.orb.near", x: -11, y: 17, duration: 12.8)
        addDriftAnimation(to: farOrb, key: "premium.orb.far", x: 14, y: -10, duration: 15.5)
        addDriftAnimation(to: softSheen, key: "premium.sheen", x: 15, y: -13, duration: 17.0)

        let sweep = CABasicAnimation(keyPath: "transform.translation.x")
        sweep.fromValue = -36.0
        sweep.toValue = 46.0
        sweep.duration = 9.4
        sweep.autoreverses = true
        sweep.repeatCount = .infinity
        sweep.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        causticSweep.add(sweep, forKey: "premium.caustic")

        let breathe = CABasicAnimation(keyPath: "opacity")
        breathe.fromValue = 0.72
        breathe.toValue = 1.0
        breathe.duration = 4.6
        breathe.autoreverses = true
        breathe.repeatCount = .infinity
        breathe.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        nearOrb.add(breathe, forKey: "premium.orb.breathe")
    }

    private func configureAurora(_ band: CAGradientLayer, rotation: CGFloat, duration: CFTimeInterval) {
        band.startPoint = CGPoint(x: 0.0, y: 0.5)
        band.endPoint = CGPoint(x: 1.0, y: 0.5)
        band.locations = [0.0, 0.23, 0.50, 0.78, 1.0]
        band.opacity = 0
        band.setAffineTransform(CGAffineTransform(rotationAngle: rotation))

        let move = CABasicAnimation(keyPath: "transform.translation.x")
        move.fromValue = -38.0
        move.toValue = 42.0
        move.duration = duration
        move.autoreverses = true
        move.repeatCount = .infinity
        move.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        band.add(move, forKey: "premium.aurora.move")

        let breathe = CABasicAnimation(keyPath: "opacity")
        breathe.fromValue = 0.38
        breathe.toValue = 0.80
        breathe.duration = duration * 0.42
        breathe.autoreverses = true
        breathe.repeatCount = .infinity
        breathe.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        band.add(breathe, forKey: "premium.aurora.breathe")
    }

    private func configureEmitters() {
        for emitter in [fireEmitter, emberEmitter, snowEmitter, mistEmitter, fireflyEmitter, sparkleEmitter] {
            emitter.birthRate = 0
            emitter.renderMode = .additive
            emitter.masksToBounds = false
        }

        fireEmitter.emitterShape = .line
        fireEmitter.emitterMode = .surface
        emberEmitter.emitterShape = .line
        emberEmitter.emitterMode = .surface
        snowEmitter.emitterShape = .line
        snowEmitter.emitterMode = .surface
        mistEmitter.emitterShape = .line
        mistEmitter.emitterMode = .surface
        mistEmitter.renderMode = .unordered
        fireflyEmitter.emitterShape = .rectangle
        fireflyEmitter.emitterMode = .volume
        sparkleEmitter.emitterShape = .rectangle
        sparkleEmitter.emitterMode = .volume

        fireEmitter.emitterCells = [makeFireCell()]
        emberEmitter.emitterCells = [makeEmberCell()]
        snowEmitter.emitterCells = [makeSnowCell()]
        mistEmitter.emitterCells = [makeMistCell()]
        fireflyEmitter.emitterCells = [makeFireflyCell()]
        sparkleEmitter.emitterCells = [makeSparkleCell()]
    }

    private func configureScene(for theme: String, palette: PremiumThemePalette) {
        fireEmitter.birthRate = 0
        emberEmitter.birthRate = 0
        snowEmitter.birthRate = 0
        mistEmitter.birthRate = 0
        fireflyEmitter.birthRate = 0
        sparkleEmitter.birthRate = 0
        grassContainer.opacity = 0
        auroraBandA.opacity = 0
        auroraBandB.opacity = 0

        switch theme {
        case "coral":
            fireEmitter.birthRate = 1.0
            emberEmitter.birthRate = 1.0
            sparkleEmitter.birthRate = 0.18
            auroraBandA.colors = [
                UIColor.clear.cgColor,
                UIColor(hex: 0xFF512F, alpha: 0.13).cgColor,
                UIColor(hex: 0xFFCC70, alpha: 0.22).cgColor,
                UIColor(hex: 0xFF6B35, alpha: 0.09).cgColor,
                UIColor.clear.cgColor
            ]
            auroraBandA.opacity = 0.52

        case "arctic":
            snowEmitter.birthRate = 1.0
            mistEmitter.birthRate = 0.42
            sparkleEmitter.birthRate = 0.42
            setAurora(primary: UIColor(hex: 0x67E8FF), secondary: UIColor(hex: 0xB7F7FF), opacity: 0.52)

        case "sapphire":
            snowEmitter.birthRate = 0.36
            mistEmitter.birthRate = 0.24
            sparkleEmitter.birthRate = 0.32
            setAurora(primary: UIColor(hex: 0x38D7FF), secondary: UIColor(hex: 0x6E77FF), opacity: 0.38)

        case "emerald":
            grassContainer.opacity = 0.68
            fireflyEmitter.birthRate = 1.0
            mistEmitter.birthRate = 0.16
            setAurora(primary: UIColor(hex: 0x28E29A), secondary: UIColor(hex: 0xE3C86A), opacity: 0.22)

        case "lavender":
            mistEmitter.birthRate = 0.20
            sparkleEmitter.birthRate = 0.52
            setAurora(primary: UIColor(hex: 0xA06DFF), secondary: UIColor(hex: 0xEEB3FF), opacity: 0.56)

        case "midnight":
            sparkleEmitter.birthRate = 0.26
            mistEmitter.birthRate = 0.08
            setAurora(primary: UIColor(hex: 0x20D7FF), secondary: UIColor(hex: 0x39FFCB), opacity: 0.34)

        case "graphite":
            sparkleEmitter.birthRate = 0.20
            mistEmitter.birthRate = 0.06
            setAurora(primary: UIColor(hex: 0x16CFC0), secondary: UIColor(hex: 0x8BFFF4), opacity: 0.24)

        case "pearl":
            sparkleEmitter.birthRate = 0.30
            mistEmitter.birthRate = 0.16
            snowEmitter.birthRate = 0.10

        case "rose":
            sparkleEmitter.birthRate = 0.34
            mistEmitter.birthRate = 0.14
            setAurora(primary: UIColor(hex: 0xF0A690), secondary: UIColor(hex: 0xFFE7DC), opacity: 0.18)

        case "champagne":
            sparkleEmitter.birthRate = 0.58
            emberEmitter.birthRate = 0.08
            setAurora(primary: UIColor(hex: 0xE8B75C), secondary: UIColor(hex: 0xFFF1AF), opacity: 0.22)

        default:
            mistEmitter.birthRate = 0.16
            sparkleEmitter.birthRate = 0.20
            setAurora(primary: palette.glowPrimary, secondary: palette.glowSecondary, opacity: 0.18)
        }
    }

    private func setAurora(primary: UIColor, secondary: UIColor, opacity: Float) {
        auroraBandA.colors = [
            UIColor.clear.cgColor,
            primary.withAlphaComponent(0.07).cgColor,
            secondary.withAlphaComponent(0.23).cgColor,
            primary.withAlphaComponent(0.09).cgColor,
            UIColor.clear.cgColor
        ]
        auroraBandB.colors = [
            UIColor.clear.cgColor,
            secondary.withAlphaComponent(0.04).cgColor,
            primary.withAlphaComponent(0.18).cgColor,
            secondary.withAlphaComponent(0.06).cgColor,
            UIColor.clear.cgColor
        ]
        auroraBandA.opacity = opacity
        auroraBandB.opacity = opacity * 0.72
    }

    private func layoutEmitter(_ emitter: CAEmitterLayer, atY y: CGFloat, height: CGFloat) {
        emitter.frame = bounds
        emitter.emitterPosition = CGPoint(x: bounds.midX, y: y)
        emitter.emitterSize = CGSize(width: bounds.width * 1.10, height: height)
    }

    private func makeFireCell() -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.contents = softDot.cgImage
        cell.birthRate = 32
        cell.lifetime = 1.18
        cell.lifetimeRange = 0.44
        cell.velocity = 86
        cell.velocityRange = 34
        cell.emissionLongitude = -.pi / 2
        cell.emissionRange = .pi / 7
        cell.scale = 0.52
        cell.scaleRange = 0.22
        cell.scaleSpeed = -0.26
        cell.alphaSpeed = -0.74
        cell.color = UIColor(hex: 0xFF6B34, alpha: 0.48).cgColor
        cell.redRange = 0.18
        cell.greenRange = 0.12
        return cell
    }

    private func makeEmberCell() -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.contents = tinyDot.cgImage
        cell.birthRate = 10
        cell.lifetime = 4.2
        cell.lifetimeRange = 1.8
        cell.velocity = 48
        cell.velocityRange = 31
        cell.emissionLongitude = -.pi / 2
        cell.emissionRange = .pi / 2.7
        cell.scale = 0.36
        cell.scaleRange = 0.26
        cell.alphaSpeed = -0.17
        cell.yAcceleration = -3
        cell.xAcceleration = 1.8
        cell.color = UIColor(hex: 0xFFC166, alpha: 0.72).cgColor
        return cell
    }

    private func makeSnowCell() -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.contents = tinyDot.cgImage
        cell.birthRate = 15
        cell.lifetime = 8.8
        cell.lifetimeRange = 3.2
        cell.velocity = 29
        cell.velocityRange = 17
        cell.emissionLongitude = .pi / 2
        cell.emissionRange = .pi / 8
        cell.scale = 0.25
        cell.scaleRange = 0.18
        cell.alphaSpeed = -0.035
        cell.yAcceleration = 8
        cell.xAcceleration = 1.4
        cell.spin = 0.22
        cell.spinRange = 0.48
        cell.color = UIColor.white.withAlphaComponent(0.56).cgColor
        return cell
    }

    private func makeMistCell() -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.contents = mistDot.cgImage
        cell.birthRate = 4
        cell.lifetime = 11.5
        cell.lifetimeRange = 3.4
        cell.velocity = 13
        cell.velocityRange = 8
        cell.emissionLongitude = -.pi / 2
        cell.emissionRange = .pi
        cell.scale = 1.05
        cell.scaleRange = 0.55
        cell.alphaSpeed = -0.018
        cell.xAcceleration = 0.8
        cell.color = UIColor.white.withAlphaComponent(0.13).cgColor
        return cell
    }

    private func makeFireflyCell() -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.contents = tinyDot.cgImage
        cell.birthRate = 3.6
        cell.lifetime = 9.8
        cell.lifetimeRange = 4.0
        cell.velocity = 7
        cell.velocityRange = 6
        cell.emissionLongitude = 0
        cell.emissionRange = .pi * 2
        cell.scale = 0.26
        cell.scaleRange = 0.16
        cell.alphaRange = 0.44
        cell.alphaSpeed = -0.025
        cell.color = UIColor(hex: 0xD8FF7B, alpha: 0.77).cgColor
        return cell
    }

    private func makeSparkleCell() -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.contents = tinyDot.cgImage
        cell.birthRate = 4.4
        cell.lifetime = 6.8
        cell.lifetimeRange = 3.0
        cell.velocity = 5
        cell.velocityRange = 4
        cell.emissionLongitude = 0
        cell.emissionRange = .pi * 2
        cell.scale = 0.18
        cell.scaleRange = 0.13
        cell.alphaRange = 0.46
        cell.alphaSpeed = -0.05
        cell.color = UIColor.white.withAlphaComponent(0.54).cgColor
        return cell
    }

    private func configureGrass() {
        let bladeCount = 22
        for index in 0..<bladeCount {
            let blade = CAShapeLayer()
            blade.fillColor = UIColor.clear.cgColor
            blade.strokeColor = UIColor(hex: 0x62B978, alpha: 0.34).cgColor
            blade.lineWidth = index % 4 == 0 ? 1.4 : 0.9
            blade.lineCap = .round
            blade.anchorPoint = CGPoint(x: 0.5, y: 1.0)
            grassContainer.addSublayer(blade)
            grassBlades.append(blade)

            let sway = CAKeyframeAnimation(keyPath: "transform.rotation.z")
            let amount = CGFloat(0.025 + Double(index % 5) * 0.006)
            sway.values = [-amount, amount * 0.55, amount, -amount * 0.35, -amount]
            sway.keyTimes = [0.0, 0.26, 0.54, 0.78, 1.0]
            sway.duration = 2.8 + CFTimeInterval(index % 7) * 0.23
            sway.repeatCount = .infinity
            sway.timingFunctions = [
                CAMediaTimingFunction(name: .easeInEaseOut),
                CAMediaTimingFunction(name: .easeInEaseOut),
                CAMediaTimingFunction(name: .easeInEaseOut),
                CAMediaTimingFunction(name: .easeInEaseOut)
            ]
            blade.add(sway, forKey: "premium.grass.sway")
        }
    }

    private func layoutGrass() {
        guard grassContainer.bounds.width > 0 else { return }
        let count = max(1, grassBlades.count)
        for (index, blade) in grassBlades.enumerated() {
            let ratio = CGFloat(index) / CGFloat(max(1, count - 1))
            let height = grassContainer.bounds.height * (0.18 + CGFloat((index * 37) % 57) / 100.0 * 0.34)
            let width: CGFloat = 10
            blade.bounds = CGRect(x: 0, y: 0, width: width, height: height)
            blade.position = CGPoint(x: ratio * grassContainer.bounds.width, y: grassContainer.bounds.height)
            let bend = CGFloat((index % 3) - 1) * 2.2
            let path = UIBezierPath()
            path.move(to: CGPoint(x: width / 2, y: height))
            path.addCurve(to: CGPoint(x: width / 2 + bend, y: 0),
                          controlPoint1: CGPoint(x: width / 2 - bend * 0.4, y: height * 0.62),
                          controlPoint2: CGPoint(x: width / 2 + bend * 0.8, y: height * 0.24))
            blade.path = path.cgPath
        }
    }

    private func particleImage(size: CGFloat, coreAlpha: CGFloat, blurAlpha: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let context = ctx.cgContext
            let rect = CGRect(x: 0, y: 0, width: size, height: size)
            let colors = [
                UIColor.white.withAlphaComponent(blurAlpha).cgColor,
                UIColor.white.withAlphaComponent(coreAlpha).cgColor,
                UIColor.white.withAlphaComponent(0).cgColor
            ] as CFArray
            let locations: [CGFloat] = [0.0, 0.22, 1.0]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
                context.drawRadialGradient(gradient,
                                           startCenter: CGPoint(x: rect.midX, y: rect.midY),
                                           startRadius: 0,
                                           endCenter: CGPoint(x: rect.midX, y: rect.midY),
                                           endRadius: size / 2,
                                           options: [])
            }
        }
    }

    private func addDriftAnimation(to target: CALayer, key: String, x: CGFloat, y: CGFloat, duration: CFTimeInterval) {
        let animation = CAKeyframeAnimation(keyPath: "transform")
        let t0 = CATransform3DIdentity
        let t1 = CATransform3DMakeTranslation(x, y, 0)
        let t2 = CATransform3DMakeTranslation(-x * 0.55, -y * 0.65, 0)
        animation.values = [
            NSValue(caTransform3D: t0),
            NSValue(caTransform3D: t1),
            NSValue(caTransform3D: t2),
            NSValue(caTransform3D: t0)
        ]
        animation.keyTimes = [0.0, 0.38, 0.74, 1.0]
        animation.duration = duration
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        animation.timingFunctions = [
            CAMediaTimingFunction(name: .easeInEaseOut),
            CAMediaTimingFunction(name: .easeInEaseOut),
            CAMediaTimingFunction(name: .easeInEaseOut)
        ]
        target.add(animation, forKey: key)
    }
}

enum PremiumHaptics {
    static func fire(_ rawStyle: String) {
        DispatchQueue.main.async {
            switch rawStyle.lowercased() {
            case "selection":
                let generator = UISelectionFeedbackGenerator()
                generator.prepare()
                generator.selectionChanged()
            case "success":
                let generator = UINotificationFeedbackGenerator()
                generator.prepare()
                generator.notificationOccurred(.success)
            case "warning":
                let generator = UINotificationFeedbackGenerator()
                generator.prepare()
                generator.notificationOccurred(.warning)
            case "error":
                let generator = UINotificationFeedbackGenerator()
                generator.prepare()
                generator.notificationOccurred(.error)
            case "light":
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.prepare()
                generator.impactOccurred(intensity: 0.72)
            case "soft":
                let generator = UIImpactFeedbackGenerator(style: .soft)
                generator.prepare()
                generator.impactOccurred(intensity: 0.80)
            case "rigid":
                let generator = UIImpactFeedbackGenerator(style: .rigid)
                generator.prepare()
                generator.impactOccurred(intensity: 0.82)
            case "heavy":
                let generator = UIImpactFeedbackGenerator(style: .heavy)
                generator.prepare()
                generator.impactOccurred(intensity: 0.92)
            case "dao":
                let generator = UIImpactFeedbackGenerator(style: .rigid)
                generator.prepare()
                generator.impactOccurred(intensity: 0.92)
            default:
                let generator = UIImpactFeedbackGenerator(style: .medium)
                generator.prepare()
                generator.impactOccurred(intensity: 0.84)
            }
        }
    }
}

private extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255.0
        let green = CGFloat((hex >> 8) & 0xFF) / 255.0
        let blue = CGFloat(hex & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}
