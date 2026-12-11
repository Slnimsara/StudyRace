import SwiftUI

struct MedalsView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedTier: MedalTier?
    @State private var appear = false

    private let columns = [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)]

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Spacing.lg) {
                    header
                    progressCard
                    grid
                    Spacer(minLength: 40)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.top, DS.Spacing.md)
            }
        }
        .navigationTitle("Medals")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $selectedTier) { tier in
            MedalDetailView(
                tier: tier,
                isUnlocked: appState.totalHoursAllTime() >= Double(tier.hoursRequired),
                totalHours: appState.totalHoursAllTime()
            )
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { appear = true }
        }
    }

    private var header: some View {
        GlassCard {
            HStack(spacing: DS.Spacing.md) {
                MascotView(mood: .celebrating, size: 90)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your medal shelf")
                        .font(DS.font(.title3, weight: .semibold))
                    Text("Every hour of study earns a medal. Keep going, you're doing great.")
                        .font(DS.font(.subheadline))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var progressCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Total study time")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.1f hours", appState.totalHoursAllTime()))
                            .font(DS.font(.title2, weight: .bold))
                            .contentTransition(.numericText())
                    }
                    Spacer()
                    MedalView(tier: appState.currentTier(), size: 72, animated: true)
                }

                if let next = appState.nextTier() {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Next: \(next.name)")
                                .font(DS.font(.footnote, weight: .semibold))
                            Spacer()
                            let remaining = max(Double(next.hoursRequired) - appState.totalHoursAllTime(), 0)
                            Text(String(format: "%.1fh to go", remaining))
                                .font(DS.font(.footnote))
                                .foregroundStyle(.secondary)
                        }
                        ProgressView(value: MedalTier.progressToNextTier(totalHours: appState.totalHoursAllTime()))
                            .tint(DS.Colors.lavender)
                    }
                } else {
                    Text("You reached Legend. Incredible work!")
                        .font(DS.font(.subheadline, weight: .semibold))
                        .foregroundStyle(DS.Colors.gold)
                }
            }
        }
    }

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: 16) {
            ForEach(Array(MedalTier.allCases.enumerated()), id: \.element.id) { index, tier in
                let unlocked = appState.totalHoursAllTime() >= Double(tier.hoursRequired)
                Button {
                    Haptics.light()
                    selectedTier = tier
                } label: {
                    GlassCard(cornerRadius: DS.Radius.lg, padding: DS.Spacing.md) {
                        VStack(spacing: 10) {
                            MedalView(tier: tier, size: 100, animated: unlocked, showLabel: false, locked: !unlocked)
                            Text(tier.name)
                                .font(DS.font(.headline, weight: .semibold))
                                .foregroundStyle(unlocked ? .primary : .secondary)
                            if unlocked {
                                Text("Unlocked")
                                    .font(DS.font(.caption, weight: .medium))
                                    .foregroundStyle(DS.Colors.success)
                            } else {
                                let remaining = max(Double(tier.hoursRequired) - appState.totalHoursAllTime(), 0)
                                Text(String(format: "%.0fh to go", remaining))
                                    .font(DS.font(.caption, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(PressScaleStyle())
                .opacity(appear ? 1 : 0)
                .offset(y: appear ? 0 : 20)
                .animation(.spring(response: 0.55, dampingFraction: 0.8).delay(Double(index) * 0.05), value: appear)
            }
        }
    }
}

#Preview {
    NavigationStack {
        MedalsView()
            .environment(AppState())
    }
}
