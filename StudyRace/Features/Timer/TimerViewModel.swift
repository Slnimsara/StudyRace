import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class TimerViewModel {
    // MARK: - Selection
    var mode: TimerMode = .focus {
        didSet { if oldValue != mode { resetForModeChange() } }
    }
    var focusMinutes: Int = 25 {
        didSet {
            guard !isRunning else { return }
            focusMinutes = min(max(focusMinutes, 1), 180)
            if mode != .stopwatch { preparePhase() }
        }
    }
    var subject: StudySubject?

    // MARK: - State
    private(set) var isRunning = false
    private(set) var phase: PomodoroPhase = .focus
    private(set) var completedPomodoros = 0
    private(set) var elapsedInPhase = 0
    private(set) var tickDate = Date()
    private(set) var didJustFinish = false
    private(set) var lastSavedSeconds = 0

    @ObservationIgnored var onSessionCompleted: ((StudySubject?, Date, Date, Int, TimerMode) async -> Void)?

    // MARK: - Private
    private var runStartedAt: Date?
    private var phaseStartedAt: Date?
    private var ticker: Timer?
    private var didSaveCurrentPhase = false

    // MARK: - Derived
    var currentElapsed: Int {
        if isRunning, let runStartedAt {
            return elapsedInPhase + max(Int(tickDate.timeIntervalSince(runStartedAt)), 0)
        }
        return elapsedInPhase
    }

    var phaseDuration: Int {
        switch mode {
        case .stopwatch:
            return 0
        case .focus:
            return focusMinutes * 60
        case .pomodoro:
            switch phase {
            case .focus: return focusMinutes * 60
            case .shortBreak: return 5 * 60
            case .longBreak: return 15 * 60
            }
        }
    }

    var remainingSeconds: Int {
        mode == .stopwatch ? currentElapsed : max(phaseDuration - currentElapsed, 0)
    }

    var displaySeconds: Int {
        mode == .stopwatch ? currentElapsed : remainingSeconds
    }

    var formattedTime: String {
        formatTimeHMS(seconds: displaySeconds)
    }

    var progress: Double {
        if mode == .stopwatch {
            let hourFraction = Double(currentElapsed % 3600) / 3600.0
            return currentElapsed == 0 ? 0 : max(hourFraction, 0.004)
        }
        guard phaseDuration > 0 else { return 0 }
        return min(Double(currentElapsed) / Double(phaseDuration), 1)
    }

    var phaseLabel: String {
        switch mode {
        case .stopwatch: return "Stopwatch"
        case .focus: return "Focus session"
        case .pomodoro: return phase.rawValue
        }
    }

    var statusLabel: String {
        if didJustFinish && !isRunning { return "Saved" }
        if isRunning {
            switch mode {
            case .stopwatch: return "Studying"
            case .focus: return "Deep focus"
            case .pomodoro: return phase == .focus ? "Deep focus" : "Resting"
            }
        }
        return currentElapsed > 0 ? "Paused" : "Ready"
    }

    var isBreak: Bool {
        mode == .pomodoro && phase != .focus
    }

    var canSaveEarly: Bool {
        mode != .stopwatch && currentElapsed >= Config.minimumSessionSeconds && !didSaveCurrentPhase
    }

    var progressCaption: String {
        switch mode {
        case .stopwatch:
            return "Every minute counts"
        case .focus:
            return isRunning ? "Stay with it" : "Ready when you are"
        case .pomodoro:
            if phase == .focus {
                let remaining = 4 - (completedPomodoros % 4)
                return "\(remaining) focus round\(remaining == 1 ? "" : "s") until a long break"
            }
            return "Breathe, stretch, hydrate"
        }
    }

    // MARK: - Controls
    func toggle() {
        isRunning ? pause() : start()
    }

    func start() {
        guard !isRunning else { return }
        didJustFinish = false
        if phaseStartedAt == nil { phaseStartedAt = Date() }
        if runStartedAt == nil { runStartedAt = Date() }
        tickDate = Date()
        isRunning = true
        Haptics.medium()
        startTicker()
        scheduleEndNotification()
    }

    func pause() {
        guard isRunning else { return }
        elapsedInPhase = currentElapsed
        runStartedAt = nil
        tickDate = Date()
        isRunning = false
        Haptics.soft()
        stopTicker()
        NotificationService.shared.cancelTimerEnd(identifier: "timer-end")
    }

    func reset() {
        pause()
        elapsedInPhase = 0
        tickDate = Date()
        phaseStartedAt = nil
        completedPomodoros = 0
        phase = .focus
        didSaveCurrentPhase = false
        didJustFinish = false
        lastSavedSeconds = 0
    }

    /// Ends the current session and saves any completed focus time.
    func endAndSave() async {
        let wasRunning = isRunning
        if wasRunning { pause() }
        let duration = currentElapsed
        let started = phaseStartedAt ?? Date().addingTimeInterval(-Double(duration))
        let shouldSave = !isBreak && duration >= Config.minimumSessionSeconds && !didSaveCurrentPhase
        if shouldSave {
            didSaveCurrentPhase = true
            lastSavedSeconds = duration
            didJustFinish = true
            await onSessionCompleted?(subject, started, Date(), duration, mode == .pomodoro ? .pomodoro : mode)
        }
        elapsedInPhase = 0
        tickDate = Date()
        phaseStartedAt = nil
        if mode == .pomodoro { phase = .focus }
        didSaveCurrentPhase = false
        NotificationService.shared.cancelTimerEnd(identifier: "timer-end")
    }

    func skipBreak() {
        guard isBreak else { return }
        pause()
        elapsedInPhase = 0
        phase = .focus
        phaseStartedAt = nil
        didSaveCurrentPhase = false
        didJustFinish = false
    }

    func teardown() {
        stopTicker()
        NotificationService.shared.cancelTimerEnd(identifier: "timer-end")
    }

    // MARK: - Tick
    private func startTicker() {
        stopTicker()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        if let ticker { RunLoop.main.add(ticker, forMode: .common) }
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    private func tick() {
        tickDate = Date()
        guard isRunning else { return }
        if mode != .stopwatch, currentElapsed >= phaseDuration {
            completePhase()
        }
    }

    private func completePhase() {
        let duration = phaseDuration
        let started = phaseStartedAt ?? Date().addingTimeInterval(-Double(duration))
        elapsedInPhase = duration
        runStartedAt = nil
        isRunning = false
        stopTicker()
        NotificationService.shared.cancelTimerEnd(identifier: "timer-end")
        Haptics.success()

        let isFocusPhase = mode != .pomodoro || phase == .focus
        if isFocusPhase, duration >= Config.minimumSessionSeconds {
            didSaveCurrentPhase = true
            lastSavedSeconds = duration
            didJustFinish = true
            Task { [weak self] in
                guard let self else { return }
                await self.onSessionCompleted?(self.subject, started, Date(), duration, self.mode == .pomodoro ? .pomodoro : self.mode)
            }
        }

        if mode == .pomodoro {
            if phase == .focus {
                completedPomodoros += 1
                phase = completedPomodoros % 4 == 0 ? .longBreak : .shortBreak
            } else {
                phase = .focus
            }
            elapsedInPhase = 0
            phaseStartedAt = nil
            didSaveCurrentPhase = false
        } else {
            phaseStartedAt = nil
        }
        tickDate = Date()
    }

    private func preparePhase() {
        elapsedInPhase = 0
        runStartedAt = nil
        phaseStartedAt = nil
        didSaveCurrentPhase = false
        didJustFinish = false
        tickDate = Date()
    }

    private func resetForModeChange() {
        pause()
        phase = .focus
        preparePhase()
        completedPomodoros = 0
        lastSavedSeconds = 0
    }

    private func scheduleEndNotification() {
        guard mode != .stopwatch else { return }
        let remaining = remainingSeconds
        guard remaining > 0 else { return }
        let title = isBreak ? "Break over 🌿" : "Focus complete ✨"
        let body = isBreak ? "Ready for another calm round?" : "Beautiful work. Your session is saved."
        NotificationService.shared.scheduleTimerEnd(after: remaining, title: title, body: body)
    }
}
