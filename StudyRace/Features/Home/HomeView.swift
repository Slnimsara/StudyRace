import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var appState

    @State private var showTimer = false
    @State private var showAnnouncements = false
    @State private var showMedals = false
    @State private var showNotificationsPrompt = false
    @State private var showHistory = false
    @State private var appeared = false
    @Namespace private var homeNamespace

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Metrics.sectionSpacing) {
                    parallaxHeader
                    if appState.isUpdateAvailable {
                        updateCard
                    }
                    startCard
                    statsRow
                    todayMedalsCard
                    weeklyGoalCard
                    racePreviewCard
                    historyCard
                    recentSessionsCard
                    if !appState.hasAskedForNotifications() {
                        notificationsCard
                    }
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, DS.Metrics.contentBottomInset)
            }
            .coordinateSpace(name: "homeScroll")
            .refreshable { await appState.refreshAll() }
        }
        .fullScreenCover(isPresented: $showTimer) {
            TimerView()
                .environment(appState)
        }
        .sheet(isPresented: $showAnnouncements) {
            AnnouncementsView()
                .environment(appState)
        }
        .sheet(isPresented: $showHistory) {
            HistorySheet()
                .environment(appState)
        }
        .sheet(isPresented: $showMedals) {
            NavigationStack {
                MedalsView()
                    .environment(appState)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { showMedals = false }
                                .font(DS.font(.subheadline, weight: .semibold))
                        }
                    }
            }
        }
        .sheet(isPresented: $showNotificationsPrompt) {
            NotificationPermissionView(isOnboarding: false)
                .environment(appState)
                .presentationDetents([.medium, .large])
                .presentationBackground(.clear)
        }
        .onAppear {
            withAnimation(.spring(response: 0.65, dampingFraction: 0.86)) { appeared = true }
            Task { await appState.refreshAll() }
        }
        .task {
            // A gentle nudge to enable reminders, shown once per install after sign-in.
            try? await Task.sleep(for: .milliseconds(900))
            if !appState.hasAskedForNotifications(), !showTimer {
                showNotificationsPrompt = true
            }
        }
    }

    // MARK: - Header
    private var parallaxHeader: some View {
        GeometryReader { proxy in
            let minY = proxy.frame(in: .named("homeScroll")).minY
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(greeting)
                        .font(DS.font(.subheadline))
                        .foregroundStyle(.secondary)
                    Text(appState.profile?.displayName.isEmpty == false ? "Hi, \(appState.profile?.displayName ?? "") 👋" : "Ready to focus?")
                        .font(DS.font(.title, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Button {
                    Haptics.selection()
                    appState.markAnnouncementsSeen()
                    showAnnouncements = true
                } label: {
                    Image(systemName: "bell.fill")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                        .frame(width: 46, height: 46)
                        .overlay(alignment: .topTrailing) {
                            if appState.announcementUnreadCount > 0 {
                                BadgeDot()
                                    .offset(x: 2, y: -1)
                            }
                        }
                        .contentShape(Circle())
                }
                .buttonStyle(PressableButtonStyle())
                .liquidGlass(in: Circle(), interactive: true)
                .accessibilityLabel("Announcements, \(appState.announcementUnreadCount) unread")

                AvatarView(
                    emoji: appState.currentUser.avatarEmoji,
                    colorHex: appState.currentUser.avatarColor,
                    url: appState.currentUser.avatarURL,
                    size: 46
                )
                .onTapGesture {
                    Haptics.selection()
                    appState.selectedTab = .profile
                }
            }
            .padding(.top, max(minY > 0 ? 0 : -minY * 0.22, 0))
            .offset(y: minY > 0 ? -minY * 0.34 : 0)
            .scaleEffect(minY > 0 ? min(1 + minY / 1600, 1.05) : 1, anchor: .top)
            .opacity(appeared ? 1 : 0)
        }
        .frame(height: 56)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<18: return "Good afternoon"
        default: return "Good evening"
        }
    }

    // MARK: - Update card
    private var updateCard: some View {
        GlassCard(cornerRadius: DS.Radius.card, padding: 16, interactive: true) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .foregroundStyle(DS.Colors.lavender)
                VStack(alignment: .leading, spacing: 3) {
                    Text("StudyRace \(appState.latestVersion?.latestVersion ?? "") is here")
                        .font(DS.font(.subheadline, weight: .semibold))
                    Text("A fresh update is ready to install.")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("New")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .foregroundStyle(.white)
                    .background(Capsule().fill(DS.Colors.danger))
            }
        }
        .scrollTransition(.interactive, axis: .vertical) { content, phase in
            content.opacity(phase.isIdentity ? 1 : 0.65).scaleEffect(phase.isIdentity ? 1 : 0.97)
        }
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    // MARK: - Start
    private var startCard: some View {
        GlassCard(cornerRadius: DS.Radius.largeCard, padding: 20) {
            VStack(spacing: 14) {
                MascotView(mood: appState.totalSecondsToday > 0 ? .studying : .idle, size: 116)
                    .frame(height: 132)

                VStack(spacing: 5) {
                    Text(startHeadline)
                        .font(DS.font(.title3, weight: .bold))
                        .multilineTextAlignment(.center)
                    Text("Small focused steps grow into something beautiful.")
                        .font(DS.font(.subheadline))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                Button {
                    Haptics.medium()
                    showTimer = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                        Text("Start Studying")
                            .font(DS.font(.headline, weight: .bold))
                    }
                    .foregroundStyle(Color(red: 0.17, green: 0.15, blue: 0.28))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .background {
                        Capsule(style: .continuous)
                            .fill(DS.Gradients.accent)
                            .overlay(Capsule().stroke(.white.opacity(0.55), lineWidth: 1))
                            .shadow(color: DS.Colors.lavender.opacity(0.40), radius: 18, x: 0, y: 10)
                    }
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("Start studying")
            }
            .frame(maxWidth: .infinity)
        }
        .scrollTransition(.interactive, axis: .vertical) { content, phase in
            content.opacity(phase.isIdentity ? 1 : 0.7).scaleEffect(phase.isIdentity ? 1 : 0.97)
        }
    }

    private var startHeadline: String {
        if appState.totalSecondsToday == 0 { return "Ready for a calm focus?" }
        if appState.todayHours < 1 { return "You're warming up ✨" }
        return "You're on a roll"
    }

    // MARK: - Stats
    private var statsRow: some View {
        HStack(spacing: 10) {
            StatPill(icon: "clock.fill", value: formatDuration(seconds: appState.totalSecondsToday), label: "Today", tint: DS.Colors.babyBlue)
            StatPill(icon: "calendar", value: formatDuration(seconds: appState.totalSecondsThisWeek), label: "This week", tint: DS.Colors.mint)
            StatPill(icon: "flame.fill", value: "\(appState.streakDays)d", label: "Streak", tint: DS.Colors.peach)
        }
        .frame(maxWidth: .infinity)
        .scrollTransition(.interactive, axis: .vertical) { content, phase in
            content.opacity(phase.isIdentity ? 1 : 0.7).offset(y: phase.isIdentity ? 0 : 8)
        }
    }

    // MARK: - Today's medals
    private var todayMedalsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Today's medals")
                            .font(DS.font(.headline, weight: .semibold))
                        Text(appState.todayHours == 0 ? "Dashed hours are waiting for you" : "\(appState.todayHours) hour\(appState.todayHours == 1 ? "" : "s") earned today")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        Haptics.selection()
                        showMedals = true
                    } label: {
                        Text("Shelf")
                            .font(DS.font(.caption, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .liquidGlass(in: Capsule(), interactive: true)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) {
                        ForEach(1...displayedHourCount, id: \.self) { hour in
                            VStack(spacing: 6) {
                                HourMedalView(
                                    hour: hour,
                                    tier: appState.currentTier,
                                    earned: hour <= appState.todayHours,
                                    size: 58
                                )
                                Text(hour <= appState.todayHours ? "Earned" : "—")
                                    .font(DS.font(.caption2, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(width: 64)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollClipDisabled()
            }
        }
        .scrollTransition(.interactive, axis: .vertical) { content, phase in
            content.opacity(phase.isIdentity ? 1 : 0.72).scaleEffect(phase.isIdentity ? 1 : 0.98)
        }
    }

    private var displayedHourCount: Int {
        let earned = appState.todayHours
        if earned == 0 { return 4 }
        return min(max(earned + 2, 4), 12)
    }

    // MARK: - Weekly goal
    private var weeklyGoalCard: some View {
        GlassCard {
            HStack(spacing: DS.Metrics.itemSpacing) {
                ZStack {
                    ProgressRing(progress: appState.weeklyGoalProgress, lineWidth: 10, size: 92)
                    VStack(spacing: 0) {
                        Text("\(Int(appState.weeklyGoalProgress * 100))%")
                            .font(DS.font(.headline, weight: .bold))
                            .contentTransition(.numericText())
                        Text("goal")
                            .font(DS.font(.caption2))
                            .foregroundStyle(.secondary)
                    }
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text("Weekly goal")
                        .font(DS.font(.headline, weight: .semibold))
                    Text(String(format: "%.1f of %.0f hours", Double(appState.totalSecondsThisWeek) / 3600, appState.profile?.weeklyGoalHours ?? 10))
                        .font(DS.font(.subheadline))
                        .foregroundStyle(.secondary)
                    Text(appState.weeklyGoalProgress >= 1 ? "Goal reached. Celebrate yourself!" : "Keep the calm momentum going.")
                        .font(DS.font(.caption))
                        .foregroundStyle(DS.Colors.lavender)
                }
                Spacer(minLength: 0)
            }
        }
        .scrollTransition(.interactive, axis: .vertical) { content, phase in
            content.opacity(phase.isIdentity ? 1 : 0.72).offset(y: phase.isIdentity ? 0 : 10)
        }
    }

    // MARK: - Race preview
    private var racePreviewCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Race leaders")
                        .font(DS.font(.headline, weight: .semibold))
                    Spacer()
                    Button {
                        Haptics.selection()
                        appState.selectedTab = .race
                    } label: {
                        Text("See all")
                            .font(DS.font(.caption, weight: .semibold))
                    }
                    .buttonStyle(PressableButtonStyle())
                }

                if appState.leaderboard.isEmpty {
                    HStack(spacing: 12) {
                        Image(systemName: "flag.checkered")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(DS.Colors.lavender)
                        Text("No race entries yet this week. Start a session to join the board.")
                            .font(DS.font(.footnote))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                } else {
                    ForEach(appState.leaderboard.prefix(3)) { entry in
                        HStack(spacing: 11) {
                            Text("\(entry.rank)")
                                .font(DS.font(.headline, weight: .bold))
                                .foregroundStyle(entry.rank <= 3 ? DS.Colors.gold : .secondary)
                                .frame(width: 22)
                            AvatarView(emoji: entry.avatarEmoji, colorHex: entry.avatarColor, url: entry.avatarURL, size: 34)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.displayName)
                                    .font(DS.font(.subheadline, weight: .semibold))
                                    .lineLimit(1)
                                if entry.isStudying {
                                    Text("Studying now")
                                        .font(DS.font(.caption2))
                                        .foregroundStyle(DS.Colors.success)
                                } else {
                                    Text("@\(entry.username)")
                                        .font(DS.font(.caption2))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            Text(entry.totalHoursMinutes)
                                .font(DS.font(.caption, weight: .semibold))
                                .contentTransition(.numericText())
                        }
                    }
                }
            }
        }
        .animation(.spring(response: 0.48, dampingFraction: 0.84), value: appState.leaderboard)
        .scrollTransition(.interactive, axis: .vertical) { content, phase in
            content.opacity(phase.isIdentity ? 1 : 0.72).offset(y: phase.isIdentity ? 0 : 10)
        }
    }

    // MARK: - History
    private var historyCard: some View {
        GlassCard(cornerRadius: DS.Radius.card, padding: 16, interactive: true) {
            Button {
                Haptics.selection()
                showHistory = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(DS.Colors.lavender)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(DS.Colors.lavender.opacity(0.14)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("History")
                            .font(DS.font(.headline, weight: .semibold))
                        Text("Totals, charts and past sessions")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Recent sessions
    private var recentSessionsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Recent sessions")
                        .font(DS.font(.headline, weight: .semibold))
                    Spacer()
                    Text(formatDuration(seconds: appState.totalSecondsAllTime))
                        .font(DS.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                if appState.pendingSyncCount > 0 {
                    HStack(spacing: 7) {
                        Image(systemName: "icloud.slash")
                            .font(.system(size: 12, weight: .semibold))
                        Text("\(appState.pendingSyncCount) session\(appState.pendingSyncCount == 1 ? "" : "s") waiting to sync")
                            .font(DS.font(.caption2, weight: .semibold))
                    }
                    .foregroundStyle(DS.Colors.warning)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(DS.Colors.warning.opacity(0.12)))
                    .accessibilityLabel("\(appState.pendingSyncCount) sessions waiting to sync")
                }

                if appState.sessions.isEmpty {
                    Text("Your first saved session will appear here.")
                        .font(DS.font(.footnote))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                } else {
                    ForEach(appState.sessions.prefix(3)) { session in
                        HStack(spacing: 11) {
                            Text(session.subjectEmoji)
                                .font(.system(size: 20))
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(Color.primary.opacity(0.06)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(session.subjectName)
                                    .font(DS.font(.subheadline, weight: .semibold))
                                    .lineLimit(1)
                                Text(TimeText.relative(session.startedAt))
                                    .font(DS.font(.caption2))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(formatDuration(seconds: session.durationSeconds))
                                .font(DS.font(.caption, weight: .semibold))
                        }
                    }
                }
            }
        }
        .scrollTransition(.interactive, axis: .vertical) { content, phase in
            content.opacity(phase.isIdentity ? 1 : 0.72)
        }
    }

    // MARK: - Notifications prompt card
    private var notificationsCard: some View {
        GlassCard(cornerRadius: DS.Radius.card, padding: 16, interactive: true) {
            HStack(spacing: 12) {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(DS.Colors.lavender)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Gentle reminders")
                        .font(DS.font(.subheadline, weight: .semibold))
                    Text("Let StudyRace remind you when focus ends and when to study.")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button("Enable") {
                    showNotificationsPrompt = true
                }
                .font(DS.font(.caption, weight: .bold))
                .buttonStyle(PressableButtonStyle())
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .liquidGlass(in: Capsule(), interactive: true)
            }
        }
    }
}

#Preview {
    HomeView()
        .environment(AppState.shared)
}
