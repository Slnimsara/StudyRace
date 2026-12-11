import SwiftUI

struct FriendsView: View {
    @Environment(AppState.self) private var appState
    @State private var searchText = ""
    @State private var requestUsername = ""
    @State private var showInviteSheet = false
    @State private var message: String?
    @State private var appear = false

    var filteredFriends: [Friend] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return appState.friends }
        return appState.friends.filter {
            $0.profile.displayName.lowercased().contains(q) || $0.profile.username.lowercased().contains(q)
        }
    }

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Spacing.lg) {
                    header
                    addFriendCard
                    if !appState.pendingRequests.isEmpty {
                        requestsSection
                    }
                    friendsSection
                    Spacer(minLength: 120)
                }
                .padding(.horizontal, DS.Spacing.md)
                .padding(.top, DS.Spacing.sm)
            }
        }
        .sheet(isPresented: $showInviteSheet) {
            inviteSheet
                .presentationDetents([.medium])
                .presentationBackground(.ultraThinMaterial)
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { appear = true }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("Friends")
                    .font(DS.font(.largeTitle, weight: .bold))
                Text("Study together, cheer each other on.")
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Haptics.light()
                showInviteSheet = true
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Invite friends")
        }
    }

    private var addFriendCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Add a friend")
                    .font(DS.font(.headline, weight: .semibold))
                Text("Search by username and send a friendly request.")
                    .font(DS.font(.footnote))
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("username", text: $requestUsername)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(DS.font(.body))
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.12)))

                    GlassButton(title: "Add", icon: "person.badge.plus", kind: .primary, isWide: false) {
                        let ok = appState.sendFriendRequest(username: requestUsername)
                        message = ok ? "Request sent! ✨" : "Please enter a username."
                        if ok { requestUsername = "" }
                    }
                }

                if let message {
                    Text(message)
                        .font(DS.font(.caption))
                        .foregroundStyle(DS.Colors.mint)
                }
            }
        }
    }

    private var requestsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Friend requests", subtitle: "Say yes to a study buddy")

            ForEach(appState.pendingRequests) { request in
                GlassCard(cornerRadius: DS.Radius.md, padding: 14) {
                    HStack(spacing: 12) {
                        AvatarView(emoji: request.from.avatarEmoji, colorHex: request.from.avatarColor, size: 48)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(request.from.displayName)
                                .font(DS.font(.subheadline, weight: .semibold))
                            Text("@\(request.from.username)")
                                .font(DS.font(.caption))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                appState.acceptRequest(request)
                            }
                        } label: {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.black.opacity(0.7))
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(DS.Colors.mint))
                        }
                        .buttonStyle(PressScaleStyle())

                        Button {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                appState.declineRequest(request)
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.primary)
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(Color.white.opacity(0.18)))
                        }
                        .buttonStyle(PressScaleStyle())
                    }
                }
            }
        }
    }

    private var friendsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Your friends", subtitle: "See who's studying now")

            GlassCard(cornerRadius: DS.Radius.md, padding: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("Search friends", text: $searchText)
                        .font(DS.font(.body))
                }
                .padding(8)
            }

            if filteredFriends.isEmpty {
                EmptyStateView(title: "No friends found", message: "Try a different name, or invite someone to race with you.")
            } else {
                ForEach(filteredFriends) { friend in
                    friendRow(friend)
                }
            }
        }
    }

    private func friendRow(_ friend: Friend) -> some View {
        GlassCard(cornerRadius: DS.Radius.md, padding: 14) {
            HStack(spacing: 12) {
                AvatarView(emoji: friend.profile.avatarEmoji, colorHex: friend.profile.avatarColor, size: 50)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(friend.profile.displayName)
                            .font(DS.font(.subheadline, weight: .semibold))
                        if friend.isStudying {
                            HStack(spacing: 4) {
                                Circle().fill(DS.Colors.success).frame(width: 7, height: 7)
                                Text("Studying now")
                            }
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(DS.Colors.success)
                        } else {
                            Text("Offline")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(friend.isStudying ? "\(friend.studyingSubject ?? "Studying") • \(formatDuration(seconds: friend.totalSecondsThisWeek)) this week" : "\(formatDuration(seconds: friend.totalSecondsThisWeek)) this week")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    appState.nudge(friend: friend)
                    message = "Nudge sent to \(friend.profile.displayName) 💫"
                } label: {
                    Text("Nudge")
                        .font(DS.font(.caption, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(DS.Colors.peach.opacity(0.35)))
                        .overlay(Capsule().stroke(DS.Colors.peach.opacity(0.6), lineWidth: 1))
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel("Nudge \(friend.profile.displayName)")
            }
        }
    }

    private var inviteSheet: some View {
        ZStack {
            CalmBackground()
            VStack(spacing: DS.Spacing.lg) {
                Capsule().fill(Color.secondary.opacity(0.3)).frame(width: 44, height: 5).padding(.top, 10)
                MascotView(mood: .celebrating, size: 110)
                Text("Invite a study buddy")
                    .font(DS.font(.title2, weight: .bold))
                Text("Racing with friends makes studying feel lighter.")
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                GlassCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Your invite link")
                            .font(DS.font(.caption, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text("https://studyrace.app/invite/\(appState.currentUser.username)")
                            .font(DS.font(.footnote))
                            .textSelection(.enabled)
                    }
                }

                if let inviteURL = URL(string: "https://studyrace.app/invite/\(appState.currentUser.username)") {
                    ShareLink(item: inviteURL) {
                        HStack {
                            Image(systemName: "paperplane.fill")
                            Text("Share invite")
                                .font(DS.font(.headline, weight: .semibold))
                        }
                        .foregroundStyle(Color(red: 0.18, green: 0.16, blue: 0.30))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Capsule().fill(DS.Gradients.accent))
                    }
                    .buttonStyle(PressScaleStyle())
                }
                .buttonStyle(PressScaleStyle())

                Spacer()
            }
            .padding(DS.Spacing.lg)
        }
    }
}

#Preview {
    FriendsView()
        .environment(AppState())
}
