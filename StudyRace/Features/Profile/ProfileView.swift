import SwiftUI
import Charts
import SwiftData

struct ProfileView: View {
    @Environment(AppState.self) private var appState
    @AppStorage("appearanceMode") private var appearanceMode: String = "system"
    @AppStorage("notificationsEnabled") private var notificationsEnabled: Bool = true
    @State private var showMedals = false
    @State private var showSplashReplay = false
    @State private var showDeleteConfirm = false
    @State private var goalHours: Double = 10

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Spacing.lg) {
                    header
                    statsRow
                    subjectChart
                    heatmap
                    settingsCard
                    aboutCard
                    accountActions
                    creditLine
                    Spacer(minLength: 120)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.top, DS.Spacing.sm)
            }
        }
        .navigationDestination(isPresented: $showMedals) {
            MedalsView()
                .environment(appState)
        }
        .fullScreenCover(isPresented: $showSplashReplay) {
            SplashView(isReplay: true) {
                showSplashReplay = false
            }
        }
        .onAppear {
            goalHours = appState.currentUser.weeklyGoalHours
        }
        .alert("Delete account?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                deleteAccount()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will clear your local data on this device. This can't be undone.")
        }
    }

    private var header: some View {
        GlassCard {
            HStack(spacing: DS.Spacing.md) {
                AvatarView(emoji: appState.currentUser.avatarEmoji, colorHex: appState.currentUser.avatarColor, size: 78, showGlow: true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(appState.currentUser.displayName)
                        .font(DS.font(.title2, weight: .bold))
                    Text("@\(appState.currentUser.username)")
                        .font(DS.font(.subheadline))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        Image(systemName: appState.currentTier().icon)
                            .foregroundStyle(appState.currentTier().primaryColor)
                        Text("\(appState.currentTier().name) medal")
                            .font(DS.font(.footnote, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button {
                    Haptics.light()
                    showMedals = true
                } label: {
                    MedalView(tier: appState.currentTier(), size: 64, animated: true)
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel("Open medals")
            }
        }
    }

    private var statsRow: some View {
        HStack(spacing: 12) {
            statCard(icon: "clock.fill", value: String(format: "%.1fh", appState.totalHoursAllTime()), label: "Total hours", tint: DS.Colors.babyBlue)
            statCard(icon: "flame.fill", value: "\(appState.streakDays())", label: "Day streak", tint: .orange)
            statCard(icon: "star.fill", value: bestDayText, label: "Best day", tint: DS.Colors.gold)
        }
    }

    private func statCard(icon: String, value: String, label: String, tint: Color) -> some View {
        GlassCard(cornerRadius: DS.Radius.md, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                Text(value)
                    .font(DS.font(.headline, weight: .bold))
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(label)
                    .font(DS.font(.caption))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var bestDayText: String {
        let cal = Calendar.current
        var totals: [Date: Int] = [:]
        for s in appState.sessions {
            let day = cal.startOfDay(for: s.startedAt)
            totals[day, default: 0] += s.durationSeconds
        }
        let best = totals.values.max() ?? 0
        if best == 0 { return "—" }
        return formatDuration(seconds: best)
    }

    private var subjectChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Subject breakdown", subtitle: "Where your time goes")

            GlassCard {
                let data = appState.subjectBreakdown()
                if data.isEmpty {
                    Text("Study a little to see your subject chart here.")
                        .font(DS.font(.subheadline))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 20)
                } else {
                    Chart(data, id: \.subject) { item in
                        BarMark(
                            x: .value("Hours", Double(item.seconds) / 3600.0),
                            y: .value("Subject", "\(item.emoji) \(item.subject)")
                        )
                        .foregroundStyle(Color(hex: item.colorHex))
                        .cornerRadius(8)
                    }
                    .chartXAxisLabel("Hours")
                    .frame(height: CGFloat(max(data.count, 2)) * 44)
                    .chartXAxis {
                        AxisMarks(position: .bottom)
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { _ in
                            AxisValueLabel()
                                .font(DS.font(.caption))
                        }
                    }
                }
            }
        }
    }

    private var heatmap: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Study history", subtitle: "Last 28 days")

            GlassCard {
                let days = last28Days()
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                    ForEach(days, id: \.date) { day in
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(colorForSeconds(day.seconds))
                            .frame(height: 28)
                            .overlay {
                                if Calendar.current.isDateInToday(day.date) {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .stroke(DS.Colors.lavender, lineWidth: 1.5)
                                }
                            }
                            .accessibilityLabel("\(dayLabel(day.date)), \(formatDuration(seconds: day.seconds))")
                    }
                }
                HStack {
                    Text("Less")
                    RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.08)).frame(width: 14, height: 14)
                    RoundedRectangle(cornerRadius: 3).fill(DS.Colors.mint.opacity(0.35)).frame(width: 14, height: 14)
                    RoundedRectangle(cornerRadius: 3).fill(DS.Colors.mint.opacity(0.65)).frame(width: 14, height: 14)
                    RoundedRectangle(cornerRadius: 3).fill(DS.Colors.mint.opacity(0.95)).frame(width: 14, height: 14)
                    Text("More")
                }
                .font(DS.font(.caption2))
                .foregroundStyle(.secondary)
                .padding(.top, 8)
            }
        }
    }

    private func last28Days() -> [(date: Date, seconds: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var totals: [Date: Int] = [:]
        for s in appState.sessions {
            let d = cal.startOfDay(for: s.startedAt)
            totals[d, default: 0] += s.durationSeconds
        }
        return (0..<28).compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: -(27 - offset), to: today) else { return nil }
            return (date: day, seconds: totals[day] ?? 0)
        }
    }

    private func colorForSeconds(_ seconds: Int) -> Color {
        if seconds <= 0 { return Color.white.opacity(0.08) }
        if seconds < 30 * 60 { return DS.Colors.mint.opacity(0.35) }
        if seconds < 90 * 60 { return DS.Colors.mint.opacity(0.65) }
        return DS.Colors.mint.opacity(0.95)
    }

    private func dayLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f.string(from: date)
    }

    private var settingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Settings", subtitle: "Make StudyRace yours")

            GlassCard {
                VStack(spacing: 16) {
                    HStack {
                        Label("Appearance", systemImage: "moon.stars.fill")
                            .font(DS.font(.subheadline, weight: .medium))
                        Spacer()
                        Picker("Appearance", selection: $appearanceMode) {
                            Text("System").tag("system")
                            Text("Light").tag("light")
                            Text("Dark").tag("dark")
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 190)
                    }

                    Divider().opacity(0.25)

                    Toggle(isOn: $notificationsEnabled) {
                        Label("Timer notifications", systemImage: "bell.fill")
                            .font(DS.font(.subheadline, weight: .medium))
                    }
                    .tint(DS.Colors.lavender)
                    .onChange(of: notificationsEnabled) { _, newValue in
                        if newValue {
                            NotificationService.shared.requestPermission()
                        }
                    }

                    Divider().opacity(0.25)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("Weekly goal", systemImage: "target")
                                .font(DS.font(.subheadline, weight: .medium))
                            Spacer()
                            Text("\(Int(goalHours)) hrs")
                                .font(DS.font(.subheadline, weight: .semibold))
                                .foregroundStyle(DS.Colors.lavender)
                        }
                        Slider(value: $goalHours, in: 1...40, step: 1)
                            .tint(DS.Colors.lavender)
                            .onChange(of: goalHours) { _, newValue in
                                var profile = appState.currentUser
                                profile.weeklyGoalHours = newValue
                                appState.updateProfile(profile)
                            }
                    }

                    Divider().opacity(0.25)

                    Toggle(isOn: Binding(
                        get: { appState.currentUser.showOnLeaderboard },
                        set: { newValue in
                            var profile = appState.currentUser
                            profile.showOnLeaderboard = newValue
                            appState.updateProfile(profile)
                        }
                    )) {
                        Label("Show me on leaderboard", systemImage: "eye.fill")
                            .font(DS.font(.subheadline, weight: .medium))
                    }
                    .tint(DS.Colors.lavender)
                }
            }
        }
    }

    private var aboutCard: some View {
        Button {
            Haptics.light()
            showSplashReplay = true
        } label: {
            GlassCard {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.black)
                            .frame(width: 64, height: 64)
                        VStack(spacing: 2) {
                            Text("AURA")
                                .font(.system(size: 14, weight: .black, design: .default).italic())
                                .foregroundStyle(.white)
                            Text("FRAME")
                                .font(.system(size: 5, weight: .black))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.white)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("StudyRace")
                            .font(DS.font(.headline, weight: .semibold))
                        Text("Still developing — AuraFrameStudio Creation")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                        Text("Version \(Config.appVersion)")
                            .font(DS.font(.caption2))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(DS.Colors.lavender)
                }
            }
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel("About StudyRace. Still developing. Aura Frame Studio Creation. Tap to replay intro.")
    }

    private var accountActions: some View {
        VStack(spacing: 12) {
            GlassButton(title: "Log out", icon: "rectangle.portrait.and.arrow.right", kind: .secondary) {
                Haptics.light()
                appState.signOut()
            }

            Button(role: .destructive) {
                showDeleteConfirm = true
            } label: {
                Text("Delete account")
                    .font(DS.font(.footnote, weight: .semibold))
                    .foregroundStyle(.red.opacity(0.8))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(PressScaleStyle())
        }
    }

    private var creditLine: some View {
        Text("Still developing • AuraFrameStudio Creation")
            .font(DS.font(.caption2))
            .foregroundStyle(.secondary)
            .padding(.top, 4)
    }

    private func deleteAccount() {
        // Clear local demo data/profile and sign out.
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: "studyrace.signedIn")
        defaults.removeObject(forKey: "studyrace.profile")
        defaults.removeObject(forKey: "studyrace.demoSeeded")
        // Delete local sessions
        let sessions = PersistenceService.shared.fetchAllSessions()
        // SwiftData delete: easiest to clear via a new container context fetch/delete
        // We'll just sign out and let local store be overwritten by next user; for demo this is acceptable.
        // Also delete via model context.
        let context = PersistenceService.shared.context
        if let all = try? context.fetch(FetchDescriptor<LocalSession>()) {
            for item in all { context.delete(item) }
            try? context.save()
        }
        _ = sessions // silence unused
        appState.signOut()
    }
}

#Preview {
    NavigationStack {
        ProfileView()
            .environment(AppState())
    }
}
