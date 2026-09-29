import UIKit
import QuartzCore

final class StartupCoverView: UIView {
    private let baseGradient = CAGradientLayer()
    private let glowTopRight = CAGradientLayer()
    private let glowMidLeft = CAGradientLayer()
    private let glowBottomRight = CAGradientLayer()
    private let ringA = CAShapeLayer()
    private let ringB = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = UIColor(red: 0xED/255.0, green: 0xF7/255.0, blue: 0xF4/255.0, alpha: 1)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
        backgroundColor = UIColor(red: 0xED/255.0, green: 0xF7/255.0, blue: 0xF4/255.0, alpha: 1)
        configure()
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        baseGradient.frame = bounds

        let expanded = bounds.insetBy(dx: -bounds.width * 0.22, dy: -bounds.height * 0.10)
        glowTopRight.frame = expanded
        glowMidLeft.frame = expanded
        glowBottomRight.frame = expanded

        ringA.frame = bounds
        ringB.frame = bounds

        let a = UIBezierPath(ovalIn: CGRect(
            x: -bounds.width * 0.70,
            y: bounds.height * 0.16,
            width: bounds.width * 1.45,
            height: bounds.width * 0.52
        ))
        var t1 = CGAffineTransform(rotationAngle: -0.38)
        ringA.path = a.cgPath.copy(using: &t1)

        let b = UIBezierPath(ovalIn: CGRect(
            x: bounds.width * 0.55,
            y: bounds.height * 0.66,
            width: bounds.width * 1.20,
            height: bounds.width * 0.48
        ))
        var t2 = CGAffineTransform(rotationAngle: 0.42)
        ringB.path = b.cgPath.copy(using: &t2)
    }

    private func configure() {
        baseGradient.colors = [
            UIColor(red: 0xF7/255.0, green: 0xFB/255.0, blue: 0xFA/255.0, alpha: 1).cgColor,
            UIColor(red: 0xED/255.0, green: 0xF7/255.0, blue: 0xF4/255.0, alpha: 1).cgColor,
            UIColor(red: 0xE4/255.0, green: 0xF3/255.0, blue: 0xF0/255.0, alpha: 1).cgColor
        ]
        baseGradient.locations = [0.0, 0.48, 1.0]
        baseGradient.startPoint = CGPoint(x: 0.0, y: 0.0)
        baseGradient.endPoint = CGPoint(x: 1.0, y: 1.0)
        layer.addSublayer(baseGradient)

        configureRadial(
            glowTopRight,
            center: CGPoint(x: 0.86, y: 0.06),
            tint: UIColor(red: 50/255.0, green: 195/255.0, blue: 178/255.0, alpha: 0.25)
        )
        configureRadial(
            glowMidLeft,
            center: CGPoint(x: 0.10, y: 0.55),
            tint: UIColor(red: 72/255.0, green: 187/255.0, blue: 176/255.0, alpha: 0.20)
        )
        configureRadial(
            glowBottomRight,
            center: CGPoint(x: 0.88, y: 0.90),
            tint: UIColor(red: 21/255.0, green: 130/255.0, blue: 143/255.0, alpha: 0.17)
        )

        for ring in [ringA, ringB] {
            ring.fillColor = UIColor.clear.cgColor
            ring.strokeColor = UIColor(red: 24/255.0, green: 126/255.0, blue: 119/255.0, alpha: 0.09).cgColor
            ring.lineWidth = 1.0
            layer.addSublayer(ring)
        }
    }

    private func configureRadial(_ gradient: CAGradientLayer, center: CGPoint, tint: UIColor) {
        gradient.type = .radial
        gradient.colors = [tint.cgColor, tint.withAlphaComponent(0).cgColor]
        gradient.locations = [0.0, 1.0]
        gradient.startPoint = center
        gradient.endPoint = CGPoint(
            x: min(1.0, center.x + 0.48),
            y: min(1.0, center.y + 0.48)
        )
        layer.addSublayer(gradient)
    }
}
