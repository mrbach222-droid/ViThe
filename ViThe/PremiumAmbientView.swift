import UIKit
import QuartzCore

struct PremiumThemePalette {
    let top: UIColor
    let middle: UIColor
    let bottom: UIColor
    let glowPrimary: UIColor
    let glowSecondary: UIColor
    let prefersLightStatusBar: Bool

    static func named(_ rawTheme: String) -> PremiumThemePalette {
        switch rawTheme.lowercased() {
        case "midnight":
            return .init(top: UIColor(hex: 0x06111D), middle: UIColor(hex: 0x0A2844), bottom: UIColor(hex: 0x020B13), glowPrimary: UIColor(hex: 0x20D7FF), glowSecondary: UIColor(hex: 0x59F0DF), prefersLightStatusBar: true)
        case "pearl":
            return .init(top: UIColor(hex: 0xFBFDFF), middle: UIColor(hex: 0xE9F3F7), bottom: UIColor(hex: 0xDCECF0), glowPrimary: UIColor(hex: 0x34C7C9), glowSecondary: UIColor(hex: 0x81BDD6), prefersLightStatusBar: false)
        case "rose":
            return .init(top: UIColor(hex: 0xFFF8F4), middle: UIColor(hex: 0xF4DFD7), bottom: UIColor(hex: 0xEAD0C8), glowPrimary: UIColor(hex: 0xD67A69), glowSecondary: UIColor(hex: 0xF4B393), prefersLightStatusBar: false)
        case "sapphire":
            return .init(top: UIColor(hex: 0xE7F7FF), middle: UIColor(hex: 0x58AEE8), bottom: UIColor(hex: 0x082D68), glowPrimary: UIColor(hex: 0x20C9FF), glowSecondary: UIColor(hex: 0x6CF4FF), prefersLightStatusBar: false)
        case "emerald":
            return .init(top: UIColor(hex: 0x031B16), middle: UIColor(hex: 0x075438), bottom: UIColor(hex: 0x02120E), glowPrimary: UIColor(hex: 0x20E6A8), glowSecondary: UIColor(hex: 0xD4C273), prefersLightStatusBar: true)
        case "lavender":
            return .init(top: UIColor(hex: 0xF3EDFF), middle: UIColor(hex: 0xC9B6EB), bottom: UIColor(hex: 0x5C4B81), glowPrimary: UIColor(hex: 0xA46DFF), glowSecondary: UIColor(hex: 0xE8A6FF), prefersLightStatusBar: false)
        case "coral":
            return .init(top: UIColor(hex: 0xFFF1E4), middle: UIColor(hex: 0xF6A77E), bottom: UIColor(hex: 0xC84B43), glowPrimary: UIColor(hex: 0xFF6F4D), glowSecondary: UIColor(hex: 0xFFC171), prefersLightStatusBar: false)
        case "graphite":
            return .init(top: UIColor(hex: 0x071316), middle: UIColor(hex: 0x17343A), bottom: UIColor(hex: 0x050B0D), glowPrimary: UIColor(hex: 0x22D8CA), glowSecondary: UIColor(hex: 0x7FF5EC), prefersLightStatusBar: true)
        case "arctic":
            return .init(top: UIColor(hex: 0xFBFEFF), middle: UIColor(hex: 0xD8F1FF), bottom: UIColor(hex: 0x9ED7F5), glowPrimary: UIColor(hex: 0x3ABDF0), glowSecondary: UIColor(hex: 0x71F1F8), prefersLightStatusBar: false)
        case "champagne":
            return .init(top: UIColor(hex: 0xFFFAF0), middle: UIColor(hex: 0xEAD2A3), bottom: UIColor(hex: 0xA8733C), glowPrimary: UIColor(hex: 0xC99547), glowSecondary: UIColor(hex: 0xF0C979), prefersLightStatusBar: false)
        default:
            return .init(top: UIColor(hex: 0xEDF8F5), middle: UIColor(hex: 0xBEE8DE), bottom: UIColor(hex: 0x4B8C82), glowPrimary: UIColor(hex: 0x48CDB9), glowSecondary: UIColor(hex: 0x9FF4E5), prefersLightStatusBar: false)
        }
    }
}

final class PremiumAmbientView: UIView {
    private let baseGradient = CAGradientLayer()
    private let primaryGlow = CAGradientLayer()
    private let secondaryGlow = CAGradientLayer()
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
        let expanded = bounds.insetBy(dx: -bounds.width * 0.34, dy: -bounds.height * 0.18)
        primaryGlow.frame = expanded
        secondaryGlow.frame = expanded.offsetBy(dx: bounds.width * 0.10, dy: bounds.height * 0.05)
        softSheen.frame = expanded
    }

    func apply(theme: String, animated: Bool = true) {
        let palette = PremiumThemePalette.named(theme)
        let updates = {
            self.baseGradient.colors = [palette.top.cgColor, palette.middle.cgColor, palette.bottom.cgColor]
            self.primaryGlow.colors = [
                palette.glowPrimary.withAlphaComponent(0.36).cgColor,
                palette.glowPrimary.withAlphaComponent(0.08).cgColor,
                UIColor.clear.cgColor
            ]
            self.secondaryGlow.colors = [
                palette.glowSecondary.withAlphaComponent(0.22).cgColor,
                palette.glowSecondary.withAlphaComponent(0.04).cgColor,
                UIColor.clear.cgColor
            ]
            self.softSheen.colors = [
                UIColor.white.withAlphaComponent(0.14).cgColor,
                UIColor.white.withAlphaComponent(0.02).cgColor,
                UIColor.clear.cgColor
            ]
        }

        CATransaction.begin()
        if animated {
            CATransaction.setAnimationDuration(0.42)
            CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeInEaseOut))
        } else {
            CATransaction.setDisableActions(true)
        }
        updates()
        CATransaction.commit()
    }

    private func configureLayers() {
        baseGradient.startPoint = CGPoint(x: 0.12, y: 0.0)
        baseGradient.endPoint = CGPoint(x: 0.90, y: 1.0)
        layer.addSublayer(baseGradient)

        primaryGlow.type = .radial
        primaryGlow.startPoint = CGPoint(x: 0.82, y: 0.06)
        primaryGlow.endPoint = CGPoint(x: 0.18, y: 0.88)
        layer.addSublayer(primaryGlow)

        secondaryGlow.type = .radial
        secondaryGlow.startPoint = CGPoint(x: 0.08, y: 0.68)
        secondaryGlow.endPoint = CGPoint(x: 0.86, y: 0.22)
        layer.addSublayer(secondaryGlow)

        softSheen.type = .radial
        softSheen.startPoint = CGPoint(x: 0.28, y: 0.10)
        softSheen.endPoint = CGPoint(x: 0.88, y: 0.82)
        layer.addSublayer(softSheen)

        addDriftAnimation(to: primaryGlow, key: "premium.primary", x: 26, y: 18, duration: 10.5)
        addDriftAnimation(to: secondaryGlow, key: "premium.secondary", x: -20, y: 24, duration: 13.0)
        addDriftAnimation(to: softSheen, key: "premium.sheen", x: 14, y: -12, duration: 15.0)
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
                generator.impactOccurred(intensity: 0.78)
            case "rigid":
                let generator = UIImpactFeedbackGenerator(style: .rigid)
                generator.prepare()
                generator.impactOccurred(intensity: 0.78)
            case "heavy":
                let generator = UIImpactFeedbackGenerator(style: .heavy)
                generator.prepare()
                generator.impactOccurred(intensity: 0.88)
            default:
                let generator = UIImpactFeedbackGenerator(style: .medium)
                generator.prepare()
                generator.impactOccurred(intensity: 0.82)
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
