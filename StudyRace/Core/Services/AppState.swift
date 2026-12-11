import Foundation
import SwiftUI
import SwiftData
import Observation

@MainActor
@Observable
final class AppState {
    // Auth / profile
    var isSignedIn: Bool = false
    var currentUser: UserProfile = .demo
    var isLoading: Bool = false
    var errorMessage: String?

    // Data
    var sessions: [StudySession] = []
    var subjects: [StudySubject] = StudySubject.defaults
    var friends: [Friend] = []
    var pendingRequests: [FriendRequest] = []

    // UI state
    var selectedTab: AppTab = .home
    var showSessionSummary: Bool = false
    var lastCompletedSession: StudySession?
    var newlyEarnedTier: MedalTier?

    // Demo
    let isDemoMode: Bool = Config.isDemoMode

    private let persistence = PersistenceService.shared
    private let demo = DemoDataService.shared
    private let defaults = UserDefaults.standard

    private let signedInKey = "studyrace.signedIn"
    private let profileKey = "studyrace.profile"

    init() {
        loadPersistedAuth()
    }

    // MARK: - Auth
    func loadPersistedAuth() {
        if isDemoMode {
            // In demo mode, keep user signed out unless they completed onboarding in this install.
            if defaults.bool(forKey: signedInKey), let profile = loadProfile() {
                currentUser = profile
                isSignedIn = true
                loadDemoData()
            } else {
                isSignedIn = false
            }
        } else {
            // Real mode: attempt to restore a cached profile; Supabase session restore would go here.
            if let profile = loadProfile() {
                currentUser = profile
                isSignedIn = true
                loadLocalData()
            }
        }
    }

    func signUpDemo(displayName: String, username: String, emoji: String, color: String, goalHours: Double) {
        let profile = UserProfile(
            id: currentUser.id == UserProfile.demo.id ? UserProfile.demo.id : UUID(),
            username: username.lowercased().replacingOccurrences(of: " ", with: "_"),
            displayName: displayName,
            avatarEmoji: emoji,
            avatarColor: color,
            weeklyGoalHours: goalHours,
            showOnLeaderboard: true,
            createdAt: Date()
        )
        currentUser = profile
        persistProfile(profile)
        isSignedIn = true
        defaults.set(true, forKey: signedInKey)
        loadDemoData(seedSessions: true)
    }

    func signInDemo(email: String, password: String) -> Bool {
        // Demo mode: accept any non-empty credentials and sign in to the demo profile.
        guard !email.trimmingCharacters(in: .whitespaces).isEmpty,
              !password.trimmingCharacters(in: .whitespaces).isEmpty else {
            errorMessage = "Please enter your email and password."
            return false
        }
        if let profile = loadProfile() {
            currentUser = profile
        } else {
            currentUser = .demo
            persistProfile(currentUser)
        }
        isSignedIn = true
        defaults.set(true, forKey: signedInKey)
        loadDemoData()
        return true
    }

    func signOut() {
        isSignedIn = false
        defaults.set(false, forKey: signedInKey)
        sessions = []
        friends = []
        pendingRequests = []
        selectedTab = .home
    }

    func updateProfile(_ profile: UserProfile) {
        currentUser = profile
        persistProfile(profile)
    }

    private func persistProfile(_ profile: UserProfile) {
        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: profileKey)
        }
    }

    private func loadProfile() -> UserProfile? {
        guard let data = defaults.data(forKey: profileKey) else { return nil }
        return try? JSONDecoder().decode(UserProfile.self, from: data)
    }

    // MARK: - Data loading
    func loadDemoData(seedSessions: Bool = false) {
        subjects = demo.subjects
        friends = demo.friends
        pendingRequests = demo.pendingRequests

        let local = persistence.fetchSessions(for: currentUser.id)
        if local.isEmpty && (seedSessions || defaults.bool(forKey: "studyrace.demoSeeded") == false) {
            let samples = demo.sampleSessions(for: currentUser.id)
            for s in samples {
                persistence.saveSession(s, synced: false)
            }
            defaults.set(true, forKey: "studyrace.demoSeeded")
            sessions = persistence.fetchSessions(for: currentUser.id)
        } else {
            sessions = local
            if sessions.isEmpty {
                // Ensure there is at least some data for a nice first run.
                let samples = demo.sampleSessions(for: currentUser.id)
                for s in samples { persistence.saveSession(s, synced: false) }
                defaults.set(true, forKey: "studyrace.demoSeeded")
                sessions = persistence.fetchSessions(for: currentUser.id)
            }
        }
    }

    func loadLocalData() {
        sessions = persistence.fetchSessions(for: currentUser.id)
    }

    func refresh() {
        if isDemoMode {
            sessions = persistence.fetchSessions(for: currentUser.id)
            // keep demo friends fresh
            friends = demo.friends
            pendingRequests = demo.pendingRequests
        } else {
            loadLocalData()
            // In a full Supabase setup, we'd fetch remote sessions and merge here.
        }
    }

    // MARK: - Sessions
    func addCompletedSession(_ session: StudySession) {
        guard session.durationSeconds >= Config.minimumSessionSeconds else { return }
        let cappedSeconds = min(session.durationSeconds, Config.maximumSessionSeconds)
        var safeSession = session
        safeSession.durationSeconds = cappedSeconds
        safeSession.endedAt = safeSession.startedAt.addingTimeInterval(TimeInterval(cappedSeconds))

        let previousTotal = totalSecondsAllTime()
        let previousTier = MedalTier.tier(forTotalHours: Double(previousTotal) / 3600.0)

        persistence.saveSession(safeSession, synced: false)
        sessions.insert(safeSession, at: 0)

        let newTotal = totalSecondsAllTime()
        let newTier = MedalTier.tier(forTotalHours: Double(newTotal) / 3600.0)
        lastCompletedSession = safeSession
        if newTier.rawValue > previousTier.rawValue || crossedHourBoundary(previous: previousTotal, new: newTotal) {
            // Show celebration for tier upgrade or any full-hour milestone.
            newlyEarnedTier = newTier
        } else {
            newlyEarnedTier = nil
        }
        showSessionSummary = true

        // In live mode, trigger async sync (best effort).
        if !isDemoMode {
            Task { await SupabaseService.shared.syncSession(safeSession) }
        }
    }

    private func crossedHourBoundary(previous: Int, new: Int) -> Bool {
        return (new / 3600) > (previous / 3600)
    }

    // MARK: - Stats
    func totalSecondsToday() -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        return sessions.filter { $0.startedAt >= start }.reduce(0) { $0 + $1.durationSeconds }
    }

    func totalSecondsThisWeek() -> Int {
        let cal = Calendar.current
        let start = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())) ?? cal.startOfDay(for: Date())
        return sessions.filter { $0.startedAt >= start }.reduce(0) { $0 + $1.durationSeconds }
    }

    func totalSecondsThisMonth() -> Int {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: Date())
        let start = cal.date(from: comps) ?? cal.startOfDay(for: Date())
        return sessions.filter { $0.startedAt >= start }.reduce(0) { $0 + $1.durationSeconds }
    }

    func totalSecondsAllTime() -> Int {
        sessions.reduce(0) { $0 + $1.durationSeconds }
    }

    func totalHoursAllTime() -> Double {
        Double(totalSecondsAllTime()) / 3600.0
    }

    func currentTier() -> MedalTier {
        MedalTier.tier(forTotalHours: totalHoursAllTime())
    }

    func nextTier() -> MedalTier? {
        MedalTier.nextTier(forTotalHours: totalHoursAllTime())
    }

    func todayHourCount() -> Int {
        totalSecondsToday() / 3600
    }

    func streakDays() -> Int {
        let cal = Calendar.current
        let minSeconds = Config.streakMinimumSeconds
        // Unique days with >= 15 minutes
        let validDays = Set(sessions.compactMap { session -> Date? in
            // sum per day check
            return cal.startOfDay(for: session.startedAt)
        })

        // Build day totals
        var totalsByDay: [Date: Int] = [:]
        for s in sessions {
            let day = cal.startOfDay(for: s.startedAt)
            totalsByDay[day, default: 0] += s.durationSeconds
        }
        let qualifyingDays = Set(totalsByDay.filter { $0.value >= minSeconds }.map { $0.key })

        var streak = 0
        var cursor = cal.startOfDay(for: Date())
        // Allow today to be not-yet-qualified but yesterday qualifies (streak still counts)
        if !qualifyingDays.contains(cursor) {
            guard let yesterday = cal.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = yesterday
        }
        while qualifyingDays.contains(cursor) {
            streak += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    func subjectBreakdown() -> [(subject: String, emoji: String, seconds: Int, colorHex: String)] {
        var dict: [String: (emoji: String, seconds: Int, color: String)] = [:]
        for s in sessions {
            let key = s.subjectName
            var entry = dict[key] ?? (emoji: s.subjectEmoji, seconds: 0, color: subjects.first(where: { $0.name == s.subjectName })?.colorHex ?? "#A7C7FF")
            entry.seconds += s.durationSeconds
            dict[key] = entry
        }
        return dict.map { (subject: $0.key, emoji: $0.value.emoji, seconds: $0.value.seconds, colorHex: $0.value.color) }
            .sorted { $0.seconds > $1.seconds }
    }

    // MARK: - Friends (demo + simple local)
    func acceptRequest(_ request: FriendRequest) {
        pendingRequests.removeAll { $0.id == request.id }
        let newFriend = Friend(profile: request.from, status: .accepted, isStudying: false, studyingSubject: nil, totalSecondsThisWeek: 3600 * 5)
        friends.append(newFriend)
        Haptics.success()
    }

    func declineRequest(_ request: FriendRequest) {
        pendingRequests.removeAll { $0.id == request.id }
    }

    func sendFriendRequest(username: String) -> Bool {
        let trimmed = username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return false }
        // Demo: pretend it worked
        Haptics.success()
        return true
    }

    func nudge(friend: Friend) {
        Haptics.light()
        NotificationService.shared.notifyNudge(from: currentUser.displayName)
    }
}

enum AppTab: String, CaseIterable, Identifiable {
    case home
    case race
    case friends
    case profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .race: return "Race"
        case .friends: return "Friends"
        case .profile: return "Profile"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .race: return "flag.checkered"
        case .friends: return "person.2.fill"
        case .profile: return "person.crop.circle.fill"
        }
    }
}
