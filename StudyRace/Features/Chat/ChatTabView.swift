import SwiftUI
import UIKit

struct ChatTabView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedChannel: ChatChannel?
    @Namespace private var chatNamespace

    var body: some View {
        ZStack {
            CalmBackground()

            if let channel = selectedChannel {
                ChatRoomView(
                    channel: channel,
                    namespace: chatNamespace,
                    onBack: {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
                            selectedChannel = nil
                        }
                    }
                )
                .transition(.opacity)
                .zIndex(2)
            } else {
                channelList
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.86), value: selectedChannel)
        .task {
            if appState.channelSummaries.isEmpty {
                await appState.refreshChat()
            }
        }
    }

    // MARK: - Channel list
    private var channelList: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: DS.Metrics.sectionSpacing) {
                header
                if appState.channelSummaries.isEmpty {
                    if appState.channels.isEmpty {
                        VStack(spacing: 12) {
                            ShimmerBlock(height: 92, cornerRadius: 24)
                            ShimmerBlock(height: 92, cornerRadius: 24)
                            ShimmerBlock(height: 92, cornerRadius: 24)
                        }
                        .padding(.top, 6)
                    } else {
                        EmptyStateView(
                            title: "No rooms yet",
                            message: "Study rooms will appear here once they're created in Supabase.",
                            icon: "bubble.left.and.bubble.right.fill"
                        )
                    }
                } else {
                    VStack(spacing: 12) {
                        ForEach(appState.channelSummaries) { summary in
                            channelCard(summary)
                        }
                    }
                }
                Spacer(minLength: 8)
            }
            .padding(.horizontal, DS.Metrics.screenHorizontal)
            .padding(.top, DS.Metrics.topPadding)
            .padding(.bottom, DS.Metrics.contentBottomInset)
        }
        .refreshable { await appState.refreshChat() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("Chat")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                Spacer()
                if appState.unreadChatTotal > 0 {
                    Text("\(appState.unreadChatTotal) new")
                        .font(DS.font(.caption, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .foregroundStyle(.white)
                        .background(Capsule().fill(DS.Colors.danger))
                }
            }
            Text("Study rooms for every subject. Be kind, stay curious.")
                .font(DS.font(.subheadline))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func channelCard(_ summary: ChannelSummary) -> some View {
        let channel = summary.channel
        return Button {
            Haptics.light()
            withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
                selectedChannel = channel
            }
        } label: {
            GlassCard(cornerRadius: 26, padding: 16, interactive: true) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(hex: channel.colorHex).opacity(0.24))
                        Text(channel.emoji)
                            .font(.system(size: 27))
                            .matchedGeometryEffect(id: "channelEmoji-\(channel.id)", in: chatNamespace)
                    }
                    .frame(width: 56, height: 56)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 7) {
                            Text(channel.name)
                                .font(DS.font(.headline, weight: .semibold))
                                .lineLimit(1)
                            if summary.unreadCount > 0 {
                                Circle()
                                    .fill(DS.Colors.lavender)
                                    .frame(width: 7, height: 7)
                                    .accessibilityLabel("Unread messages")
                            }
                        }
                        if let last = summary.lastMessage {
                            Text(last.isMine ? "You: \(last.body)" : "\(last.displayName): \(last.body)")
                                .font(DS.font(.footnote))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        } else {
                            Text(channel.description)
                                .font(DS.font(.footnote))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)

                    VStack(alignment: .trailing, spacing: 7) {
                        if let last = summary.lastMessage {
                            Text(TimeText.relative(last.createdAt))
                                .font(DS.font(.caption2))
                                .foregroundStyle(.secondary)
                        } else {
                            Text("New")
                                .font(DS.font(.caption2, weight: .semibold))
                                .foregroundStyle(DS.Colors.lavender)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.secondary.opacity(0.6))
                    }
                }
            }
        }
        .buttonStyle(PressableButtonStyle())
    }
}

// MARK: - Chat room
struct ChatRoomView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let channel: ChatChannel
    let namespace: Namespace.ID
    let onBack: () -> Void

    @State private var messages: [ChatMessage] = []
    @State private var pending: [ChatMessage] = []
    @State private var text = ""
    @State private var replyTo: ChatMessage?
    @State private var isLoading = true
    @State private var isLoadingOlder = false
    @State private var hasMore = false
    @State private var isSending = false
    @State private var lastSentAt = Date.distantPast
    @State private var reportTarget: ChatMessage?
    @State private var showReport = false
    @State private var deleteTarget: ChatMessage?
    @State private var showDelete = false
    @State private var selectedProfile: UserProfile?
    @State private var keyboardUp = false
    @FocusState private var composerFocused: Bool

    private let bottomID = "chat-bottom"

    private var displayMessages: [ChatMessage] {
        messages + pending
    }

    var body: some View {
        ZStack {
            CalmBackground()
            VStack(spacing: 0) {
                header
                GeometryReader { geo in
                    messagesList(width: geo.size.width)
                }
                composer
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) { keyboardUp = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) { keyboardUp = false }
        }
        .task { await loadInitial() }
        .onChange(of: appState.messagesRevision) { _, _ in
            Task { await reloadLatest() }
        }
        .confirmationDialog("Report message", isPresented: $showReport, titleVisibility: .visible) {
            Button("Spam or advertising") { report("spam") }
            Button("Harassment or bullying") { report("harassment") }
            Button("Other") { report("other") }
            Button("Cancel", role: .cancel) { reportTarget = nil }
        } message: {
            Text("Reports are private and reviewed by the StudyRace team.")
        }
        .alert("Delete message?", isPresented: $showDelete) {
            Button("Delete", role: .destructive) {
                if let target = deleteTarget {
                    Task { await delete(target) }
                }
            }
            Button("Cancel", role: .cancel) { deleteTarget = nil }
        } message: {
            Text("This can't be undone.")
        }
        .sheet(item: $selectedProfile) { profile in
            ChatProfileSheet(profile: profile)
                .environment(appState)
                .presentationDetents([.medium, .large])
                .presentationBackground(.clear)
        }
    }

    // MARK: Header
    private var header: some View {
        HStack(spacing: 12) {
            GlassIconButton(icon: "chevron.left", size: 42, accessibilityLabel: "Back to rooms") {
                Haptics.selection()
                onBack()
            }

            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(hex: channel.colorHex).opacity(0.24))
                Text(channel.emoji)
                    .font(.system(size: 22))
                    .matchedGeometryEffect(id: "channelEmoji-\(channel.id)", in: namespace)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 1) {
                Text(channel.name)
                    .font(DS.font(.headline, weight: .semibold))
                    .lineLimit(1)
                Text(channel.description)
                    .font(DS.font(.caption2))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(DS.Colors.lavender)
                .padding(9)
                .liquidGlass(in: Circle())
                .accessibilityHidden(true)
        }
        .padding(.horizontal, DS.Metrics.screenHorizontal)
        .padding(.top, DS.Metrics.topPadding)
        .padding(.bottom, 8)
    }

    // MARK: Messages
    private func messagesList(width: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 8) {
                    if hasMore {
                        Button {
                            Task { await loadOlder() }
                        } label: {
                            HStack(spacing: 7) {
                                if isLoadingOlder {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Image(systemName: "arrow.up.circle.fill")
                                }
                                Text(isLoadingOlder ? "Loading…" : "Load earlier messages")
                                    .font(DS.font(.caption, weight: .semibold))
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(PressableButtonStyle())
                        .liquidGlass(in: Capsule(), interactive: true)
                        .padding(.bottom, 6)
                    }

                    if isLoading {
                        VStack(spacing: 12) {
                            ForEach(0..<5, id: \.self) { index in
                                HStack {
                                    if index.isMultiple(of: 2) { Spacer() }
                                    ShimmerBlock(height: 44, cornerRadius: 20)
                                        .frame(width: width * 0.55)
                                    if !index.isMultiple(of: 2) { Spacer() }
                                }
                            }
                        }
                        .padding(.top, 20)
                    } else if displayMessages.isEmpty {
                        EmptyStateView(
                            title: "Start the conversation",
                            message: "Share a goal, a question, or a small win. This room is yours.",
                            icon: "bubble.left.fill",
                            mascotMood: .idle
                        )
                        .padding(.top, 30)
                    } else {
                        ForEach(Array(displayMessages.enumerated()), id: \.element.id) { index, message in
                            let previous = index > 0 ? displayMessages[index - 1] : nil
                            let next = index + 1 < displayMessages.count ? displayMessages[index + 1] : nil
                            let showsDay = shouldShowDay(message, previous: previous)
                            let firstInGroup = showsDay || !sameGroup(previous, message)
                            let lastInGroup: Bool = {
                                guard let next else { return true }
                                return !sameGroup(message, next) || shouldShowDay(next, previous: message)
                            }()

                            if showsDay {
                                Text(TimeText.dayHeader(message.createdAt))
                                    .font(DS.font(.caption2, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .liquidGlass(in: Capsule())
                                    .padding(.vertical, 6)
                            }

                            messageRow(
                                message,
                                previous: previous,
                                firstInGroup: firstInGroup,
                                lastInGroup: lastInGroup,
                                maxWidth: width * 0.78
                            )
                            .id(message.id)
                        }
                    }

                    Color.clear
                        .frame(height: 1)
                        .id(bottomID)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: displayMessages.last?.id) { _, _ in
                scrollToBottom(proxy, animated: !reduceMotion)
            }
            .onChange(of: isLoading) { _, loading in
                if !loading { scrollToBottom(proxy, animated: false) }
            }
            .task {
                try? await Task.sleep(for: .milliseconds(120))
                scrollToBottom(proxy, animated: false)
            }
        }
    }

    private func messageRow(
        _ message: ChatMessage,
        previous: ChatMessage?,
        firstInGroup: Bool,
        lastInGroup: Bool,
        maxWidth: CGFloat
    ) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            if !message.isMine {
                if firstInGroup {
                    Button {
                        openProfile(for: message)
                    } label: {
                        AvatarView(emoji: message.avatarEmoji, colorHex: message.avatarColor, size: 30)
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.92))
                } else {
                    Color.clear.frame(width: 30, height: 1)
                }
            } else {
                Spacer(minLength: 30)
            }

            VStack(alignment: message.isMine ? .trailing : .leading, spacing: 3) {
                if firstInGroup && !message.isMine {
                    Button {
                        openProfile(for: message)
                    } label: {
                        Text(message.displayName)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                bubble(message, maxWidth: maxWidth)

                if lastInGroup {
                    HStack(spacing: 5) {
                        if message.isPending && !message.isFailed {
                            ProgressView().controlSize(.mini)
                        }
                        if message.isFailed {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(DS.Colors.danger)
                        }
                        Text(message.createdAt.formatted(date: .omitted, time: .shortened))
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)
                }
            }
            .frame(maxWidth: maxWidth, alignment: message.isMine ? .trailing : .leading)

            if !message.isMine {
                Spacer(minLength: 30)
            }
        }
        .frame(maxWidth: .infinity, alignment: message.isMine ? .trailing : .leading)
        .contentShape(Rectangle())
        .onTapGesture {
            if message.isFailed { retry(message) }
        }
        .contextMenu {
            if !message.isDeleted {
                Button {
                    UIPasteboard.general.string = message.body
                    Haptics.light()
                    appState.showToast(.success("Copied.", icon: "doc.on.doc.fill"))
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                if !message.isPending {
                    Button {
                        replyTo = message
                        composerFocused = true
                        Haptics.selection()
                    } label: {
                        Label("Reply", systemImage: "arrowshape.turn.up.left")
                    }
                }
                if !message.isMine {
                    Button {
                        reportTarget = message
                        showReport = true
                    } label: {
                        Label("Report", systemImage: "flag")
                    }
                }
                if message.isMine || appState.isAdmin {
                    Button(role: .destructive) {
                        deleteTarget = message
                        showDelete = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
        }
    }

    private func bubble(_ message: ChatMessage, maxWidth: CGFloat) -> some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 22,
            bottomLeadingRadius: message.isMine ? 22 : 6,
            bottomTrailingRadius: message.isMine ? 6 : 22,
            topTrailingRadius: 22,
            style: .continuous
        )
        return VStack(alignment: .leading, spacing: 5) {
            if let preview = message.replyPreview, !message.isDeleted {
                HStack(spacing: 6) {
                    Capsule()
                        .fill(DS.Colors.lavender)
                        .frame(width: 3)
                    Text(preview)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(message.isMine ? Color(red: 0.24, green: 0.22, blue: 0.38).opacity(0.75) : Color.secondary)
                        .lineLimit(2)
                }
                .padding(.vertical, 3)
                .padding(.horizontal, 7)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(message.isMine ? 0.22 : 0.10))
                }
            }

            Text(message.isDeleted ? "This message was deleted" : message.body)
                .font(DS.font(.body))
                .italic(message.isDeleted)
                .foregroundStyle(
                    message.isMine
                    ? Color(red: 0.16, green: 0.14, blue: 0.28)
                    : Color.primary
                )
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            shape.fill(
                message.isMine
                ? AnyShapeStyle(DS.Gradients.accent)
                : AnyShapeStyle(.ultraThinMaterial)
            )
            .overlay {
                shape.stroke(
                    LinearGradient(
                        colors: [.white.opacity(message.isMine ? 0.5 : 0.35), .white.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            }
            .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
        }
        .opacity(message.isPending && !message.isFailed ? 0.72 : 1)
        .frame(maxWidth: maxWidth, alignment: message.isMine ? .trailing : .leading)
        .accessibilityLabel("\(message.displayName): \(message.body)")
    }

    // MARK: Composer
    private var composer: some View {
        VStack(spacing: 8) {
            if let replyTo {
                HStack(spacing: 8) {
                    Image(systemName: "arrowshape.turn.up.left.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(DS.Colors.lavender)
                    Text(replyTo.displayName)
                        .font(DS.font(.caption, weight: .semibold))
                    Text(replyTo.body)
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        withAnimation(.snappy) { self.replyTo = nil }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel("Cancel reply")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .liquidGlass(in: Capsule())
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            HStack(alignment: .bottom, spacing: 10) {
                TextField("Message \(channel.name)…", text: $text, axis: .vertical)
                    .font(DS.font(.body))
                    .lineLimit(1...5)
                    .focused($composerFocused)
                    .textInputAutocapitalization(.sentences)
                    .onChange(of: text) { _, value in
                        if value.count > Config.maxMessageLength {
                            text = String(value.prefix(Config.maxMessageLength))
                        }
                    }

                Button {
                    send()
                } label: {
                    ZStack {
                        Circle()
                            .fill(isSendDisabled ? AnyShapeStyle(Color.primary.opacity(0.08)) : AnyShapeStyle(DS.Gradients.accent))
                        Image(systemName: isSending ? "ellipsis" : "arrow.up")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(isSendDisabled ? Color.secondary : Color(red: 0.16, green: 0.14, blue: 0.28))
                    }
                    .frame(width: 42, height: 42)
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(isSendDisabled)
                .accessibilityLabel("Send message")
            }
            .padding(.leading, 16)
            .padding(.trailing, 7)
            .padding(.vertical, 7)
            .liquidGlass(in: Capsule(style: .continuous), interactive: true)

            if text.count > 450 {
                Text("\(text.count)/\(Config.maxMessageLength)")
                    .font(DS.font(.caption2, weight: .semibold))
                    .foregroundStyle(text.count >= Config.maxMessageLength ? DS.Colors.danger : .secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 8)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, DS.Metrics.screenHorizontal)
        .padding(.top, 8)
        .padding(.bottom, keyboardUp ? 8 : 86)
        .background {
            LinearGradient(
                colors: [.clear, Color.primary.opacity(0.025)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.88), value: replyTo?.id)
        .animation(.spring(response: 0.3, dampingFraction: 0.9), value: keyboardUp)
    }

    private var isSendDisabled: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: Data
    private func loadInitial() async {
        isLoading = true
        do {
            let fetched = try await appState.fetchMessages(channelId: channel.id)
            messages = fetched
            hasMore = fetched.count >= 50
        } catch {
            appState.showToast(.error(AppError.from(error).localizedDescription))
        }
        isLoading = false
        await appState.markChannelRead(channel.id)
    }

    private func reloadLatest() async {
        do {
            let fetched = try await appState.fetchMessages(channelId: channel.id)
            messages = fetched
            if !fetched.isEmpty { hasMore = fetched.count >= 50 || hasMore }
            await appState.markChannelRead(channel.id)
        } catch {
            Log.debug("Chat refresh skipped: \(error.localizedDescription)")
        }
    }

    private func loadOlder() async {
        guard !isLoadingOlder, let oldest = messages.first?.createdAt else { return }
        isLoadingOlder = true
        do {
            let older = try await appState.fetchMessages(channelId: channel.id, before: oldest)
            let existing = Set(messages.map(\.id))
            messages = older.filter { !existing.contains($0.id) } + messages
            hasMore = older.count >= 50
        } catch {
            appState.showToast(.error(AppError.from(error).localizedDescription))
        }
        isLoadingOlder = false
    }

    private func send() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard text.count <= Config.maxMessageLength else {
            appState.showToast(.error("Messages are limited to \(Config.maxMessageLength) characters."))
            return
        }
        guard Date().timeIntervalSince(lastSentAt) >= Config.messageRateLimitSeconds else {
            appState.showToast(.error("Take a breath - one message per second."))
            return
        }

        let replyID = replyTo?.id
        let replyPreview = replyTo?.body
        let profile = appState.currentUser
        let optimistic = ChatMessage(
            id: UUID(),
            channelId: channel.id,
            userId: profile.id,
            username: profile.username,
            displayName: profile.displayName,
            avatarEmoji: profile.avatarEmoji,
            avatarColor: profile.avatarColor,
            body: trimmed,
            replyTo: replyID,
            replyPreview: replyPreview,
            createdAt: Date(),
            isMine: true,
            isPending: true
        )
        pending.append(optimistic)
        text = ""
        replyTo = nil
        lastSentAt = Date()
        Haptics.light()
        isSending = true
        Task {
            do {
                try await appState.sendChatMessage(channelId: channel.id, body: trimmed, replyTo: replyID)
                pending.removeAll { $0.id == optimistic.id }
                isSending = false
                await reloadLatest()
            } catch {
                isSending = false
                if let index = pending.firstIndex(where: { $0.id == optimistic.id }) {
                    pending[index].isPending = false
                    pending[index].isFailed = true
                }
                Haptics.error()
                appState.showToast(.error(AppError.from(error).localizedDescription))
            }
        }
    }

    private func retry(_ message: ChatMessage) {
        guard message.isFailed else { return }
        pending.removeAll { $0.id == message.id }
        text = message.body
        replyTo = message.replyTo.flatMap { id in messages.first(where: { $0.id == id }) }
        lastSentAt = .distantPast
        send()
    }

    private func delete(_ message: ChatMessage) async {
        if message.isPending {
            pending.removeAll { $0.id == message.id }
        } else {
            await appState.deleteChatMessage(id: message.id)
            messages.removeAll { $0.id == message.id }
        }
        deleteTarget = nil
        Haptics.medium()
    }

    private func report(_ reason: String) {
        guard let target = reportTarget else { return }
        reportTarget = nil
        Task { await appState.reportChatMessage(id: target.id, reason: reason) }
    }

    private func openProfile(for message: ChatMessage) {
        let profile = appState.profile(for: message.userId) ?? UserProfile(
            id: message.userId,
            username: message.username,
            displayName: message.displayName,
            avatarEmoji: message.avatarEmoji,
            avatarColor: message.avatarColor,
            weeklyGoalHours: 10,
            showOnLeaderboard: true,
            isAdmin: false,
            timezone: TimeZone.current.identifier,
            createdAt: Date()
        )
        Haptics.selection()
        selectedProfile = profile
    }

    private func shouldShowDay(_ message: ChatMessage, previous: ChatMessage?) -> Bool {
        guard let previous else { return true }
        return !Calendar.current.isDate(message.createdAt, inSameDayAs: previous.createdAt)
    }

    private func sameGroup(_ lhs: ChatMessage?, _ rhs: ChatMessage) -> Bool {
        guard let lhs else { return false }
        return lhs.userId == rhs.userId
            && lhs.isMine == rhs.isMine
            && Calendar.current.isDate(lhs.createdAt, inSameDayAs: rhs.createdAt)
            && abs(rhs.createdAt.timeIntervalSince(lhs.createdAt)) < 300
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        if animated {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) {
                proxy.scrollTo(bottomID, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(bottomID, anchor: .bottom)
        }
    }
}
