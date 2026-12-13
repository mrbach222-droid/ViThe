import SwiftUI

@main
struct HenDiApp: App {
    @StateObject private var viewModel = HenDiViewModel()
    @State private var showSplash = true
    @AppStorage(HenDiNavigation.itineraryRequestKey) private var openItineraryShortcut = false

    var body: some Scene {
        WindowGroup {
            RootTabView(viewModel: viewModel)
                .tint(HenDiTheme.brandRose)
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
