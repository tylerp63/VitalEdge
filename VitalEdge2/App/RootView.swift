import SwiftUI

struct RootView: View {
    @State private var selectedTab: Tab = .today
    @State private var showOnboarding: Bool = !OnboardingState.hasSeen

    enum Tab { case today, history }

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max.fill") }
                .tag(Tab.today)

            HistoryView()
                .tabItem { Label("History", systemImage: "chart.bar.fill") }
                .tag(Tab.history)
        }
        .tint(Theme.Tint.brand)
        // The design language is charcoal dark-first; scene-wide override.
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView(onFinish: { showOnboarding = false })
        }
    }
}
