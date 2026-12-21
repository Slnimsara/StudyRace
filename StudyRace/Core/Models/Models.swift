import Foundation
import SwiftUI

// MARK: - User profile
struct UserProfile: Identifiable, Codable, Hashable {
    var id: UUID
    var username: String
    var displayName: String
    var avatarEmoji: String
    var avatarColor: String
    var avatarURL: String?
    var weeklyGoalHours: Double
    var showOnLeaderboard: Bool
    var isAdmin: Bool
    var timezone: String
    var rulesAcceptedVersion: Int
    var rulesAcceptedAt: Date?
    var createdAt: Date

    var initials: String {
        String(displayName.prefix(1)).uppercased()
    }

    /// An intentionally empty profile used before sign-in. Contains no sample data.
    static var empty: UserProfile {
        UserProfile(
            id: UUID(),
            username: "",
            displayName: "",
            avatarEmoji: "🌟",
            avatarColor: "#B8A9F0",
            avatarURL: nil,
            weeklyGoalHours: 10,
            showOnLeaderboard: true,
            isAdmin: false,
            timezone: TimeZone.current.identifier,
            rulesAcceptedVersion: 0,
            rulesAcceptedAt: nil,
            createdAt: Date()
        )
    }
}

// MARK: - Subject
struct StudySubject: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var emoji: String
    var colorHex: String
}

// MARK: - Session
struct StudySession: Identifiable, Codable, Hashable {
    var id: UUID
    var userId: UUID
    var subjectId: UUID?
    var subjectName: String
    var subjectEmoji: String
    var startedAt: Date
    var endedAt: Date
    var durationSeconds: Int
    var mode: TimerMode

    var durationMinutes: Int { durationSeconds / 60 }
    var durationHoursDouble: Double { Double(durationSeconds) / 3600.0 }
    var formattedDuration: String { formatDuration(seconds: durationSeconds) }
}

enum TimerMode: String, Codable, CaseIterable, Identifiable {
    case stopwatch
    case focus
    case pomodoro

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stopwatch: return "Stopwatch"
        case .focus: return "Focus"
        case .pomodoro: return "Pomodoro"
        }
    }

    var icon: String {
        switch self {
        case .stopwatch: return "stopwatch"
        case .focus: return "timer"
        case .pomodoro: return "leaf.fill"
        }
    }
}

enum PomodoroPhase: String, Codable {
    case focus = "Focus"
    case shortBreak = "Break"
    case longBreak = "Long break"
}

// MARK: - Friends
struct Friend: Identifiable, Hashable {
    var id: UUID { profile.id }
    var profile: UserProfile
    var isStudying: Bool
    var studyingSubject: String?
    var totalSecondsThisWeek: Int
}

struct FriendRequest: Identifiable, Hashable {
    var id: UUID
    var profile: UserProfile
    var createdAt: Date
    var isIncoming: Bool
}

// MARK: - Leaderboard
struct LeaderboardEntry: Identifiable, Hashable {
    var id: UUID { userId }
    var userId: UUID
    var username: String
    var displayName: String
    var avatarEmoji: String
    var avatarColor: String
    var avatarURL: String?
    var totalSeconds: Int
    var rank: Int
    var isCurrentUser: Bool
    var isStudying: Bool
    var studyingSubject: String?

    var totalHoursMinutes: String { formatDuration(seconds: totalSeconds) }
    var totalHoursDouble: Double { Double(totalSeconds) / 3600.0 }
    var tier: MedalTier { MedalTier.tier(forTotalHours: totalHoursDouble) }
}

enum LeaderboardPeriod: String, CaseIterable, Identifiable {
    case daily = "Daily"
    case weekly = "Weekly"
    case monthly = "Monthly"
    case allTime = "All-Time"

    var id: String { rawValue }

    var serverValue: String {
        switch self {
        case .daily: return "daily"
        case .weekly: return "weekly"
        case .monthly: return "monthly"
        case .allTime: return "alltime"
        }
    }
}

enum LeaderboardScope: String, CaseIterable, Identifiable {
    case friends = "Friends"
    case global = "Global"

    var id: String { rawValue }

    var serverValue: String {
        switch self {
        case .friends: return "friends"
        case .global: return "global"
        }
    }
}

// MARK: - Medals
enum MedalTier: Int, CaseIterable, Codable, Identifiable {
    case bronze = 1
    case silver = 5
    case gold = 10
    case platinum = 25
    case diamond = 50
    case master = 100
    case legend = 250

    var id: Int { rawValue }
    var hoursRequired: Int { rawValue }

    var name: String {
        switch self {
        case .bronze: return "Bronze"
        case .silver: return "Silver"
        case .gold: return "Gold"
        case .platinum: return "Platinum"
        case .diamond: return "Diamond"
        case .master: return "Master"
        case .legend: return "Legend"
        }
    }

    var subtitle: String {
        switch self {
        case .bronze: return "Your first hour!"
        case .silver: return "Building momentum"
        case .gold: return "Shining bright"
        case .platinum: return "Rare focus"
        case .diamond: return "Brilliant dedication"
        case .master: return "A true study master"
        case .legend: return "Legendary commitment"
        }
    }

    var icon: String {
        switch self {
        case .bronze: return "leaf.fill"
        case .silver: return "moon.stars.fill"
        case .gold: return "sun.max.fill"
        case .platinum: return "sparkles"
        case .diamond: return "diamond.fill"
        case .master: return "crown.fill"
        case .legend: return "flame.fill"
        }
    }

    var primaryColor: Color {
        switch self {
        case .bronze: return Color(red: 0.86, green: 0.62, blue: 0.45)
        case .silver: return Color(red: 0.84, green: 0.88, blue: 0.94)
        case .gold: return Color(red: 1.0, green: 0.84, blue: 0.42)
        case .platinum: return Color(red: 0.78, green: 0.92, blue: 0.96)
        case .diamond: return Color(red: 0.72, green: 0.88, blue: 1.0)
        case .master: return Color(red: 0.86, green: 0.74, blue: 1.0)
        case .legend: return Color(red: 1.0, green: 0.76, blue: 0.80)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .bronze: return Color(red: 0.55, green: 0.34, blue: 0.24)
        case .silver: return Color(red: 0.52, green: 0.58, blue: 0.68)
        case .gold: return Color(red: 0.92, green: 0.62, blue: 0.18)
        case .platinum: return Color(red: 0.48, green: 0.70, blue: 0.80)
        case .diamond: return Color(red: 0.46, green: 0.72, blue: 0.98)
        case .master: return Color(red: 0.54, green: 0.38, blue: 0.92)
        case .legend: return Color(red: 0.98, green: 0.52, blue: 0.68)
        }
    }

    var deepColor: Color {
        switch self {
        case .bronze: return Color(red: 0.42, green: 0.24, blue: 0.16)
        case .silver: return Color(red: 0.38, green: 0.45, blue: 0.55)
        case .gold: return Color(red: 0.66, green: 0.44, blue: 0.08)
        case .platinum: return Color(red: 0.28, green: 0.52, blue: 0.62)
        case .diamond: return Color(red: 0.24, green: 0.48, blue: 0.80)
        case .master: return Color(red: 0.30, green: 0.18, blue: 0.55)
        case .legend: return Color(red: 0.62, green: 0.24, blue: 0.36)
        }
    }

    static func tier(forTotalHours hours: Double) -> MedalTier {
        let sorted = MedalTier.allCases.sorted { $0.hoursRequired > $1.hoursRequired }
        return sorted.first(where: { hours >= Double($0.hoursRequired) }) ?? .bronze
    }

    static func nextTier(forTotalHours hours: Double) -> MedalTier? {
        let sorted = MedalTier.allCases.sorted { $0.hoursRequired < $1.hoursRequired }
        return sorted.first(where: { Double($0.hoursRequired) > hours })
    }

    static func progressToNextTier(totalHours: Double) -> Double {
        guard let next = nextTier(forTotalHours: totalHours) else { return 1.0 }
        let current = tier(forTotalHours: totalHours)
        if totalHours < 1 { return min(max(totalHours, 0), 1) }
        let span = Double(next.hoursRequired - current.hoursRequired)
        guard span > 0 else { return 1.0 }
        return min(max((totalHours - Double(current.hoursRequired)) / span, 0), 1)
    }
}

// MARK: - Feedback & Rules
enum FeedbackCategory: String, CaseIterable, Codable, Identifiable {
    case bug
    case idea
    case other

    var id: String { rawValue }
    var title: String {
        switch self {
        case .bug: return "Bug"
        case .idea: return "Idea"
        case .other: return "Other"
        }
    }

    var icon: String {
        switch self {
        case .bug: return "ladybug.fill"
        case .idea: return "lightbulb.fill"
        case .other: return "ellipsis.bubble.fill"
        }
    }
}

struct FeedbackItem: Identifiable, Hashable {
    var id: UUID
    var userId: UUID
    var category: FeedbackCategory
    var message: String
    var rating: Int?
    var platform: String
    var appVersion: String?
    var createdAt: Date
}

enum CommunityRules {
    static let version = 1
    static let items: [String] = [
        "Be kind and respectful. No bullying, insults, harassment or hate.",
        "No fights and no threats. Disagree politely or walk away.",
        "No inappropriate photos, videos, voice messages or profile pictures. Nothing sexual, violent or shocking.",
        "No inappropriate behaviour or language. Keep StudyRace clean and study-friendly.",
        "Do not share private information (phone numbers, addresses, passwords) and do not spam or scam.",
        "Report anything that breaks these rules. Messages can be removed and accounts can be blocked."
    ]
}

// MARK: - Chat
struct ChatChannel: Identifiable, Hashable {
    var id: UUID
    var name: String
    var emoji: String
    var colorHex: String
    var description: String
    var sortOrder: Int
}

enum MessageKind: String, Codable, Hashable {
    case text
    case voice
}

struct ChatMessage: Identifiable, Hashable {
    var id: UUID
    var channelId: UUID
    var userId: UUID
    var username: String
    var displayName: String
    var avatarEmoji: String
    var avatarColor: String
    var avatarURL: String?
    var body: String
    var kind: MessageKind
    var audioURL: String?
    var audioDurationMs: Int?
    var replyTo: UUID?
    var replyPreview: String?
    var createdAt: Date
    var isMine: Bool
    var isPending: Bool = false
    var isFailed: Bool = false
    var isDeleted: Bool = false

    var isVoice: Bool { kind == .voice }
}

struct BlockedUser: Identifiable, Hashable {
    var id: UUID { profile.id }
    var profile: UserProfile
    var blockedAt: Date
}

struct ChannelSummary: Identifiable, Hashable {
    var id: UUID { channel.id }
    var channel: ChatChannel
    var lastMessage: ChatMessage?
    var unreadCount: Int
    var onlineCount: Int = 0
}

// MARK: - Meta
struct Announcement: Identifiable, Hashable {
    var id: UUID
    var title: String
    var body: String
    var kind: String
    var link: String?
    var createdAt: Date

    var icon: String {
        switch kind {
        case "update": return "arrow.up.circle.fill"
        case "event": return "calendar.badge.clock"
        default: return "megaphone.fill"
        }
    }
}

struct AppVersionInfo: Identifiable, Hashable {
    var id: UUID
    var latestVersion: String
    var minVersion: String
    var releaseNotes: String
    var downloadURL: String
    var forceUpdate: Bool
    var createdAt: Date
}

struct MessageReport: Identifiable, Hashable {
    var id: UUID
    var messageId: UUID
    var reporterId: UUID
    var reason: String
    var createdAt: Date
    var messageBody: String?
    var messageAuthor: String?
}

// MARK: - Semantic version comparison
enum VersionCompare {
    /// Returns true when `lhs` is a newer semantic version than `rhs` (1.10 > 1.9).
    static func isNewer(_ lhs: String, than rhs: String) -> Bool {
        let left = lhs.split(separator: ".").map { Int($0) ?? 0 }
        let right = rhs.split(separator: ".").map { Int($0) ?? 0 }
        let count = max(left.count, right.count)
        for index in 0..<count {
            let l = index < left.count ? left[index] : 0
            let r = index < right.count ? right[index] : 0
            if l != r { return l > r }
        }
        return false
    }
}

// MARK: - Formatting helpers
func formatDuration(seconds: Int) -> String {
    let safe = max(seconds, 0)
    let h = safe / 3600
    let m = (safe % 3600) / 60
    if h > 0 { return "\(h)h \(m)m" }
    return "\(m)m"
}

func formatTimeHMS(seconds: Int) -> String {
    let safe = max(seconds, 0)
    let h = safe / 3600
    let m = (safe % 3600) / 60
    let s = safe % 60
    if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
    return String(format: "%02d:%02d", m, s)
}

func formatTimeShort(seconds: Int) -> String {
    let safe = max(seconds, 0)
    return String(format: "%02d:%02d", safe / 60, safe % 60)
}

enum PerformanceMode: String, CaseIterable, Identifiable {
    case auto
    case high
    case batterySaver

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "Auto"
        case .high: return "High quality"
        case .batterySaver: return "Battery saver"
        }
    }

    var subtitle: String {
        switch self {
        case .auto: return "Balances visuals and battery"
        case .high: return "Full animations and effects"
        case .batterySaver: return "Turns off background motion, shine and confetti"
        }
    }
}

// MARK: - App tabs
enum AppTab: String, CaseIterable, Identifiable {
    case home
    case race
    case chat
    case friends
    case profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .race: return "Race"
        case .chat: return "Chat"
        case .friends: return "Friends"
        case .profile: return "Profile"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .race: return "flag.checkered"
        case .chat: return "bubble.left.and.bubble.right.fill"
        case .friends: return "person.2.fill"
        case .profile: return "person.crop.circle.fill"
        }
    }

    var index: Int {
        AppTab.allCases.firstIndex(of: self) ?? 0
    }
}
