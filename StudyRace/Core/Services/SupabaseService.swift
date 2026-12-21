import Foundation
import Supabase

// MARK: - Row DTOs
struct ProfileRow: Decodable {
    let id: UUID
    let username: String
    let display_name: String
    let avatar_emoji: String
    let avatar_color: String
    let avatar_url: String?
    let weekly_goal_hours: Double
    let show_on_leaderboard: Bool
    let is_admin: Bool?
    let timezone: String?
    let rules_accepted_version: Int?
    let rules_accepted_at: Date?
    let created_at: Date

    var model: UserProfile {
        UserProfile(
            id: id,
            username: username,
            displayName: display_name,
            avatarEmoji: avatar_emoji,
            avatarColor: avatar_color,
            avatarURL: avatar_url,
            weeklyGoalHours: weekly_goal_hours,
            showOnLeaderboard: show_on_leaderboard,
            isAdmin: is_admin ?? false,
            timezone: timezone ?? TimeZone.current.identifier,
            rulesAcceptedVersion: rules_accepted_version ?? 0,
            rulesAcceptedAt: rules_accepted_at,
            createdAt: created_at
        )
    }
}

struct FriendLinkRow: Decodable {
    let id: UUID
    let requester_id: UUID
    let addressee_id: UUID
    let status: String
    let created_at: Date
}

struct LiveStatusRow: Decodable {
    let user_id: UUID
    let is_studying: Bool
    let subject_name: String
    let subject_emoji: String
    let started_at: Date?
    let updated_at: Date?
}

struct SessionRow: Decodable {
    let id: UUID
    let user_id: UUID
    let subject_id: UUID?
    let subject_name: String
    let subject_emoji: String
    let started_at: Date
    let ended_at: Date
    let duration_seconds: Int
    let mode: String
}

struct LeaderboardRow: Decodable {
    let position: Int
    let user_id: UUID
    let username: String
    let display_name: String
    let avatar_emoji: String
    let avatar_color: String
    let avatar_url: String?
    let total_seconds: Int
    let is_studying: Bool?
    let studying_subject: String?
}

struct ChannelRow: Decodable {
    let id: UUID
    let name: String
    let emoji: String
    let color_hex: String
    let description: String
    let sort_order: Int
}

struct MessageRow: Decodable {
    let id: UUID
    let channel_id: UUID
    let user_id: UUID
    let body: String
    let kind: String?
    let audio_url: String?
    let audio_duration_ms: Int?
    let reply_to: UUID?
    let created_at: Date
    let is_deleted: Bool
}

struct LastReadRow: Decodable {
    let channel_id: UUID
    let last_read_at: Date
}

struct BlockRow: Decodable {
    let blocker_id: UUID
    let blocked_id: UUID
    let created_at: Date
}

struct AnnouncementRow: Decodable {
    let id: UUID
    let title: String
    let body: String
    let kind: String
    let link: String?
    let created_at: Date
}

struct VersionRow: Decodable {
    let id: UUID
    let latest_version: String
    let min_version: String
    let release_notes: String
    let download_url: String
    let force_update: Bool
    let created_at: Date
}

struct ReportRow: Decodable {
    let id: UUID
    let message_id: UUID
    let reporter_id: UUID
    let reason: String
    let created_at: Date
}

// MARK: - Payloads
private struct SessionInsert: Encodable {
    let id: UUID
    let user_id: UUID
    let subject_id: UUID?
    let subject_name: String
    let subject_emoji: String
    let started_at: Date
    let ended_at: Date
    let duration_seconds: Int
    let mode: String
}

private struct SubjectInsert: Encodable {
    let id: UUID
    let user_id: UUID
    let name: String
    let emoji: String
    let color_hex: String
}

private struct ProfileUpdatePayload: Encodable {
    let display_name: String
    let avatar_emoji: String
    let avatar_color: String
    let weekly_goal_hours: Double
    let show_on_leaderboard: Bool
    let timezone: String
}

private struct ProfileAvatarPayload: Encodable {
    let avatar_url: String?

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        if let avatar_url {
            try container.encode(avatar_url, forKey: .avatar_url)
        } else {
            try container.encodeNil(forKey: .avatar_url)
        }
    }

    enum CodingKeys: String, CodingKey { case avatar_url }
}

private struct RulesAcceptancePayload: Encodable {
    let rules_accepted_version: Int
    let rules_accepted_at: Date
}

struct FeedbackRow: Decodable {
    let id: UUID
    let user_id: UUID
    let category: String
    let message: String
    let rating: Int?
    let platform: String
    let app_version: String?
    let created_at: Date
}

private struct FeedbackInsert: Encodable {
    let user_id: UUID
    let category: String
    let message: String
    let rating: Int?
    let platform: String
    let app_version: String?
}

private struct FriendshipInsert: Encodable {
    let requester_id: UUID
    let addressee_id: UUID
    let status: String
}

private struct FriendshipStatusPayload: Encodable {
    let status: String
}

private struct NudgeInsert: Encodable {
    let from_user_id: UUID
    let to_user_id: UUID
    let message: String
}

private struct LiveStatusUpsert: Encodable {
    let user_id: UUID
    let is_studying: Bool
    let subject_name: String
    let subject_emoji: String
    let started_at: Date?
    let updated_at: Date
}

private struct LeaderboardParams: Encodable {
    let p_scope: String
    let p_period: String
}

private struct UsernameAvailabilityParams: Encodable {
    let p_username: String
}

private struct ProfileStatsParams: Encodable {
    let p_user_id: UUID
}

private struct ProfileStatsRow: Decodable {
    let total_seconds: Int
}

private struct MessageInsert: Encodable {
    let id: UUID
    let channel_id: UUID
    let user_id: UUID
    let body: String
    let kind: String
    let audio_url: String?
    let audio_duration_ms: Int?
    let reply_to: UUID?
}

private struct MessageDeletePayload: Encodable {
    let is_deleted: Bool
}

private struct LastReadUpsert: Encodable {
    let channel_id: UUID
    let user_id: UUID
    let last_read_at: Date
}

private struct BlockInsert: Encodable {
    let blocker_id: UUID
    let blocked_id: UUID
}

private struct ReportInsert: Encodable {
    let message_id: UUID
    let reporter_id: UUID
    let reason: String
}

private struct VersionInsert: Encodable {
    let latest_version: String
    let min_version: String
    let release_notes: String
    let download_url: String
    let force_update: Bool
}

private struct AnnouncementInsert: Encodable {
    let title: String
    let body: String
    let kind: String
    let link: String?
}

// MARK: - Service
@MainActor
final class SupabaseService {
    static let shared = SupabaseService()

    let client: SupabaseClient?

    private init() {
        guard Config.isConfigured, let url = URL(string: Config.supabaseURL) else {
            client = nil
            return
        }
        client = SupabaseClient(supabaseURL: url, supabaseKey: Config.supabaseAnonKey)
    }

    var isAvailable: Bool { client != nil }

    private func requireClient() throws -> SupabaseClient {
        guard let client else { throw AppError.notConfigured }
        return client
    }

    // MARK: - Auth
    var currentUserId: UUID? {
        client?.auth.currentSession?.user.id
    }

    func signIn(email: String, password: String) async throws {
        let client = try requireClient()
        try await client.auth.signIn(email: email, password: password)
    }

    /// Returns true when a session was created, false when email confirmation is pending.
    func signUp(email: String, password: String, username: String, displayName: String, emoji: String, color: String, goalHours: Double) async throws -> Bool {
        let client = try requireClient()
        let metadata: [String: AnyJSON] = [
            "username": .string(username),
            "display_name": .string(displayName),
            "avatar_emoji": .string(emoji),
            "avatar_color": .string(color),
            "weekly_goal_hours": .double(goalHours)
        ]
        let response = try await client.auth.signUp(email: email, password: password, data: metadata)
        switch response {
        case .session: return true
        case .user: return false
        }
    }

    func signOut() async {
        guard let client else { return }
        try? await client.auth.signOut()
    }

    func resetPassword(email: String) async throws {
        let client = try requireClient()
        try await client.auth.resetPasswordForEmail(email, redirectTo: Config.authRedirectURL)
    }

    @discardableResult
    func handleAuthCallback(url: URL) async throws -> Session {
        let client = try requireClient()
        return try await client.auth.session(from: url)
    }

    func updatePassword(_ password: String) async throws {
        let client = try requireClient()
        try await client.auth.update(user: UserAttributes(password: password))
    }

    // MARK: - Profiles
    func fetchProfile(id: UUID) async throws -> UserProfile {
        let client = try requireClient()
        let row: ProfileRow = try await client.from("profiles")
            .select()
            .eq("id", value: id.uuidString)
            .single()
            .execute()
            .value
        return row.model
    }

    func usernameIsAvailable(_ username: String) async throws -> Bool {
        let client = try requireClient()
        let params = UsernameAvailabilityParams(p_username: username)
        return try await client.rpc("is_username_available", params: params).execute().value
    }

    func updateProfile(_ profile: UserProfile) async throws {
        let client = try requireClient()
        let payload = ProfileUpdatePayload(
            display_name: profile.displayName,
            avatar_emoji: profile.avatarEmoji,
            avatar_color: profile.avatarColor,
            weekly_goal_hours: profile.weeklyGoalHours,
            show_on_leaderboard: profile.showOnLeaderboard,
            timezone: profile.timezone
        )
        try await client.from("profiles")
            .update(payload)
            .eq("id", value: profile.id.uuidString)
            .execute()
    }

    func acceptCommunityRules(version: Int) async throws {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        let payload = RulesAcceptancePayload(rules_accepted_version: version, rules_accepted_at: Date())
        try await client.from("profiles")
            .update(payload)
            .eq("id", value: me.uuidString)
            .execute()
    }

    func updateAvatarURL(_ url: String?) async throws {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        let payload = ProfileAvatarPayload(avatar_url: url)
        try await client.from("profiles")
            .update(payload)
            .eq("id", value: me.uuidString)
            .execute()
    }

    // MARK: - Storage
    func uploadAvatar(data: Data, userId: UUID) async throws -> String {
        let client = try requireClient()
        let path = "\(userId.uuidString.lowercased())/avatar-\(Int(Date().timeIntervalSince1970)).jpg"
        _ = try await client.storage
            .from("avatars")
            .upload(
                path,
                data: data,
                options: FileOptions(cacheControl: "3600", contentType: "image/jpeg", upsert: false)
            )
        let publicURL = try client.storage.from("avatars").getPublicURL(path: path)
        return publicURL.absoluteString
    }

    func uploadVoice(data: Data, userId: UUID) async throws -> String {
        let client = try requireClient()
        let path = "\(userId.uuidString.lowercased())/\(UUID().uuidString.lowercased()).m4a"
        _ = try await client.storage
            .from("voice")
            .upload(
                path,
                data: data,
                options: FileOptions(cacheControl: "3600", contentType: "audio/m4a", upsert: false)
            )
        let publicURL = try client.storage.from("voice").getPublicURL(path: path)
        return publicURL.absoluteString
    }

    func removeStorageFiles(bucket: String, paths: [String]) async {
        guard let client, !paths.isEmpty else { return }
        try? await client.storage.from(bucket).remove(paths: paths)
    }

    func listStorageFiles(bucket: String, folder: String) async -> [String] {
        guard let client else { return [] }
        let files = (try? await client.storage.from(bucket).list(path: folder)) ?? []
        return files.compactMap { file in
            let name = file.name
            guard !name.isEmpty, name != ".emptyFolderPlaceholder" else { return nil }
            return "\(folder)/\(name)"
        }
    }

    func removeAllUserStorageFiles(userId: UUID) async {
        let folder = userId.uuidString.lowercased()
        let avatarPaths = await listStorageFiles(bucket: "avatars", folder: folder)
        let voicePaths = await listStorageFiles(bucket: "voice", folder: folder)
        await removeStorageFiles(bucket: "avatars", paths: avatarPaths)
        await removeStorageFiles(bucket: "voice", paths: voicePaths)
    }

    func searchProfiles(query: String, excluding id: UUID) async throws -> [UserProfile] {
        let client = try requireClient()
        let safe = query.filter { $0.isLetter || $0.isNumber || $0 == "_" }
        guard !safe.isEmpty else { return [] }
        let rows: [ProfileRow] = try await client.from("profiles")
            .select()
            .or("username.ilike.%\(safe)%,display_name.ilike.%\(safe)%")
            .neq("id", value: id.uuidString)
            .limit(20)
            .execute()
            .value
        return rows.map(\.model)
    }

    func fetchProfiles(ids: [UUID]) async throws -> [UserProfile] {
        guard !ids.isEmpty else { return [] }
        let client = try requireClient()
        let values: [any PostgrestFilterValue] = ids.map { $0.uuidString }
        let rows: [ProfileRow] = try await client.from("profiles")
            .select()
            .in("id", values: values)
            .execute()
            .value
        return rows.map(\.model)
    }

    // MARK: - Subjects
    func fetchSubjects(userId: UUID) async throws -> [StudySubject] {
        let client = try requireClient()
        struct Row: Decodable {
            let id: UUID
            let name: String
            let emoji: String
            let color_hex: String
        }
        let rows: [Row] = try await client.from("subjects")
            .select()
            .eq("user_id", value: userId.uuidString)
            .order("created_at", ascending: true)
            .execute()
            .value
        return rows.map { StudySubject(id: $0.id, name: $0.name, emoji: $0.emoji, colorHex: $0.color_hex) }
    }

    func createSubjects(_ subjects: [StudySubject], userId: UUID) async throws {
        guard !subjects.isEmpty else { return }
        let client = try requireClient()
        let payloads = subjects.map {
            SubjectInsert(id: $0.id, user_id: userId, name: $0.name, emoji: $0.emoji, color_hex: $0.colorHex)
        }
        try await client.from("subjects").insert(payloads).execute()
    }

    func createSubject(_ subject: StudySubject, userId: UUID) async throws {
        try await createSubjects([subject], userId: userId)
    }

    // MARK: - Sessions
    func uploadSession(_ session: StudySession) async throws {
        let client = try requireClient()
        let payload = SessionInsert(
            id: session.id,
            user_id: session.userId,
            subject_id: session.subjectId,
            subject_name: session.subjectName,
            subject_emoji: session.subjectEmoji,
            started_at: session.startedAt,
            ended_at: session.endedAt,
            duration_seconds: session.durationSeconds,
            mode: session.mode.rawValue
        )
        try await client.from("study_sessions")
            .upsert(payload, onConflict: "id", ignoreDuplicates: true)
            .execute()
    }

    /// Upserts a running/completed session checkpoint. Unlike uploadSession this updates
    /// the row when it already exists so elapsed time can be synced while running.
    func upsertSessionCheckpoint(_ session: StudySession) async throws {
        let client = try requireClient()
        let payload = SessionInsert(
            id: session.id,
            user_id: session.userId,
            subject_id: session.subjectId,
            subject_name: session.subjectName,
            subject_emoji: session.subjectEmoji,
            started_at: session.startedAt,
            ended_at: session.endedAt,
            duration_seconds: session.durationSeconds,
            mode: session.mode.rawValue
        )
        try await client.from("study_sessions")
            .upsert(payload, onConflict: "id")
            .execute()
    }

    func fetchSessions(userId: UUID) async throws -> [StudySession] {
        let client = try requireClient()
        let rows: [SessionRow] = try await client.from("study_sessions")
            .select()
            .eq("user_id", value: userId.uuidString)
            .order("started_at", ascending: false)
            .limit(1000)
            .execute()
            .value
        return rows.map {
            StudySession(
                id: $0.id,
                userId: $0.user_id,
                subjectId: $0.subject_id,
                subjectName: $0.subject_name,
                subjectEmoji: $0.subject_emoji,
                startedAt: $0.started_at,
                endedAt: $0.ended_at,
                durationSeconds: $0.duration_seconds,
                mode: TimerMode(rawValue: $0.mode) ?? .stopwatch
            )
        }
    }

    // MARK: - Friends
    func fetchFriendLinks() async throws -> [FriendLinkRow] {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        return try await client.from("friendships")
            .select()
            .or("requester_id.eq.\(me.uuidString),addressee_id.eq.\(me.uuidString)")
            .order("created_at", ascending: false)
            .execute()
            .value
    }

    @discardableResult
    func sendFriendRequest(toUserId: UUID) async throws -> Bool {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        let existing: [FriendLinkRow] = try await client.from("friendships")
            .select()
            .or("and(requester_id.eq.\(me.uuidString),addressee_id.eq.\(toUserId.uuidString)),and(requester_id.eq.\(toUserId.uuidString),addressee_id.eq.\(me.uuidString))")
            .limit(1)
            .execute()
            .value
        if let link = existing.first {
            if link.status == "declined" {
                let payload = FriendshipStatusPayload(status: "pending")
                try await client.from("friendships")
                    .update(payload)
                    .eq("id", value: link.id.uuidString)
                    .execute()
                return true
            }
            return false
        }
        let insert = FriendshipInsert(requester_id: me, addressee_id: toUserId, status: "pending")
        try await client.from("friendships").insert(insert).execute()
        return true
    }

    func respondToRequest(id: UUID, accept: Bool) async throws {
        let client = try requireClient()
        if accept {
            let payload = FriendshipStatusPayload(status: "accepted")
            try await client.from("friendships").update(payload).eq("id", value: id.uuidString).execute()
        } else {
            try await client.from("friendships").delete().eq("id", value: id.uuidString).execute()
        }
    }

    func fetchLiveStatus(ids: [UUID]) async throws -> [LiveStatusRow] {
        guard !ids.isEmpty else { return [] }
        let client = try requireClient()
        let values: [any PostgrestFilterValue] = ids.map { $0.uuidString }
        return try await client.from("live_status")
            .select()
            .in("user_id", values: values)
            .execute()
            .value
    }

    func setLiveStatus(isStudying: Bool, subjectName: String, subjectEmoji: String, startedAt: Date?) async throws {
        guard let me = currentUserId else { return }
        let client = try requireClient()
        let payload = LiveStatusUpsert(
            user_id: me,
            is_studying: isStudying,
            subject_name: subjectName,
            subject_emoji: subjectEmoji,
            started_at: startedAt,
            updated_at: Date()
        )
        try await client.from("live_status").upsert(payload, onConflict: "user_id").execute()
    }

    /// Best-effort live status update. Timer flows never surface presence errors.
    func setLiveStatusSafe(isStudying: Bool, subjectName: String = "Studying", subjectEmoji: String = "📚") async {
        guard currentUserId != nil else { return }
        do {
            try await setLiveStatus(
                isStudying: isStudying,
                subjectName: subjectName,
                subjectEmoji: subjectEmoji,
                startedAt: isStudying ? Date() : nil
            )
        } catch {
            Log.debug("Live status update skipped: \(error.localizedDescription)")
        }
    }

    func sendNudge(toUserId: UUID, message: String) async throws {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        let payload = NudgeInsert(from_user_id: me, to_user_id: toUserId, message: message)
        try await client.from("nudges").insert(payload).execute()
    }

    // MARK: - Leaderboard
    func fetchLeaderboard(scope: LeaderboardScope, period: LeaderboardPeriod) async throws -> [LeaderboardEntry] {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        let params = LeaderboardParams(p_scope: scope.serverValue, p_period: period.serverValue)
        let rows: [LeaderboardRow] = try await client.rpc("get_leaderboard", params: params).execute().value
        return rows.map {
            LeaderboardEntry(
                userId: $0.user_id,
                username: $0.username,
                displayName: $0.display_name,
                avatarEmoji: $0.avatar_emoji,
                avatarColor: $0.avatar_color,
                avatarURL: $0.avatar_url,
                totalSeconds: $0.total_seconds,
                rank: $0.position,
                isCurrentUser: $0.user_id == me,
                isStudying: $0.is_studying ?? false,
                studyingSubject: $0.studying_subject
            )
        }
    }

    func fetchProfileStats(userId: UUID) async throws -> Int {
        let client = try requireClient()
        let rows: [ProfileStatsRow] = try await client
            .rpc("get_profile_stats", params: ProfileStatsParams(p_user_id: userId))
            .execute()
            .value
        return rows.first?.total_seconds ?? 0
    }

    // MARK: - Meta
    func fetchLatestVersion() async throws -> AppVersionInfo? {
        let client = try requireClient()
        let rows: [VersionRow] = try await client.from("app_versions")
            .select()
            .order("created_at", ascending: false)
            .limit(1)
            .execute()
            .value
        guard let row = rows.first else { return nil }
        return AppVersionInfo(
            id: row.id,
            latestVersion: row.latest_version,
            minVersion: row.min_version,
            releaseNotes: row.release_notes,
            downloadURL: row.download_url,
            forceUpdate: row.force_update,
            createdAt: row.created_at
        )
    }

    func publishVersion(latest: String, minimum: String, notes: String, downloadURL: String, forceUpdate: Bool) async throws {
        let client = try requireClient()
        let payload = VersionInsert(
            latest_version: latest,
            min_version: minimum,
            release_notes: notes,
            download_url: downloadURL,
            force_update: forceUpdate
        )
        try await client.from("app_versions").insert(payload).execute()
    }

    func fetchAnnouncements() async throws -> [Announcement] {
        let client = try requireClient()
        let rows: [AnnouncementRow] = try await client.from("announcements")
            .select()
            .order("created_at", ascending: false)
            .limit(50)
            .execute()
            .value
        return rows.map {
            Announcement(
                id: $0.id,
                title: $0.title,
                body: $0.body,
                kind: $0.kind,
                link: $0.link,
                createdAt: $0.created_at
            )
        }
    }

    func postAnnouncement(title: String, body: String, kind: String, link: String?) async throws {
        let client = try requireClient()
        let payload = AnnouncementInsert(title: title, body: body, kind: kind, link: link)
        try await client.from("announcements").insert(payload).execute()
    }

    func fetchReports() async throws -> [ReportRow] {
        let client = try requireClient()
        return try await client.from("message_reports")
            .select()
            .order("created_at", ascending: false)
            .limit(100)
            .execute()
            .value
    }

    func deleteMessageAsAdmin(id: UUID) async throws {
        let client = try requireClient()
        try await client.from("messages").delete().eq("id", value: id.uuidString).execute()
    }

    // MARK: - Feedback
    func submitFeedback(category: FeedbackCategory, message: String, rating: Int?, platform: String, appVersion: String) async throws {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        let payload = FeedbackInsert(
            user_id: me,
            category: category.rawValue,
            message: message,
            rating: rating,
            platform: platform,
            app_version: appVersion
        )
        try await client.from("feedback").insert(payload).execute()
    }

    func fetchFeedback(limit: Int = 100) async throws -> [FeedbackItem] {
        let client = try requireClient()
        let rows: [FeedbackRow] = try await client.from("feedback")
            .select()
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .value
        return rows.map {
            FeedbackItem(
                id: $0.id,
                userId: $0.user_id,
                category: FeedbackCategory(rawValue: $0.category) ?? .other,
                message: $0.message,
                rating: $0.rating,
                platform: $0.platform,
                appVersion: $0.app_version,
                createdAt: $0.created_at
            )
        }
    }

    // MARK: - Chat
    func fetchChannels() async throws -> [ChatChannel] {
        let client = try requireClient()
        let rows: [ChannelRow] = try await client.from("channels")
            .select()
            .order("sort_order", ascending: true)
            .execute()
            .value
        return rows.map {
            ChatChannel(
                id: $0.id,
                name: $0.name,
                emoji: $0.emoji,
                colorHex: $0.color_hex,
                description: $0.description,
                sortOrder: $0.sort_order
            )
        }
    }

    func fetchRecentMessages(limit: Int = 200) async throws -> [MessageRow] {
        let client = try requireClient()
        return try await client.from("messages")
            .select()
            .eq("is_deleted", value: false)
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .value
    }

    func fetchMessages(channelId: UUID, before: Date?, limit: Int = 50) async throws -> [MessageRow] {
        let client = try requireClient()
        var query = client.from("messages")
            .select()
            .eq("channel_id", value: channelId.uuidString)
            .eq("is_deleted", value: false)
        if let before {
            query = query.lt("created_at", value: before)
        }
        return try await query
            .order("created_at", ascending: false)
            .limit(limit)
            .execute()
            .value
    }

    func fetchMessages(ids: [UUID]) async throws -> [MessageRow] {
        guard !ids.isEmpty else { return [] }
        let client = try requireClient()
        let values: [any PostgrestFilterValue] = ids.map { $0.uuidString }
        return try await client.from("messages")
            .select()
            .in("id", values: values)
            .execute()
            .value
    }

    @discardableResult
    func sendMessage(channelId: UUID, body: String, replyTo: UUID?) async throws -> UUID {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        let id = UUID()
        let payload = MessageInsert(
            id: id,
            channel_id: channelId,
            user_id: me,
            body: body,
            kind: "text",
            audio_url: nil,
            audio_duration_ms: nil,
            reply_to: replyTo
        )
        try await client.from("messages").insert(payload).execute()
        return id
    }

    @discardableResult
    func sendVoiceMessage(channelId: UUID, audioURL: String, durationMs: Int, replyTo: UUID?) async throws -> UUID {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        let id = UUID()
        let payload = MessageInsert(
            id: id,
            channel_id: channelId,
            user_id: me,
            body: "🎤 Voice message",
            kind: "voice",
            audio_url: audioURL,
            audio_duration_ms: durationMs,
            reply_to: replyTo
        )
        try await client.from("messages").insert(payload).execute()
        return id
    }

    func deleteMessage(id: UUID) async throws {
        let client = try requireClient()
        try await client.from("messages").delete().eq("id", value: id.uuidString).execute()
    }

    func softDeleteMessage(id: UUID) async throws {
        let client = try requireClient()
        let payload = MessageDeletePayload(is_deleted: true)
        try await client.from("messages").update(payload).eq("id", value: id.uuidString).execute()
    }

    func reportMessage(id: UUID, reason: String) async throws {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        let payload = ReportInsert(message_id: id, reporter_id: me, reason: reason)
        try await client.from("message_reports").insert(payload).execute()
    }

    func fetchLastReads() async throws -> [LastReadRow] {
        guard let me = currentUserId else { return [] }
        let client = try requireClient()
        return try await client.from("last_read")
            .select()
            .eq("user_id", value: me.uuidString)
            .execute()
            .value
    }

    func markChannelRead(channelId: UUID, at date: Date = Date()) async throws {
        guard let me = currentUserId else { return }
        let client = try requireClient()
        let payload = LastReadUpsert(channel_id: channelId, user_id: me, last_read_at: date)
        try await client.from("last_read").upsert(payload, onConflict: "channel_id,user_id").execute()
    }

    // MARK: - Blocks
    func fetchBlocks() async throws -> [BlockRow] {
        guard let me = currentUserId else { return [] }
        let client = try requireClient()
        return try await client.from("blocks")
            .select()
            .eq("blocker_id", value: me.uuidString)
            .order("created_at", ascending: false)
            .execute()
            .value
    }

    func blockUser(id: UUID) async throws {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        let payload = BlockInsert(blocker_id: me, blocked_id: id)
        try await client.from("blocks").upsert(payload, onConflict: "blocker_id,blocked_id", ignoreDuplicates: true).execute()
    }

    func unblockUser(id: UUID) async throws {
        guard let me = currentUserId else { throw AppError.notSignedIn }
        let client = try requireClient()
        try await client.from("blocks")
            .delete()
            .eq("blocker_id", value: me.uuidString)
            .eq("blocked_id", value: id.uuidString)
            .execute()
    }

    // MARK: - Account
    func deleteAccount() async throws {
        let client = try requireClient()
        try await client.rpc("delete_my_account").execute()
        try? await client.auth.signOut()
    }

    static func storagePath(fromPublicURL urlString: String?, bucket: String) -> String? {
        guard let urlString, let range = urlString.range(of: "/storage/v1/object/public/\(bucket)/") else { return nil }
        let path = String(urlString[range.upperBound...])
        return path.isEmpty ? nil : path
    }
}
