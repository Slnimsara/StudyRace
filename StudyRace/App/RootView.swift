import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appearanceMode") private var appearanceMode: String = "system"
    @State private var showSplash = true
    @State private var splashDone = false

    var body: some View {
        ZStack {
            Group {
                if appState.isSignedIn {
                    MainTabView()
                        .environment(appState)
                } else {
                    OnboardingView()
                        .environment(appState)
                }
            }
            .opacity(showSplash ? 0 : 1)
            .scaleEffect(showSplash ? 0.985 : 1)
            .animation(.easeOut(duration: 0.45), value: showSplash)

            if showSplash {
                SplashView(isReplay: false) {
                    splashDone = true
                    withAnimation(.easeOut(duration: 0.45)) {
                        showSplash = false
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .preferredColorScheme(preferredScheme)
    }

    private var preferredScheme: ColorScheme? {
        switch appearanceMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}

struct MainTabView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var state = appState
        ZStack(alignment: .bottom) {
            Group {
                switch state.selectedTab {
                case .home:
                    NavigationStack {
                        HomeView()
                            .environment(appState)
                    }
                case .race:
                    NavigationStack {
                        LeaderboardView()
                            .environment(appState)
                    }
                case .friends:
                    NavigationStack {
                        FriendsView()
                            .environment(appState)
                    }
                case .profile:
                    NavigationStack {
                        ProfileView()
                            .environment(appState)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            GlassTabBar(selectedTab: $state.selectedTab)
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
        }
        .ignoresSafeArea(.keyboard)
    }
}

struct GlassTabBar: View {
    @Binding var selectedTab: AppTab
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AppTab.allCases) { tab in
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .symbolEffect(.bounce, value: selectedTab == tab)
                        Text(tab.title)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(selectedTab == tab ? Color(red: 0.18, green: 0.16, blue: 0.30) : .primary.opacity(0.65))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if selectedTab == tab {
                            Capsule(style: .continuous)
                                .fill(DS.Gradients.accent)
                                .matchedGeometryEffect(id: "tab", in: ns)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selectedTab == tab ? .isSelected : [])
            }
        }
        .padding(8)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule(style: .continuous)
                        .stroke(.white.opacity(0.45), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.12), radius: 18, x: 0, y: 10)
        }
    }
}

#Preview {
    RootView()
        .environment(AppState())
}
