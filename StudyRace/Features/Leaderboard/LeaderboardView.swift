import SwiftUI

struct LeaderboardView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var scope: LeaderboardScope = .friends
    @State private var period: LeaderboardPeriod = .weekly
    @State private var isLoading = true
    @Namespace private var scopeNamespace

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: DS.Metrics.sectionSpacing) {
                    header
                    scopePicker
                    periodPicker
                    content
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, DS.Metrics.contentBottomInset)
            }
            .refreshable { await load() }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: "\(scope.rawValue)-\(period.rawValue)") {
            await load()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("The Race")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                    Text("Focused hours, friendly competition.")
                        .font(DS.font(.subheadline))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                MedalView(tier: appState.currentTier, size: 54, animated: false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var scopePicker: some View {
        HStack(spacing: 4) {
            ForEach(LeaderboardScope.allCases) { item in
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                        scope = item
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: item == .friends ? "person.2.fill" : "globe.americas.fill")
                            .font(.system(size: 13, weight: .semibold))
                        Text(item.rawValue)
                            .font(DS.font(.subheadline, weight: .semibold))
                    }
                    .foregroundStyle(scope == item ? Color(red: 0.17, green: 0.15, blue: 0.28) : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background {
                        if scope == item {
                            Capsule()
                                .fill(DS.Gradients.accent)
                                .matchedGeometryEffect(id: "scope", in: scopeNamespace)
                                .overlay(Capsule().stroke(.white.opacity(0.5), lineWidth: 1))
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("\(item.rawValue) leaderboard")
            }
        }
        .padding(4)
        .liquidGlass(in: Capsule())
    }

    private var periodPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LeaderboardPeriod.allCases) { item in
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.84)) {
                            period = item
                        }
                    } label: {
                        Text(item.rawValue)
                            .font(DS.font(.footnote, weight: .semibold))
                            .foregroundStyle(period == item ? Color(red: 0.17, green: 0.15, blue: 0.28) : Color.primary)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 9)
                            .background {
                                if period == item {
                                    Capsule().fill(DS.Gradients.accent)
                                        .overlay(Capsule().stroke(.white.opacity(0.5), lineWidth: 1))
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .liquidGlass(in: Capsule(), interactive: true)
                }
            }
        }
        .scrollClipDisabled()
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && appState.leaderboard.isEmpty {
            VStack(spacing: 12) {
                ShimmerBlock(height: 132, cornerRadius: 30)
                ForEach(0..<4, id: \.self) { _ in
                    ShimmerBlock(height: 72, cornerRadius: 24)
                }
            }
        } else if appState.leaderboard.isEmpty {
            GlassCard(cornerRadius: DS.Radius.largeCard) {
                EmptyStateView(
                    title: scope == .friends ? "Your friends race starts here" : "The global board is quiet",
                    message: scope == .friends
                        ? "Add friends, then study together to see each other's totals."
                        : "Be the first to study this period. Turn on Show on leaderboard in Settings to join.",
                    icon: "flag.checkered",
                    mascotMood: .sleepy
                )
            }
        } else {
            VStack(spacing: DS.Metrics.itemSpacing) {
                if !appState.leaderboard.isEmpty {
                    podium
                }
                let rest = Array(appState.leaderboard.dropFirst(min(appState.leaderboard.count, 3)))
                if !rest.isEmpty {
                    VStack(spacing: 10) {
                        ForEach(rest) { entry in
                            row(entry)
                                .scrollTransition(.interactive, axis: .vertical) { content, phase in
                                    content
                                        .opacity(phase.isIdentity ? 1 : 0.65)
                                        .offset(y: phase.isIdentity ? 0 : 10)
                                }
                        }
                    }
                }
            }
            .animation(.spring(response: 0.5, dampingFraction: 0.82), value: appState.leaderboard)
        }
    }

    // MARK: - Podium
    private var podium: some View {
        let entries = Array(appState.leaderboard.prefix(3))
        return HStack(alignment: .bottom, spacing: 8) {
            if entries.count >= 2 { podiumColumn(entries[1], place: 2, height: 104) }
            if let first = entries.first { podiumColumn(first, place: 1, height: 132) }
            if entries.count >= 3 { podiumColumn(entries[2], place: 3, height: 90) }
        }
        .frame(maxWidth: .infinity)
    }

    private func podiumColumn(_ entry: LeaderboardEntry, place: Int, height: CGFloat) -> some View {
        VStack(spacing: 7) {
            ZStack(alignment: .topTrailing) {
                AvatarView(emoji: entry.avatarEmoji, colorHex: entry.avatarColor, url: entry.avatarURL, size: place == 1 ? 62 : 52)
                if place == 1 {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(DS.Colors.gold)
                        .offset(x: 4, y: -12)
                        .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
                }
            }
            Text(entry.displayName)
                .font(DS.font(place == 1 ? .subheadline : .caption, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(entry.totalHoursMinutes)
                .font(DS.font(.caption2, weight: .semibold))
                .foregroundStyle(place == 1 ? DS.Colors.primaryText : Color.secondary)
                .lineLimit(1)
            if entry.isStudying {
                Circle().fill(DS.Colors.success).frame(width: 6, height: 6)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
        .padding(.vertical, 12)
        .frame(height: height, alignment: .top)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    place == 1
                    ? AnyShapeStyle(DS.Gradients.gold.opacity(0.30))
                    : AnyShapeStyle(.ultraThinMaterial)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(.white.opacity(0.38), lineWidth: 1)
                }
        }
        .overlay(alignment: .bottom) {
            Text("\(place)")
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(.secondary)
                .padding(.bottom, 5)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Rank \(place), \(entry.displayName), \(entry.totalHoursMinutes)")
    }

    // MARK: - Row
    private func row(_ entry: LeaderboardEntry) -> some View {
        GlassCard(
            cornerRadius: 24,
            padding: 14,
            interactive: true
        ) {
            HStack(spacing: 12) {
                Text("\(entry.rank)")
                    .font(DS.font(.headline, weight: .bold))
                    .foregroundStyle(entry.isCurrentUser ? DS.Colors.lavender : .secondary)
                    .frame(width: 26)
                    .contentTransition(.numericText())

                AvatarView(emoji: entry.avatarEmoji, colorHex: entry.avatarColor, url: entry.avatarURL, size: 42)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(entry.displayName)
                            .font(DS.font(.subheadline, weight: .semibold))
                            .lineLimit(1)
                        if entry.isCurrentUser {
                            Text("You")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .foregroundStyle(.white)
                                .background(Capsule().fill(DS.Colors.lavender))
                        }
                    }
                    if entry.isStudying {
                        HStack(spacing: 4) {
                            Circle().fill(DS.Colors.success).frame(width: 5, height: 5)
                            Text("Studying \(entry.studyingSubject ?? "")")
                                .font(DS.font(.caption2))
                                .foregroundStyle(DS.Colors.success)
                                .lineLimit(1)
                        }
                    } else {
                        Text("@\(entry.username)")
                            .font(DS.font(.caption2))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 3) {
                    Text(entry.totalHoursMinutes)
                        .font(DS.font(.subheadline, weight: .bold))
                        .contentTransition(.numericText())
                    Text(entry.tier.name)
                        .font(DS.font(.caption2, weight: .medium))
                        .foregroundStyle(entry.tier.primaryColor)
                }
            }
        }
    }

    private func load() async {
        isLoading = true
        await appState.loadLeaderboard(scope: scope, period: period, animated: !reduceMotion)
        isLoading = false
    }
}

#Preview {
    NavigationStack {
        LeaderboardView()
            .environment(AppState.shared)
    }
}
