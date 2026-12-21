import Foundation
import SwiftData
import SwiftUI

@MainActor
final class PersistenceService {
    static let shared = PersistenceService()

    let container: ModelContainer?
    let context: ModelContext?

    private init() {
        let schema = Schema([LocalSession.self])
        if let disk = try? ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)]
        ) {
            container = disk
            context = ModelContext(disk)
            return
        }

        if let memory = try? ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        ) {
            Log.error("Local store unavailable; using in-memory SwiftData.")
            container = memory
            context = ModelContext(memory)
            return
        }

        Log.error("SwiftData could not be initialized; local sessions will not persist.")
        container = nil
        context = nil
    }

    func saveSession(_ session: StudySession, synced: Bool = false) {
        guard let context else { return }
        let local = LocalSession.from(session, isSynced: synced)
        context.insert(local)
        do {
            try context.save()
        } catch {
            Log.error("Failed to save local session: \(error.localizedDescription)")
        }
    }

    /// Inserts or updates a session by id. Used for running-session checkpoints.
    func upsertSession(_ session: StudySession, synced: Bool = false) {
        guard let context else { return }
        let descriptor = FetchDescriptor<LocalSession>(
            predicate: #Predicate { $0.id == session.id }
        )
        do {
            if let existing = try context.fetch(descriptor).first {
                existing.userId = session.userId
                existing.subjectId = session.subjectId
                existing.subjectName = session.subjectName
                existing.subjectEmoji = session.subjectEmoji
                existing.startedAt = session.startedAt
                existing.endedAt = session.endedAt
                existing.durationSeconds = session.durationSeconds
                existing.modeRaw = session.mode.rawValue
                existing.isSynced = synced
            } else {
                context.insert(LocalSession.from(session, isSynced: synced))
            }
            try context.save()
        } catch {
            Log.error("Failed to upsert local session: \(error.localizedDescription)")
        }
    }

    func insertIfMissing(_ sessions: [StudySession]) {
        guard let context else { return }
        let existing: [LocalSession]
        do {
            existing = try context.fetch(FetchDescriptor<LocalSession>())
        } catch {
            Log.error("Failed to fetch local sessions: \(error.localizedDescription)")
            return
        }
        let existingIDs = Set(existing.map(\.id))
        var inserted = false
        for session in sessions where !existingIDs.contains(session.id) {
            context.insert(LocalSession.from(session, isSynced: true))
            inserted = true
        }
        if inserted {
            do { try context.save() } catch {
                Log.error("Failed to merge remote sessions: \(error.localizedDescription)")
            }
        }
    }

    func fetchSessions(for userId: UUID) -> [StudySession] {
        guard let context else { return [] }
        let descriptor = FetchDescriptor<LocalSession>(
            predicate: #Predicate { $0.userId == userId },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        do {
            return try context.fetch(descriptor).map { $0.toStudySession() }
        } catch {
            Log.error("Failed to fetch local sessions: \(error.localizedDescription)")
            return []
        }
    }

    func markSynced(ids: [UUID]) {
        guard let context, !ids.isEmpty else { return }
        let all: [LocalSession]
        do { all = try context.fetch(FetchDescriptor<LocalSession>()) } catch { return }
        let idSet = Set(ids)
        for item in all where idSet.contains(item.id) {
            item.isSynced = true
        }
        try? context.save()
    }

    func pendingSessions(for userId: UUID) -> [StudySession] {
        guard let context else { return [] }
        let descriptor = FetchDescriptor<LocalSession>(
            predicate: #Predicate { $0.isSynced == false && $0.userId == userId },
            sortBy: [SortDescriptor(\.startedAt, order: .forward)]
        )
        do {
            return try context.fetch(descriptor).map { $0.toStudySession() }
        } catch {
            return []
        }
    }

    func allPendingCount() -> Int {
        guard let context else { return 0 }
        let descriptor = FetchDescriptor<LocalSession>(predicate: #Predicate { $0.isSynced == false })
        return (try? context.fetchCount(descriptor)) ?? 0
    }

    func deleteAll() {
        guard let context else { return }
        guard let all = try? context.fetch(FetchDescriptor<LocalSession>()) else { return }
        for item in all { context.delete(item) }
        try? context.save()
    }
}

/// Applies the model container only when SwiftData could be initialized.
struct ModelContainerModifier: ViewModifier {
    let container: ModelContainer?

    func body(content: Content) -> some View {
        if let container {
            content.modelContainer(container)
        } else {
            content
        }
    }
}
