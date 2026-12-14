import SwiftUI

struct VersionUpdateSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let version: AppVersionInfo
    var onDismiss: () -> Void

    @State private var appeared = false

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    HStack {
                        Spacer()
                        GlassIconButton(icon: "xmark", accessibilityLabel: "Close update") {
                            onDismiss()
                            dismiss()
                        }
                    }

                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [DS.Colors.lavender.opacity(0.45), .clear],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: 100
                                )
                            )
                            .frame(width: 170, height: 170)
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 64, weight: .semibold, design: .rounded))
                            .foregroundStyle(DS.Colors.lavender)
                            .symbolEffect(.bounce, value: appeared)
                    }
                    .frame(height: 150)

                    VStack(spacing: 7) {
                        Text("StudyRace \(version.latestVersion)")
                            .font(DS.font(.title2, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text("A new version is ready.")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 9) {
                            Text("What's new")
                                .font(DS.font(.headline, weight: .semibold))
                            Text(version.releaseNotes.isEmpty ? "Polish, performance and small fixes to keep your study space calm." : version.releaseNotes)
                                .font(DS.font(.subheadline))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    GlassActionButton(title: "Update now", icon: "arrow.down.circle.fill", style: .primary) {
                        openStore()
                    }

                    Button("Maybe later") {
                        Haptics.selection()
                        onDismiss()
                        dismiss()
                    }
                    .font(DS.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .buttonStyle(PressableButtonStyle())

                    Text("Version \(Config.appVersion) (\(Config.appBuild)) installed")
                        .font(DS.font(.caption2))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 28)
            }
        }
        .onAppear {
            withAnimation(reduceMotion ? .none : .spring(response: 0.6, dampingFraction: 0.78)) {
                appeared = true
            }
        }
    }

    private func openStore() {
        Haptics.medium()
        guard let url = URL(string: version.downloadURL), !version.downloadURL.isEmpty else {
            onDismiss()
            dismiss()
            return
        }
        openURL(url)
        onDismiss()
        dismiss()
    }
}

struct ForcedUpdateView: View {
    @Environment(\.openURL) private var openURL
    let version: AppVersionInfo

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    MascotView(mood: .sleepy, size: 132)
                    VStack(spacing: 8) {
                        Text("Time for an update")
                            .font(DS.font(.title, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text("StudyRace \(version.latestVersion) is required to keep studying together safely.")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 9) {
                            Text("What's new")
                                .font(DS.font(.headline, weight: .semibold))
                            Text(version.releaseNotes.isEmpty ? "Important fixes and improvements." : version.releaseNotes)
                                .font(DS.font(.subheadline))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    GlassActionButton(title: "Update StudyRace", icon: "arrow.down.circle.fill", style: .primary) {
                        guard let url = URL(string: version.downloadURL), !version.downloadURL.isEmpty else { return }
                        openURL(url)
                    }

                    Text("Version \(Config.appVersion) (\(Config.appBuild)) installed")
                        .font(DS.font(.caption2))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, 36)
                .padding(.bottom, 28)
            }
        }
    }
}
