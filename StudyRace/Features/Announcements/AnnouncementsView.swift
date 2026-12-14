import SwiftUI

struct AnnouncementsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var appeared = false

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Metrics.sectionSpacing) {
                    header
                    if appState.announcements.isEmpty {
                        GlassCard(cornerRadius: DS.Radius.largeCard) {
                            EmptyStateView(
                                title: "All quiet for now",
                                message: "Product updates, study events and community news will land here.",
                                icon: "bell.badge.fill",
                                mascotMood: .sleepy
                            )
                        }
                        .opacity(appeared ? 1 : 0)
                    } else {
                        VStack(spacing: 12) {
                            ForEach(appState.announcements) { announcement in
                                card(announcement)
                                    .scrollTransition(.interactive, axis: .vertical) { content, phase in
                                        content
                                            .opacity(phase.isIdentity ? 1 : 0.6)
                                            .offset(y: phase.isIdentity ? 0 : 12)
                                    }
                            }
                        }
                    }
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 28)
            }
            .refreshable { await appState.loadAnnouncements() }
        }
        .onAppear {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.86)) { appeared = true }
            Task {
                await appState.loadAnnouncements()
                appState.markAnnouncementsSeen()
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Announcements")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                Text("Updates and news from StudyRace")
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            GlassIconButton(icon: "xmark", accessibilityLabel: "Close announcements") {
                dismiss()
            }
        }
    }

    private func card(_ announcement: Announcement) -> some View {
        GlassCard(cornerRadius: 26, padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: announcement.icon)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(DS.Colors.lavender)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(DS.Colors.lavender.opacity(0.16)))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(announcement.title)
                            .font(DS.font(.headline, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(TimeText.relative(announcement.createdAt))
                            .font(DS.font(.caption2))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Text(kindLabel(announcement.kind))
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .textCase(.uppercase)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .foregroundStyle(DS.Colors.lavender)
                        .background(Capsule().fill(DS.Colors.lavender.opacity(0.14)))
                }

                Text(announcement.body)
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let link = announcement.link, let url = URL(string: link) {
                    Button {
                        Haptics.selection()
                        openURL(url)
                    } label: {
                        HStack(spacing: 6) {
                            Text("Learn more")
                                .font(DS.font(.caption, weight: .semibold))
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .liquidGlass(in: Capsule(), interactive: true)
                }
            }
        }
    }

    private func kindLabel(_ kind: String) -> String {
        switch kind {
        case "update": return "Update"
        case "event": return "Event"
        default: return "News"
        }
    }
}

#Preview {
    AnnouncementsView()
        .environment(AppState.shared)
}
