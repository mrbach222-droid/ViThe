import SwiftUI
import UIKit

/// Gắn thanh "Xong" lên mọi bàn phím và cho phép chạm ra ngoài để hạ bàn phím.
enum KeyboardDismisser {
    static func install() {
        NotificationCenter.default.addObserver(forName: UITextField.textDidBeginEditingNotification, object: nil, queue: .main) { note in
            guard let field = note.object as? UITextField, field.inputAccessoryView == nil else { return }
            let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 44))
            bar.items = [
                UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
                UIBarButtonItem(title: "Xong", style: .done, target: field, action: #selector(UIResponder.resignFirstResponder))
            ]
            field.inputAccessoryView = bar
            field.reloadInputViews()
        }
    }
}

@main
struct HenDiApp: App {
    @StateObject private var viewModel = HenDiViewModel()
    @State private var showSplash = true
    @AppStorage(HenDiNavigation.itineraryRequestKey) private var openItineraryShortcut = false

    var body: some Scene {
        WindowGroup {
            RootTabView(viewModel: viewModel)
                .tint(HenDiTheme.brandRose)
                .scrollDismissesKeyboard(.interactively)
                .onAppear { KeyboardDismisser.install() }
                .overlay {
                    if showSplash {
                        HenDiSplashView()
                            .transition(.opacity)
                    }
                }
                .task {
                    handleSiriShortcutIfNeeded()
                    try? await Task.sleep(for: .seconds(1.15))
                    withAnimation(.easeOut(duration: 0.28)) {
                        showSplash = false
                    }
                }
                .onChange(of: openItineraryShortcut) { _, triggered in
                    if triggered {
                        handleSiriShortcutIfNeeded()
                    }
                }
                .onOpenURL { url in
                    guard url.scheme?.lowercased() == "hendi" else { return }
                    if viewModel.activePlan != nil {
                        viewModel.selectedTab = .itinerary
                    } else {
                        viewModel.selectedTab = .home
                    }
                }
        }
    }

    private func handleSiriShortcutIfNeeded() {
        guard openItineraryShortcut else { return }
        openItineraryShortcut = false
        viewModel.selectedTab = .itinerary
    }
}

struct RootTabView: View {
    @ObservedObject var viewModel: HenDiViewModel

    var body: some View {
        TabView(selection: $viewModel.selectedTab) {
            Tab("Trang chủ", systemImage: "sparkles.rectangle.stack.fill", value: AppTab.home) {
                HomeView(viewModel: viewModel)
            }

            Tab("Sở thích", systemImage: "slider.horizontal.3", value: AppTab.preferences) {
                PreferencesView(viewModel: viewModel)
            }

            Tab("Lịch trình", systemImage: "calendar.day.timeline.left", value: AppTab.itinerary) {
                ItineraryView(viewModel: viewModel)
            }

            Tab("Bản đồ", systemImage: "map.fill", value: AppTab.map) {
                MapRouteView(viewModel: viewModel)
            }

            Tab("Cá nhân", systemImage: "person.crop.circle.fill", value: AppTab.profile) {
                ProfileView(viewModel: viewModel)
            }
        }
    }
}
