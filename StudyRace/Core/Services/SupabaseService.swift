import Foundation
import Supabase

@MainActor
final class SupabaseService {
    static let shared = SupabaseService()

    let client: SupabaseClient?

    private init() {
        if Config.isDemoMode {
            client = nil
        } else {
            if let url = URL(string: Config.supabaseURL) {
                client = SupabaseClient(supabaseURL: url, supabaseKey: Config.supabaseAnonKey)
            } else {
                client = nil
            }
        }
    }

    var isAvailable: Bool { client != nil && !Config.isDemoMode }

    // MARK: - Auth
    func signUp(email: String, password: String, username: String, displayName: String) async throws {
        guard let client else { return }
        let metadata: [String: AnyJSON] = [
            "username": .string(username),
            "display_name": .string(displayName)
        ]
        try await client.auth.signUp(email: email, password: password, data: metadata)
    }

    func signIn(email: String, password: String) async throws {
        guard let client else { return }
        try await client.auth.signIn(email: email, password: password)
    }

    func signOut() async {
        guard let client else { return }
        try? await client.auth.signOut()
    }

    func currentUserId() async -> UUID? {
        guard let client else { return nil }
        let session = try? await client.auth.session
        return session?.user.id
    }

    // MARK: - Sessions
    struct SessionInsert: Encodable {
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

    func syncSession(_ session: StudySession) async {
        guard let client else { return }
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
        do {
            try await client.from("study_sessions").insert(payload).execute()
        } catch {
            print("Supabase sync failed: \(error)")
        }
    }

    func fetchMySessions(userId: UUID) async -> [StudySession] {
        guard let client else { return [] }
        struct Row: Decodable {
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
        do {
            let rows: [Row] = try await client.from("study_sessions")
                .select()
                .eq("user_id", value: userId.uuidString)
                .order("started_at", ascending: false)
                .execute()
                .value
            return rows.map { r in
                StudySession(
                    id: r.id,
                    userId: r.user_id,
                    subjectId: r.subject_id,
                    subjectName: r.subject_name,
                    subjectEmoji: r.subject_emoji,
                    startedAt: r.started_at,
                    endedAt: r.ended_at,
                    durationSeconds: r.duration_seconds,
                    mode: TimerMode(rawValue: r.mode) ?? .stopwatch
                )
            }
        } catch {
            print("Supabase fetch failed: \(error)")
            return []
        }
    }
}
