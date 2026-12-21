import Foundation
import Observation
import SwiftUI

enum TimerRunState: String, Codable {
    case running
    case paused
}

struct PersistedTimerState: Codable {
    var sessionId: UUID
    var mode: TimerMode
    var subjectId: UUID?
    var subjectName: String
    var subjectEmoji: String
    // Overall timer start (stopwatch/focus). For pomodoro this is the current focus-leg start.
    var startedAt: Date
    var accumulatedPausedSeconds: Int
    var pausedAt: Date?
    var state: TimerRunState
    var targetSeconds: Int
    var pomodoroPhase: PomodoroPhase
    var completedPomodoros: Int
    // Phase timing (used for focus/pomodoro countdown; for stopwatch same as overall)
    var phaseStartedAt: Date
    var phaseAccumulatedPausedSeconds: Int
    var phasePausedAt: Date?
    var lastCheckpointSeconds: Int
    var focusMinutes: Int
}

@MainActor
@Observable
final class TimerStore {
    static let shared = TimerStore()

    private enum Keys {
        static let state = "studyrace.timer.state.v1"
    }

    private(set) var active: PersistedTimerState?
    private(set) var tickNow: Date = Date()
    private(set) var lastSavedSeconds: Int = 0
    private(set) var didJustFinish: Bool = false
    private(set) var syncStatus: String = "Synced"

    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private var lastLiveStatusPing: Date = .distantPast
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private let supabase = SupabaseService.shared
    @ObservationIgnored private let persistence = PersistenceService.shared
    @ObservationIgnored private let notifications = NotificationService.shared

    private init() {
        load()
    }

    // MARK: - Derived
    var isActive: Bool { active != nil }
    var isRunning: Bool { active?.state == .running }
    var isPaused: Bool { active?.state == .paused }

    var mode: TimerMode { active?.mode ?? .focus }
    var phase: PomodoroPhase { active?.pomodoroPhase ?? .focus }
    var completedPomodoros: Int { active?.completedPomodoros ?? 0 }
    var subjectName: String { active?.subjectName ?? "General Study" }
    var subjectEmoji: String { active?.subjectEmoji ?? "📚" }
    var subjectId: UUID? { active?.subjectId }

    var elapsedSeconds: Int {
        guard let s = active else { return 0 }
        return Self.elapsed(for: s, now: tickNow)
    }

    var phaseElapsedSeconds: Int {
        guard let s = active else { return 0 }
        return Self.phaseElapsed(for: s, now: tickNow)
    }

    var targetSeconds: Int { active?.targetSeconds ?? 0 }

    var remainingSeconds: Int {
        guard let s = active else { return 0 }
        if s.mode == .stopwatch { return elapsedSeconds }
        return max(s.targetSeconds - phaseElapsedSeconds, 0)
    }

    var displaySeconds: Int {
        guard let s = active else { return 0 }
        return s.mode == .stopwatch ? elapsedSeconds : remainingSeconds
    }

    var progress: Double {
        guard let s = active else { return 0 }
        if s.mode == .stopwatch {
            let hourFraction = Double(elapsedSeconds % 3600) / 3600.0
            return elapsedSeconds == 0 ? 0 : max(hourFraction, 0.004)
        }
        guard s.targetSeconds > 0 else { return 0 }
        return min(Double(phaseElapsedSeconds) / Double(s.targetSeconds), 1)
    }

    var formattedTime: String { formatTimeHMS(seconds: displaySeconds) }

    var phaseLabel: String {
        guard let s = active else { return "Ready" }
        switch s.mode {
        case .stopwatch: return "Stopwatch"
        case .focus: return "Focus session"
        case .pomodoro: return s.pomodoroPhase.rawValue
        }
    }

    var statusLabel: String {
        if didJustFinish && !isActive { return "Saved" }
        guard let s = active else { return "Ready" }
        if s.state == .running {
            switch s.mode {
            case .stopwatch: return "Studying"
            case .focus: return "Deep focus"
            case .pomodoro: return s.pomodoroPhase == .focus ? "Deep focus" : "Resting"
            }
        }
        return "Paused"
    }

    var isBreak: Bool {
        guard let s = active else { return false }
        return s.mode == .pomodoro && s.pomodoroPhase != .focus
    }

    var progressCaption: String {
        guard let s = active else { return "Every minute counts" }
        switch s.mode {
        case .stopwatch:
            return "Every minute counts"
        case .focus:
            return s.state == .running ? "Stay with it" : "Ready when you are"
        case .pomodoro:
            if s.pomodoroPhase == .focus {
                let remaining = 4 - (s.completedPomodoros % 4)
                return "\(remaining) focus round\(remaining == 1 ? "" : "s") until a long break"
            }
            return "Breathe, stretch, hydrate"
        }
    }

    static func elapsed(for state: PersistedTimerState, now: Date) -> Int {
        let end = state.pausedAt ?? now
        let raw = end.timeIntervalSince(state.startedAt) - Double(state.accumulatedPausedSeconds)
        return max(Int(raw), 0)
    }

    static func phaseElapsed(for state: PersistedTimerState, now: Date) -> Int {
        let end = state.phasePausedAt ?? now
        let raw = end.timeIntervalSince(state.phaseStartedAt) - Double(state.phaseAccumulatedPausedSeconds)
        return max(Int(raw), 0)
    }

    // MARK: - Persistence
    private func load() {
        guard let data = defaults.data(forKey: Keys.state),
              let decoded = try? JSONDecoder().decode(PersistedTimerState.self, from: data) else {
            active = nil
            return
        }
        active = decoded
        tickNow = Date()
    }

    private func persist() {
        guard let active else {
            defaults.removeObject(forKey: Keys.state)
            return
        }
        if let data = try? JSONEncoder().encode(active) {
            defaults.set(data, forKey: Keys.state)
        }
    }

    private func clearPersisted() {
        defaults.removeObject(forKey: Keys.state)
    }

    // MARK: - Lifecycle hooks
    func restoreOnLaunchOrForeground() async {
        load()
        tickNow = Date()
        guard let s = active else {
            await clearStaleLiveStatusIfNeeded()
            return
        }

        if s.mode != .stopwatch {
            let pElapsed = Self.phaseElapsed(for: s, now: tickNow)
            if pElapsed >= s.targetSeconds {
                await autoCompleteExpiredPhase(state: s)
                return
            }
        }

        if s.state == .running {
            startTicker()
            scheduleEndNotificationIfNeeded()
            await pingLiveStatusIfNeeded(force: true)
            await checkpointIfNeeded(force: false)
        } else {
            stopTicker()
            // If paused and no recent checkpoint, clear live status (stale guard).
            await clearStaleLiveStatusIfNeeded()
        }
    }

    func handleBecameActive() async {
        await restoreOnLaunchOrForeground()
    }

    func handleEnteredBackground() async {
        tickNow = Date()
        guard active != nil else { return }
        persist()
        await checkpointIfNeeded(force: true)
    }

    // MARK: - Controls
    func start(mode: TimerMode, focusMinutes: Int, subject: StudySubject?) {
        if active != nil {
            resume()
            return
        }
        let now = Date()
        let mins = max(1, min(focusMinutes, 180))
        let target = mode == .stopwatch ? 0 : mins * 60
        let phase: PomodoroPhase = .focus
        let state = PersistedTimerState(
            sessionId: UUID(),
            mode: mode,
            subjectId: subject?.id,
            subjectName: subject?.name ?? "General Study",
            subjectEmoji: subject?.emoji ?? "📚",
            startedAt: now,
            accumulatedPausedSeconds: 0,
            pausedAt: nil,
            state: .running,
            targetSeconds: target,
            pomodoroPhase: phase,
            completedPomodoros: 0,
            phaseStartedAt: now,
            phaseAccumulatedPausedSeconds: 0,
            phasePausedAt: nil,
            lastCheckpointSeconds: 0,
            focusMinutes: mins
        )
        active = state
        didJustFinish = false
        lastSavedSeconds = 0
        persist()
        tickNow = now
        startTicker()
        scheduleEndNotificationIfNeeded()
        Task { await pingLiveStatusIfNeeded(force: true) }
        Haptics.medium()
    }

    func resume() {
        guard var s = active, s.state == .paused else { return }
        let now = Date()
        if let pausedAt = s.pausedAt {
            s.accumulatedPausedSeconds += max(Int(now.timeIntervalSince(pausedAt)), 0)
            s.pausedAt = nil
        }
        if let phasePausedAt = s.phasePausedAt {
            s.phaseAccumulatedPausedSeconds += max(Int(now.timeIntervalSince(phasePausedAt)), 0)
            s.phasePausedAt = nil
        }
        s.state = .running
        active = s
        tickNow = now
        persist()
        startTicker()
        scheduleEndNotificationIfNeeded()
        Task { await pingLiveStatusIfNeeded(force: true) }
        Haptics.soft()
    }

    func pause() {
        guard var s = active, s.state == .running else { return }
        let now = Date()
        s.pausedAt = now
        s.phasePausedAt = now
        s.state = .paused
        active = s
        tickNow = now
        persist()
        stopTicker()
        notifications.cancelTimerEnd(identifier: "timer-end")
        Task {
            await checkpointIfNeeded(force: true)
            await clearStaleLiveStatusIfNeeded()
        }
        Haptics.soft()
    }

    func toggleStartPause(mode: TimerMode, focusMinutes: Int, subject: StudySubject?) {
        if let s = active {
            if s.state == .running { pause() } else { resume() }
        } else {
            start(mode: mode, focusMinutes: focusMinutes, subject: subject)
        }
    }

    func resetDiscard() async {
        guard active != nil else { return }
        stopTicker()
        notifications.cancelTimerEnd(identifier: "timer-end")
        active = nil
        clearPersisted()
        didJustFinish = false
        lastSavedSeconds = 0
        syncStatus = "Synced"
        await clearStaleLiveStatusIfNeeded()
        await AppState.shared.refreshTotalsLight()
    }

    /// Finish and save the current session. Only this (and auto-complete) ends a session.
    func finishAndSave() async {
        guard let s = active else { return }
        let now = Date()
        tickNow = now
        stopTicker()
        notifications.cancelTimerEnd(identifier: "timer-end")

        let studyElapsed = currentStudyElapsed(for: s, now: now)
        let isStudyPhase = !(s.mode == .pomodoro && s.pomodoroPhase != .focus)

        // Clear active state first to avoid duplicate saves.
        active = nil
        clearPersisted()

        guard isStudyPhase, studyElapsed >= Config.minimumSessionSeconds else {
            await clearStaleLiveStatusIfNeeded()
            syncStatus = "Synced"
            lastSavedSeconds = 0
            didJustFinish = false
            await AppState.shared.refreshAfterSessionSave()
            return
        }

        let session = makeSession(from: s, elapsed: studyElapsed, endedAt: now)
        await saveSession(session, isFinal: true)
        lastSavedSeconds = session.durationSeconds
        didJustFinish = true
        await clearStaleLiveStatusIfNeeded()
        await AppState.shared.refreshAfterSessionSave()
    }

    func skipBreak() {
        guard var s = active, s.mode == .pomodoro, s.pomodoroPhase != .focus else { return }
        let now = Date()
        s.pomodoroPhase = .focus
        s.targetSeconds = max(1, min(s.focusMinutes, 180)) * 60
        s.phaseStartedAt = now
        s.phaseAccumulatedPausedSeconds = 0
        s.phasePausedAt = s.state == .paused ? now : nil
        s.startedAt = now
        s.accumulatedPausedSeconds = 0
        s.pausedAt = s.state == .paused ? now : nil
        s.sessionId = UUID()
        s.lastCheckpointSeconds = 0
        active = s
        tickNow = now
        persist()
        if s.state == .running {
            scheduleEndNotificationIfNeeded()
        } else {
            notifications.cancelTimerEnd(identifier: "timer-end")
        }
    }

    func updateSubject(_ subject: StudySubject?) {
        guard var s = active else { return }
        s.subjectId = subject?.id
        s.subjectName = subject?.name ?? "General Study"
        s.subjectEmoji = subject?.emoji ?? "📚"
        active = s
        persist()
        Task { await pingLiveStatusIfNeeded(force: true) }
    }

    func updateFocusMinutes(_ minutes: Int) {
        let mins = max(1, min(minutes, 180))
        guard var s = active else { return }
        s.focusMinutes = mins
        // Only apply to target if not actively counting a focus phase.
        if s.mode == .focus, s.state != .running, phaseElapsedSeconds == 0 {
            s.targetSeconds = mins * 60
        }
        if s.mode == .pomodoro, s.pomodoroPhase == .focus, s.state != .running, phaseElapsedSeconds == 0 {
            s.targetSeconds = mins * 60
        }
        active = s
        persist()
    }

    // MARK: - Ticker
    private func startTicker() {
        stopTicker()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.tick()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    private func tick() async {
        tickNow = Date()
        guard let s = active, s.state == .running else { return }

        if s.mode != .stopwatch {
            let pElapsed = Self.phaseElapsed(for: s, now: tickNow)
            if pElapsed >= s.targetSeconds {
                await completePhaseOrSession()
                return
            }
        }

        await checkpointIfNeeded(force: false)
        await pingLiveStatusIfNeeded(force: false)
    }

    private func completePhaseOrSession() async {
        guard let s = active else { return }
        let now = Date()
        tickNow = now
        stopTicker()
        notifications.cancelTimerEnd(identifier: "timer-end")
        Haptics.success()

        if s.mode == .focus {
            let session = makeFocusSession(from: s, durationSeconds: s.targetSeconds)
            active = nil
            clearPersisted()
            await saveSession(session, isFinal: true)
            lastSavedSeconds = session.durationSeconds
            didJustFinish = true
            await clearStaleLiveStatusIfNeeded()
            await AppState.shared.refreshAfterSessionSave()
            return
        }

        if s.mode == .pomodoro {
            if s.pomodoroPhase == .focus {
                let focusSession = makeFocusSession(from: s, durationSeconds: s.targetSeconds)
                await saveSession(focusSession, isFinal: true)
                lastSavedSeconds = focusSession.durationSeconds
                didJustFinish = true

                var next = s
                next.completedPomodoros += 1
                next.pomodoroPhase = (next.completedPomodoros % 4 == 0) ? .longBreak : .shortBreak
                next.targetSeconds = next.pomodoroPhase == .longBreak ? 15 * 60 : 5 * 60
                next.phaseStartedAt = now
                next.phaseAccumulatedPausedSeconds = 0
                next.phasePausedAt = nil
                next.state = .running
                next.pausedAt = nil
                next.sessionId = UUID() // next focus leg id (used when focus resumes)
                next.startedAt = now
                next.accumulatedPausedSeconds = 0
                next.lastCheckpointSeconds = 0
                active = next
                persist()
                startTicker()
                scheduleEndNotificationIfNeeded()
                await pingLiveStatusIfNeeded(force: true)
                await AppState.shared.refreshAfterSessionSave()
                return
            } else {
                // Break finished -> move to focus (running), new focus leg.
                var next = s
                next.pomodoroPhase = .focus
                next.targetSeconds = max(1, min(s.focusMinutes, 180)) * 60
                next.phaseStartedAt = now
                next.phaseAccumulatedPausedSeconds = 0
                next.phasePausedAt = nil
                next.state = .running
                next.pausedAt = nil
                next.sessionId = UUID()
                next.startedAt = now
                next.accumulatedPausedSeconds = 0
                next.lastCheckpointSeconds = 0
                active = next
                tickNow = now
                persist()
                startTicker()
                scheduleEndNotificationIfNeeded()
                await pingLiveStatusIfNeeded(force: true)
                return
            }
        }

        // stopwatch shouldn't auto-complete
        startTicker()
    }

    private func autoCompleteExpiredPhase(state s: PersistedTimerState) async {
        tickNow = Date()
        stopTicker()
        notifications.cancelTimerEnd(identifier: "timer-end")

        if s.mode == .focus {
            let session = makeFocusSession(from: s, durationSeconds: s.targetSeconds)
            active = nil
            clearPersisted()
            await saveSession(session, isFinal: true)
            lastSavedSeconds = session.durationSeconds
            didJustFinish = true
            await clearStaleLiveStatusIfNeeded()
            await AppState.shared.refreshAfterSessionSave()
            return
        }

        if s.mode == .pomodoro {
            var next = s
            let now = Date()
            if s.pomodoroPhase == .focus {
                let focusSession = makeFocusSession(from: s, durationSeconds: s.targetSeconds)
                await saveSession(focusSession, isFinal: true)
                lastSavedSeconds = focusSession.durationSeconds
                didJustFinish = true

                next.completedPomodoros += 1
                next.pomodoroPhase = (next.completedPomodoros % 4 == 0) ? .longBreak : .shortBreak
                next.targetSeconds = next.pomodoroPhase == .longBreak ? 15 * 60 : 5 * 60
                next.phaseStartedAt = now
                next.phaseAccumulatedPausedSeconds = 0
                next.phasePausedAt = nil
                next.state = .running
                next.pausedAt = nil
                next.sessionId = UUID()
                next.startedAt = now
                next.accumulatedPausedSeconds = 0
                next.lastCheckpointSeconds = 0
                active = next
                persist()
                startTicker()
                scheduleEndNotificationIfNeeded()
                await pingLiveStatusIfNeeded(force: true)
                await AppState.shared.refreshAfterSessionSave()
                return
            } else {
                // Break expired while closed: move to focus, paused, ready.
                next.pomodoroPhase = .focus
                next.targetSeconds = max(1, min(s.focusMinutes, 180)) * 60
                next.phaseStartedAt = now
                next.phaseAccumulatedPausedSeconds = 0
                next.phasePausedAt = now
                next.state = .paused
                next.pausedAt = now
                next.sessionId = UUID()
                next.startedAt = now
                next.accumulatedPausedSeconds = 0
                next.lastCheckpointSeconds = 0
                active = next
                persist()
                stopTicker()
                await clearStaleLiveStatusIfNeeded()
                await AppState.shared.refreshAfterSessionSave()
                return
            }
        }

        active = s
        persist()
    }

    // MARK: - Checkpointing / sync
    private func checkpointIfNeeded(force: Bool) async {
        guard var s = active else { return }
        // Don't checkpoint break time.
        if s.mode == .pomodoro && s.pomodoroPhase != .focus { return }

        let now = Date()
        let elapsed = currentStudyElapsed(for: s, now: now)
        guard elapsed >= Config.minimumSessionSeconds else { return }
        if !force && elapsed - s.lastCheckpointSeconds < 60 { return }

        s.lastCheckpointSeconds = elapsed
        active = s
        persist()

        let session = makeSession(from: s, elapsed: elapsed, endedAt: now)
        await saveSession(session, isFinal: false)
    }

    private func currentStudyElapsed(for s: PersistedTimerState, now: Date) -> Int {
        let raw: Int
        if s.mode == .pomodoro {
            raw = Self.phaseElapsed(for: s, now: now)
        } else {
            raw = Self.elapsed(for: s, now: now)
        }
        return min(max(raw, 0), Config.maximumSessionSeconds)
    }

    private func makeSession(from s: PersistedTimerState, elapsed: Int, endedAt: Date) -> StudySession {
        let startedAt: Date
        if s.mode == .pomodoro {
            startedAt = s.phaseStartedAt
        } else {
            startedAt = s.startedAt
        }
        return StudySession(
            id: s.sessionId,
            userId: AppState.shared.currentUserId ?? UUID(),
            subjectId: s.subjectId,
            subjectName: s.subjectName,
            subjectEmoji: s.subjectEmoji,
            startedAt: startedAt,
            endedAt: endedAt,
            durationSeconds: min(max(elapsed, Config.minimumSessionSeconds), Config.maximumSessionSeconds),
            mode: s.mode
        )
    }

    private func makeFocusSession(from s: PersistedTimerState, durationSeconds: Int) -> StudySession {
        let startedAt = s.phaseStartedAt
        let capped = min(max(durationSeconds, Config.minimumSessionSeconds), Config.maximumSessionSeconds)
        return StudySession(
            id: s.sessionId,
            userId: AppState.shared.currentUserId ?? UUID(),
            subjectId: s.subjectId,
            subjectName: s.subjectName,
            subjectEmoji: s.subjectEmoji,
            startedAt: startedAt,
            endedAt: startedAt.addingTimeInterval(Double(capped)),
            durationSeconds: capped,
            mode: s.mode == .pomodoro ? .pomodoro : .focus
        )
    }

    private func saveSession(_ session: StudySession, isFinal: Bool) async {
        persistence.upsertSession(session, synced: false)
        syncStatus = "Pending sync"

        guard NetworkMonitor.shared.isOnline else {
            syncStatus = "Pending sync"
            return
        }
        do {
            try await supabase.upsertSessionCheckpoint(session)
            persistence.markSynced(ids: [session.id])
            syncStatus = "Synced"
            if isFinal {
                await AppState.shared.refreshAfterSessionSave()
            } else {
                await AppState.shared.refreshTotalsLight()
            }
        } catch {
            Log.error("Session checkpoint save failed: \(error.localizedDescription)")
            syncStatus = "Pending sync"
        }
    }

    // MARK: - Live status
    private func pingLiveStatusIfNeeded(force: Bool) async {
        guard let s = active else { return }
        let now = Date()
        if !force && now.timeIntervalSince(lastLiveStatusPing) < 45 { return }
        lastLiveStatusPing = now
        if s.state == .running, !(s.mode == .pomodoro && s.pomodoroPhase != .focus) {
            await supabase.setLiveStatusSafe(isStudying: true, subjectName: s.subjectName, subjectEmoji: s.subjectEmoji)
        } else {
            await supabase.setLiveStatusSafe(isStudying: false)
        }
    }

    func clearStaleLiveStatusIfNeeded() async {
        guard let s = active else {
            await supabase.setLiveStatusSafe(isStudying: false)
            return
        }
        let isStudying = s.state == .running && !(s.mode == .pomodoro && s.pomodoroPhase != .focus)
        if !isStudying {
            await supabase.setLiveStatusSafe(isStudying: false)
        }
    }

    // MARK: - Notification
    private func scheduleEndNotificationIfNeeded() {
        guard let s = active, s.state == .running, s.mode != .stopwatch else { return }
        let remaining = max(s.targetSeconds - Self.phaseElapsed(for: s, now: Date()), 0)
        guard remaining > 0 else { return }
        let isBreakPhase = s.mode == .pomodoro && s.pomodoroPhase != .focus
        let title = isBreakPhase ? "Break over 🌿" : "Focus complete ✨"
        let body = isBreakPhase ? "Ready for another calm round?" : "Beautiful work. Your session is saved."
        notifications.scheduleTimerEnd(after: remaining, title: title, body: body)
    }

    // MARK: - UI helpers
    func displayedSubject() -> StudySubject? {
        guard let id = subjectId else { return nil }
        return StudySubject(id: id, name: subjectName, emoji: subjectEmoji, colorHex: "#B8A9F0")
    }

    /// A live snapshot of the currently running/paused study session for totals/UI.
    /// For pomodoro breaks, returns nil (breaks are not study time).
    func liveSessionSnapshot(now: Date = Date()) -> StudySession? {
        guard let s = active else { return nil }
        if s.mode == .pomodoro && s.pomodoroPhase != .focus { return nil }
        let elapsed = currentStudyElapsed(for: s, now: now)
        guard elapsed > 0 else { return nil }
        let startedAt = s.mode == .pomodoro ? s.phaseStartedAt : s.startedAt
        return StudySession(
            id: s.sessionId,
            userId: AppState.shared.currentUserId ?? UUID(),
            subjectId: s.subjectId,
            subjectName: s.subjectName,
            subjectEmoji: s.subjectEmoji,
            startedAt: startedAt,
            endedAt: now,
            durationSeconds: elapsed,
            mode: s.mode
        )
    }
}
