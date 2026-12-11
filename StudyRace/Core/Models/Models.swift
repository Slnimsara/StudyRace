import Foundation
import SwiftUI

// MARK: - User
struct UserProfile: Identifiable, Codable, Hashable {
    var id: UUID
    var username: String
    var displayName: String
    var avatarEmoji: String
    var avatarColor: String
    var weeklyGoalHours: Double
    var showOnLeaderboard: Bool
    var createdAt: Date

    var initials: String {
        String(displayName.prefix(1)).uppercased()
    }

    static let demo = UserProfile(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID(),
        username: "you",
        displayName: "You",
        avatarEmoji: "🌟",
        avatarColor: "#B8A9F0",
        weeklyGoalHours: 10,
        showOnLeaderboard: true,
        createdAt: Date().addingTimeInterval(-86400 * 30)
    )
}

// MARK: - Subject
struct StudySubject: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var emoji: String
    var colorHex: String

    static let defaults: [StudySubject] = [
        StudySubject(id: UUID(), name: "Math", emoji: "📐", colorHex: "#A7C7FF"),
        StudySubject(id: UUID(), name: "Science", emoji: "🔬", colorHex: "#B8F0D8"),
        StudySubject(id: UUID(), name: "ICT", emoji: "💻", colorHex: "#D6C7FF"),
        StudySubject(id: UUID(), name: "English", emoji: "📖", colorHex: "#FFD6B8"),
        StudySubject(id: UUID(), name: "History", emoji: "🏛️", colorHex: "#F7D6E8"),
        StudySubject(id: UUID(), name: "Art", emoji: "🎨", colorHex: "#FFE8A3")
    ]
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

    var formattedDuration: String {
        formatDuration(seconds: durationSeconds)
    }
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

// MARK: - Friend
struct Friend: Identifiable, Hashable {
    var id: UUID { profile.id }
    var profile: UserProfile
    var status: FriendStatus
    var isStudying: Bool
    var studyingSubject: String?
    var totalSecondsThisWeek: Int

    var isOnline: Bool { isStudying }
}

enum FriendStatus: String, Codable {
    case pendingIncoming
    case pendingOutgoing
    case accepted
    case none
}

struct FriendRequest: Identifiable, Hashable {
    var id: UUID
    var from: UserProfile
    var createdAt: Date
}

// MARK: - Leaderboard
struct LeaderboardEntry: Identifiable, Hashable {
    var id: UUID { userId }
    var userId: UUID
    var username: String
    var displayName: String
    var avatarEmoji: String
    var avatarColor: String
    var totalSeconds: Int
    var rank: Int
    var previousRank: Int?
    var isCurrentUser: Bool
    var isStudying: Bool
    var studyingSubject: String?

    var totalHoursMinutes: String { formatDuration(seconds: totalSeconds) }
    var totalHoursDouble: Double { Double(totalSeconds) / 3600.0 }

    var rankDelta: Int? {
        guard let previousRank else { return nil }
        return previousRank - rank // positive means moved up
    }

    var tier: MedalTier { MedalTier.tier(forTotalHours: totalHoursDouble) }
}

enum LeaderboardPeriod: String, CaseIterable, Identifiable {
    case daily = "Daily"
    case weekly = "Weekly"
    case monthly = "Monthly"
    case allTime = "All-Time"
    var id: String { rawValue }
}

enum LeaderboardScope: String, CaseIterable, Identifiable {
    case friends = "Friends"
    case global = "Global"
    var id: String { rawValue }
}

// MARK: - Medal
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
        case .bronze: return Color(red: 0.82, green: 0.58, blue: 0.42)
        case .silver: return Color(red: 0.78, green: 0.82, blue: 0.88)
        case .gold: return Color(red: 1.0, green: 0.82, blue: 0.38)
        case .platinum: return Color(red: 0.78, green: 0.90, blue: 0.95)
        case .diamond: return Color(red: 0.72, green: 0.88, blue: 1.0)
        case .master: return Color(red: 0.86, green: 0.74, blue: 1.0)
        case .legend: return Color(red: 1.0, green: 0.72, blue: 0.78)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .bronze: return Color(red: 0.55, green: 0.34, blue: 0.24)
        case .silver: return Color(red: 0.52, green: 0.58, blue: 0.68)
        case .gold: return Color(red: 0.92, green: 0.62, blue: 0.18)
        case .platinum: return Color(red: 0.52, green: 0.72, blue: 0.82)
        case .diamond: return Color(red: 0.46, green: 0.72, blue: 0.98)
        case .master: return Color(red: 0.58, green: 0.44, blue: 0.92)
        case .legend: return Color(red: 0.98, green: 0.52, blue: 0.68)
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
        let currentMin = Double(current.hoursRequired)
        // If we're below bronze, progress from 0 to 1
        if totalHours < 1 {
            return totalHours / 1.0
        }
        let span = Double(next.hoursRequired) - currentMin
        guard span > 0 else { return 1.0 }
        return min(max((totalHours - currentMin) / span, 0), 1)
    }
}

// MARK: - Helpers
func formatDuration(seconds: Int) -> String {
    let h = seconds / 3600
    let m = (seconds % 3600) / 60
    if h > 0 {
        return "\(h)h \(m)m"
    }
    return "\(m)m"
}

func formatTimeHMS(seconds: Int) -> String {
    let h = seconds / 3600
    let m = (seconds % 3600) / 60
    let s = seconds % 60
    if h > 0 {
        return String(format: "%d:%02d:%02d", h, m, s)
    }
    return String(format: "%02d:%02d", m, s)
}

func formatTimeShort(seconds: Int) -> String {
    let m = seconds / 60
    let s = seconds % 60
    return String(format: "%02d:%02d", m, s)
}
