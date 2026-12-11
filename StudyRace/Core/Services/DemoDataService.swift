import Foundation

final class DemoDataService {
    static let shared = DemoDataService()
    private init() {}

    let currentUser = UserProfile.demo

    lazy var subjects: [StudySubject] = StudySubject.defaults

    lazy var friends: [Friend] = [
        Friend(profile: UserProfile(id: uuid("2"), username: "nimal", displayName: "Nimal", avatarEmoji: "🦊", avatarColor: "#A7C7FF", weeklyGoalHours: 12, showOnLeaderboard: true, createdAt: daysAgo(40)),
               status: .accepted, isStudying: true, studyingSubject: "Math", totalSecondsThisWeek: 14 * 3600 + 20 * 60),
        Friend(profile: UserProfile(id: uuid("3"), username: "sana", displayName: "Sana", avatarEmoji: "🐼", avatarColor: "#B8F0D8", weeklyGoalHours: 8, showOnLeaderboard: true, createdAt: daysAgo(25)),
               status: .accepted, isStudying: false, studyingSubject: nil, totalSecondsThisWeek: 9 * 3600 + 45 * 60),
        Friend(profile: UserProfile(id: uuid("4"), username: "kavi", displayName: "Kavi", avatarEmoji: "🐸", avatarColor: "#FFD6B8", weeklyGoalHours: 15, showOnLeaderboard: true, createdAt: daysAgo(50)),
               status: .accepted, isStudying: true, studyingSubject: "ICT", totalSecondsThisWeek: 11 * 3600 + 10 * 60),
        Friend(profile: UserProfile(id: uuid("5"), username: "maya", displayName: "Maya", avatarEmoji: "🦋", avatarColor: "#F7D6E8", weeklyGoalHours: 10, showOnLeaderboard: true, createdAt: daysAgo(18)),
               status: .accepted, isStudying: false, studyingSubject: nil, totalSecondsThisWeek: 7 * 3600 + 30 * 60),
        Friend(profile: UserProfile(id: uuid("6"), username: "leo", displayName: "Leo", avatarEmoji: "🦁", avatarColor: "#FFE8A3", weeklyGoalHours: 20, showOnLeaderboard: true, createdAt: daysAgo(60)),
               status: .accepted, isStudying: false, studyingSubject: nil, totalSecondsThisWeek: 16 * 3600 + 5 * 60)
    ]

    lazy var pendingRequests: [FriendRequest] = [
        FriendRequest(id: UUID(), from: UserProfile(id: uuid("7"), username: "hana", displayName: "Hana", avatarEmoji: "🐰", avatarColor: "#D6C7FF", weeklyGoalHours: 6, showOnLeaderboard: true, createdAt: daysAgo(2)), createdAt: Date().addingTimeInterval(-3600 * 5)),
        FriendRequest(id: UUID(), from: UserProfile(id: uuid("8"), username: "dev", displayName: "Dev", avatarEmoji: "🐻", avatarColor: "#C7E8FF", weeklyGoalHours: 9, showOnLeaderboard: true, createdAt: daysAgo(1)), createdAt: Date().addingTimeInterval(-3600 * 20))
    ]

    func sampleSessions(for userId: UUID) -> [StudySession] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var sessions: [StudySession] = []

        // Past 14 days of sessions for the current user
        let patterns: [(daysAgo: Int, hour: Int, min: Int, duration: Int, subject: StudySubject)] = [
            (0, 8, 0, 50 * 60, subjects[0]),
            (0, 14, 30, 35 * 60, subjects[2]),
            (1, 9, 0, 75 * 60, subjects[1]),
            (1, 20, 0, 45 * 60, subjects[3]),
            (2, 10, 0, 90 * 60, subjects[0]),
            (3, 16, 0, 60 * 60, subjects[2]),
            (4, 11, 0, 45 * 60, subjects[4]),
            (5, 9, 30, 120 * 60, subjects[1]),
            (6, 15, 0, 30 * 60, subjects[5]),
            (7, 10, 0, 55 * 60, subjects[0]),
            (8, 13, 0, 40 * 60, subjects[3]),
            (9, 18, 0, 80 * 60, subjects[2]),
            (10, 9, 0, 65 * 60, subjects[1]),
            (11, 14, 0, 50 * 60, subjects[0]),
            (12, 11, 30, 95 * 60, subjects[4])
        ]

        for p in patterns {
            let day = cal.date(byAdding: .day, value: -p.daysAgo, to: today) ?? today
            let start = cal.date(bySettingHour: p.hour, minute: p.min, second: 0, of: day) ?? day
            let end = start.addingTimeInterval(TimeInterval(p.duration))
            sessions.append(StudySession(
                id: UUID(),
                userId: userId,
                subjectId: p.subject.id,
                subjectName: p.subject.name,
                subjectEmoji: p.subject.emoji,
                startedAt: start,
                endedAt: end,
                durationSeconds: p.duration,
                mode: p.daysAgo % 3 == 0 ? .pomodoro : .focus
            ))
        }

        // A bit of extra history for totals (to make medals interesting)
        for i in 13...30 {
            let day = cal.date(byAdding: .day, value: -i, to: today) ?? today
            let start = cal.date(bySettingHour: 10, minute: 0, second: 0, of: day) ?? day
            let duration = [30, 45, 60, 75, 90][i % 5] * 60
            let sub = subjects[i % subjects.count]
            sessions.append(StudySession(
                id: UUID(),
                userId: userId,
                subjectId: sub.id,
                subjectName: sub.name,
                subjectEmoji: sub.emoji,
                startedAt: start,
                endedAt: start.addingTimeInterval(TimeInterval(duration)),
                durationSeconds: duration,
                mode: .stopwatch
            ))
        }
        return sessions.sorted { $0.startedAt > $1.startedAt }
    }

    func leaderboard(period: LeaderboardPeriod, scope: LeaderboardScope, currentUser: UserProfile, currentUserSeconds: Int) -> [LeaderboardEntry] {
        // Build entries based on period
        let multiplier: Double
        switch period {
        case .daily: multiplier = 1.0 / 7.0
        case .weekly: multiplier = 1.0
        case .monthly: multiplier = 3.8
        case .allTime: multiplier = 8.5
        }

        var entries: [LeaderboardEntry] = friends.map { friend in
            let base = Double(friend.totalSecondsThisWeek) * multiplier
            let noise = Double(abs(friend.profile.username.hashValue % 1200))
            let seconds = Int(base + noise)
            return LeaderboardEntry(
                userId: friend.profile.id,
                username: friend.profile.username,
                displayName: friend.profile.displayName,
                avatarEmoji: friend.profile.avatarEmoji,
                avatarColor: friend.profile.avatarColor,
                totalSeconds: seconds,
                rank: 0,
                previousRank: nil,
                isCurrentUser: false,
                isStudying: friend.isStudying && (period == .daily || period == .weekly),
                studyingSubject: friend.isStudying ? friend.studyingSubject : nil
            )
        }

        let mySeconds: Int
        switch period {
        case .daily: mySeconds = currentUserSecondsForDayFallback(currentUserSeconds)
        case .weekly: mySeconds = currentUserSeconds
        case .monthly: mySeconds = Int(Double(currentUserSeconds) * 3.8)
        case .allTime: mySeconds = Int(Double(currentUserSeconds) * 8.5) + 3600 * 6
        }

        entries.append(LeaderboardEntry(
            userId: currentUser.id,
            username: currentUser.username,
            displayName: currentUser.displayName,
            avatarEmoji: currentUser.avatarEmoji,
            avatarColor: currentUser.avatarColor,
            totalSeconds: mySeconds,
            rank: 0,
            previousRank: nil,
            isCurrentUser: true,
            isStudying: false,
            studyingSubject: nil
        ))

        if scope == .global {
            // Add extra global racers
            let globals: [(String, String, String, String, Int)] = [
                ("zara", "Zara", "🌸", "#F7D6E8", Int(18.5 * 3600)),
                ("omar", "Omar", "🐯", "#FFD6B8", Int(13.2 * 3600)),
                ("priya", "Priya", "🦄", "#D6C7FF", Int(10.1 * 3600)),
                ("jay", "Jay", "🐨", "#C7E8FF", Int(8.4 * 3600))
            ]
            for (i, g) in globals.enumerated() {
                let secs = Int(Double(g.4) * multiplier)
                entries.append(LeaderboardEntry(
                    userId: uuid("9\(i)"),
                    username: g.0,
                    displayName: g.1,
                    avatarEmoji: g.2,
                    avatarColor: g.3,
                    totalSeconds: secs,
                    rank: 0,
                    previousRank: nil,
                    isCurrentUser: false,
                    isStudying: i == 0 && period == .daily,
                    studyingSubject: i == 0 ? "Science" : nil
                ))
            }
        }

        entries.sort { $0.totalSeconds > $1.totalSeconds }
        for i in entries.indices {
            entries[i].rank = i + 1
            // Small deterministic previous rank for movement arrows
            let hash = abs(entries[i].username.hashValue % 5)
            if hash == 0 { entries[i].previousRank = entries[i].rank + 1 }
            else if hash == 1 { entries[i].previousRank = max(1, entries[i].rank - 1) }
            else { entries[i].previousRank = entries[i].rank }
        }
        return entries
    }

    private func currentUserSecondsForDayFallback(_ weekly: Int) -> Int {
        // Approx a nice today value
        return max(Int(Double(weekly) / 6.5), 1200)
    }

    private func uuid(_ suffix: String) -> UUID {
        let padded = suffix.padding(toLength: 12, withPad: "0", startingAt: 0)
        return UUID(uuidString: "00000000-0000-0000-0000-\(padded)") ?? UUID()
    }

    private func daysAgo(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
    }
}
