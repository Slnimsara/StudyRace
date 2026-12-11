import Foundation
import SwiftUI
import Observation

@MainActor
@Observable
final class TimerViewModel {
    // Configuration
    var mode: TimerMode = .stopwatch
    var selectedSubject: StudySubject
    var availableSubjects: [StudySubject]

    // Focus settings
    var focusDurationMinutes: Int = 25
    let focusPresets: [Int] = [25, 45, 60, 90]

    // Pomodoro settings
    var pomodoroFocusMinutes: Int = 25
    var pomodoroBreakMinutes: Int = 5
    var pomodoroLongBreakMinutes: Int = 15
    var pomodoroCyclesBeforeLongBreak: Int = 4

    // Runtime
    var isRunning: Bool = false
    var isPaused: Bool = false
    var hasStarted: Bool = false
    var elapsedSeconds: Int = 0
    var remainingSeconds: Int = 25 * 60
    var pomodoroPhase: PomodoroPhase = .focus
    var pomodoroCompletedFocusSessions: Int = 0
    var totalFocusedSeconds: Int = 0 // counts only focus/study time (not breaks)

    // Strict focus
    var strictFocusEnabled: Bool = false
    var strictFocusWarning: String?

    // UI
    var showFinishConfirm: Bool = false
    var showSubjectCreator: Bool = false
    var newSubjectName: String = ""
    var newSubjectEmoji: String = "📚"

    // Internal timing
    private var phaseStartDate: Date?
    private var accumulatedSeconds: Int = 0
    private var timer: Timer?
    private var sessionStartDate: Date?

    // Completion callback
    var onSessionCompleted: ((StudySession) -> Void)?

    var currentUserId: UUID

    init(userId: UUID, subjects: [StudySubject]) {
        self.currentUserId = userId
        self.availableSubjects = subjects
        self.selectedSubject = subjects.first ?? StudySubject.defaults[0]
        self.remainingSeconds = focusDurationMinutes * 60
    }

    // MARK: - Computed
    var displaySeconds: Int {
        switch mode {
        case .stopwatch:
            return elapsedSeconds
        case .focus:
            return remainingSeconds
        case .pomodoro:
            return remainingSeconds
        }
    }

    var displayTime: String {
        formatTimeHMS(seconds: displaySeconds)
    }

    var progress: Double {
        switch mode {
        case .stopwatch:
            // Soft looping progress for visual (every 60 min wraps)
            let cycle = 3600
            let value = elapsedSeconds % cycle
            return elapsedSeconds == 0 ? 0 : max(Double(value) / Double(cycle), 0.02)
        case .focus:
            let total = max(focusDurationMinutes * 60, 1)
            return min(max(Double(total - remainingSeconds) / Double(total), 0), 1)
        case .pomodoro:
            let total = max(currentPomodoroPhaseDurationSeconds, 1)
            return min(max(Double(total - remainingSeconds) / Double(total), 0), 1)
        }
    }

    var primaryButtonTitle: String {
        if !hasStarted { return "Start" }
        if isRunning { return "Pause" }
        return "Resume"
    }

    var primaryButtonIcon: String {
        if !hasStarted { return "play.fill" }
        if isRunning { return "pause.fill" }
        return "play.fill"
    }

    var phaseLabel: String {
        switch mode {
        case .stopwatch: return "Free study"
        case .focus: return "Focus time"
        case .pomodoro: return pomodoroPhase.rawValue
        }
    }

    var canFinish: Bool {
        hasStarted && totalCountedSeconds() >= 1
    }

    var currentPomodoroPhaseDurationSeconds: Int {
        switch pomodoroPhase {
        case .focus: return pomodoroFocusMinutes * 60
        case .shortBreak: return pomodoroBreakMinutes * 60
        case .longBreak: return pomodoroLongBreakMinutes * 60
        }
    }

    // MARK: - Actions
    func configureForMode() {
        guard !hasStarted else { return }
        switch mode {
        case .stopwatch:
            elapsedSeconds = 0
            remainingSeconds = 0
        case .focus:
            remainingSeconds = focusDurationMinutes * 60
            elapsedSeconds = 0
        case .pomodoro:
            pomodoroPhase = .focus
            remainingSeconds = pomodoroFocusMinutes * 60
            pomodoroCompletedFocusSessions = 0
            elapsedSeconds = 0
        }
        totalFocusedSeconds = 0
        accumulatedSeconds = 0
    }

    func startOrToggle() {
        if !hasStarted {
            startSession()
        } else if isRunning {
            pause()
        } else {
            resume()
        }
    }

    func startSession() {
        hasStarted = true
        isRunning = true
        isPaused = false
        sessionStartDate = Date()
        phaseStartDate = Date()
        accumulatedSeconds = 0
        elapsedSeconds = 0
        totalFocusedSeconds = 0
        pomodoroCompletedFocusSessions = 0
        if mode == .focus {
            remainingSeconds = focusDurationMinutes * 60
        } else if mode == .pomodoro {
            pomodoroPhase = .focus
            remainingSeconds = currentPomodoroPhaseDurationSeconds
        } else {
            remainingSeconds = 0
        }
        schedulePhaseNotificationIfNeeded()
        startTicking()
        Haptics.medium()
    }

    func pause() {
        guard isRunning else { return }
        // Capture current phase elapsed before stopping.
        if let start = phaseStartDate {
            accumulatedSeconds += max(Int(Date().timeIntervalSince(start)), 0)
            phaseStartDate = nil
        }
        isRunning = false
        isPaused = true
        // Update display based on accumulatedSeconds without auto-finishing.
        applyElapsedForCurrentPhase(accumulatedSeconds, allowAutoFinish: false)
        stopTicking()
        cancelPhaseNotification()
        Haptics.light()
    }

    func resume() {
        guard hasStarted, !isRunning else { return }
        isRunning = true
        isPaused = false
        phaseStartDate = Date()
        schedulePhaseNotificationIfNeeded()
        startTicking()
        Haptics.light()
    }

    func finishSession() {
        reconcileTime()
        stopTicking()
        cancelPhaseNotification()
        isRunning = false
        isPaused = false

        let total = totalCountedSeconds()
        guard total >= Config.minimumSessionSeconds else {
            // Too short: discard gently.
            resetAfterDiscard()
            Haptics.warning()
            return
        }

        let capped = min(total, Config.maximumSessionSeconds)
        let start = sessionStartDate ?? Date().addingTimeInterval(TimeInterval(-capped))
        let end = start.addingTimeInterval(TimeInterval(capped))
        let session = StudySession(
            id: UUID(),
            userId: currentUserId,
            subjectId: selectedSubject.id,
            subjectName: selectedSubject.name,
            subjectEmoji: selectedSubject.emoji,
            startedAt: start,
            endedAt: end,
            durationSeconds: capped,
            mode: mode
        )

        Haptics.success()
        onSessionCompleted?(session)
        resetAfterDiscard()
    }

    func discardIfTooShort() {
        if totalCountedSeconds() < Config.minimumSessionSeconds {
            stopTicking()
            cancelPhaseNotification()
            resetAfterDiscard()
        }
    }

    func resetAfterDiscard() {
        hasStarted = false
        isRunning = false
        isPaused = false
        elapsedSeconds = 0
        accumulatedSeconds = 0
        totalFocusedSeconds = 0
        pomodoroCompletedFocusSessions = 0
        pomodoroPhase = .focus
        sessionStartDate = nil
        phaseStartDate = nil
        strictFocusWarning = nil
        configureForMode()
    }

    // MARK: - Tick / time reconciliation
    private func startTicking() {
        stopTicking()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    private func stopTicking() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard isRunning else { return }
        reconcileTime()
    }

    private func reconcileTime() {
        guard let phaseStartDate else {
            return
        }
        let delta = Int(Date().timeIntervalSince(phaseStartDate))
        let phaseElapsed = accumulatedSeconds + max(delta, 0)
        applyElapsedForCurrentPhase(phaseElapsed, allowAutoFinish: true)
    }

    private func applyElapsedForCurrentPhase(_ phaseElapsed: Int, allowAutoFinish: Bool) {
        switch mode {
        case .stopwatch:
            elapsedSeconds = phaseElapsed
            totalFocusedSeconds = phaseElapsed

        case .focus:
            let total = focusDurationMinutes * 60
            let remaining = total - phaseElapsed
            if remaining <= 0 {
                elapsedSeconds = total
                remainingSeconds = 0
                totalFocusedSeconds = total
                if allowAutoFinish && isRunning {
                    isRunning = false
                    phaseStartDate = nil
                    stopTicking()
                    cancelPhaseNotification()
                    Haptics.success()
                    finishSession()
                }
                return
            } else {
                elapsedSeconds = phaseElapsed
                remainingSeconds = remaining
                totalFocusedSeconds = phaseElapsed
            }

        case .pomodoro:
            let total = currentPomodoroPhaseDurationSeconds
            let remaining = total - phaseElapsed
            if remaining <= 0 {
                if allowAutoFinish && isRunning {
                    handlePomodoroPhaseEnd()
                } else {
                    remainingSeconds = 0
                    if pomodoroPhase == .focus {
                        let completedFocus = pomodoroCompletedFocusSessions * pomodoroFocusMinutes * 60
                        totalFocusedSeconds = completedFocus + total
                    }
                }
                return
            } else {
                remainingSeconds = remaining
                if pomodoroPhase == .focus {
                    let completedFocus = pomodoroCompletedFocusSessions * pomodoroFocusMinutes * 60
                    totalFocusedSeconds = completedFocus + phaseElapsed
                }
            }
        }
    }

    private func handlePomodoroPhaseEnd() {
        // Close out current phase
        if pomodoroPhase == .focus {
            pomodoroCompletedFocusSessions += 1
            totalFocusedSeconds = pomodoroCompletedFocusSessions * pomodoroFocusMinutes * 60
            // Decide next break
            if pomodoroCompletedFocusSessions % pomodoroCyclesBeforeLongBreak == 0 {
                pomodoroPhase = .longBreak
            } else {
                pomodoroPhase = .shortBreak
            }
        } else {
            // Break finished, go back to focus
            pomodoroPhase = .focus
        }

        // Reset phase timer
        accumulatedSeconds = 0
        phaseStartDate = Date()
        remainingSeconds = currentPomodoroPhaseDurationSeconds
        Haptics.success()
        schedulePhaseNotificationIfNeeded()
    }

    // MARK: - Background / strict focus
    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            // Reconcile on return
            if isRunning {
                reconcileTime()
            }
            strictFocusWarning = nil
        case .inactive:
            break
        case .background:
            if isRunning {
                reconcileTime()
                if strictFocusEnabled {
                    // Gentle warning: mark paused and notify
                    strictFocusWarning = "You left the app — timer paused to keep things honest."
                    pause()
                    NotificationService.shared.scheduleTimerEnd(
                        after: 1,
                        title: "Timer paused",
                        body: "You stepped away during strict focus. Come back when you're ready.",
                        identifier: "strict-focus-warning"
                    )
                }
            }
        @unknown default:
            break
        }
    }

    // MARK: - Notifications
    private func schedulePhaseNotificationIfNeeded() {
        cancelPhaseNotification()
        guard isRunning else { return }
        switch mode {
        case .stopwatch:
            return
        case .focus:
            let seconds = remainingSeconds
            guard seconds > 0 else { return }
            NotificationService.shared.scheduleTimerEnd(
                after: seconds,
                title: "Focus complete 🌟",
                body: "Nice work! Your \(focusDurationMinutes)-minute focus session is done.",
                identifier: "timer-end"
            )
        case .pomodoro:
            let seconds = remainingSeconds
            guard seconds > 0 else { return }
            let title: String
            let body: String
            if pomodoroPhase == .focus {
                title = "Focus session done 🌿"
                body = "Time for a little break. You earned it."
            } else {
                title = "Break is over ✨"
                body = "Ready for another gentle focus round?"
            }
            NotificationService.shared.scheduleTimerEnd(after: seconds, title: title, body: body, identifier: "timer-end")
        }
    }

    private func cancelPhaseNotification() {
        NotificationService.shared.cancelTimerEnd(identifier: "timer-end")
    }

    // MARK: - Helpers
    func totalCountedSeconds() -> Int {
        switch mode {
        case .stopwatch:
            return elapsedSeconds
        case .focus:
            return totalFocusedSeconds
        case .pomodoro:
            // only focus time counts
            if pomodoroPhase == .focus {
                let completedFocus = pomodoroCompletedFocusSessions * pomodoroFocusMinutes * 60
                let currentPhaseElapsed = currentPomodoroPhaseDurationSeconds - remainingSeconds
                return completedFocus + max(currentPhaseElapsed, 0)
            } else {
                return pomodoroCompletedFocusSessions * pomodoroFocusMinutes * 60
            }
        }
    }

    func addCustomSubject() {
        let trimmed = newSubjectName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let subject = StudySubject(id: UUID(), name: trimmed, emoji: newSubjectEmoji.isEmpty ? "📚" : newSubjectEmoji, colorHex: ["#A7C7FF", "#B8F0D8", "#D6C7FF", "#FFD6B8", "#F7D6E8", "#FFE8A3"].randomElement() ?? "#A7C7FF")
        availableSubjects.append(subject)
        selectedSubject = subject
        newSubjectName = ""
        newSubjectEmoji = "📚"
        showSubjectCreator = false
        Haptics.success()
    }
}
