import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var appState
    @State private var showTimer = false
    @State private var appear = false

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Spacing.lg) {
                    header
                    mascotAndStart
                    todayStats
                    todayMedals
                    weeklyGoalCard
                    leaderboardPreview
                    Spacer(minLength: 120)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.top, DS.Spacing.sm)
            }
        }
        .fullScreenCover(isPresented: $showTimer) {
            TimerView(userId: appState.currentUser.id, subjects: appState.subjects)
                .environment(appState)
        }
        .onAppear {
            appState.refresh()
            withAnimation(.spring(response: 0.7, dampingFraction: 0.8)) { appear = true }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(greeting)
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)
                Text(appState.currentUser.displayName.isEmpty ? "Ready to study?" : "Hi, \(appState.currentUser.displayName) 👋")
                    .font(DS.font(.title, weight: .bold))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                streakBadge
                StatPill(icon: "clock.fill", value: formatDuration(seconds: appState.totalSecondsToday()), label: "Today", tint: DS.Colors.babyBlue)
            }
        }
        .opacity(appear ? 1 : 0)
        .offset(y: appear ? 0 : 10)
    }

    private var streakBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill")
                .foregroundStyle(.orange)
                .symbolEffect(.bounce, value: appState.streakDays())
            Text("\(appState.streakDays()) day streak")
                .font(DS.font(.footnote, weight: .semibold))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule().fill(.ultraThinMaterial))
        .overlay(Capsule().stroke(.white.opacity(0.35), lineWidth: 1))
        .accessibilityLabel("\(appState.streakDays()) day streak")
    }

    private var mascotAndStart: some View {
        GlassCard(cornerRadius: DS.Radius.xl, padding: DS.Spacing.lg) {
            VStack(spacing: DS.Spacing.md) {
                MascotView(mood: mascotMood, size: 140)
                    .padding(.top, 6)

                Text(motivationalLine)
                    .font(DS.font(.title3, weight: .semibold))
                    .multilineTextAlignment(.center)

                Text("A little focus time goes a long way.")
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button {
                    Haptics.medium()
                    showTimer = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                        Text("Start Studying")
                            .font(DS.font(.headline, weight: .bold))
                    }
                    .foregroundStyle(Color(red: 0.18, green: 0.16, blue: 0.30))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background {
                        Capsule(style: .continuous)
                            .fill(DS.Gradients.accent)
                            .overlay(Capsule().stroke(.white.opacity(0.6), lineWidth: 1))
                            .shadow(color: DS.Colors.lavender.opacity(0.45), radius: 18, x: 0, y: 10)
                    }
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel("Start studying")
                .accessibilityHint("Opens the study timer")
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var mascotMood: MascotMood {
        if appState.totalSecondsToday() > 0 { return .studying }
        return .idle
    }

    private var motivationalLine: String {
        let today = appState.totalSecondsToday()
        if today == 0 { return "Ready for a calm focus session?" }
        if today < 3600 { return "You're on a roll!" }
        if today < 7200 { return "Amazing focus today." }
        return "You're glowing today!"
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Night owl mode"
        }
    }

    private var todayStats: some View {
        HStack(spacing: 12) {
            GlassCard(cornerRadius: DS.Radius.md, padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "calendar")
                        .foregroundStyle(DS.Colors.babyBlue)
                    Text(formatDuration(seconds: appState.totalSecondsToday()))
                        .font(DS.font(.title3, weight: .bold))
                        .contentTransition(.numericText())
                    Text("Today's time")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                }
            }
            GlassCard(cornerRadius: DS.Radius.md, padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(.orange)
                    Text("\(appState.streakDays()) days")
                        .font(DS.font(.title3, weight: .bold))
                        .contentTransition(.numericText())
                    Text("Study streak")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var todayMedals: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Today's medals", subtitle: "One medal for every hour you study today")

            GlassCard {
                let count = appState.todayHourCount()
                if count == 0 {
                    HStack(spacing: 14) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 24))
                            .foregroundStyle(DS.Colors.lavender)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Your first medal is close")
                                .font(DS.font(.subheadline, weight: .semibold))
                            Text("Study for 1 hour today to earn it.")
                                .font(DS.font(.caption))
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(0..<count, id: \.self) { index in
                                VStack(spacing: 6) {
                                    MedalView(tier: appState.currentTier(), size: 58, animated: true)
                                    Text("Hour \(index + 1)")
                                        .font(DS.font(.caption2))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }

    private var weeklyGoalCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Weekly goal", subtitle: "A gentle target for this week")

            GlassCard {
                HStack(spacing: DS.Spacing.md) {
                    let goalSeconds = Int(appState.currentUser.weeklyGoalHours * 3600)
                    let weekSeconds = appState.totalSecondsThisWeek()
                    let progress = goalSeconds > 0 ? min(Double(weekSeconds) / Double(goalSeconds), 1) : 0

                    ZStack {
                        ProgressRing(progress: progress, lineWidth: 10, size: 92, gradient: DS.Gradients.mintAccent, showGlow: true)
                        VStack(spacing: 2) {
                            Text("\(Int(progress * 100))%")
                                .font(DS.font(.headline, weight: .bold))
                                .contentTransition(.numericText())
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(formatDuration(seconds: weekSeconds)) of \(formatDuration(seconds: goalSeconds))")
                            .font(DS.font(.headline, weight: .semibold))
                            .contentTransition(.numericText())
                        Text(weekSeconds >= goalSeconds ? "Goal reached! You're amazing." : "You're getting closer. Keep it steady.")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
        }
    }

    private var leaderboardPreview: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Race preview", subtitle: "Top 3 this week")

            GlassCard {
                let entries = Array(DemoDataService.shared.leaderboard(period: .weekly, scope: .friends, currentUser: appState.currentUser, currentUserSeconds: appState.totalSecondsThisWeek()).prefix(3))
                VStack(spacing: 12) {
                    if entries.isEmpty {
                        Text("No racers yet. Invite a friend!")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(entries) { entry in
                            HStack(spacing: 12) {
                                Text("#\(entry.rank)")
                                    .font(DS.font(.subheadline, weight: .bold))
                                    .frame(width: 32)
                                    .foregroundStyle(rankColor(entry.rank))
                                AvatarView(emoji: entry.avatarEmoji, colorHex: entry.avatarColor, size: 38)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.isCurrentUser ? "You" : entry.displayName)
                                        .font(DS.font(.subheadline, weight: .semibold))
                                    Text(entry.totalHoursMinutes)
                                        .font(DS.font(.caption))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if entry.rank == 1 {
                                    Image(systemName: "crown.fill")
                                        .foregroundStyle(DS.Colors.gold)
                                }
                            }
                            if entry.id != entries.last?.id {
                                Divider().opacity(0.25)
                            }
                        }
                    }
                }
            }
        }
    }

    private func rankColor(_ rank: Int) -> Color {
        switch rank {
        case 1: return DS.Colors.gold
        case 2: return Color(red: 0.75, green: 0.78, blue: 0.84)
        case 3: return Color(red: 0.82, green: 0.58, blue: 0.42)
        default: return .secondary
        }
    }
}

#Preview {
    HomeView()
        .environment(AppState())
}
