import SwiftUI
import UIKit

struct RootView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var splashFinished = false
    @State private var keyboardHeight: CGFloat = 0
    @State private var showUpdateSheet = false

    var body: some View {
        ZStack {
            CalmBackground()

            if appState.configMissing {
                SetupErrorView()
            } else if !appState.isBootstrapped || (appState.isSignedIn && !splashFinished) {
                LaunchLoadingView()
            } else if !appState.isSignedIn {
                OnboardingView()
            } else if appState.forceUpdateRequired, let version = appState.latestVersion {
                ForcedUpdateView(version: version)
            } else if appState.needsRulesAcceptance {
                CommunityRulesView(mode: .gate)
                    .transition(.opacity)
            } else {
                MainTabView(keyboardHeight: keyboardHeight)
            }

            if !splashFinished {
                SplashView(isReplay: false) {
                    withAnimation(.easeOut(duration: 0.3)) { splashFinished = true }
                }
                .zIndex(10)
                .transition(.opacity)
            }
        }
        .overlay(alignment: .top) {
            if let toast = appState.toast {
                ToastView(toast: toast)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(20)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let screen = UIScreen.main.bounds
            let height = max(0, screen.maxY - frame.minY)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) {
                keyboardHeight = height
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) {
                keyboardHeight = 0
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await appState.handleForeground() }
            case .background:
                appState.handleBackground()
            default:
                break
            }
        }
        .onChange(of: appState.shouldPresentUpdateSheet) { _, shouldShow in
            if shouldShow {
                withAnimation(.snappy) { showUpdateSheet = true }
            }
        }
        .task {
            if appState.shouldPresentUpdateSheet {
                try? await Task.sleep(for: .milliseconds(1300))
                showUpdateSheet = true
            }
        }
        .sheet(isPresented: $showUpdateSheet, onDismiss: {
            appState.dismissUpdateSheet()
        }) {
            if let version = appState.latestVersion {
                VersionUpdateSheet(version: version) {
                    appState.dismissUpdateSheet()
                    showUpdateSheet = false
                }
                .presentationDetents([.medium, .large])
                .presentationBackground(.clear)
            }
        }
        .sheet(isPresented: Binding(
            get: { appState.passwordRecoveryPending },
            set: { if !$0 { appState.cancelPasswordRecovery() } }
        )) {
            PasswordRecoveryView()
                .environment(appState)
                .presentationDetents([.medium])
                .presentationBackground(.clear)
                .interactiveDismissDisabled()
        }
    }
}

// MARK: - Tabs
struct MainTabView: View {
    @Environment(AppState.self) private var appState
    let keyboardHeight: CGFloat
    @State private var showTimer = false
    @State private var timerTick = Date()
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch appState.selectedTab {
                case .home:
                    HomeView()
                case .race:
                    NavigationStack { LeaderboardView() }
                case .chat:
                    ChatTabView()
                case .friends:
                    NavigationStack { FriendsView() }
                case .profile:
                    NavigationStack { ProfileView() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)

            VStack(spacing: 10) {
                if TimerStore.shared.isActive && !appState.hideTabBar && keyboardHeight == 0 {
                    MiniTimerPill(
                        now: timerTick,
                        onTap: { showTimer = true },
                        onToggle: {
                            let store = TimerStore.shared
                            if store.isRunning {
                                store.pause()
                            } else {
                                store.resume()
                            }
                        }
                    )
                    .padding(.horizontal, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if !appState.hideTabBar && keyboardHeight == 0 {
                    LiquidBubbleTabBar(
                        selected: Binding(
                            get: { appState.selectedTab },
                            set: { newValue in
                                guard newValue != appState.selectedTab else { return }
                                appState.selectedTab = newValue
                            }
                        ),
                        chatBadge: appState.unreadChatTotal,
                        profileBadge: appState.isUpdateAvailable
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.94)))
                }
            }
            .zIndex(5)
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: appState.hideTabBar)
        .animation(.spring(response: 0.35, dampingFraction: 0.9), value: keyboardHeight == 0)
        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: TimerStore.shared.isActive)
        .onReceive(ticker) { now in
            timerTick = now
            _ = TimerStore.shared.tickNow
        }
        .fullScreenCover(isPresented: $showTimer) {
            TimerView()
                .environment(appState)
        }
    }
}

struct MiniTimerPill: View {
    let now: Date
    let onTap: () -> Void
    let onToggle: () -> Void

    private var store: TimerStore { .shared }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onTap) {
                HStack(spacing: 10) {
                    Text(store.subjectEmoji)
                        .font(.system(size: 16))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(store.isBreak ? "Break" : "Studying")
                            .font(DS.font(.caption2, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(displayTime)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onToggle) {
                Image(systemName: store.isRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(DS.Colors.lavender)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(DS.Colors.lavender.opacity(0.16)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(store.isRunning ? "Pause timer" : "Resume timer")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlass(in: Capsule(style: .continuous), interactive: true)
        .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 6)
        .accessibilityElement(children: .contain)
    }

    private var displayTime: String {
        // Use store's computed value; tickNow is driven by timer.
        _ = now
        return store.formattedTime
    }
}

// MARK: - Liquid bubble tab bar
struct LiquidBubbleTabBar: View {
    @Binding var selected: AppTab
    var chatBadge: Int
    var profileBadge: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0
    @State private var dragging = false
    @State private var hoverIndex: Int?

    private var tabs: [AppTab] { AppTab.allCases }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let tabWidth = width / CGFloat(tabs.count)
            let selectedIndex = CGFloat(selected.index)
            let bubbleWidth = tabWidth - 8
            let travel = dragOffset
            let stretch = dragging && !reduceMotion
                ? 1 + 0.25 * sin(min(abs(travel) / max(tabWidth, 1), 1) * .pi)
                : 1
            let squash = dragging && !reduceMotion ? 1 - (stretch - 1) * 0.55 : 1

            ZStack(alignment: .leading) {
                bubble(width: bubbleWidth, stretch: stretch, squash: squash)
                    .offset(x: selectedIndex * tabWidth + 4 + dragOffset, y: 5)

                HStack(spacing: 0) {
                    ForEach(tabs) { tab in
                        tabButton(tab, tabWidth: tabWidth)
                            .scaleEffect(hoverIndex == tab.index ? 1.12 : 1)
                            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: hoverIndex)
                    }
                }
            }
            .contentShape(Capsule())
            .gesture(dragGesture(tabWidth: tabWidth))
        }
        .frame(height: DS.Metrics.tabBarHeight)
        .liquidGlass(in: Capsule(style: .continuous), interactive: true)
        .padding(.horizontal, DS.Metrics.tabBarSideMargin)
        .padding(.bottom, DS.Metrics.tabBarBottomInset)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Main navigation")
    }

    private func bubble(width: CGFloat, stretch: CGFloat, squash: CGFloat) -> some View {
        Capsule(style: .continuous)
            .fill(DS.Gradients.accent.opacity(0.50))
            .overlay {
                Capsule(style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.8), .white.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .frame(width: width, height: DS.Metrics.tabBarHeight - 10)
            .scaleEffect(x: stretch, y: squash, anchor: .center)
            .shadow(color: DS.Colors.lavender.opacity(0.38), radius: 12, x: 0, y: 5)
            .animation(dragging ? .interactiveSpring(response: 0.25, dampingFraction: 0.8) : .spring(response: 0.48, dampingFraction: 0.78), value: dragOffset)
            .allowsHitTesting(false)
    }

    private func tabButton(_ tab: AppTab, tabWidth: CGFloat) -> some View {
        let isSelected = selected == tab
        return Button {
            Haptics.light()
            withAnimation(.spring(response: 0.48, dampingFraction: 0.78)) {
                selected = tab
                dragOffset = 0
            }
        } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: tab.icon)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .symbolEffect(.bounce, value: isSelected)
                        .frame(width: 24, height: 24)
                    if tab == .chat, chatBadge > 0 {
                        BadgeDot(count: chatBadge)
                            .offset(x: 7, y: -3)
                    } else if tab == .profile, profileBadge {
                        BadgeDot()
                            .offset(x: 7, y: -3)
                    }
                }
                Text(tab.title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isSelected ? Color(red: 0.16, green: 0.14, blue: 0.26) : Color.primary.opacity(0.62))
            .frame(width: tabWidth, height: DS.Metrics.tabBarHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.94))
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func dragGesture(tabWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                dragging = true
                let raw = value.translation.width
                let minOffset = -CGFloat(selected.index) * tabWidth
                let maxOffset = CGFloat(tabs.count - 1 - selected.index) * tabWidth
                if raw < minOffset {
                    dragOffset = minOffset + (raw - minOffset) * 0.28
                } else if raw > maxOffset {
                    dragOffset = maxOffset + (raw - maxOffset) * 0.28
                } else {
                    dragOffset = raw
                }
                let target = Int(round(CGFloat(selected.index) + dragOffset / tabWidth))
                let clamped = min(max(target, 0), tabs.count - 1)
                if hoverIndex != clamped {
                    hoverIndex = clamped
                    Haptics.selection()
                }
            }
            .onEnded { value in
                let predicted = CGFloat(selected.index) + (value.predictedEndTranslation.width / tabWidth) * 0.6
                let targetIndex = min(max(Int(round(predicted)), 0), tabs.count - 1)
                let targetTab = tabs[targetIndex]
                dragging = false
                hoverIndex = nil
                withAnimation(.spring(response: 0.5, dampingFraction: 0.76)) {
                    dragOffset = 0
                    selected = targetTab
                }
                Haptics.medium()
            }
    }
}

// MARK: - Launch and setup states
private struct LaunchLoadingView: View {
    var body: some View {
        VStack(spacing: 18) {
            MascotView(mood: .sleepy, size: 120)
            ProgressView()
                .tint(DS.Colors.lavender)
            Text("Getting your study space ready…")
                .font(DS.font(.subheadline, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SetupErrorView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    MascotView(mood: .sleepy, size: 130)
                    Text("Connect StudyRace to Supabase")
                        .font(DS.font(.title2, weight: .bold))
                        .multilineTextAlignment(.center)
                    Text("Open StudyRace/Core/Config.swift and replace the two placeholders with your project URL and anon key. Then rebuild the app.")
                        .font(DS.font(.subheadline))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            codeRow("static let supabaseURL", value: "\"https://YOUR_PROJECT.supabase.co\"")
                            Divider().opacity(0.3)
                            codeRow("static let supabaseAnonKey", value: "\"YOUR_ANON_KEY\"")
                        }
                    }

                    GlassActionButton(title: "Open Supabase dashboard", icon: "safari.fill", style: .primary) {
                        if let url = URL(string: "https://supabase.com/dashboard") { openURL(url) }
                    }

                    Text("This screen disappears automatically once the keys are configured.")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, 28)
                .padding(.bottom, 28)
            }
        }
    }

    private func codeRow(_ name: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(DS.Colors.lavender)
            Text(value)
                .font(.system(size: 11, weight: .regular, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}

#Preview {
    RootView()
        .environment(AppState.shared)
}


private struct PasswordRecoveryView: View {
    @Environment(AppState.self) private var appState
    @State private var password = ""
    @State private var confirm = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            CalmBackground()
            VStack(spacing: 18) {
                Capsule()
                    .fill(Color.primary.opacity(0.15))
                    .frame(width: 44, height: 5)
                    .padding(.top, 10)

                Image(systemName: "lock.rotation")
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .foregroundStyle(DS.Colors.lavender)

                Text("Choose a new password")
                    .font(DS.font(.title2, weight: .bold))
                Text("Your secure reset link was verified. Pick a new password for your StudyRace account.")
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                VStack(spacing: 12) {
                    GlassTextField(
                        title: "New password",
                        icon: "lock.fill",
                        isSecure: true,
                        textContentType: .newPassword,
                        text: $password
                    )
                    GlassTextField(
                        title: "Confirm password",
                        icon: "lock.fill",
                        isSecure: true,
                        textContentType: .newPassword,
                        text: $confirm
                    )
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(DS.font(.footnote))
                        .foregroundStyle(DS.Colors.danger)
                        .multilineTextAlignment(.center)
                }

                GlassActionButton(
                    title: isSaving ? "Updating…" : "Update password",
                    icon: "checkmark.circle.fill",
                    style: .primary
                ) {
                    save()
                }
                .disabled(isSaving)

                Button("Cancel") {
                    appState.cancelPasswordRecovery()
                }
                .font(DS.font(.footnote, weight: .medium))
                .foregroundStyle(.secondary)
                .buttonStyle(PressableButtonStyle())
            }
            .padding(24)
        }
    }

    private func save() {
        let clean = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 6 else {
            errorMessage = "Password must be at least 6 characters."
            return
        }
        guard clean == confirm else {
            errorMessage = "Passwords do not match."
            return
        }
        errorMessage = nil
        isSaving = true
        Task {
            do {
                try await appState.completePasswordReset(newPassword: clean)
                isSaving = false
            } catch {
                errorMessage = AppError.from(error).localizedDescription
                isSaving = false
            }
        }
    }
}
