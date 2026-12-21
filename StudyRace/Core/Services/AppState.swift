import Foundation
import Observation
import SwiftUI
import Supabase

enum SignUpResult {
    case signedIn
    case confirmationPending
}

@MainActor
@Observable
final class AppState {
    static let shared = AppState()

    // MARK: - Session and identity
    private(set) var isBootstrapped = false
    private(set) var isSignedIn = false
    private(set) var authLoading = false
    private(set) var profile: UserProfile?
    private(set) var serverAllTimeSeconds: Int = 0

    var selectedTab: AppTab = .home
    var toast: ToastMessage?
    var hideTabBar = false
    var isOffline = false
    var isRefreshing = false
    var messagesRevision = 0
    private(set) var pendingSyncCount = 0
    private(set) var feedbackItems: [FeedbackItem] = []
    private(set) var isLoadingFeedback = false
    var lastFeedbackAt: Date? {
        get { defaults.object(forKey: Keys.lastFeedbackAt) as? Date }
        set { defaults.set(newValue, forKey: Keys.lastFeedbackAt) }
    }

    var latestVersion: AppVersionInfo?
    var updateSheetDismissedForVersion: String?

    // MARK: - Data
    private(set) var sessions: [StudySession] = []
    private(set) var subjects: [StudySubject] = []
    private(set) var friends: [Friend] = []
    private(set) var pendingRequests: [FriendRequest] = []
    private(set) var outgoingRequests: [FriendRequest] = []
    private(set) var leaderboard: [LeaderboardEntry] = []
    private(set) var channels: [ChatChannel] = []
    private(set) var channelSummaries: [ChannelSummary] = []
    private(set) var announcements: [Announcement] = []
    private(set) var blocks: [BlockedUser] = []
    private(set) var reportRows: [MessageReport] = []
    private(set) var knownProfiles: [UUID: UserProfile] = [:]
    private(set) var announcementUnreadCount = 0
    private(set) var lastReads: [UUID: Date] = [:]
    private(set) var leaderboardScope: LeaderboardScope = .friends
    private(set) var leaderboardPeriod: LeaderboardPeriod = .weekly

    // MARK: - Settings
    var themeRaw: String {
        didSet { defaults.set(themeRaw, forKey: Keys.theme) }
    }
    var notificationsEnabled: Bool {
        didSet {
            defaults.set(notificationsEnabled, forKey: Keys.notifications)
            applyNotificationSettings()
        }
    }
    var dailyReminderHour: Int {
        didSet {
            defaults.set(dailyReminderHour, forKey: Keys.reminderHour)
            applyNotificationSettings()
        }
    }
    var dailyReminderMinute: Int {
        didSet {
            defaults.set(dailyReminderMinute, forKey: Keys.reminderMinute)
            applyNotificationSettings()
        }
    }
    var performanceModeRaw: String {
        didSet { defaults.set(performanceModeRaw, forKey: Keys.performanceMode) }
    }

    // MARK: - Dependencies
    private let supabase = SupabaseService.shared
    private let persistence = PersistenceService.shared
    private let notifications = NotificationService.shared
    private let network = NetworkMonitor.shared
    private let defaults = UserDefaults.standard

    private var realtimeChannel: RealtimeChannelV2?
    private var realtimeSubscriptions: [RealtimeSubscription] = []
    private var messagesRefreshTask: Task<Void, Never>?
    private var socialRefreshTask: Task<Void, Never>?
    private var announcementsRefreshTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var didLoad = false

    private enum Keys {
        static let theme = "studyrace.theme"
        static let notifications = "studyrace.notificationsEnabled"
        static let reminderHour = "studyrace.reminderHour"
        static let reminderMinute = "studyrace.reminderMinute"
        static let announcementSeen = "studyrace.announcementsSeenAt"
        static let notifiedVersion = "studyrace.notifiedVersion"
        static let askedNotifications = "studyrace.notificationsAsked"
        static let timezone = "studyrace.lastSyncedTimezone"
        static let profileCache = "studyrace.cachedProfile"
        static let performanceMode = "studyrace.performanceMode"
        static let lastFeedbackAt = "studyrace.lastFeedbackAt"
    }

    private init() {
        themeRaw = defaults.string(forKey: Keys.theme) ?? "system"
        notificationsEnabled = defaults.object(forKey: Keys.notifications) as? Bool ?? true
        dailyReminderHour = defaults.object(forKey: Keys.reminderHour) as? Int ?? 19
        dailyReminderMinute = defaults.object(forKey: Keys.reminderMinute) as? Int ?? 0
        performanceModeRaw = defaults.string(forKey: Keys.performanceMode) ?? PerformanceMode.auto.rawValue
        network.start()
        isOffline = !network.isOnline
    }

    var performanceMode: PerformanceMode {
        get { PerformanceMode(rawValue: performanceModeRaw) ?? .auto }
        set { performanceModeRaw = newValue.rawValue }
    }

    var reduceEffects: Bool {
        switch performanceMode {
        case .high: return false
        case .batterySaver: return true
        case .auto:
            return ProcessInfo.processInfo.isLowPowerModeEnabled || ProcessInfo.processInfo.thermalState == .serious || ProcessInfo.processInfo.thermalState == .critical
        }
    }

    // MARK: - Computed
    var currentUserId: UUID? { profile?.id ?? supabase.currentUserId }
    var isAdmin: Bool { profile?.isAdmin ?? false }
    var currentUser: UserProfile { profile ?? .empty }
    var configMissing: Bool { !Config.isConfigured }
    var colorScheme: ColorScheme? {
        switch themeRaw {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var isUpdateAvailable: Bool {
        guard let latestVersion else { return false }
        return VersionCompare.isNewer(latestVersion.latestVersion, than: Config.appVersion)
    }

    var forceUpdateRequired: Bool {
        guard let latestVersion, isUpdateAvailable else { return false }
        return latestVersion.forceUpdate
            || VersionCompare.isNewer(latestVersion.minVersion, than: Config.appVersion)
    }

    var shouldPresentUpdateSheet: Bool {
        isUpdateAvailable && !forceUpdateRequired && updateSheetDismissedForVersion != latestVersion?.latestVersion
    }

    var unreadChatTotal: Int {
        channelSummaries.reduce(0) { $0 + $1.unreadCount }
    }

    /// Sessions merged with the currently running timer (live), so totals update everywhere.
    var sessionsForDisplay: [StudySession] {
        var base = sessions
        guard let live = TimerStore.shared.liveSessionSnapshot() else { return base }
        if let idx = base.firstIndex(where: { $0.id == live.id }) {
            base[idx] = live
        } else {
            base.insert(live, at: 0)
        }
        return base.sorted { $0.startedAt > $1.startedAt }
    }

    var totalSecondsAllTime: Int {
        let local = sessionsForDisplay.reduce(0) { $0 + $1.durationSeconds }
        // If server total is higher (other devices) use it, but also ensure running session's
        // unsynced delta isn't lost.
        let runningExtra: Int = {
            guard let live = TimerStore.shared.liveSessionSnapshot() else { return 0 }
            let saved = sessions.first(where: { $0.id == live.id })?.durationSeconds ?? 0
            return max(live.durationSeconds - saved, 0)
        }()
        return max(local, serverAllTimeSeconds + runningExtra)
    }

    var totalHoursAllTime: Double { Double(totalSecondsAllTime) / 3600.0 }
    var currentTier: MedalTier { MedalTier.tier(forTotalHours: totalHoursAllTime) }
    var nextTier: MedalTier? { MedalTier.nextTier(forTotalHours: totalHoursAllTime) }

    var totalSecondsToday: Int {
        let start = Calendar.current.startOfDay(for: Date())
        return sessionsForDisplay.filter { $0.startedAt >= start }.reduce(0) { $0 + $1.durationSeconds }
    }

    var totalSecondsThisWeek: Int {
        let calendar = Calendar.current
        guard let start = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return 0 }
        return sessionsForDisplay.filter { $0.startedAt >= start }.reduce(0) { $0 + $1.durationSeconds }
    }

    var todayHours: Int { totalSecondsToday / 3600 }

    var weeklyGoalProgress: Double {
        let goal = profile?.weeklyGoalHours ?? 10
        guard goal > 0 else { return 0 }
        return min(Double(totalSecondsThisWeek) / (goal * 3600), 1)
    }

    var streakDays: Int {
        let calendar = Calendar.current
        let days = Set(sessions.map { calendar.startOfDay(for: $0.startedAt) })
        guard !days.isEmpty else { return 0 }
        var streak = 0
        var day = calendar.startOfDay(for: Date())
        if !days.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day), days.contains(yesterday) else {
                return 0
            }
            day = yesterday
        }
        while days.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    var powerHourCount: Int {
        let grouped = Dictionary(grouping: sessions) { Calendar.current.startOfDay(for: $0.startedAt) }
        return grouped.values.filter { day in
            day.reduce(0) { $0 + $1.durationSeconds } >= 3600
        }.count
    }

    // MARK: - Bootstrap
    var passwordRecoveryPending = false

    func handleAuthCallback(_ url: URL) async {
        guard url.scheme?.lowercased() == "studyrace" else { return }
        do {
            _ = try await supabase.handleAuthCallback(url: url)
            let raw = url.absoluteString.lowercased()
            if raw.contains("type=recovery") || raw.contains("reset") {
                passwordRecoveryPending = true
            }
            isBootstrapped = false
            didLoad = false
            await bootstrap()
        } catch {
            Log.error("Auth callback failed: \(error.localizedDescription)")
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    func completePasswordReset(newPassword: String) async throws {
        let clean = newPassword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 6 else { throw AppError.validation("Password must be at least 6 characters.") }
        try await supabase.updatePassword(clean)
        passwordRecoveryPending = false
        showToast(.success("Password updated. You're signed in.", icon: "checkmark.circle.fill"))
        isBootstrapped = false
        didLoad = false
        await bootstrap()
    }

    func cancelPasswordRecovery() {
        passwordRecoveryPending = false
    }

    func bootstrap() async {
        guard !isBootstrapped else { return }
        guard Config.isConfigured else {
            isBootstrapped = true
            return
        }

        network.start()
        isOffline = !network.isOnline

        do {
            _ = try await supabase.client?.auth.session
        } catch {
            Log.debug("No stored Supabase session: \(error.localizedDescription)")
        }

        guard let userId = supabase.currentUserId else {
            isBootstrapped = true
            return
        }

        await finishSignIn(userId: userId)
        isBootstrapped = true
    }

    private func finishSignIn(userId: UUID) async {
        authLoading = true
        defer { authLoading = false }

        do {
            let fetched = try await supabase.fetchProfile(id: userId)
            profile = fetched
            isSignedIn = true
            knownProfiles[fetched.id] = fetched
            cacheProfile(fetched)
            await syncTimezoneIfNeeded(fetched)
            await refreshAll()
            await setupRealtime()
            await TimerStore.shared.restoreOnLaunchOrForeground()
        } catch {
            Log.error("Profile load failed: \(error.localizedDescription)")
            // A stored session should survive temporary connectivity loss. Only
            // clear it when the server explicitly rejects the profile.
            if !network.isOnline, let cached = cachedProfile(), cached.id == userId {
                profile = cached
                isSignedIn = true
                knownProfiles[cached.id] = cached
                await refreshAll()
                await TimerStore.shared.restoreOnLaunchOrForeground()
                showToast(.error("Offline - showing saved data.", icon: "icloud.slash"))
                return
            }
            await supabase.signOut()
            clearUserState()
            showToast(.error("We couldn't load your profile. Please sign in again."))
        }
    }

    private func cacheProfile(_ profile: UserProfile) {
        guard let data = try? JSONEncoder().encode(profile) else { return }
        defaults.set(data, forKey: Keys.profileCache)
    }

    private func cachedProfile() -> UserProfile? {
        guard let data = defaults.data(forKey: Keys.profileCache) else { return nil }
        return try? JSONDecoder().decode(UserProfile.self, from: data)
    }

    // MARK: - Auth
    func signIn(email: String, password: String) async throws {
        authLoading = true
        defer { authLoading = false }
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard cleanEmail.contains("@"), cleanEmail.contains(".") else {
            throw AppError.validation("Please enter a valid email address.")
        }
        guard !password.isEmpty else {
            throw AppError.validation("Please enter your password.")
        }
        do {
            try await supabase.signIn(email: cleanEmail, password: password)
        } catch {
            throw AppError.auth(friendlyAuthMessage(error))
        }
        guard let userId = supabase.currentUserId else {
            throw AppError.auth("Sign in did not return a session. Please try again.")
        }
        await finishSignIn(userId: userId)
    }

    func signUp(
        email: String,
        password: String,
        username: String,
        displayName: String,
        emoji: String,
        color: String,
        goalHours: Double
    ) async throws -> SignUpResult {
        authLoading = true
        defer { authLoading = false }

        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDisplayName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)

        guard cleanEmail.contains("@"), cleanEmail.contains(".") else {
            throw AppError.validation("Please enter a valid email address.")
        }
        guard password.count >= 8 else {
            throw AppError.validation("Your password needs at least 8 characters.")
        }
        guard isValidUsername(cleanUsername) else {
            throw AppError.validation("Usernames are 3–20 characters, using letters, numbers and underscores.")
        }
        guard !cleanDisplayName.isEmpty else {
            throw AppError.validation("Please add a display name.")
        }
        guard goalHours >= 1, goalHours <= 80 else {
            throw AppError.validation("Weekly goals can be between 1 and 80 hours.")
        }
        guard try await supabase.usernameIsAvailable(cleanUsername) else {
            throw AppError.validation("That username is already taken. Try another one.")
        }

        do {
            let created = try await supabase.signUp(
                email: cleanEmail,
                password: password,
                username: cleanUsername,
                displayName: cleanDisplayName,
                emoji: emoji,
                color: color,
                goalHours: goalHours
            )
            if created, let userId = supabase.currentUserId {
                await finishSignIn(userId: userId)
                return .signedIn
            }
            return .confirmationPending
        } catch {
            throw AppError.auth(friendlyAuthMessage(error))
        }
    }

    func resetPassword(email: String) async throws {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard cleanEmail.contains("@") else {
            throw AppError.validation("Please enter the email for your account.")
        }
        do {
            try await supabase.resetPassword(email: cleanEmail)
            showToast(.success("Password reset email sent.", icon: "envelope.badge.fill"))
        } catch {
            throw AppError.auth(friendlyAuthMessage(error))
        }
    }

    func signOut() async {
        await teardownRealtime()
        await supabase.signOut()
        persistence.deleteAll()
        clearUserState()
        showToast(.success("Signed out."))
    }

    func deleteAccount() async throws {
        let userId = currentUserId
        do {
            if let userId {
                await supabase.removeAllUserStorageFiles(userId: userId)
            }
            try await supabase.deleteAccount()
        } catch {
            throw AppError.server("We couldn't delete your account. \(error.localizedDescription)")
        }
        await teardownRealtime()
        persistence.deleteAll()
        clearUserState()
        showToast(.success("Your account has been deleted."))
    }

    private func clearUserState() {
        profile = nil
        isSignedIn = false
        sessions = []
        subjects = []
        friends = []
        pendingRequests = []
        outgoingRequests = []
        leaderboard = []
        channels = []
        channelSummaries = []
        knownProfiles = [:]
        blocks = []
        announcements = []
        announcementUnreadCount = 0
        lastReads = [:]
        serverAllTimeSeconds = 0
        pendingSyncCount = 0
        latestVersion = nil
        didLoad = false
        defaults.removeObject(forKey: Keys.profileCache)
        selectedTab = .home
    }

    private func friendlyAuthMessage(_ error: Error) -> String {
        let text = error.localizedDescription.lowercased()
        if text.contains("invalid login") || text.contains("invalid credentials") {
            return "That email and password don't match. Please try again."
        }
        if text.contains("already registered") || text.contains("already exists") {
            return "An account with this email already exists. Try signing in."
        }
        if text.contains("email not confirmed") {
            return "Please confirm your email first, then sign in."
        }
        if text.contains("network") || text.contains("offline") {
            return "We couldn't reach the server. Check your connection and try again."
        }
        return error.localizedDescription
    }

    private func isValidUsername(_ value: String) -> Bool {
        guard value.count >= 3, value.count <= 20 else { return false }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_")
        return value.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    // MARK: - Refresh
    func refreshAll() async {
        guard isSignedIn, !isRefreshing, let userId = currentUserId else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        isOffline = !network.isOnline

        if !didLoad {
            didLoad = true
            await loadProfile()
            await loadSubjects()
            await loadBlocks()
        }

        await syncPendingSessions()
        pendingSyncCount = persistence.allPendingCount()
        await loadSessions(userId: userId)
        await loadLeaderboard(scope: leaderboardScope, period: leaderboardPeriod, animated: false)
        await loadFriends()
        await loadChannels()
        await loadAnnouncements()
        await checkForUpdates()
        await checkStreakReminder()

        if !notificationsEnabled {
            applyNotificationSettings()
        }
    }

    func handleForeground() async {
        isOffline = !network.isOnline
        guard isSignedIn else { return }
        await TimerStore.shared.handleBecameActive()
        await refreshAll()
        await teardownRealtime()
        await setupRealtime()
        await scheduleBackgroundRefresh()
    }

    func handleBackground() {
        // Don't cancel the timer-end notification here; the running timer owns it.
        Task { await TimerStore.shared.handleEnteredBackground() }
        Task { await teardownRealtime() }
        Task { await scheduleBackgroundRefresh() }
    }

    private func scheduleBackgroundRefresh() async {
        BackgroundRefresh.schedule()
    }

    /// Work performed by BGAppRefreshTask. Keeps version, announcements and offline sessions fresh.
    func backgroundRefresh() async {
        guard Config.isConfigured else { return }
        if !isBootstrapped { await bootstrap() }
        guard isSignedIn else { return }
        isOffline = !network.isOnline
        await syncPendingSessions()
        await checkForUpdates()
        await loadAnnouncements()
        await scheduleBackgroundRefresh()
    }

    // MARK: - Rules
    var needsRulesAcceptance: Bool {
        guard isSignedIn, let profile else { return false }
        return profile.rulesAcceptedVersion < CommunityRules.version
    }

    func acceptCommunityRules() async {
        do {
            try await supabase.acceptCommunityRules(version: CommunityRules.version)
            if var p = profile {
                p.rulesAcceptedVersion = CommunityRules.version
                p.rulesAcceptedAt = Date()
                profile = p
                knownProfiles[p.id] = p
                cacheProfile(p)
            }
            showToast(.success("Welcome to StudyRace.", icon: "heart.fill"))
        } catch {
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    func declineCommunityRules() async {
        await signOut()
    }

    // MARK: - Feedback
    func submitFeedback(category: FeedbackCategory, message: String, rating: Int?) async throws {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3, trimmed.count <= 1000 else {
            throw AppError.validation("Feedback must be between 3 and 1000 characters.")
        }
        if let last = lastFeedbackAt, Date().timeIntervalSince(last) < 60 {
            throw AppError.validation("Please wait a minute before sending more feedback.")
        }
        try await supabase.submitFeedback(
            category: category,
            message: trimmed,
            rating: rating,
            platform: "ios",
            appVersion: Config.appVersion
        )
        lastFeedbackAt = Date()
    }

    func loadFeedbackInbox() async {
        guard isAdmin else { return }
        isLoadingFeedback = true
        defer { isLoadingFeedback = false }
        do {
            feedbackItems = try await supabase.fetchFeedback(limit: 100)
        } catch {
            Log.error("Feedback load failed: \(error.localizedDescription)")
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    // MARK: - Profile and subjects
    private func loadProfile() async {
        guard let userId = currentUserId else { return }
        do {
            let fetched = try await supabase.fetchProfile(id: userId)
            profile = fetched
            knownProfiles[fetched.id] = fetched
            await syncTimezoneIfNeeded(fetched)
        } catch {
            Log.error("Profile refresh failed: \(error.localizedDescription)")
        }
    }

    private func syncTimezoneIfNeeded(_ fetched: UserProfile) async {
        let timezone = TimeZone.current.identifier
        guard fetched.timezone != timezone, defaults.string(forKey: Keys.timezone) != timezone else { return }
        var updated = fetched
        updated.timezone = timezone
        do {
            try await supabase.updateProfile(updated)
            profile = updated
            knownProfiles[updated.id] = updated
            defaults.set(timezone, forKey: Keys.timezone)
        } catch {
            Log.debug("Timezone sync skipped: \(error.localizedDescription)")
        }
    }

    private func loadSubjects() async {
        guard let userId = currentUserId else { return }
        do {
            subjects = try await supabase.fetchSubjects(userId: userId)
        } catch {
            Log.error("Subjects load failed: \(error.localizedDescription)")
        }
    }

    func addSubject(name: String, emoji: String, colorHex: String) async throws {
        guard let userId = currentUserId else { throw AppError.notSignedIn }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AppError.validation("Give your subject a name.") }
        let subject = StudySubject(id: UUID(), name: trimmed, emoji: emoji, colorHex: colorHex)
        do {
            try await supabase.createSubject(subject, userId: userId)
            subjects.append(subject)
        } catch {
            throw AppError.from(error)
        }
    }

    func updateProfile(_ updated: UserProfile) async throws {
        guard let current = profile, updated.id == current.id else { throw AppError.notSignedIn }
        do {
            try await supabase.updateProfile(updated)
            profile = updated
            knownProfiles[updated.id] = updated
            cacheProfile(updated)
        } catch {
            throw AppError.from(error)
        }
    }

    func uploadAvatar(imageData: Data) async throws {
        guard var current = profile else { throw AppError.notSignedIn }
        let previousURL = current.avatarURL
        let newURL = try await supabase.uploadAvatar(data: imageData, userId: current.id)
        do {
            try await supabase.updateAvatarURL(newURL)
        } catch {
            // Best effort cleanup of the newly uploaded file if profile update fails.
            if let path = SupabaseService.storagePath(fromPublicURL: newURL, bucket: "avatars") {
                await supabase.removeStorageFiles(bucket: "avatars", paths: [path])
            }
            throw AppError.from(error)
        }
        current.avatarURL = newURL
        profile = current
        knownProfiles[current.id] = current
        cacheProfile(current)
        if let oldPath = SupabaseService.storagePath(fromPublicURL: previousURL, bucket: "avatars"),
           oldPath != SupabaseService.storagePath(fromPublicURL: newURL, bucket: "avatars") {
            await supabase.removeStorageFiles(bucket: "avatars", paths: [oldPath])
        }
    }

    func removeAvatar() async throws {
        guard var current = profile else { throw AppError.notSignedIn }
        let previousURL = current.avatarURL
        try await supabase.updateAvatarURL(nil)
        current.avatarURL = nil
        profile = current
        knownProfiles[current.id] = current
        cacheProfile(current)
        if let oldPath = SupabaseService.storagePath(fromPublicURL: previousURL, bucket: "avatars") {
            await supabase.removeStorageFiles(bucket: "avatars", paths: [oldPath])
        }
    }

    func setShowOnLeaderboard(_ value: Bool) async {
        guard var updated = profile else { return }
        updated.showOnLeaderboard = value
        do {
            try await supabase.updateProfile(updated)
            profile = updated
            knownProfiles[updated.id] = updated
            cacheProfile(updated)
            showToast(.success(value ? "You're on the global board." : "You're hidden from the global board."))
            await loadLeaderboard(scope: leaderboardScope, period: leaderboardPeriod, animated: false)
        } catch {
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    // MARK: - Sessions
    private func loadSessions(userId: UUID) async {
        let pending = persistence.pendingSessions(for: userId)
        do {
            let remote = try await supabase.fetchSessions(userId: userId)
            persistence.insertIfMissing(remote)
            let pendingIDs = Set(pending.map(\.id))
            let merged = remote.filter { !pendingIDs.contains($0.id) } + pending
            sessions = merged.sorted { $0.startedAt > $1.startedAt }
        } catch {
            Log.error("Sessions load failed: \(error.localizedDescription)")
            sessions = persistence.fetchSessions(for: userId)
        }
    }

    func refreshSessions() async {
        guard let userId = currentUserId else { return }
        await loadSessions(userId: userId)
    }

    func saveCompletedSession(
        subject: StudySubject?,
        startedAt: Date,
        endedAt: Date,
        durationSeconds: Int,
        mode: TimerMode
    ) async {
        guard let userId = currentUserId else { return }
        let clamped = min(max(durationSeconds, Config.minimumSessionSeconds), Config.maximumSessionSeconds)
        guard durationSeconds >= Config.minimumSessionSeconds else {
            showToast(.error("Sessions shorter than a minute aren't saved."))
            return
        }
        let session = StudySession(
            id: UUID(),
            userId: userId,
            subjectId: subject?.id,
            subjectName: subject?.name ?? "General Study",
            subjectEmoji: subject?.emoji ?? "📚",
            startedAt: startedAt,
            endedAt: endedAt,
            durationSeconds: clamped,
            mode: mode
        )
        let tierBefore = currentTier
        sessions.insert(session, at: 0)
        persistence.saveSession(session, synced: false)
        pendingSyncCount = persistence.allPendingCount()

        if network.isOnline {
            do {
                try await supabase.uploadSession(session)
                persistence.markSynced(ids: [session.id])
                pendingSyncCount = persistence.allPendingCount()
                showToast(.success("Session saved. Nice focus!"))
            } catch {
                Log.error("Session upload failed: \(error.localizedDescription)")
                showToast(.error("Offline - will sync", icon: "icloud.slash"))
            }
        } else {
            showToast(.error("Offline - will sync", icon: "icloud.slash"))
        }

        await supabase.setLiveStatusSafe(isStudying: false)
        await loadLeaderboard(scope: leaderboardScope, period: leaderboardPeriod, animated: true)
        await loadFriends()

        let tierAfter = currentTier
        if tierAfter.rawValue > tierBefore.rawValue {
            Haptics.success()
            showToast(.success("New medal unlocked: \(tierAfter.name)!", icon: "medal.fill"))
        }
    }

    func syncPendingSessions() async {
        guard let userId = currentUserId, network.isOnline else { return }
        let pending = persistence.pendingSessions(for: userId)
        guard !pending.isEmpty else { return }
        var synced: [UUID] = []
        for session in pending {
            do {
                try await supabase.uploadSession(session)
                synced.append(session.id)
            } catch {
                Log.debug("Pending session sync paused: \(error.localizedDescription)")
                break
            }
        }
        if !synced.isEmpty {
            persistence.markSynced(ids: synced)
            pendingSyncCount = persistence.allPendingCount()
            Log.info("Synced \(synced.count) offline session(s).")
        }
    }

    func refreshAfterSessionSave() async {
        guard let userId = currentUserId else { return }
        await syncPendingSessions()
        pendingSyncCount = persistence.allPendingCount()
        await loadSessions(userId: userId)
        await loadLeaderboard(scope: leaderboardScope, period: leaderboardPeriod, animated: true)
        await loadFriends()
    }

    func refreshTotalsLight() async {
        guard let userId = currentUserId else { return }
        sessions = persistence.fetchSessions(for: userId)
        pendingSyncCount = persistence.allPendingCount()
    }

    // MARK: - Live status
    func setStudying(subject: StudySubject?) async {
        await supabase.setLiveStatusSafe(
            isStudying: true,
            subjectName: subject?.name ?? "Studying",
            subjectEmoji: subject?.emoji ?? "📚"
        )
    }

    func setNotStudying() async {
        await supabase.setLiveStatusSafe(isStudying: false)
    }

    // MARK: - Leaderboard
    func loadLeaderboard(scope: LeaderboardScope, period: LeaderboardPeriod, animated: Bool = true) async {
        guard isSignedIn else { return }
        leaderboardScope = scope
        leaderboardPeriod = period
        do {
            let rows = try await supabase.fetchLeaderboard(scope: scope, period: period)
            if animated {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.82)) {
                    leaderboard = rows
                }
            } else {
                leaderboard = rows
            }
            if period == .allTime, let me = currentUserId,
               let mine = rows.first(where: { $0.userId == me }) {
                serverAllTimeSeconds = mine.totalSeconds
            }
        } catch {
            Log.error("Leaderboard load failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Friends
    private func loadFriends() async {
        guard let userId = currentUserId else { return }
        do {
            let links = try await supabase.fetchFriendLinks()
            let otherIDs = links.compactMap { link -> UUID? in
                link.requester_id == userId ? link.addressee_id : link.requester_id
            }
            let profiles = try await supabase.fetchProfiles(ids: Array(Set(otherIDs)))
            mergeProfiles(profiles)
            let profileMap = Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0) })
            let live = (try? await supabase.fetchLiveStatus(ids: Array(Set(otherIDs + [userId])))) ?? []
            let liveMap = Dictionary(uniqueKeysWithValues: live.map { ($0.user_id, $0) })
            let friendTotals = (try? await supabase.fetchLeaderboard(scope: .friends, period: .weekly)) ?? []
            let totalMap = Dictionary(uniqueKeysWithValues: friendTotals.map { ($0.userId, $0.totalSeconds) })

            var accepted: [Friend] = []
            var incoming: [FriendRequest] = []
            var outgoing: [FriendRequest] = []

            for link in links {
                let otherID = link.requester_id == userId ? link.addressee_id : link.requester_id
                guard let otherProfile = profileMap[otherID] else { continue }
                switch link.status {
                case "accepted":
                    let status = liveMap[otherID]
                    accepted.append(
                        Friend(
                            profile: otherProfile,
                            isStudying: status?.is_studying ?? false,
                            studyingSubject: status?.subject_name,
                            totalSecondsThisWeek: totalMap[otherID] ?? 0
                        )
                    )
                case "pending":
                    if link.addressee_id == userId {
                        incoming.append(FriendRequest(id: link.id, profile: otherProfile, createdAt: link.created_at, isIncoming: true))
                    } else {
                        outgoing.append(FriendRequest(id: link.id, profile: otherProfile, createdAt: link.created_at, isIncoming: false))
                    }
                default:
                    break
                }
            }

            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                friends = accepted.sorted { $0.totalSecondsThisWeek > $1.totalSecondsThisWeek }
                pendingRequests = incoming
                outgoingRequests = outgoing
            }
        } catch {
            Log.error("Friends load failed: \(error.localizedDescription)")
        }
    }

    func refreshFriends() async {
        await loadFriends()
    }

    func searchPeople(_ query: String) async throws -> [UserProfile] {
        guard let userId = currentUserId else { throw AppError.notSignedIn }
        let results = try await supabase.searchProfiles(query: query, excluding: userId)
        mergeProfiles(results)
        return results
    }

    func sendFriendRequest(to userId: UUID) async throws {
        do {
            let created = try await supabase.sendFriendRequest(toUserId: userId)
            if created {
                showToast(.success("Friend request sent."))
                await loadFriends()
            } else {
                showToast(.error("You're already connected with this person."))
            }
        } catch {
            throw AppError.from(error)
        }
    }

    func respond(to request: FriendRequest, accept: Bool) async {
        do {
            try await supabase.respondToRequest(id: request.id, accept: accept)
            Haptics.success()
            await loadFriends()
            showToast(.success(accept ? "Friend added." : "Request declined."))
        } catch {
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    func sendNudge(to userId: UUID) async {
        do {
            try await supabase.sendNudge(toUserId: userId, message: "Ready for a study sprint?")
            Haptics.success()
            showToast(.success("Nudge sent!", icon: "hand.wave.fill"))
        } catch {
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    // MARK: - Chat
    private func loadChannels() async {
        guard isSignedIn else { return }
        do {
            let fetched = try await supabase.fetchChannels()
            let reads = (try? await supabase.fetchLastReads()) ?? []
            var readMap: [UUID: Date] = [:]
            for read in reads { readMap[read.channel_id] = read.last_read_at }
            let recent = (try? await supabase.fetchRecentMessages(limit: 400)) ?? []
            let authorIDs = Array(Set(recent.map(\.user_id)))
            if !authorIDs.isEmpty {
                // The chat DTOs carry no join; fetch only authors we don't know yet.
                let missing = authorIDs.filter { knownProfiles[$0] == nil }
                if !missing.isEmpty, let profiles = try? await supabase.fetchProfiles(ids: missing) {
                    mergeProfiles(profiles)
                }
            }
            applyChannels(fetched, recent: recent, reads: readMap)
        } catch {
            Log.error("Channels load failed: \(error.localizedDescription)")
        }
    }

    private func applyChannels(_ fetched: [ChatChannel], recent: [MessageRow], reads: [UUID: Date]) {
        lastReads = reads
        channels = fetched.sorted { $0.sortOrder < $1.sortOrder }
        let me = currentUserId
        let summaries = channels.map { channel -> ChannelSummary in
            let messages = recent
                .filter { $0.channel_id == channel.id && !$0.is_deleted && !isBlocked($0.user_id) }
                .sorted { $0.created_at < $1.created_at }
            let last = messages.last
            let readAt = reads[channel.id] ?? .distantPast
            let unread = messages.filter { $0.user_id != me && $0.created_at > readAt }.count
            let lastMessage = last.map { row in
                makeMessage(row, replyPreview: nil)
            }
            return ChannelSummary(channel: channel, lastMessage: lastMessage, unreadCount: unread)
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) {
            channelSummaries = summaries
        }
    }

    private func makeMessage(_ row: MessageRow, replyPreview: String?) -> ChatMessage {
        let author = knownProfiles[row.user_id]
        let kind = MessageKind(rawValue: row.kind ?? "text") ?? .text
        return ChatMessage(
            id: row.id,
            channelId: row.channel_id,
            userId: row.user_id,
            username: author?.username ?? "studier",
            displayName: author?.displayName ?? "Studier",
            avatarEmoji: author?.avatarEmoji ?? "🌟",
            avatarColor: author?.avatarColor ?? "#B8A9F0",
            avatarURL: author?.avatarURL,
            body: row.is_deleted ? "This message was deleted" : row.body,
            kind: row.is_deleted ? .text : kind,
            audioURL: row.is_deleted ? nil : row.audio_url,
            audioDurationMs: row.audio_duration_ms,
            replyTo: row.reply_to,
            replyPreview: replyPreview,
            createdAt: row.created_at,
            isMine: row.user_id == currentUserId,
            isDeleted: row.is_deleted
        )
    }

    func fetchMessages(channelId: UUID, before: Date? = nil) async throws -> [ChatMessage] {
        do {
            let rows = try await supabase.fetchMessages(channelId: channelId, before: before, limit: 50)
            let authorIDs = Array(Set(rows.map(\.user_id)))
            let missing = authorIDs.filter { knownProfiles[$0] == nil }
            if !missing.isEmpty {
                let profiles = try await supabase.fetchProfiles(ids: missing)
                mergeProfiles(profiles)
            }
            let replyIDs = Array(Set(rows.compactMap(\.reply_to))).filter { replyID in
                !rows.contains(where: { $0.id == replyID })
            }
            var replyMap: [UUID: String] = [:]
            if !replyIDs.isEmpty, let replies = try? await supabase.fetchMessages(ids: replyIDs) {
                for reply in replies { replyMap[reply.id] = reply.body }
            }
            for row in rows {
                if replyMap[row.id] == nil, let replyID = row.reply_to,
                   let parent = rows.first(where: { $0.id == replyID }) {
                    replyMap[row.id] = parent.body
                }
            }
            return rows
                .filter { !isBlocked($0.user_id) }
                .map { makeMessage($0, replyPreview: $0.reply_to.flatMap { replyMap[$0] }) }
                .sorted { $0.createdAt < $1.createdAt }
        } catch {
            throw AppError.from(error)
        }
    }

    @discardableResult
    func sendChatMessage(channelId: UUID, body: String, replyTo: UUID?) async throws -> UUID {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AppError.validation("Write a message first.") }
        guard trimmed.count <= Config.maxMessageLength else {
            throw AppError.validation("Messages are limited to \(Config.maxMessageLength) characters.")
        }
        do {
            let id = try await supabase.sendMessage(channelId: channelId, body: trimmed, replyTo: replyTo)
            await refreshChannelPreviewsSoon()
            return id
        } catch {
            throw AppError.from(error)
        }
    }

    @discardableResult
    func sendVoiceMessage(channelId: UUID, audioData: Data, durationMs: Int, replyTo: UUID?) async throws -> UUID {
        guard let userId = currentUserId else { throw AppError.notSignedIn }
        do {
            let url = try await supabase.uploadVoice(data: audioData, userId: userId)
            let id = try await supabase.sendVoiceMessage(channelId: channelId, audioURL: url, durationMs: durationMs, replyTo: replyTo)
            await refreshChannelPreviewsSoon()
            return id
        } catch {
            throw AppError.from(error)
        }
    }

    func deleteChatMessage(id: UUID) async {
        do {
            try await supabase.softDeleteMessage(id: id)
            messagesRevision += 1
            await refreshChannelPreviewsSoon()
            showToast(.success("Message deleted."))
        } catch {
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    func reportChatMessage(id: UUID, reason: String) async {
        do {
            try await supabase.reportMessage(id: id, reason: reason)
            Haptics.success()
            showToast(.success("Thanks. Our team will review it.", icon: "flag.fill"))
        } catch {
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    func markChannelRead(_ channelId: UUID) async {
        let now = Date()
        lastReads[channelId] = now
        if let index = channelSummaries.firstIndex(where: { $0.channel.id == channelId }) {
            channelSummaries[index].unreadCount = 0
        }
        try? await supabase.markChannelRead(channelId: channelId, at: now)
    }

    func refreshChannelPreviewsSoon() async {
        guard isSignedIn else { return }
        try? await Task.sleep(for: .milliseconds(250))
        await loadChannels()
    }

    func refreshChat() async {
        await loadBlocks()
        await loadChannels()
    }

    func isFriend(_ userId: UUID) -> Bool {
        friends.contains { $0.profile.id == userId }
    }

    func fetchProfileStats(userId: UUID) async -> Int {
        (try? await supabase.fetchProfileStats(userId: userId)) ?? 0
    }

    func profile(for userId: UUID) -> UserProfile? {
        if userId == profile?.id { return profile }
        return knownProfiles[userId]
    }

    private func mergeProfiles(_ profiles: [UserProfile]) {
        for item in profiles { knownProfiles[item.id] = item }
    }

    // MARK: - Blocks
    private func loadBlocks() async {
        guard isSignedIn else { return }
        do {
            let rows = try await supabase.fetchBlocks()
            let ids = rows.map(\.blocked_id)
            let profiles = try await supabase.fetchProfiles(ids: ids)
            mergeProfiles(profiles)
            let profileMap = Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0) })
            blocks = rows.compactMap { row in
                guard let blocked = profileMap[row.blocked_id] else { return nil }
                return BlockedUser(profile: blocked, blockedAt: row.created_at)
            }
            // Apply blocks to already-loaded chat immediately.
            channelSummaries = channelSummaries.map { summary in
                var copy = summary
                if let last = copy.lastMessage, isBlocked(last.userId) {
                    copy.lastMessage = nil
                }
                return copy
            }
        } catch {
            Log.error("Blocks load failed: \(error.localizedDescription)")
        }
    }

    func isBlocked(_ userId: UUID) -> Bool {
        blocks.contains { $0.profile.id == userId }
    }

    func blockUser(_ userId: UUID) async {
        do {
            try await supabase.blockUser(id: userId)
            await loadBlocks()
            await loadChannels()
            messagesRevision += 1
            showToast(.success("User blocked.", icon: "hand.raised.fill"))
        } catch {
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    func unblockUser(_ userId: UUID) async {
        do {
            try await supabase.unblockUser(id: userId)
            await loadBlocks()
            await loadChannels()
            messagesRevision += 1
            showToast(.success("User unblocked."))
        } catch {
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    // MARK: - Version and announcements
    func checkForUpdates() async {
        guard isSignedIn else { return }
        do {
            latestVersion = try await supabase.fetchLatestVersion()
            guard let latest = latestVersion,
                  VersionCompare.isNewer(latest.latestVersion, than: Config.appVersion) else {
                return
            }
            if defaults.string(forKey: Keys.notifiedVersion) != latest.latestVersion, notificationsEnabled {
                defaults.set(latest.latestVersion, forKey: Keys.notifiedVersion)
                notifications.notifyVersion(latest.latestVersion)
            }
        } catch {
            Log.error("Version check failed: \(error.localizedDescription)")
        }
    }

    func dismissUpdateSheet() {
        updateSheetDismissedForVersion = latestVersion?.latestVersion
    }

    func loadAnnouncements() async {
        guard isSignedIn else { return }
        do {
            let fetched = try await supabase.fetchAnnouncements()
            announcements = fetched
            updateAnnouncementUnreadCount()
        } catch {
            Log.error("Announcements load failed: \(error.localizedDescription)")
        }
    }

    private func updateAnnouncementUnreadCount() {
        let seen = defaults.object(forKey: Keys.announcementSeen) as? Date ?? .distantPast
        announcementUnreadCount = announcements.filter { $0.createdAt > seen }.count
    }

    func markAnnouncementsSeen() {
        defaults.set(Date(), forKey: Keys.announcementSeen)
        announcementUnreadCount = 0
    }

    // MARK: - Admin
    func publishVersion(latest: String, minimum: String, notes: String, downloadURL: String, forceUpdate: Bool) async throws {
        guard isAdmin else { throw AppError.auth("Admin access is required.") }
        guard VersionCompare.isNewer(latest, than: Config.appVersion) || latest == Config.appVersion else {
            throw AppError.validation("The latest version should be the same or newer than \(Config.appVersion).")
        }
        guard VersionCompare.isNewer(latest, than: minimum) || latest == minimum else {
            throw AppError.validation("The minimum version cannot be newer than the latest version.")
        }
        do {
            try await supabase.publishVersion(
                latest: latest,
                minimum: minimum,
                notes: notes,
                downloadURL: downloadURL,
                forceUpdate: forceUpdate
            )
            await checkForUpdates()
            showToast(.success("Version \(latest) published."))
        } catch {
            throw AppError.from(error)
        }
    }

    func postAnnouncement(title: String, body: String, kind: String, link: String?) async throws {
        guard isAdmin else { throw AppError.auth("Admin access is required.") }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, !cleanBody.isEmpty else {
            throw AppError.validation("Add a title and a message.")
        }
        do {
            try await supabase.postAnnouncement(title: cleanTitle, body: cleanBody, kind: kind, link: link)
            await loadAnnouncements()
            showToast(.success("Announcement sent."))
        } catch {
            throw AppError.from(error)
        }
    }

    func loadReports() async {
        guard isAdmin else { return }
        do {
            let rows = try await supabase.fetchReports()
            let messageIDs = rows.map(\.message_id)
            let messages = (try? await supabase.fetchMessages(ids: Array(Set(messageIDs)))) ?? []
            let authorIDs = Array(Set(messages.map(\.user_id)))
            if !authorIDs.isEmpty, let profiles = try? await supabase.fetchProfiles(ids: authorIDs) {
                mergeProfiles(profiles)
            }
            let messageMap = Dictionary(uniqueKeysWithValues: messages.map { ($0.id, $0) })
            reportRows = rows.map { row in
                let message = messageMap[row.message_id]
                let author = message.flatMap { knownProfiles[$0.user_id] }
                return MessageReport(
                    id: row.id,
                    messageId: row.message_id,
                    reporterId: row.reporter_id,
                    reason: row.reason,
                    createdAt: row.created_at,
                    messageBody: message?.body,
                    messageAuthor: author?.username
                )
            }
        } catch {
            Log.error("Reports load failed: \(error.localizedDescription)")
        }
    }

    func adminDeleteMessage(id: UUID) async {
        guard isAdmin else { return }
        do {
            try await supabase.deleteMessageAsAdmin(id: id)
            reportRows.removeAll { $0.messageId == id }
            messagesRevision += 1
            await refreshChannelPreviewsSoon()
            showToast(.success("Message removed."))
        } catch {
            showToast(.error(AppError.from(error).localizedDescription))
        }
    }

    // MARK: - Settings helpers
    func setTheme(_ theme: String) {
        withAnimation(.smooth(duration: 0.35)) { themeRaw = theme }
    }

    func requestNotificationPermission() async -> Bool {
        let granted = await notifications.requestPermission()
        defaults.set(true, forKey: Keys.askedNotifications)
        if granted {
            notificationsEnabled = true
            applyNotificationSettings()
        } else {
            notificationsEnabled = false
        }
        return granted
    }

    func hasAskedForNotifications() -> Bool {
        defaults.bool(forKey: Keys.askedNotifications)
    }

    func markNotificationsAsked() {
        defaults.set(true, forKey: Keys.askedNotifications)
    }

    func applyNotificationSettings() {
        Task {
            if notificationsEnabled {
                _ = await notifications.authorizationStatus()
                notifications.scheduleDailyReminder(hour: dailyReminderHour, minute: dailyReminderMinute)
            } else {
                notifications.cancelDailyReminder()
                notifications.cancelTimerEnd()
            }
        }
    }

    private func checkStreakReminder() async {
        if notificationsEnabled {
            notifications.scheduleDailyReminder(hour: dailyReminderHour, minute: dailyReminderMinute)
        }
    }

    // MARK: - Realtime
    private func setupRealtime() async {
        guard let client = supabase.client, isSignedIn else { return }

        let channel = client.channel("studyrace-live")

        realtimeSubscriptions.append(
            channel.onPostgresChange(AnyAction.self, schema: "public", table: "study_sessions") { [weak self] _ in
                Task { @MainActor in self?.scheduleSocialRefresh() }
            }
        )
        realtimeSubscriptions.append(
            channel.onPostgresChange(AnyAction.self, schema: "public", table: "live_status") { [weak self] _ in
                Task { @MainActor in self?.scheduleSocialRefresh() }
            }
        )
        realtimeSubscriptions.append(
            channel.onPostgresChange(AnyAction.self, schema: "public", table: "messages") { [weak self] _ in
                Task { @MainActor in self?.scheduleMessagesRefresh() }
            }
        )
        realtimeSubscriptions.append(
            channel.onPostgresChange(AnyAction.self, schema: "public", table: "announcements") { [weak self] _ in
                Task { @MainActor in self?.scheduleAnnouncementsRefresh() }
            }
        )
        realtimeSubscriptions.append(
            channel.onPostgresChange(AnyAction.self, schema: "public", table: "app_versions") { [weak self] _ in
                Task { @MainActor in await self?.checkForUpdates() }
            }
        )

        do {
            try await channel.subscribeWithError()
            realtimeChannel = channel
        } catch {
            Log.error("Realtime connection failed: \(error.localizedDescription)")
        }
    }

    private func teardownRealtime() async {
        messagesRefreshTask?.cancel()
        socialRefreshTask?.cancel()
        announcementsRefreshTask?.cancel()
        realtimeSubscriptions.removeAll()
        if let channel = realtimeChannel {
            await channel.unsubscribe()
            await supabase.client?.removeChannel(channel)
        }
        realtimeChannel = nil
    }

    private func scheduleMessagesRefresh() {
        messagesRevision += 1
        messagesRefreshTask?.cancel()
        messagesRefreshTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await self?.loadChannels()
        }
    }

    private func scheduleSocialRefresh() {
        socialRefreshTask?.cancel()
        socialRefreshTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            await self?.loadFriends()
            if let userId = self?.currentUserId {
                await self?.loadSessions(userId: userId)
            }
            await self?.loadLeaderboard(scope: self?.leaderboardScope ?? .friends, period: self?.leaderboardPeriod ?? .weekly, animated: true)
        }
    }

    private func scheduleAnnouncementsRefresh() {
        announcementsRefreshTask?.cancel()
        announcementsRefreshTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            await self?.loadAnnouncements()
            if let newest = self?.announcements.first,
               self?.notificationsEnabled == true {
                self?.notifications.notifyAnnouncement(newest.title)
            }
        }
    }

    // MARK: - Toast
    func showToast(_ message: ToastMessage) {
        toastTask?.cancel()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
            toast = message
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self?.toast = nil
            }
        }
    }
}

