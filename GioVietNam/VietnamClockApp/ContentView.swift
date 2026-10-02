import SwiftUI

struct ContentView: View {
    @StateObject private var activityManager = LiveActivityManager()

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black, Color(red: 0.05, green: 0.08, blue: 0.14)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer(minLength: 24)

                VStack(spacing: 7) {
                    Text("🇻🇳")
                        .font(.system(size: 48))
                    Text("GIỜ VIỆT NAM")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .tracking(2.4)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 10) {
                    Text(.currentDate, format: VietnamTimeFormat.clock)
                        .font(.system(size: 58, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)

                    Text(.currentDate, format: VietnamTimeFormat.date)
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)

                    Text("Asia/Ho_Chi_Minh  •  UTC+7")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 28)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(.white.opacity(0.12), lineWidth: 1)
                }

                VStack(spacing: 12) {
                    Button {
                        Task {
                            if activityManager.isRunning {
                                await activityManager.stop()
                            } else {
                                await activityManager.start()
                            }
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: activityManager.isRunning ? "stop.circle.fill" : "waveform.path.ecg.rectangle.fill")
                            Text(activityManager.isRunning ? "Tắt Dynamic Island" : "Bật Dynamic Island")
                        }
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.roundedRectangle(radius: 18))
                    .tint(activityManager.isRunning ? .red.opacity(0.85) : .blue)

                    Text(activityManager.message)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Label("Thu gọn: 🇻🇳 18:00:32", systemImage: "sparkles")
                    Label("Nhấn giữ để xem ngày và UTC+7", systemImage: "hand.tap.fill")
                    Label("Không cần kết nối time.is liên tục", systemImage: "wifi.slash")
                }
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

                Spacer()
            }
            .padding(.horizontal, 20)
        }
        .task {
            activityManager.refresh()
        }
    }
}

#Preview {
    ContentView()
}
