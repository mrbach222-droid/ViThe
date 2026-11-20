import CoreGraphics
import CoreVideo
import Foundation
import Vision

struct FaceGeometry {
    var box: CGRect
    var roll: CGFloat
    var nose: CGPoint
    var leftEye: CGPoint
    var rightEye: CGPoint
    var mouth: CGPoint

    var center: CGPoint { CGPoint(x: box.midX, y: box.midY) }
    var top: CGPoint { local(x: 0, y: -0.69) }
    var faceCenter: CGPoint { local(x: 0, y: 0.06) }

    func point(_ point: FacePoint) -> CGPoint {
        switch point {
        case .center: faceCenter
        case .forehead: local(x: 0, y: -0.35)
        case .leftCheek: local(x: -0.29, y: 0.13)
        case .rightCheek: local(x: 0.29, y: 0.13)
        case .nose: nose
        case .mouth: mouth
        case .eyes: CGPoint(x: (leftEye.x + rightEye.x) / 2, y: (leftEye.y + rightEye.y) / 2)
        }
    }

    private func local(x: CGFloat, y: CGFloat) -> CGPoint {
        let verticalRoll = atan2(sin(roll) * box.width, cos(roll) * box.height)
        let horizontal = x * box.width
        let vertical = y * box.height
        return CGPoint(x: center.x + horizontal * cos(verticalRoll) - vertical * sin(verticalRoll),
                       y: center.y + horizontal * sin(verticalRoll) + vertical * cos(verticalRoll))
    }
}

struct TrackedGeometry {
    var face: FaceGeometry?
    var shoulders: CGPoint?

    static let demo = Self(
        face: .init(box: CGRect(x: 0.31, y: 0.31, width: 0.38, height: 0.30), roll: 0,
                    nose: CGPoint(x: 0.50, y: 0.48),
                    leftEye: CGPoint(x: 0.42, y: 0.43),
                    rightEye: CGPoint(x: 0.58, y: 0.43),
                    mouth: CGPoint(x: 0.50, y: 0.53)),
        shoulders: CGPoint(x: 0.50, y: 0.66)
    )
}

final class CameraTracker {
    private let queue = DispatchQueue(label: "vn.bach.camera.tracking", qos: .userInitiated)
    private let lock = NSLock()
    private var result = TrackedGeometry()
    private var busy = false
    private var lastStart = -1.0
    private var generation = 0

    func reset() {
        lock.lock()
        defer { lock.unlock() }
        generation += 1
        lastStart = -1
        result = TrackedGeometry()
    }

    func track(_ buffer: CVPixelBuffer, time: Double, needsBody: Bool) -> TrackedGeometry {
        lock.lock()
        defer { lock.unlock() }
        if !busy, time - lastStart >= 0.10 {
            busy = true
            lastStart = time
            let currentGeneration = generation
            queue.async { [self] in
                let next = Self.detect(buffer, needsBody: needsBody)
                lock.lock()
                if generation == currentGeneration { result = next }
                busy = false
                lock.unlock()
            }
        }
        return result
    }

    private static func detect(_ buffer: CVPixelBuffer, needsBody: Bool) -> TrackedGeometry {
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up)
        let faceRequest = VNDetectFaceLandmarksRequest()
        let bodyRequest = VNDetectHumanBodyPoseRequest()
        try? handler.perform([faceRequest])
        if needsBody { try? handler.perform([bodyRequest]) }

        let face = faceRequest.results?.max {
            $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height
        }.map { observation -> FaceGeometry in
            let crop = observation.boundingBox
            let box = CGRect(x: crop.minX, y: 1 - crop.maxY, width: crop.width, height: crop.height)
            func center(_ region: VNFaceLandmarkRegion2D?, fallback: CGPoint) -> CGPoint {
                guard let points = region?.normalizedPoints, !points.isEmpty else {
                    return CGPoint(x: box.minX + box.width * fallback.x,
                                   y: box.minY + box.height * fallback.y)
                }
                let sum = points.reduce(CGPoint.zero) {
                    CGPoint(x: $0.x + $1.x, y: $0.y + $1.y)
                }
                return CGPoint(x: box.minX + box.width * sum.x / CGFloat(points.count),
                               y: box.maxY - box.height * sum.y / CGFloat(points.count))
            }
            let first = center(observation.landmarks?.leftEye, fallback: CGPoint(x: 0.32, y: 0.37))
            let second = center(observation.landmarks?.rightEye, fallback: CGPoint(x: 0.68, y: 0.37))
            let left = first.x < second.x ? first : second
            let right = first.x < second.x ? second : first
            let aspect = CGFloat(CVPixelBufferGetHeight(buffer)) / CGFloat(CVPixelBufferGetWidth(buffer))
            return FaceGeometry(
                box: box,
                roll: atan2((right.y - left.y) * aspect, right.x - left.x),
                nose: center(observation.landmarks?.nose, fallback: CGPoint(x: 0.5, y: 0.55)),
                leftEye: left, rightEye: right,
                mouth: center(observation.landmarks?.outerLips, fallback: CGPoint(x: 0.5, y: 0.75))
            )
        }

        var shoulders: CGPoint?
        if let body = bodyRequest.results?.first,
           let left = try? body.recognizedPoint(.leftShoulder), left.confidence > 0.25,
           let right = try? body.recognizedPoint(.rightShoulder), right.confidence > 0.25 {
            shoulders = CGPoint(x: (left.location.x + right.location.x) / 2,
                                y: 1 - (left.location.y + right.location.y) / 2)
        }
        return TrackedGeometry(face: face, shoulders: shoulders)
    }
}
