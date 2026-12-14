import SwiftUI

struct ChatProfileSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let profile: UserProfile

    @State private var totalSeconds: Int = 0
    @State private var isLoadingStats = true
    @State private var isFriend = false
    @State private var isBlocked = false
    @State private var requestSent = false
    @State private var showBlockConfirm = false

    private var tier: MedalTier {
        MedalTier.tier(forTotalHours: Double(totalSeconds) / 3600.0)
    }

    private var isMe: Bool { appState.currentUserId == profile.id }

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    HStack {
                        Spacer()
                        GlassIconButton(icon: "xmark", accessibilityLabel: "Close profile") { dismiss() }
                    }

                    VStack(spacing: 10) {
                        AvatarView(emoji: profile.avatarEmoji, colorHex: profile.avatarColor, url: profile.avatarURL, size: 92)
                            .shadow(color: Color(hex: profile.avatarColor).opacity(0.35), radius: 18, x: 0, y: 8)
                        Text(profile.displayName)
                            .font(DS.font(.title2, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text("@\(profile.username)")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                        if isMe {
                            Text("That's you")
                                .font(DS.font(.caption, weight: .semibold))
                                .foregroundStyle(DS.Colors.lavender)
                        }
                    }

                    GlassCard(cornerRadius: DS.Radius.card) {
                        HStack(spacing: DS.Metrics.itemSpacing) {
                            MedalView(tier: tier, size: 84, animated: true)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(tier.name)
                                    .font(DS.font(.headline, weight: .semibold))
                                if isLoadingStats {
                                    ShimmerBlock(height: 14, cornerRadius: 6)
                                        .frame(width: 100)
                                } else {
                                    Text(formatDuration(seconds: totalSeconds))
                                        .font(DS.font(.title3, weight: .bold))
                                        .contentTransition(.numericText())
                                    Text("total study time")
                                        .font(DS.font(.caption))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    if !isMe {
                        VStack(spacing: 10) {
                            if isFriend {
                                HStack(spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(DS.Colors.success)
                                    Text("You're friends")
                                        .font(DS.font(.subheadline, weight: .semibold))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .liquidGlass(in: Capsule())
                            } else {
                                GlassActionButton(
                                    title: requestSent ? "Request sent" : "Add Friend",
                                    icon: requestSent ? "checkmark" : "person.badge.plus",
                                    style: .primary,
                                    isEnabled: !requestSent
                                ) {
                                    Task {
                                        do {
                                            try await appState.sendFriendRequest(to: profile.id)
                                            withAnimation(.snappy) { requestSent = true }
                                        } catch {
                                            appState.showToast(.error(AppError.from(error).localizedDescription))
                                        }
                                    }
                                }
                            }

                            GlassActionButton(
                                title: isBlocked ? "Unblock user" : "Block user",
                                icon: "hand.raised.fill",
                                style: .destructive
                            ) {
                                if isBlocked {
                                    Task {
                                        await appState.unblockUser(profile.id)
                                        isBlocked = false
                                    }
                                } else {
                                    showBlockConfirm = true
                                }
                            }
                        }
                    }

                    Text("StudyRace keeps study data private. Only your username, avatar and totals are visible to others.")
                        .font(DS.font(.caption2))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 28)
            }
        }
        .task {
            isFriend = appState.isFriend(profile.id)
            isBlocked = appState.isBlocked(profile.id)
            totalSeconds = await appState.fetchProfileStats(userId: profile.id)
            isLoadingStats = false
        }
        .confirmationDialog("Block @\(profile.username)?", isPresented: $showBlockConfirm, titleVisibility: .visible) {
            Button("Block", role: .destructive) {
                Task {
                    await appState.blockUser(profile.id)
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Their messages will be hidden from your chat rooms.")
        }
    }
}
