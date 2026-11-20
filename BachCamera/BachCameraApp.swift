import AVKit
import Photos
import SwiftUI
import UIKit

@main
struct BachCameraApp: App {
    var body: some Scene {
        WindowGroup {
            CameraHome()
                .preferredColorScheme(.dark)
                .tint(Palette.accent)
        }
    }
}

enum Palette {
    static let background = Color(red: 0.067, green: 0.058, blue: 0.088)
    static let panel = Color(red: 0.118, green: 0.101, blue: 0.150)
    static let accent = Color(red: 1.0, green: 0.76, blue: 0.68)
    static let border = Color.white.opacity(0.11)
    static let secondary = Color(red: 0.74, green: 0.70, blue: 0.77)
}

@MainActor
struct CameraHome: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @StateObject private var camera = CameraController()
    @StateObject private var store = EffectStore()
    @State private var preset = EffectPreset.samples[1]
    @State private var showStudio = false
    @State private var showBeauty = false
    @State private var recordingMode = false
    @State private var comparing = false

    var body: some View {
        VStack(spacing: 12) {
            toolbar
            stage
            if showBeauty && !camera.isRecording {
                HStack(spacing: 12) {
                    Text("Mịn da")
                    Slider(value: $preset.beauty, in: 0...1)
                        .accessibilityLabel("Mức làm mịn da")
                    Text("\(Int(preset.beauty * 100))%")
                        .monospacedDigit()
                }
                .font(.footnote.weight(.medium))
                .padding(.horizontal, 20)
            }
            controls
        }
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(Palette.background.ignoresSafeArea())
        .task(id: phase) {
            if phase == .active || phase == .inactive {
                if phase == .active {
                    camera.effect(preset)
                    await camera.open()
                }
            } else {
                camera.close()
            }
        }
        .onChange(of: preset) { _, newValue in camera.effect(newValue) }
        .sheet(isPresented: $showStudio) {
            EffectStudio(preset: $preset, store: store, frames: camera.frames, status: camera.status)
        }
        .sheet(item: $camera.capture) { capture in
            CaptureReview(capture: capture)
        }
        .alert("Bách Camera", isPresented: Binding(
            get: { camera.message != nil },
            set: { if !$0 { camera.message = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(camera.message ?? "")
        }
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Bách Camera")
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                    .tracking(-0.9)
                Text("Ảnh & clip với hiệu ứng")
                    .font(.caption)
                    .foregroundStyle(Palette.secondary)
            }
            Spacer()
            Button {
                showBeauty.toggle()
            } label: {
                Image(systemName: "wand.and.stars")
                    .frame(width: 44, height: 44)
                    .background(showBeauty ? Palette.accent.opacity(0.18) : Palette.panel, in: Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(showBeauty ? Palette.accent : .white)
            .accessibilityLabel("Chỉnh mịn da")
            .disabled(camera.isRecording || camera.isPreparing)

            Button {
                camera.flip()
            } label: {
                Image(systemName: "arrow.trianglehead.camera.rotate")
                    .frame(width: 44, height: 44)
                    .background(Palette.panel, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đổi camera")
            .disabled(camera.isRecording || camera.isPreparing || camera.status != .live)
        }
        .padding(.horizontal, 19)
    }

    private var stage: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width - 24, proxy.size.height * 9 / 16)
            let displayWidth = max(width, 1)
            ZStack(alignment: .top) {
                CameraSurface(frames: camera.frames)
                if camera.status == .starting {
                    ProgressView().tint(Palette.accent)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if camera.status == .unavailable {
                    VStack(spacing: 12) {
                        Image(systemName: "camera.slash").font(.title)
                        Text("Camera chưa sẵn sàng").font(.headline)
                        Button("Mở Cài đặt") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    }
                    .multilineTextAlignment(.center)
                    .padding(18)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                HStack {
                    if camera.status == .sample {
                        Text("KHUNG MẪU").font(.caption2.weight(.semibold)).tracking(1.6)
                    }
                    Spacer()
                    if camera.isRecording {
                        Label(String(format: "00:%02d", min(camera.seconds, 30)), systemImage: "record.circle.fill")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Color.red.opacity(0.9), in: Capsule())
                    } else if camera.status == .live {
                        Button(comparing ? "Bản gốc" : "So ảnh gốc") {
                            comparing.toggle()
                            camera.showOriginal(comparing)
                        }
                        .font(.caption.weight(.semibold))
                        .padding(8)
                        .background(.black.opacity(0.55), in: Capsule())
                    }
                }
                .padding(12)
            }
            .frame(width: displayWidth, height: displayWidth * 16 / 9)
            .clipShape(.rect(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Palette.border))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityLabel("Khung camera")
    }

    private var controls: some View {
        VStack(spacing: 9) {
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    ForEach(EffectPreset.samples + store.presets) { effect in
                        Button {
                            preset = effect
                            comparing = false
                            camera.showOriginal(false)
                        } label: {
                            Text(effect.name)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8)
                                .background(preset.id == effect.id ? Palette.accent : Palette.panel,
                                            in: Capsule())
                                .foregroundStyle(preset.id == effect.id ? Palette.background : .white)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 15)
            }
            .scrollIndicators(.hidden)
            .disabled(camera.isRecording || camera.isPreparing)

            HStack {
                Button {
                    comparing = false
                    camera.showOriginal(false)
                    showStudio = true
                } label: {
                    Label("Xưởng", systemImage: "square.stack.3d.up")
                        .font(.footnote.weight(.semibold))
                        .padding(.vertical, 12)
                        .padding(.horizontal, 13)
                        .background(Palette.panel, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(camera.isRecording || camera.isPreparing)
                .frame(maxWidth: .infinity)

                Button {
                    if recordingMode {
                        comparing = false
                        camera.showOriginal(false)
                        Task { await camera.record() }
                    } else {
                        camera.photo()
                    }
                } label: {
                    Circle()
                        .strokeBorder(camera.isRecording ? Color.red : Palette.accent, lineWidth: 2)
                        .frame(width: 62, height: 62)
                        .overlay {
                            if camera.isPreparing {
                                ProgressView().tint(Palette.accent)
                            } else if camera.isRecording {
                                RoundedRectangle(cornerRadius: 6).fill(.red).frame(width: 24, height: 24)
                            } else {
                                Circle().fill(recordingMode ? Color.red : Palette.accent).padding(6)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(camera.isRecording ? "Dừng quay" : (recordingMode ? "Bắt đầu quay" : "Chụp ảnh"))
                .disabled(camera.isPreparing || (camera.status != .live && camera.status != .sample))

                Button {
                    recordingMode.toggle()
                } label: {
                    Label(recordingMode ? "Video" : "Ảnh", systemImage: recordingMode ? "video" : "camera")
                        .font(.footnote.weight(.semibold))
                        .padding(.vertical, 12)
                        .padding(.horizontal, 13)
                        .background(Palette.panel, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Đổi giữa chụp ảnh và quay video")
                .disabled(camera.isRecording || camera.isPreparing)
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 12)
        }
    }
}

struct CameraSurface: View {
    @ObservedObject var frames: CameraFrames

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Palette.panel
                if let image = frames.image {
                    Image(uiImage: UIImage(cgImage: image))
                        .resizable()
                        .interpolation(.medium)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
    }
}

@MainActor
struct CaptureReview: View {
    let capture: CaptureResult
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var saving = false
    @State private var saved = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 15) {
                if capture.isVideo {
                    VideoPlayer(player: player)
                        .clipShape(.rect(cornerRadius: 18))
                } else if let image = UIImage(contentsOfFile: capture.url.path) {
                    Image(uiImage: image).resizable().aspectRatio(contentMode: .fit)
                        .clipShape(.rect(cornerRadius: 18))
                }
                HStack(spacing: 12) {
                    Button {
                        Task { await save() }
                    } label: {
                        Label(saved ? "Đã lưu" : "Lưu vào Ảnh", systemImage: saved ? "checkmark" : "square.and.arrow.down")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(saved || saving)
                    ShareLink(item: capture.url) {
                        Label("Chia sẻ", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                }
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.background)
            .navigationTitle(capture.isVideo ? "Clip vừa quay" : "Ảnh vừa chụp")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Xong") { dismiss() } } }
        }
        .onAppear { if capture.isVideo { player = AVPlayer(url: capture.url) } }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        do {
            let authorization = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard authorization == .authorized || authorization == .limited else { throw EffectError.photosDenied }
            let url = capture.url
            let isVideo = capture.isVideo
            try await PHPhotoLibrary.shared().performChanges {
                if isVideo {
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                } else {
                    PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
                }
            }
            saved = true
        } catch {
            self.error = error.localizedDescription
        }
    }
}
