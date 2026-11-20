import AudioToolbox
import AVFoundation
import CoreImage
import Foundation
import Photos
import SwiftUI
import UIKit

final class CameraFrames: ObservableObject {
    @Published private(set) var image: CGImage?
    private let lock = NSLock()
    private var pending: CGImage?
    private var deliveryScheduled = false

    func offer(_ frame: CGImage) {
        lock.lock()
        pending = frame
        let shouldSchedule = !deliveryScheduled
        deliveryScheduled = true
        lock.unlock()
        guard shouldSchedule else { return }
        DispatchQueue.main.async { [weak self] in self?.deliver() }
    }

    func clear() {
        lock.lock()
        pending = nil
        lock.unlock()
        image = nil
    }

    private func deliver() {
        lock.lock()
        let frame = pending
        pending = nil
        deliveryScheduled = false
        lock.unlock()
        if let frame { image = frame }
    }
}

enum CameraStatus: Equatable {
    case starting, live, sample, unavailable
}

struct CaptureResult: Identifiable {
    let id = UUID()
    let url: URL
    let isVideo: Bool
}

@MainActor
final class CameraController: ObservableObject {
    @Published private(set) var status = CameraStatus.starting
    @Published private(set) var isRecording = false
    @Published private(set) var isPreparing = false
    @Published private(set) var seconds = 0
    @Published var capture: CaptureResult?
    @Published var message: String?

    let frames = CameraFrames()
    private let pipeline = CameraPipeline()
    private var active = false

    init() {
        pipeline.onFrame = { [weak frames] image in frames?.offer(image) }
        pipeline.onStatus = { [weak self] status in
            DispatchQueue.main.async {
                self?.status = status
                if status == .unavailable { self?.frames.clear() }
            }
        }
        pipeline.onRecording = { [weak self] recording, seconds in
            DispatchQueue.main.async {
                self?.isPreparing = false
                self?.isRecording = recording
                self?.seconds = seconds
            }
        }
        pipeline.onCapture = { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let item): self?.capture = item
                case .failure(let error): self?.message = error.localizedDescription
                }
            }
        }
    }

    func open() async {
        active = true
        #if targetEnvironment(simulator)
        pipeline.start()
        #else
        let allowed = await AVCaptureDevice.requestAccess(for: .video)
        guard active else { return }
        if allowed {
            pipeline.start()
        } else {
            status = .unavailable
        }
        #endif
    }

    func close() {
        active = false
        pipeline.stop()
    }

    func effect(_ preset: EffectPreset) { pipeline.setPreset(preset) }
    func showOriginal(_ active: Bool) { pipeline.setComparing(active) }
    func flip() { pipeline.flip() }
    func photo() { pipeline.takePhoto() }

    func record() async {
        guard !isPreparing else { return }
        if isRecording {
            pipeline.stopMovie()
        } else {
            isPreparing = true
            #if targetEnvironment(simulator)
            let audio = false
            #else
            let audio = await AVCaptureDevice.requestAccess(for: .audio)
            #endif
            guard active, status == .live || status == .sample else {
                isPreparing = false
                return
            }
            if !audio && status == .live {
                message = "Micro đang tắt. Clip sẽ được lưu không có tiếng."
            }
            pipeline.startMovie(audio: audio)
        }
    }
}

final class CameraPipeline: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate,
                            AVCaptureAudioDataOutputSampleBufferDelegate {
    var onFrame: ((CGImage) -> Void)?
    var onStatus: ((CameraStatus) -> Void)?
    var onRecording: ((Bool, Int) -> Void)?
    var onCapture: ((Result<CaptureResult, Error>) -> Void)?
    private let queue = DispatchQueue(label: "vn.bach.camera.capture", qos: .userInitiated)
    private let tracker = CameraTracker()
    private let renderer = EffectRenderer()
    private let session = AVCaptureSession()
    private let video = AVCaptureVideoDataOutput()
    private let audio = AVCaptureAudioDataOutput()
    private var cameraInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?
    private var configured = false
    private var cameraPosition = AVCaptureDevice.Position.front
    private var sampleTimer: DispatchSourceTimer?
    private var preset = EffectPreset()
    private var comparing = false
    private var movie: MovieCapture?
    private var finishingMovie = false
    private var lastFrame: CGImage?
    private var lastFrameTime = 0.0
    private var movieSecond = 0
    private let startTime = ProcessInfo.processInfo.systemUptime

    func start() {
        queue.async { [self] in
            #if targetEnvironment(simulator)
            guard sampleTimer == nil else { return }
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now(), repeating: .milliseconds(42), leeway: .milliseconds(5))
            timer.setEventHandler { [weak self] in
                let now = ProcessInfo.processInfo.systemUptime
                self?.render(nil, time: CMTime(seconds: now, preferredTimescale: 60_000))
            }
            sampleTimer = timer
            timer.resume()
            onStatus?(.sample)
            #else
            if !configured { configured = configure() }
            guard configured else { onStatus?(.unavailable); return }
            if !session.isRunning { session.startRunning() }
            onStatus?(session.isRunning ? .live : .unavailable)
            #endif
        }
    }

    func stop() {
        queue.async { [self] in
            completeMovie()
            sampleTimer?.cancel()
            sampleTimer = nil
            if session.isRunning { session.stopRunning() }
            tracker.reset()
            lastFrame = nil
            lastFrameTime = 0
            onStatus?(.starting)
        }
    }

    func setPreset(_ preset: EffectPreset) {
        queue.async { [self] in
            self.preset = preset
            renderer.setPreset(preset)
        }
    }

    func setComparing(_ active: Bool) {
        queue.async { [self] in comparing = active }
    }

    func flip() {
        queue.async { [self] in
            guard configured, movie == nil, !finishingMovie, let previous = cameraInput else { return }
            let position: AVCaptureDevice.Position = cameraPosition == .front ? .back : .front
            guard let next = makeInput(position) else { return }
            session.beginConfiguration()
            session.removeInput(previous)
            if session.canAddInput(next) {
                session.addInput(next)
                cameraInput = next
                cameraPosition = position
                tracker.reset()
                lastFrame = nil
            } else if session.canAddInput(previous) {
                session.addInput(previous)
            }
            setOrientation()
            session.commitConfiguration()
        }
    }

    func takePhoto() {
        queue.async { [self] in
            guard movie == nil, !finishingMovie, let frame = lastFrame,
                  let data = UIImage(cgImage: frame).jpegData(compressionQuality: 0.94) else {
                onCapture?(.failure(EffectError.cameraUnavailable))
                return
            }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                .appendingPathExtension("jpg")
            do {
                try data.write(to: url, options: .atomic)
                onCapture?(.success(CaptureResult(url: url, isVideo: false)))
            } catch {
                onCapture?(.failure(error))
            }
        }
    }

    func startMovie(audio requested: Bool) {
        queue.async { [self] in
            guard movie == nil, !finishingMovie, sampleTimer != nil || session.isRunning else {
                onRecording?(false, 0)
                onCapture?(.failure(EffectError.videoFailed))
                return
            }
            let hasAudio = requested && attachAudio()
            do {
                movie = try MovieCapture(withAudio: hasAudio, context: renderer.context)
                movieSecond = 0
                onRecording?(true, 0)
            } catch {
                detachAudio()
                onRecording?(false, 0)
                onCapture?(.failure(error))
            }
        }
    }

    func stopMovie() { queue.async { [self] in completeMovie() } }

    private func configure() -> Bool {
        guard let input = makeInput(cameraPosition) else { return false }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
        guard session.canAddInput(input) else { return false }
        session.addInput(input)
        video.alwaysDiscardsLateVideoFrames = true
        video.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        ]
        video.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddOutput(video) else {
            session.removeInput(input)
            return false
        }
        session.addOutput(video)
        cameraInput = input
        setOrientation()
        return true
    }

    private func makeInput(_ position: AVCaptureDevice.Position) -> AVCaptureDeviceInput? {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
        else { return nil }
        return try? AVCaptureDeviceInput(device: device)
    }

    private func setOrientation() {
        guard let connection = video.connection(with: .video) else { return }
        if connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = cameraPosition == .front
        }
    }

    private func attachAudio() -> Bool {
        guard audioInput == nil, let device = AVCaptureDevice.default(for: .audio),
              let input = try? AVCaptureDeviceInput(device: device) else { return false }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        guard session.canAddInput(input) else { return false }
        session.addInput(input)
        guard session.canAddOutput(audio) else { session.removeInput(input); return false }
        audio.setSampleBufferDelegate(self, queue: queue)
        session.addOutput(audio)
        audioInput = input
        return true
    }

    private func detachAudio() {
        guard let input = audioInput else { return }
        session.beginConfiguration()
        session.removeOutput(audio)
        session.removeInput(input)
        session.commitConfiguration()
        audioInput = nil
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        if output === audio {
            movie?.appendAudio(sampleBuffer)
        } else if let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) {
            render(buffer, time: CMSampleBufferGetPresentationTimeStamp(sampleBuffer))
        }
    }

    private func render(_ buffer: CVPixelBuffer?, time: CMTime) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastFrameTime > 0.029 else { return }
        lastFrameTime = now
        let tracking: TrackedGeometry
        if let buffer {
            let needsBody = preset.layers.contains { $0.visible && $0.anchor == .around }
            let needsFace = preset.beauty > 0.002 || preset.layers.contains {
                $0.visible && $0.anchor != .screen
            }
            tracking = needsFace ? tracker.track(buffer, time: now, needsBody: needsBody) : TrackedGeometry()
        } else {
            tracking = .demo
        }
        guard let frame = renderer.render(buffer, tracking: tracking, preset: preset, time: now - startTime,
                                          compare: comparing && movie == nil) else { return }
        lastFrame = frame
        onFrame?(frame)
        guard let movie else { return }
        do {
            let elapsed = try movie.appendFrame(frame, time: time)
            let seconds = Int(elapsed)
            if seconds != movieSecond {
                movieSecond = seconds
                onRecording?(true, seconds)
            }
            if elapsed >= 30 {
                completeMovie()
            }
        } catch {
            movie.cancel()
            self.movie = nil
            detachAudio()
            onRecording?(false, 0)
            onCapture?(.failure(error))
        }
    }

    private func completeMovie() {
        guard let finished = movie else { return }
        movie = nil
        finishingMovie = true
        detachAudio()
        finished.finish { [self] result in
            queue.async { [self] in
                finishingMovie = false
                onRecording?(false, 0)
                onCapture?(result.map { CaptureResult(url: $0, isVideo: true) })
            }
        }
    }
}

final class MovieCapture {
    let url: URL
    private let writer: AVAssetWriter
    private let video: AVAssetWriterInput
    private let audio: AVAssetWriterInput?
    private let adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let context: CIContext
    private var firstTime: CMTime?
    private var frameCount = 0

    init(withAudio: Bool, context: CIContext) throws {
        let size = EffectRenderer.size
        let width = Int(size.width)
        let height = Int(size.height)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mp4")
        let writer = try AVAssetWriter(outputURL: file, fileType: .mp4)
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 4_000_000]
        ])
        video.expectsMediaDataInRealTime = true
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ])
        guard writer.canAdd(video) else { throw EffectError.videoFailed }
        writer.add(video)
        if withAudio {
            let microphone = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 96_000
            ])
            microphone.expectsMediaDataInRealTime = true
            guard writer.canAdd(microphone) else { throw EffectError.videoFailed }
            writer.add(microphone)
            audio = microphone
        } else {
            audio = nil
        }
        self.url = file
        self.writer = writer
        self.video = video
        self.adaptor = adaptor
        self.context = context
    }

    func appendFrame(_ frame: CGImage, time: CMTime) throws -> Double {
        guard time.isNumeric else { return 0 }
        if firstTime == nil {
            guard writer.startWriting() else { throw writer.error ?? EffectError.videoFailed }
            writer.startSession(atSourceTime: time)
            firstTime = time
        }
        guard writer.status == .writing else { throw writer.error ?? EffectError.videoFailed }
        if video.isReadyForMoreMediaData, let pool = adaptor.pixelBufferPool {
            var buffer: CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &buffer) == kCVReturnSuccess,
                  let buffer else { throw EffectError.videoFailed }
            let region = CGRect(origin: .zero, size: EffectRenderer.size)
            context.render(CIImage(cgImage: frame), to: buffer, bounds: region,
                           colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
            guard adaptor.append(buffer, withPresentationTime: time) else {
                throw writer.error ?? EffectError.videoFailed
            }
            frameCount += 1
        }
        return max(0, time.seconds - (firstTime?.seconds ?? time.seconds))
    }

    func appendAudio(_ buffer: CMSampleBuffer) {
        guard let firstTime, writer.status == .writing, let audio, audio.isReadyForMoreMediaData,
              CMTimeCompare(CMSampleBufferGetPresentationTimeStamp(buffer), firstTime) >= 0 else { return }
        _ = audio.append(buffer)
    }

    func finish(_ completion: @escaping (Result<URL, Error>) -> Void) {
        guard frameCount > 0, writer.status == .writing else {
            let error = writer.error ?? EffectError.videoFailed
            cancel()
            completion(.failure(error))
            return
        }
        video.markAsFinished()
        audio?.markAsFinished()
        writer.finishWriting { [self] in
            if writer.status == .completed {
                completion(.success(url))
            } else {
                try? FileManager.default.removeItem(at: url)
                completion(.failure(writer.error ?? EffectError.videoFailed))
            }
        }
    }

    func cancel() {
        if writer.status == .writing { writer.cancelWriting() }
        try? FileManager.default.removeItem(at: url)
    }
}
