import Foundation
import SwiftData

@MainActor
final class PersistenceService {
    static let shared = PersistenceService()

    let container: ModelContainer
    let context: ModelContext

    private init() {
        do {
            let schema = Schema([LocalSession.self])
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(for: schema, configurations: [config])
            context = ModelContext(container)
        } catch {
            // Fallback to in-memory so the app never crashes on launch.
            do {
                let schema = Schema([LocalSession.self])
                let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
                container = try ModelContainer(for: schema, configurations: [config])
                context = ModelContext(container)
                print("Persistence fallback to in-memory: \(error)")
            } catch {
                // Last resort: this should not happen, but avoid crashing in production.
                fatalError("Could not create ModelContainer: \(error)")
            }
        }
    }

    func saveSession(_ session: StudySession, synced: Bool = false) {
        let local = LocalSession.from(session, isSynced: synced)
        context.insert(local)
        try? context.save()
    }

    func fetchSessions(for userId: UUID) -> [StudySession] {
        let descriptor = FetchDescriptor<LocalSession>(
            predicate: #Predicate { $0.userId == userId },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        let items = (try? context.fetch(descriptor)) ?? []
        return items.map { $0.toStudySession() }
    }

    func fetchAllSessions() -> [StudySession] {
        let descriptor = FetchDescriptor<LocalSession>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        let items = (try? context.fetch(descriptor)) ?? []
        return items.map { $0.toStudySession() }
    }

    func totalSeconds(for userId: UUID) -> Int {
        fetchSessions(for: userId).reduce(0) { $0 + $1.durationSeconds }
    }

    func totalSecondsToday(for userId: UUID) -> Int {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        return fetchSessions(for: userId)
            .filter { $0.startedAt >= start }
            .reduce(0) { $0 + $1.durationSeconds }
    }

    func totalSecondsThisWeek(for userId: UUID) -> Int {
        let cal = Calendar.current
        let start = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())) ?? cal.startOfDay(for: Date())
        return fetchSessions(for: userId)
            .filter { $0.startedAt >= start }
            .reduce(0) { $0 + $1.durationSeconds }
    }

    func totalSecondsThisMonth(for userId: UUID) -> Int {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: Date())
        let start = cal.date(from: comps) ?? cal.startOfDay(for: Date())
        return fetchSessions(for: userId)
            .filter { $0.startedAt >= start }
            .reduce(0) { $0 + $1.durationSeconds }
    }

    func unsyncedSessions() -> [LocalSession] {
        let descriptor = FetchDescriptor<LocalSession>(
            predicate: #Predicate { $0.isSynced == false },
            sortBy: [SortDescriptor(\.startedAt, order: .forward)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    func markSynced(ids: [UUID]) {
        let descriptor = FetchDescriptor<LocalSession>()
        let items = (try? context.fetch(descriptor)) ?? []
        for item in items where ids.contains(item.id) {
            item.isSynced = true
        }
        try? context.save()
    }
}
