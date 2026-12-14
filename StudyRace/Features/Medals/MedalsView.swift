import SwiftUI

struct MedalsView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedTier: MedalTier?
    @State private var appeared = false

    private let columns = [
        GridItem(.flexible(), spacing: DS.Metrics.itemSpacing),
        GridItem(.flexible(), spacing: DS.Metrics.itemSpacing)
    ]

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Metrics.sectionSpacing) {
                    progressCard
                    medalGrid
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, DS.Metrics.contentBottomInset)
            }
        }
        .navigationTitle("Medals")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedTier) { tier in
            MedalDetailView(
                tier: tier,
                totalHours: appState.totalHoursAllTime,
                isUnlocked: appState.totalHoursAllTime >= Double(tier.hoursRequired)
            )
            .presentationDetents([.large])
            .presentationBackground(.clear)
        }
        .onAppear {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) { appeared = true }
        }
    }

    private var progressCard: some View {
        GlassCard(cornerRadius: DS.Radius.largeCard) {
            HStack(spacing: DS.Metrics.itemSpacing) {
                MedalView(tier: appState.currentTier, size: 96, animated: true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your medal shelf")
                        .font(DS.font(.headline, weight: .semibold))
                    Text(String(format: "%.1f hours studied", appState.totalHoursAllTime))
                        .font(DS.font(.title2, weight: .bold))
                        .contentTransition(.numericText())
                    if let next = appState.nextTier {
                        let remaining = max(Double(next.hoursRequired) - appState.totalHoursAllTime, 0)
                        Text(String(format: "%.1f hours to %@", remaining, next.name))
                            .font(DS.font(.footnote))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Legend unlocked. Incredible.")
                            .font(DS.font(.footnote, weight: .semibold))
                            .foregroundStyle(DS.Colors.gold)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)

            if appState.nextTier != nil {
                ProgressView(value: MedalTier.progressToNextTier(totalHours: appState.totalHoursAllTime))
                    .tint(DS.Colors.lavender)
                    .padding(.top, 8)
            }
        }
    }

    private var medalGrid: some View {
        LazyVGrid(columns: columns, spacing: DS.Metrics.itemSpacing) {
            ForEach(Array(MedalTier.allCases.enumerated()), id: \.element.id) { index, tier in
                let unlocked = appState.totalHoursAllTime >= Double(tier.hoursRequired)
                Button {
                    Haptics.light()
                    selectedTier = tier
                } label: {
                    GlassCard(cornerRadius: DS.Radius.card, padding: 18, interactive: true) {
                        VStack(spacing: 8) {
                            MedalView(tier: tier, size: 96, animated: unlocked, locked: !unlocked)
                            Text(tier.name)
                                .font(DS.font(.headline, weight: .semibold))
                                .foregroundStyle(unlocked ? .primary : .secondary)
                            if unlocked {
                                Label("Unlocked", systemImage: "checkmark.seal.fill")
                                    .font(DS.font(.caption, weight: .semibold))
                                    .foregroundStyle(DS.Colors.success)
                            } else {
                                let remaining = max(Double(tier.hoursRequired) - appState.totalHoursAllTime, 0)
                                Text(String(format: "%.0fh to go", remaining))
                                    .font(DS.font(.caption, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(PressableButtonStyle())
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 18)
                .animation(
                    .spring(response: 0.5, dampingFraction: 0.84).delay(Double(index) * 0.04),
                    value: appeared
                )
                .accessibilityLabel("\(tier.name) medal, \(unlocked ? "unlocked" : "locked")")
            }
        }
    }
}

// MARK: - Detail
struct MedalDetailView: View {
    let tier: MedalTier
    let totalHours: Double
    let isUnlocked: Bool

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGSize = .zero
    @State private var settled: CGSize = .zero

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Metrics.sectionSpacing) {
                    HStack {
                        Spacer()
                        GlassIconButton(icon: "xmark", accessibilityLabel: "Close") { dismiss() }
                    }

                    GeometryReader { geo in
                        let maxDrag = max(geo.size.width * 0.55, 120)
                        let dx = max(-maxDrag, min(maxDrag, drag.width + settled.width))
                        let dy = max(-maxDrag, min(maxDrag, drag.height + settled.height))
                        let rotationY = Double(dx / maxDrag) * 26
                        let rotationX = Double(-dy / maxDrag) * 20

                        VStack(spacing: 0) {
                            MedalView(
                                tier: tier,
                                size: min(geo.size.width * 0.72, 280),
                                animated: isUnlocked,
                                locked: !isUnlocked,
                                shineProgress: reduceMotion ? nil : 0.5 + Double(dx / maxDrag) * 0.28
                            )
                            .rotation3DEffect(.degrees(rotationY), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                            .rotation3DEffect(.degrees(rotationX), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
                            .offset(y: -dy * 0.04)
                            .shadow(color: tier.primaryColor.opacity(0.28), radius: 30, x: 0, y: 22)
                            .gesture(
                                DragGesture()
                                    .onChanged { value in drag = value.translation }
                                    .onEnded { _ in
                                        withAnimation(.spring(response: 0.55, dampingFraction: 0.68)) {
                                            settled = .zero
                                            drag = .zero
                                        }
                                    }
                            )
                            .animation(.smooth(duration: 0.2), value: drag)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: geo.size.height)
                    }
                    .frame(height: 330)

                    VStack(spacing: 8) {
                        Text(tier.name)
                            .font(DS.font(.largeTitle, weight: .bold))
                        Text(tier.subtitle)
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                        Text(isUnlocked ? "Unlocked" : "\(tier.hoursRequired) hours required")
                            .font(DS.font(.caption, weight: .semibold))
                            .foregroundStyle(isUnlocked ? DS.Colors.success : .secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .liquidGlass(in: Capsule())
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Label("Tier progress", systemImage: "chart.line.uptrend.xyaxis")
                                    .font(DS.font(.subheadline, weight: .semibold))
                                Spacer()
                                Text(String(format: "%.2f / %d h", min(totalHours, Double(tier.hoursRequired)), tier.hoursRequired))
                                    .font(DS.font(.caption, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                            ProgressView(value: min(totalHours / Double(tier.hoursRequired), 1))
                                .tint(tier.primaryColor)
                            Text("Drag the medal to tilt it. The shine follows your movement.")
                                .font(DS.font(.caption))
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let next = MedalTier.nextTier(forTotalHours: totalHours) {
                        GlassCard {
                            HStack(spacing: 14) {
                                MedalView(tier: next, size: 56, animated: false, locked: true)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Next: \(next.name)")
                                        .font(DS.font(.headline, weight: .semibold))
                                    Text(String(format: "%.1f hours to go", max(Double(next.hoursRequired) - totalHours, 0)))
                                        .font(DS.font(.footnote))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                        }
                    }

                    Spacer(minLength: 30)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 32)
            }
        }
    }
}

#Preview {
    NavigationStack {
        MedalsView()
            .environment(AppState.shared)
    }
}
