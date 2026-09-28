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
            return .init(top: UIColor(hex: 0x06111D), middle: UIColor(hex: 0x0A2844), bottom: UIColor(hex: 0x020B13), glowPrimary: UIColor(hex: 0x20D7FF), glowSecondary: UIColor(hex: 0x59F0DF), highlight: UIColor(hex: 0xB9FAFF), prefersLightStatusBar: true)
        case "pearl":
            return .init(top: UIColor(hex: 0xFBFDFF), middle: UIColor(hex: 0xE9F3F7), bottom: UIColor(hex: 0xDCECF0), glowPrimary: UIColor(hex: 0x34C7C9), glowSecondary: UIColor(hex: 0x81BDD6), highlight: UIColor(hex: 0xFFFFFF), prefersLightStatusBar: false)
        case "rose":
            return .init(top: UIColor(hex: 0xFFF8F4), middle: UIColor(hex: 0xF4DFD7), bottom: UIColor(hex: 0xEAD0C8), glowPrimary: UIColor(hex: 0xD67A69), glowSecondary: UIColor(hex: 0xF4B393), highlight: UIColor(hex: 0xFFF0E9), prefersLightStatusBar: false)
        case "sapphire":
            return .init(top: UIColor(hex: 0xE7F7FF), middle: UIColor(hex: 0x58AEE8), bottom: UIColor(hex: 0x082D68), glowPrimary: UIColor(hex: 0x20C9FF), glowSecondary: UIColor(hex: 0x6CF4FF), highlight: UIColor(hex: 0xE7FDFF), prefersLightStatusBar: false)
        case "emerald":
            return .init(top: UIColor(hex: 0x031B16), middle: UIColor(hex: 0x075438), bottom: UIColor(hex: 0x02120E), glowPrimary: UIColor(hex: 0x20E6A8), glowSecondary: UIColor(hex: 0xD4C273), highlight: UIColor(hex: 0xD9FFE9), prefersLightStatusBar: true)
        case "lavender":
            return .init(top: UIColor(hex: 0xF3EDFF), middle: UIColor(hex: 0xC9B6EB), bottom: UIColor(hex: 0x5C4B81), glowPrimary: UIColor(hex: 0xA46DFF), glowSecondary: UIColor(hex: 0xE8A6FF), highlight: UIColor(hex: 0xFFF1FF), prefersLightStatusBar: false)
        case "coral":
            return .init(top: UIColor(hex: 0xFFF1E4), middle: UIColor(hex: 0xF6A77E), bottom: UIColor(hex: 0xC84B43), glowPrimary: UIColor(hex: 0xFF6F4D), glowSecondary: UIColor(hex: 0xFFC171), highlight: UIColor(hex: 0xFFF2DB), prefersLightStatusBar: false)
        case "graphite":
            return .init(top: UIColor(hex: 0x071316), middle: UIColor(hex: 0x17343A), bottom: UIColor(hex: 0x050B0D), glowPrimary: UIColor(hex: 0x22D8CA), glowSecondary: UIColor(hex: 0x7FF5EC), highlight: UIColor(hex: 0xCCFFFA), prefersLightStatusBar: true)
        case "arctic":
            return .init(top: UIColor(hex: 0xFBFEFF), middle: UIColor(hex: 0xD8F1FF), bottom: UIColor(hex: 0x9ED7F5), glowPrimary: UIColor(hex: 0x3ABDF0), glowSecondary: UIColor(hex: 0x71F1F8), highlight: UIColor(hex: 0xFFFFFF), prefersLightStatusBar: false)
        case "champagne":
            return .init(top: UIColor(hex: 0xFFFAF0), middle: UIColor(hex: 0xEAD2A3), bottom: UIColor(hex: 0xA8733C), glowPrimary: UIColor(hex: 0xC99547), glowSecondary: UIColor(hex: 0xF0C979), highlight: UIColor(hex: 0xFFF8E5), prefersLightStatusBar: false)
        default:
            return .init(top: UIColor(hex: 0xEDF8F5), middle: UIColor(hex: 0xBEE8DE), bottom: UIColor(hex: 0x4B8C82), glowPrimary: UIColor(hex: 0x48CDB9), glowSecondary: UIColor(hex: 0x9FF4E5), highlight: UIColor(hex: 0xF4FFFC), prefersLightStatusBar: false)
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
    private let nearOrb = CAGradientLayer()
    private let farOrb = CAGradientLayer()
    private let softSheen = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true
        configureLayers()
        apply(theme: "glass", animated: false)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true
        configureLayers()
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

        horizonGlow.frame = CGRect(
            x: -bounds.width * 0.18,
            y: bounds.height * 0.46,
            width: bounds.width * 1.38,
            height: bounds.height * 0.46
        )
        causticSweep.frame = CGRect(
            x: -bounds.width * 0.80,
            y: -bounds.height * 0.08,
            width: bounds.width * 2.25,
            height: bounds.height * 1.12
        )

        let nearSize = max(bounds.width, bounds.height * 0.31)
        nearOrb.frame = CGRect(
            x: bounds.width * 0.58,
            y: bounds.height * 0.13,
            width: nearSize * 0.55,
            height: nearSize * 0.55
        )
        nearOrb.cornerRadius = nearOrb.bounds.width / 2

        let farSize = max(bounds.width, bounds.height * 0.20)
        farOrb.frame = CGRect(
            x: -farSize * 0.22,
            y: bounds.height * 0.62,
            width: farSize * 0.39,
            height: farSize * 0.39
        )
        farOrb.cornerRadius = farOrb.bounds.width / 2
    }

    func apply(theme: String, animated: Bool = true) {
        let palette = PremiumThemePalette.named(theme)
        let darkTheme = palette.prefersLightStatusBar

        let updates = {
            self.baseGradient.colors = [palette.top.cgColor, palette.middle.cgColor, palette.bottom.cgColor]

            self.primaryGlow.colors = [
                palette.glowPrimary.withAlphaComponent(darkTheme ? 0.46 : 0.34).cgColor,
                palette.glowPrimary.withAlphaComponent(0.09).cgColor,
                UIColor.clear.cgColor
            ]
            self.secondaryGlow.colors = [
                palette.glowSecondary.withAlphaComponent(darkTheme ? 0.30 : 0.24).cgColor,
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
                palette.highlight.withAlphaComponent(darkTheme ? 0.045 : 0.12).cgColor,
                palette.glowSecondary.withAlphaComponent(darkTheme ? 0.10 : 0.09).cgColor,
                UIColor.clear.cgColor
            ]
            self.causticSweep.colors = [
                UIColor.clear.cgColor,
                palette.highlight.withAlphaComponent(darkTheme ? 0.03 : 0.09).cgColor,
                palette.glowPrimary.withAlphaComponent(darkTheme ? 0.075 : 0.07).cgColor,
                palette.highlight.withAlphaComponent(darkTheme ? 0.025 : 0.06).cgColor,
                UIColor.clear.cgColor
            ]
            self.nearOrb.colors = [
                palette.highlight.withAlphaComponent(darkTheme ? 0.24 : 0.34).cgColor,
                palette.glowSecondary.withAlphaComponent(darkTheme ? 0.11 : 0.14).cgColor,
                palette.glowPrimary.withAlphaComponent(0.035).cgColor,
                UIColor.clear.cgColor
            ]
            self.nearOrb.borderColor = palette.highlight.withAlphaComponent(darkTheme ? 0.16 : 0.28).cgColor
            self.farOrb.colors = [
                palette.highlight.withAlphaComponent(darkTheme ? 0.13 : 0.23).cgColor,
                palette.glowPrimary.withAlphaComponent(0.055).cgColor,
                UIColor.clear.cgColor
            ]
            self.farOrb.borderColor = palette.glowSecondary.withAlphaComponent(darkTheme ? 0.10 : 0.18).cgColor
            self.softSheen.colors = [
                palette.highlight.withAlphaComponent(darkTheme ? 0.10 : 0.17).cgColor,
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
        animation.keyTimes = [
            NSNumber(value: 0.0),
            NSNumber(value: 0.38),
            NSNumber(value: 0.74),
            NSNumber(value: 1.0)
        ]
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
                generator.impactOccurred(intensity: 0.90)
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
