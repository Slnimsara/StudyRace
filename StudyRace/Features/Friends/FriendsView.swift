import SwiftUI

struct FriendsView: View {
    @Environment(AppState.self) private var appState

    @State private var query = ""
    @State private var results: [UserProfile] = []
    @State private var isSearching = false
    @State private var selectedProfile: UserProfile?
    @State private var appeared = false

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: DS.Metrics.sectionSpacing) {
                    header
                    searchField
                    if trimmedQuery.count >= 2 {
                        searchResults
                    } else {
                        requestsSection
                        friendsSection
                        outgoingSection
                    }
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, DS.Metrics.contentBottomInset)
            }
            .refreshable { await appState.refreshFriends() }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $selectedProfile) { profile in
            ChatProfileSheet(profile: profile)
                .environment(appState)
                .presentationDetents([.medium, .large])
                .presentationBackground(.clear)
        }
        .task(id: query) {
            await search()
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.86)) { appeared = true }
            Task { await appState.refreshFriends() }
        }
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Header
    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Friends")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                Text("\(appState.friends.count) study friend\(appState.friends.count == 1 ? "" : "s")")
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            ZStack {
                Circle()
                    .fill(DS.Colors.mint.opacity(0.22))
                    .frame(width: 48, height: 48)
                Image(systemName: "person.2.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(DS.Colors.success)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Search
    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Find by username or name", text: $query)
                .font(DS.font(.body))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if isSearching {
                ProgressView().controlSize(.small)
            } else if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .liquidGlass(in: Capsule(style: .continuous), interactive: true)
    }

    private var searchResults: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Results")
                .font(DS.font(.headline, weight: .semibold))
            if results.isEmpty && !isSearching {
                GlassCard {
                    Text("No one found for “\(trimmedQuery)”. Try a username with letters, numbers or underscores.")
                        .font(DS.font(.footnote))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                ForEach(results) { profile in
                    searchRow(profile)
                }
            }
        }
    }

    private func searchRow(_ profile: UserProfile) -> some View {
        let isFriend = appState.isFriend(profile.id)
        let isPending = appState.outgoingRequests.contains { $0.profile.id == profile.id }
        return GlassCard(cornerRadius: 24, padding: 14) {
            HStack(spacing: 12) {
                AvatarView(emoji: profile.avatarEmoji, colorHex: profile.avatarColor, url: profile.avatarURL, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.displayName)
                        .font(DS.font(.subheadline, weight: .semibold))
                        .lineLimit(1)
                    Text("@\(profile.username)")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if isFriend {
                    Label("Friends", systemImage: "checkmark.circle.fill")
                        .font(DS.font(.caption2, weight: .semibold))
                        .foregroundStyle(DS.Colors.success)
                } else if isPending {
                    Text("Requested")
                        .font(DS.font(.caption2, weight: .semibold))
                        .foregroundStyle(.secondary)
                } else {
                    Button {
                        Haptics.light()
                        Task {
                            do {
                                try await appState.sendFriendRequest(to: profile.id)
                            } catch {
                                appState.showToast(.error(AppError.from(error).localizedDescription))
                            }
                        }
                    } label: {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 38, height: 38)
                            .contentShape(Circle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .liquidGlass(in: Circle(), interactive: true)
                    .accessibilityLabel("Add \(profile.displayName)")
                }
            }
        }
    }

    // MARK: - Requests
    @ViewBuilder
    private var requestsSection: some View {
        if !appState.pendingRequests.isEmpty || !appState.outgoingRequests.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Requests", subtitle: appState.pendingRequests.isEmpty ? "Waiting for a reply" : "\(appState.pendingRequests.count) waiting for you")
                ForEach(appState.pendingRequests) { request in
                    GlassCard(cornerRadius: 24, padding: 14) {
                        HStack(spacing: 12) {
                            Button {
                                selectedProfile = request.profile
                            } label: {
                                AvatarView(emoji: request.profile.avatarEmoji, colorHex: request.profile.avatarColor, url: request.profile.avatarURL, size: 44)
                            }
                            .buttonStyle(PressableButtonStyle(scale: 0.94))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(request.profile.displayName)
                                    .font(DS.font(.subheadline, weight: .semibold))
                                Text("@\(request.profile.username) wants to study together")
                                    .font(DS.font(.caption))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            HStack(spacing: 6) {
                                Button {
                                    Task { await appState.respond(to: request, accept: false) }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 13, weight: .bold))
                                        .frame(width: 34, height: 34)
                                        .contentShape(Circle())
                                }
                                .buttonStyle(PressableButtonStyle())
                                .liquidGlass(in: Circle(), interactive: true)
                                .accessibilityLabel("Decline request")

                                Button {
                                    Task { await appState.respond(to: request, accept: true) }
                                } label: {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(Color(red: 0.16, green: 0.14, blue: 0.26))
                                        .frame(width: 34, height: 34)
                                        .background(Circle().fill(DS.Gradients.fresh))
                                        .contentShape(Circle())
                                }
                                .buttonStyle(PressableButtonStyle())
                                .accessibilityLabel("Accept request")
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Friends
    private var friendsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "Your circle",
                subtitle: appState.friends.isEmpty ? "Add friends to race together" : "Tap a friend to see their medal"
            )
            if appState.friends.isEmpty {
                GlassCard(cornerRadius: DS.Radius.largeCard) {
                    EmptyStateView(
                        title: "A quiet circle",
                        message: "Search a username above and send your first friend request.",
                        icon: "person.badge.plus",
                        mascotMood: .idle
                    )
                }
            } else {
                ForEach(appState.friends) { friend in
                    friendRow(friend)
                }
            }
        }
    }

    private func friendRow(_ friend: Friend) -> some View {
        GlassCard(cornerRadius: 24, padding: 14, interactive: true) {
            HStack(spacing: 12) {
                Button {
                    selectedProfile = friend.profile
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        AvatarView(emoji: friend.profile.avatarEmoji, colorHex: friend.profile.avatarColor, url: friend.profile.avatarURL, size: 46)
                        if friend.isStudying {
                            Circle()
                                .fill(DS.Colors.success)
                                .frame(width: 11, height: 11)
                                .overlay(Circle().stroke(.white, lineWidth: 2))
                        }
                    }
                }
                .buttonStyle(PressableButtonStyle(scale: 0.94))

                VStack(alignment: .leading, spacing: 2) {
                    Text(friend.profile.displayName)
                        .font(DS.font(.subheadline, weight: .semibold))
                        .lineLimit(1)
                    if friend.isStudying {
                        Text("Studying \(friend.studyingSubject ?? "")")
                            .font(DS.font(.caption))
                            .foregroundStyle(DS.Colors.success)
                            .lineLimit(1)
                    } else {
                        Text(friend.totalSecondsThisWeek == 0 ? "Ready to race this week" : "\(formatDuration(seconds: friend.totalSecondsThisWeek)) this week")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 4) {
                    MedalView(
                        tier: MedalTier.tier(forTotalHours: Double(friend.totalSecondsThisWeek) / 3600.0),
                        size: 20,
                        animated: false
                    )
                    .frame(width: 28, height: 28)
                    Button {
                        Task { await appState.sendNudge(to: friend.profile.id) }
                    } label: {
                        Image(systemName: "hand.wave.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 32, height: 32)
                            .contentShape(Circle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .liquidGlass(in: Circle(), interactive: true)
                    .accessibilityLabel("Send a nudge to \(friend.profile.displayName)")
                }
            }
        }
    }

    // MARK: - Outgoing
    @ViewBuilder
    private var outgoingSection: some View {
        if !appState.outgoingRequests.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Sent requests")
                    .font(DS.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                ForEach(appState.outgoingRequests) { request in
                    HStack(spacing: 10) {
                        AvatarView(emoji: request.profile.avatarEmoji, colorHex: request.profile.avatarColor, url: request.profile.avatarURL, size: 30)
                        Text(request.profile.displayName)
                            .font(DS.font(.caption, weight: .medium))
                        Spacer()
                        Text("Pending")
                            .font(DS.font(.caption2))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 8)
                }
            }
        }
    }

    private func search() async {
        let clean = trimmedQuery
        guard clean.count >= 2 else {
            results = []
            isSearching = false
            return
        }
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        isSearching = true
        do {
            let found = try await appState.searchPeople(clean)
            guard !Task.isCancelled else { return }
            results = found
        } catch {
            if !Task.isCancelled {
                appState.showToast(.error(AppError.from(error).localizedDescription))
            }
        }
        isSearching = false
    }
}

#Preview {
    NavigationStack {
        FriendsView()
            .environment(AppState.shared)
    }
}
