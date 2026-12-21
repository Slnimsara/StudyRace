import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var showBlocked = false
    @State private var showDeleteConfirm = false
    @State private var showPermissionAlert = false
    @State private var showVersion = false
    @State private var showRules = false
    @State private var showFeedback = false
    @State private var isDeleting = false

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Metrics.sectionSpacing) {
                    notificationsSection
                    preferencesSection
                    privacySection
                    accountSection
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, DS.Metrics.contentBottomInset)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showBlocked) {
            NavigationStack {
                BlockedUsersView()
                    .environment(appState)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { showBlocked = false }
                        }
                    }
            }
            .presentationBackground(.clear)
        }
        .sheet(isPresented: $showRules) {
            NavigationStack {
                CommunityRulesView(mode: .readOnly)
                    .environment(appState)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { showRules = false }
                        }
                    }
            }
        }
        .sheet(isPresented: $showFeedback) {
            FeedbackSheet()
                .environment(appState)
        }
        .sheet(isPresented: $showVersion) {
            if let version = appState.latestVersion {
                VersionUpdateSheet(version: version) { showVersion = false }
                    .presentationDetents([.medium, .large])
                    .presentationBackground(.clear)
            }
        }
        .alert("Notifications are off", isPresented: $showPermissionAlert) {
            Button("Open Settings") { openSystemSettings() }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("You can enable StudyRace notifications in iOS Settings.")
        }
        .alert("Delete your account?", isPresented: $showDeleteConfirm) {
            Button("Delete account", role: .destructive) {
                deleteAccount()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes your profile, sessions, friendships and messages. This can't be undone.")
        }
    }

    // MARK: - Notifications
    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Notifications", subtitle: "Calm reminders, only when you want them")
            GlassCard {
                VStack(spacing: 14) {
                    Toggle(isOn: notificationsBinding) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Study reminders")
                                .font(DS.font(.subheadline, weight: .semibold))
                            Text("Timer endings, daily nudge and updates")
                                .font(DS.font(.caption2))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(DS.Colors.lavender)

                    if appState.notificationsEnabled {
                        Divider().opacity(0.3)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Daily reminder")
                                    .font(DS.font(.subheadline, weight: .semibold))
                                Text("One gentle nudge each day")
                                    .font(DS.font(.caption2))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            DatePicker(
                                "Reminder time",
                                selection: reminderBinding,
                                displayedComponents: .hourAndMinute
                            )
                            .labelsHidden()
                            .tint(DS.Colors.lavender)
                        }
                    }
                }
            }
        }
    }

    private var notificationsBinding: Binding<Bool> {
        Binding(
            get: { appState.notificationsEnabled },
            set: { newValue in
                if newValue {
                    Task {
                        let granted = await appState.requestNotificationPermission()
                        if !granted { showPermissionAlert = true }
                    }
                } else {
                    appState.notificationsEnabled = false
                }
            }
        )
    }

    private var reminderBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: appState.dailyReminderHour,
                    minute: appState.dailyReminderMinute,
                    second: 0,
                    of: Date()
                ) ?? Date()
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                appState.dailyReminderHour = components.hour ?? 19
                appState.dailyReminderMinute = components.minute ?? 0
            }
        )
    }

    // MARK: - Preferences
    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Preferences")
            GlassCard {
                VStack(spacing: 14) {
                    Toggle(isOn: leaderboardBinding) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Show on leaderboard")
                                .font(DS.font(.subheadline, weight: .semibold))
                            Text("Appear on the global race board")
                                .font(DS.font(.caption2))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(DS.Colors.lavender)

                    Divider().opacity(0.3)

                    VStack(alignment: .leading, spacing: 9) {
                        Text("Appearance")
                            .font(DS.font(.subheadline, weight: .semibold))
                        HStack(spacing: 6) {
                            themeButton("System", value: "system", icon: "circle.lefthalf.filled")
                            themeButton("Light", value: "light", icon: "sun.max.fill")
                            themeButton("Dark", value: "dark", icon: "moon.stars.fill")
                        }
                    }

                    Divider().opacity(0.3)

                    VStack(alignment: .leading, spacing: 9) {
                        Text("Performance mode")
                            .font(DS.font(.subheadline, weight: .semibold))
                        Text("Battery saver turns off background motion, shine and confetti.")
                            .font(DS.font(.caption2))
                            .foregroundStyle(.secondary)
                        VStack(spacing: 6) {
                            performanceButton(.auto)
                            performanceButton(.high)
                            performanceButton(.batterySaver)
                        }
                    }

                    Divider().opacity(0.3)

                    Button {
                        showBlocked = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "hand.raised.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text("Blocked users")
                                .font(DS.font(.subheadline, weight: .medium))
                            Spacer()
                            Text("\(appState.blocks.count)")
                                .font(DS.font(.caption))
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.secondary.opacity(0.6))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider().opacity(0.3)

                    Button {
                        if appState.isUpdateAvailable { showVersion = true }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text("App version")
                                .font(DS.font(.subheadline, weight: .medium))
                            Spacer()
                            if appState.isUpdateAvailable {
                                BadgeDot()
                            }
                            Text("\(Config.appVersion) (\(Config.appBuild))")
                                .font(DS.font(.caption))
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!appState.isUpdateAvailable)
                }
            }
        }
    }

    private var leaderboardBinding: Binding<Bool> {
        Binding(
            get: { appState.profile?.showOnLeaderboard ?? true },
            set: { newValue in
                Task { await appState.setShowOnLeaderboard(newValue) }
            }
        )
    }

    private func performanceButton(_ mode: PerformanceMode) -> some View {
        let selected = appState.performanceMode == mode
        return Button {
            Haptics.selection()
            appState.performanceMode = mode
        } label: {
            HStack(spacing: 10) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(selected ? DS.Colors.lavender : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.title)
                        .font(DS.font(.caption, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(mode.subtitle)
                        .font(DS.font(.caption2))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(DS.Colors.lavender.opacity(0.12))
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
    }

    private func themeButton(_ title: String, value: String, icon: String) -> some View {
        Button {
            Haptics.selection()
            appState.setTheme(value)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(appState.themeRaw == value ? Color(red: 0.17, green: 0.15, blue: 0.28) : Color.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background {
                if appState.themeRaw == value {
                    Capsule().fill(DS.Gradients.accent)
                        .overlay(Capsule().stroke(.white.opacity(0.5), lineWidth: 1))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PressableButtonStyle())
    }

    // MARK: - Privacy
    private var privacySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Privacy & support")
            VStack(spacing: 2) {
                Button {
                    showRules = true
                } label: {
                    settingsRow(icon: "heart.text.square.fill", title: "Community rules")
                }
                .buttonStyle(PressableButtonStyle())

                Button {
                    showFeedback = true
                } label: {
                    settingsRow(icon: "envelope.fill", title: "Send feedback")
                }
                .buttonStyle(PressableButtonStyle())

                NavigationLink {
                    LegalView(kind: .privacy)
                } label: {
                    settingsRow(icon: "lock.shield.fill", title: "Privacy Policy")
                }
                .buttonStyle(PressableButtonStyle())

                NavigationLink {
                    LegalView(kind: .terms)
                } label: {
                    settingsRow(icon: "doc.text.fill", title: "Terms of Service")
                }
                .buttonStyle(PressableButtonStyle())

                NavigationLink {
                    AboutView()
                } label: {
                    settingsRow(icon: "info.circle.fill", title: "About StudyRace")
                }
                .buttonStyle(PressableButtonStyle())
            }
        }
    }

    private func settingsRow(icon: String, title: String) -> some View {
        GlassCard(cornerRadius: 20, padding: 14, interactive: true) {
            HStack(spacing: 11) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DS.Colors.lavender)
                    .frame(width: 28)
                Text(title)
                    .font(DS.font(.subheadline, weight: .medium))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary.opacity(0.6))
            }
        }
    }

    // MARK: - Account
    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Account", subtitle: "@\(appState.currentUser.username)")
            VStack(spacing: 10) {
                GlassActionButton(title: "Log out", icon: "rectangle.portrait.and.arrow.right", style: .secondary) {
                    Task {
                        await appState.signOut()
                        dismiss()
                    }
                }

                GlassActionButton(
                    title: isDeleting ? "Deleting…" : "Delete account",
                    icon: "trash.fill",
                    style: .destructive
                ) {
                    showDeleteConfirm = true
                }
                .disabled(isDeleting)
            }
        }
    }

    // MARK: - Actions
    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func deleteAccount() {
        isDeleting = true
        Task {
            do {
                try await appState.deleteAccount()
                isDeleting = false
                dismiss()
            } catch {
                isDeleting = false
                appState.showToast(.error(AppError.from(error).localizedDescription))
            }
        }
    }
}

// MARK: - Blocked users
struct BlockedUsersView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    if appState.blocks.isEmpty {
                        EmptyStateView(
                            title: "No blocked users",
                            message: "Blocked people can't appear in your chat rooms. You can block someone from their profile.",
                            icon: "hand.raised.fill"
                        )
                    } else {
                        ForEach(appState.blocks) { blocked in
                            GlassCard(cornerRadius: 22, padding: 14) {
                                HStack(spacing: 12) {
                                    AvatarView(emoji: blocked.profile.avatarEmoji, colorHex: blocked.profile.avatarColor, url: blocked.profile.avatarURL, size: 42)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(blocked.profile.displayName)
                                            .font(DS.font(.subheadline, weight: .semibold))
                                        Text("@\(blocked.profile.username)")
                                            .font(DS.font(.caption2))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button("Unblock") {
                                        Task { await appState.unblockUser(blocked.profile.id) }
                                    }
                                    .font(DS.font(.caption, weight: .semibold))
                                    .buttonStyle(PressableButtonStyle())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .liquidGlass(in: Capsule(), interactive: true)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("Blocked users")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Legal
enum LegalKind {
    case privacy
    case terms

    var title: String {
        switch self {
        case .privacy: return "Privacy Policy"
        case .terms: return "Terms of Service"
        }
    }
}

struct LegalView: View {
    let kind: LegalKind

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(kind.title)
                        .font(DS.font(.largeTitle, weight: .bold))
                    Text("Last updated: December 2026")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)

                    ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                        GlassCard(cornerRadius: 24) {
                            VStack(alignment: .leading, spacing: 7) {
                                Text(section.title)
                                    .font(DS.font(.headline, weight: .semibold))
                                Text(section.body)
                                    .font(DS.font(.subheadline))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    Text("StudyRace is built by AuraFrameStudio. Questions? Contact support through the project repository.")
                        .font(DS.font(.caption2))
                        .foregroundStyle(.secondary)
                        .padding(.top, 6)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, DS.Metrics.contentBottomInset)
            }
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var sections: [(title: String, body: String)] {
        switch kind {
        case .privacy:
            return [
                ("What we collect", "Your email, username, display name, avatar choice, weekly goal, timezone and study sessions. Chat messages are stored so rooms stay in sync. We do not collect advertising identifiers."),
                ("How it is used", "Your data powers your study totals, medals, leaderboards and chat rooms. Totals are calculated on our server. Your email is used only for authentication and password recovery."),
                ("Who can see it", "Accepted friends see your study totals and live status. If you enable Show on leaderboard, other signed-in studiers see your username, avatar and totals. Your email is never shown."),
                ("Storage and security", "Data is stored in Supabase with row-level security. Sessions and messages are protected so only permitted users can read them."),
                ("Your choices", "You can hide from the global leaderboard, block other users, delete messages you wrote, or delete your account and all associated data at any time."),
                ("Children", "StudyRace is intended for students aged 13 and older. Contact us if a younger child has created an account.")
            ]
        case .terms:
            return [
                ("Use of StudyRace", "StudyRace helps you track focus time and study alongside others. Use it lawfully and respectfully. You are responsible for the activity on your account."),
                ("Accounts", "Choose a unique username and keep your password private. One account per person. We may suspend accounts that abuse the service."),
                ("Chat conduct", "Be kind. Harassment, hate speech, spam, advertising, illegal content and sharing private information are not allowed. Messages can be reported to admins, who may remove them."),
                ("Medals and leaderboards", "Medals reflect focus time recorded in the app. Study totals are calculated server-side. Attempting to falsify sessions or manipulate leaderboards may result in removal."),
                ("Availability", "We work hard to keep StudyRace running but cannot guarantee uninterrupted service. Offline sessions are stored locally and synced when the connection returns."),
                ("Changes", "We may update these terms as the app grows. Continued use after an update means you accept the revised terms.")
            ]
        }
    }
}

struct AboutView: View {
    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    MascotView(mood: .celebrating, size: 140)
                    VStack(spacing: 6) {
                        Text("StudyRace")
                            .font(DS.font(.largeTitle, weight: .bold))
                        Text("Version \(Config.appVersion) (\(Config.appBuild))")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                        Text("Still developing — AuraFrameStudio Creation")
                            .font(DS.font(.caption, weight: .medium))
                            .foregroundStyle(.secondary)
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 9) {
                            Label("Focus timers with stopwatch, focus and Pomodoro modes", systemImage: "timer")
                            Label("Server-side leaderboards with friends and global scopes", systemImage: "flag.checkered")
                            Label("Study rooms with realtime chat", systemImage: "bubble.left.and.bubble.right.fill")
                            Label("Offline-first session saving", systemImage: "icloud.fill")
                            Label("Medals from Bronze to Legend", systemImage: "medal.fill")
                        }
                        .font(DS.font(.footnote))
                    }

                    Text("Made with care for calm, consistent studying.")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, 20)
                .padding(.bottom, DS.Metrics.contentBottomInset)
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        SettingsView()
            .environment(AppState.shared)
    }
}
