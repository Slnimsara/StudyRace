import SwiftUI

struct LeaderboardView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var period: LeaderboardPeriod = .weekly
    @State private var scope: LeaderboardScope = .friends
    @State private var showRaceTrack = true
    @State private var appear = false

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Spacing.lg) {
                    header
                    controls
                    if entries.isEmpty {
                        EmptyStateView(title: "No racers yet", message: "Invite a friend to start a friendly race. Studying is more fun together.")
                    } else {
                        podium
                        if showRaceTrack {
                            raceTrack
                        }
                        leaderboardList
                    }
                    Spacer(minLength: 120)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.top, DS.Spacing.sm)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { appear = true }
        }
    }

    private var entries: [LeaderboardEntry] {
        let mySeconds: Int
        switch period {
        case .daily: mySeconds = appState.totalSecondsToday()
        case .weekly: mySeconds = appState.totalSecondsThisWeek()
        case .monthly: mySeconds = appState.totalSecondsThisMonth()
        case .allTime: mySeconds = appState.totalSecondsAllTime()
        }
        return DemoDataService.shared.leaderboard(period: period, scope: scope, currentUser: appState.currentUser, currentUserSeconds: mySeconds)
    }

    private var myEntry: LeaderboardEntry? {
        entries.first(where: { $0.isCurrentUser })
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("Race")
                    .font(DS.font(.largeTitle, weight: .bold))
                Text("Friendly competition makes focus fun.")
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            MascotView(mood: .studying, size: 72)
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            GlassCard(cornerRadius: DS.Radius.xl, padding: 6) {
                HStack(spacing: 4) {
                    ForEach(LeaderboardPeriod.allCases) { item in
                        segmentButton(title: item.rawValue, selected: period == item) {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { period = item }
                        }
                    }
                }
            }

            HStack(spacing: 10) {
                GlassCard(cornerRadius: DS.Radius.xl, padding: 6) {
                    HStack(spacing: 4) {
                        ForEach(LeaderboardScope.allCases) { item in
                            segmentButton(title: item.rawValue, selected: scope == item) {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { scope = item }
                            }
                        }
                    }
                }

                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { showRaceTrack.toggle() }
                } label: {
                    Image(systemName: showRaceTrack ? "eye.slash.fill" : "eye.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 48, height: 48)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel(showRaceTrack ? "Hide race track" : "Show race track")
            }
        }
    }

    private func segmentButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(DS.font(.footnote, weight: .semibold))
                .foregroundStyle(selected ? Color(red: 0.18, green: 0.16, blue: 0.30) : .primary.opacity(0.75))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background {
                    if selected {
                        Capsule().fill(DS.Gradients.accent)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private var podium: some View {
        let top3 = Array(entries.prefix(3))
        return GlassCard(cornerRadius: DS.Radius.xl, padding: DS.Spacing.lg) {
            VStack(spacing: 12) {
                Text("Top 3")
                    .font(DS.font(.headline, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(alignment: .bottom, spacing: 10) {
                    if top3.count > 1 { podiumColumn(entry: top3[1], height: 100, place: 2) }
                    if top3.count > 0 { podiumColumn(entry: top3[0], height: 130, place: 1) }
                    if top3.count > 2 { podiumColumn(entry: top3[2], height: 84, place: 3) }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func podiumColumn(entry: LeaderboardEntry, height: CGFloat, place: Int) -> some View {
        VStack(spacing: 8) {
            ZStack(alignment: .top) {
                AvatarView(emoji: entry.avatarEmoji, colorHex: entry.avatarColor, size: place == 1 ? 68 : 56, showGlow: place == 1)
                    .offset(y: appear ? (place == 1 ? -4 : 0) : 0)
                    .animation(reduceMotion ? .none : .easeInOut(duration: 2.0).repeatForever(autoreverses: true), value: appear)

                if place == 1 {
                    Image(systemName: "crown.fill")
                        .foregroundStyle(DS.Colors.gold)
                        .offset(y: -20)
                        .shadow(color: DS.Colors.gold.opacity(0.5), radius: 8)
                }
            }

            Text(entry.isCurrentUser ? "You" : entry.displayName)
                .font(DS.font(.footnote, weight: .semibold))
                .lineLimit(1)

            Text(entry.totalHoursMinutes)
                .font(DS.font(.caption2))
                .foregroundStyle(.secondary)

            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(podiumGradient(place))
                    .frame(height: height)
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(.white.opacity(0.5), lineWidth: 1)
                    }
                VStack(spacing: 4) {
                    Text("\(place)")
                        .font(DS.font(.title2, weight: .bold))
                    Image(systemName: place == 1 ? "medal.fill" : "star.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .foregroundStyle(Color(red: 0.22, green: 0.2, blue: 0.28))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func podiumGradient(_ place: Int) -> LinearGradient {
        switch place {
        case 1: return LinearGradient(colors: [Color(red: 1.0, green: 0.92, blue: 0.68), Color(red: 0.98, green: 0.76, blue: 0.42)], startPoint: .top, endPoint: .bottom)
        case 2: return LinearGradient(colors: [Color(red: 0.90, green: 0.92, blue: 0.96), Color(red: 0.74, green: 0.78, blue: 0.86)], startPoint: .top, endPoint: .bottom)
        default: return LinearGradient(colors: [Color(red: 0.95, green: 0.80, blue: 0.70), Color(red: 0.84, green: 0.62, blue: 0.50)], startPoint: .top, endPoint: .bottom)
        }
    }

    private var raceTrack: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionHeader(title: "Race track", subtitle: "See who's ahead right now")
                    Spacer()
                }

                raceTrackVisual

                if let me = myEntry {
                    let others = entries.filter { !$0.isCurrentUser }
                    if let ahead = others.first(where: { $0.totalSeconds > me.totalSeconds }) {
                        let diff = ahead.totalSeconds - me.totalSeconds
                        Text("You are \(formatDuration(seconds: diff)) behind \(ahead.displayName). You've got this!")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                    } else if let behind = others.sorted(by: { $0.totalSeconds > $1.totalSeconds }).first(where: { $0.totalSeconds < me.totalSeconds }) {
                        let diff = me.totalSeconds - behind.totalSeconds
                        Text("You are ahead of \(behind.displayName) by \(formatDuration(seconds: diff)). Nice pace!")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("You're leading the race. Keep shining!")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var raceTrackVisual: some View {
        let maxSeconds = max(entries.map(\.totalSeconds).max() ?? 1, 1)
        return VStack(spacing: 12) {
            ForEach(Array(entries.prefix(6))) { entry in
                HStack(spacing: 10) {
                    Text(entry.isCurrentUser ? "You" : String(entry.displayName.prefix(6)))
                        .font(DS.font(.caption, weight: .semibold))
                        .frame(width: 52, alignment: .leading)
                        .lineLimit(1)

                    GeometryReader { geo in
                        let width = geo.size.width
                        let fraction = CGFloat(entry.totalSeconds) / CGFloat(maxSeconds)
                        let x = max(18, width * fraction)

                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.12))
                                .frame(height: 10)
                            Capsule()
                                .fill(entry.isCurrentUser ? DS.Gradients.accent : DS.Gradients.mintAccent)
                                .frame(width: max(18, width * fraction), height: 10)
                                .animation(.spring(response: 0.8, dampingFraction: 0.8), value: entry.totalSeconds)

                            AvatarView(emoji: entry.avatarEmoji, colorHex: entry.avatarColor, size: 30, showGlow: entry.isCurrentUser)
                                .offset(x: min(x - 15, width - 30))
                                .animation(.spring(response: 0.8, dampingFraction: 0.8), value: entry.totalSeconds)
                        }
                    }
                    .frame(height: 34)
                }
            }
        }
    }

    private var leaderboardList: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Rankings", subtitle: scope == .friends ? "Your friends" : "Everyone")

            VStack(spacing: 10) {
                ForEach(entries) { entry in
                    leaderboardRow(entry)
                }
            }

            if let myEntry, !entries.prefix(8).contains(where: { $0.isCurrentUser }) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your spot")
                        .font(DS.font(.footnote, weight: .semibold))
                        .foregroundStyle(.secondary)
                    leaderboardRow(myEntry, pinned: true)
                }
                .padding(.top, 6)
            }
        }
    }

    private func leaderboardRow(_ entry: LeaderboardEntry, pinned: Bool = false) -> some View {
        HStack(spacing: 12) {
            VStack(spacing: 2) {
                Text("#\(entry.rank)")
                    .font(DS.font(.headline, weight: .bold))
                    .foregroundStyle(entry.rank <= 3 ? DS.Colors.gold : .primary)
                if let delta = entry.rankDelta, delta != 0 {
                    HStack(spacing: 2) {
                        Image(systemName: delta > 0 ? "arrow.up" : "arrow.down")
                        Text("\(abs(delta))")
                    }
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(delta > 0 ? DS.Colors.success : DS.Colors.danger)
                }
            }
            .frame(width: 36)

            AvatarView(emoji: entry.avatarEmoji, colorHex: entry.avatarColor, size: 44, showGlow: entry.isCurrentUser)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(entry.isCurrentUser ? "You" : entry.displayName)
                        .font(DS.font(.subheadline, weight: .semibold))
                    if entry.isStudying {
                        studyingBadge(subject: entry.studyingSubject)
                    }
                }
                Text("@\(entry.username)")
                    .font(DS.font(.caption))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(entry.totalHoursMinutes)
                    .font(DS.font(.subheadline, weight: .semibold))
                    .contentTransition(.numericText())
                HStack(spacing: 4) {
                    Image(systemName: entry.tier.icon)
                        .font(.system(size: 10, weight: .bold))
                    Text(entry.tier.name)
                }
                .font(DS.font(.caption2, weight: .medium))
                .foregroundStyle(entry.tier.primaryColor)
            }
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                        .stroke(entry.isCurrentUser ? DS.Colors.lavender.opacity(0.9) : .white.opacity(0.25), lineWidth: entry.isCurrentUser ? 1.5 : 1)
                }
                .shadow(color: entry.isCurrentUser ? DS.Colors.lavender.opacity(0.25) : .black.opacity(0.05), radius: entry.isCurrentUser ? 14 : 8, x: 0, y: 6)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.displayName), rank \(entry.rank), \(entry.totalHoursMinutes)")
    }

    private func studyingBadge(subject: String?) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(DS.Colors.success)
                .frame(width: 7, height: 7)
            Text(subject == nil ? "Studying now" : "Studying \(subject!)")
                .lineLimit(1)
        }
        .font(.system(size: 10, weight: .semibold, design: .rounded))
        .foregroundStyle(DS.Colors.success)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(DS.Colors.success.opacity(0.12)))
    }
}

#Preview {
    LeaderboardView()
        .environment(AppState())
}
