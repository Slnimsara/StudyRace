import SwiftUI

struct CommunityRulesView: View {
    @Environment(AppState.self) private var appState
    let mode: Mode

    enum Mode {
        case gate
        case readOnly
    }

    @State private var agreed = false
    @State private var isSaving = false

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    MascotView(mood: .celebrating, size: 120)
                        .padding(.top, 8)

                    VStack(spacing: 6) {
                        Text("Community rules")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                        Text("A kind, safe study space for everyone.")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    GlassCard(cornerRadius: DS.Radius.largeCard, padding: 18) {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(Array(CommunityRules.items.enumerated()), id: \.offset) { index, rule in
                                HStack(alignment: .top, spacing: 12) {
                                    Text("\(index + 1)")
                                        .font(DS.font(.caption, weight: .bold))
                                        .foregroundStyle(DS.Colors.lavender)
                                        .frame(width: 24, height: 24)
                                        .background(Circle().fill(DS.Colors.lavender.opacity(0.16)))
                                    Text(rule)
                                        .font(DS.font(.subheadline))
                                        .foregroundStyle(.primary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }

                    if mode == .gate {
                        GlassCard(cornerRadius: 24, padding: 16) {
                            Toggle(isOn: $agreed) {
                                Text("I have read and agree to the rules")
                                    .font(DS.font(.subheadline, weight: .semibold))
                            }
                            .tint(DS.Colors.lavender)
                        }

                        GlassActionButton(
                            title: isSaving ? "Saving..." : "I agree",
                            icon: "checkmark.circle.fill",
                            style: .primary
                        ) {
                            guard agreed, !isSaving else { return }
                            isSaving = true
                            Task {
                                await appState.acceptCommunityRules()
                                isSaving = false
                            }
                        }
                        .disabled(!agreed || isSaving)
                        .opacity((!agreed || isSaving) ? 0.55 : 1)

                        Button("Decline") {
                            Task { await appState.declineCommunityRules() }
                        }
                        .font(DS.font(.subheadline, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                    }

                    Spacer(minLength: 20)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 30)
            }
        }
    }
}
