import SwiftUI

struct TimerView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var viewModel = TimerViewModel()
    @State private var showEndConfirmation = false
    @Namespace private var modeNamespace

    var body: some View {
        ZStack {
            CalmBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Metrics.sectionSpacing) {
                    topBar
                    modePicker
                    timerHero
                    subjectAndPresets
                    controls
                    Spacer(minLength: 16)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 28)
            }
        }
        .onAppear(perform: configure)
        .onDisappear(perform: tearDown)
        .onChange(of: viewModel.isRunning) { _, running in
            UIApplication.shared.isIdleTimerDisabled = running
            Task {
                if running {
                    await appState.setStudying(subject: viewModel.subject)
                } else {
                    await appState.setNotStudying()
                }
            }
        }
        .onChange(of: viewModel.subject) { _, _ in
            guard viewModel.isRunning else { return }
            Task { await appState.setStudying(subject: viewModel.subject) }
        }
        .confirmationDialog("End this session?", isPresented: $showEndConfirmation, titleVisibility: .visible) {
            Button("End & Save") {
                Task {
                    await viewModel.endAndSave()
                    Haptics.success()
                    dismiss()
                }
            }
            Button("Keep studying", role: .cancel) {}
        } message: {
            Text("Your focus time so far will be saved.")
        }
    }

    // MARK: - Top bar
    private var topBar: some View {
        HStack(spacing: 12) {
            GlassIconButton(icon: "xmark", accessibilityLabel: "Close timer") {
                if viewModel.currentElapsed >= Config.minimumSessionSeconds && !viewModel.didJustFinish {
                    showEndConfirmation = true
                } else {
                    Task { await viewModel.endAndSave() }
                    dismiss()
                }
            }
            Spacer()
            VStack(spacing: 1) {
                Text("StudyRace Timer")
                    .font(DS.font(.headline, weight: .semibold))
                Text(viewModel.statusLabel)
                    .font(DS.font(.caption))
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
            }
            Spacer()
            GlassIconButton(
                icon: viewModel.isRunning ? "speaker.slash.fill" : "speaker.wave.2.fill",
                accessibilityLabel: viewModel.isRunning ? "Mute timer" : "Timer sound on"
            ) {
                // The timer relies on local notifications; keep the control as a calm status toggle.
                if viewModel.isRunning {
                    NotificationService.shared.cancelTimerEnd(identifier: "timer-end")
                } else if viewModel.mode != .stopwatch {
                    NotificationService.shared.scheduleTimerEnd(
                        after: max(viewModel.remainingSeconds, 1),
                        title: "Focus complete ✨",
                        body: "Your focus session is done."
                    )
                }
            }
        }
    }

    // MARK: - Mode
    private var modePicker: some View {
        HStack(spacing: 4) {
            ForEach(TimerMode.allCases) { mode in
                Button {
                    Haptics.selection()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                        viewModel.mode = mode
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: mode.icon)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .symbolEffect(.bounce, value: viewModel.mode)
                        Text(mode.title)
                            .font(DS.font(.caption, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(viewModel.mode == mode ? Color(red: 0.17, green: 0.15, blue: 0.28) : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if viewModel.mode == mode {
                            Capsule(style: .continuous)
                                .fill(DS.Gradients.accent)
                                .matchedGeometryEffect(id: "timerMode", in: modeNamespace)
                                .overlay(Capsule().stroke(.white.opacity(0.55), lineWidth: 1))
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel("\(mode.title) mode")
            }
        }
        .padding(5)
        .liquidGlass(in: Capsule(style: .continuous))
    }

    // MARK: - Hero
    private var timerHero: some View {
        VStack(spacing: 18) {
            ZStack {
                ProgressRing(
                    progress: viewModel.progress,
                    lineWidth: 18,
                    size: 286,
                    gradient: ringGradient,
                    showGlow: true
                )

                Circle()
                    .fill(.white.opacity(0.06))
                    .frame(width: 214, height: 214)
                    .overlay {
                        Circle().stroke(.white.opacity(0.20), lineWidth: 1)
                    }

                VStack(spacing: 8) {
                    MascotView(mood: mascotMood, size: 64)
                        .frame(height: 76)
                    Text(viewModel.formattedTime)
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: viewModel.mode != .stopwatch))
                        .animation(.snappy(duration: 0.25), value: viewModel.displaySeconds)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(viewModel.phaseLabel)
                        .font(DS.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(viewModel.phaseLabel), \(viewModel.formattedTime) \(viewModel.statusLabel)")

            HStack(spacing: 8) {
                Image(systemName: viewModel.isBreak ? "cup.and.saucer.fill" : "sparkles")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DS.Colors.lavender)
                Text(viewModel.progressCaption)
                    .font(DS.font(.footnote))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .liquidGlass(in: Capsule())
        }
    }

    private var ringGradient: LinearGradient {
        if viewModel.isBreak {
            return DS.Gradients.fresh
        }
        if viewModel.mode == .pomodoro {
            return DS.Gradients.warm
        }
        return DS.Gradients.accent
    }

    private var mascotMood: MascotMood {
        if viewModel.didJustFinish && !viewModel.isRunning { return .celebrating }
        if viewModel.isBreak { return .sleepy }
        if viewModel.isRunning { return .studying }
        return .idle
    }

    // MARK: - Subject and presets
    private var subjectAndPresets: some View {
        VStack(spacing: DS.Metrics.itemSpacing) {
            HStack(spacing: 10) {
                Menu {
                    Button {
                        viewModel.subject = nil
                    } label: {
                        Label("General Study", systemImage: "book.closed.fill")
                    }
                    ForEach(appState.subjects) { subject in
                        Button {
                            viewModel.subject = subject
                        } label: {
                            Label("\(subject.emoji)  \(subject.name)", systemImage: "book.fill")
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text(viewModel.subject?.emoji ?? "📚")
                            .font(.system(size: 18))
                        Text(viewModel.subject?.name ?? "General Study")
                            .font(DS.font(.subheadline, weight: .semibold))
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .contentShape(Capsule())
                }
                .liquidGlass(in: Capsule(style: .continuous), interactive: true)
                .disabled(viewModel.isRunning && viewModel.currentElapsed > 0)

                Spacer(minLength: 0)

                if viewModel.completedPomodoros > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("\(viewModel.completedPomodoros)")
                            .font(DS.font(.caption, weight: .bold))
                            .contentTransition(.numericText())
                    }
                    .foregroundStyle(DS.Colors.success)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .liquidGlass(in: Capsule())
                }
            }

            if viewModel.mode != .stopwatch, !viewModel.isRunning {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(presetMinutes, id: \.self) { minutes in
                            Button {
                                Haptics.selection()
                                withAnimation(.snappy) { viewModel.focusMinutes = minutes }
                            } label: {
                                Text("\(minutes)m")
                                    .font(DS.font(.footnote, weight: .semibold))
                                    .foregroundStyle(viewModel.focusMinutes == minutes ? Color(red: 0.17, green: 0.15, blue: 0.28) : Color.primary)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 9)
                                    .background {
                                        if viewModel.focusMinutes == minutes {
                                            Capsule().fill(DS.Gradients.accent)
                                                .overlay(Capsule().stroke(.white.opacity(0.5), lineWidth: 1))
                                        }
                                    }
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(PressableButtonStyle())
                            .liquidGlass(in: Capsule(), interactive: true)
                        }
                    }
                }
                .scrollClipDisabled()
            }

            if viewModel.didJustFinish {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(DS.Colors.success)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Session saved")
                            .font(DS.font(.subheadline, weight: .semibold))
                        Text("\(formatDuration(seconds: viewModel.lastSavedSeconds)) of focus added.")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(14)
                .liquidGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.84), value: viewModel.didJustFinish)
    }

    private var presetMinutes: [Int] {
        [5, 15, 25, 45, 60]
    }

    // MARK: - Controls
    private var controls: some View {
        VStack(spacing: 12) {
            Button {
                if viewModel.didJustFinish {
                    dismiss()
                    return
                }
                viewModel.toggle()
            } label: {
                HStack(spacing: 11) {
                    Image(systemName: viewModel.didJustFinish ? "house.fill" : (viewModel.isRunning ? "pause.fill" : "play.fill"))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .symbolEffect(.bounce, value: viewModel.isRunning)
                    Text(primaryTitle)
                        .font(DS.font(.headline, weight: .bold))
                }
                .foregroundStyle(Color(red: 0.17, green: 0.15, blue: 0.28))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background {
                    Capsule(style: .continuous)
                        .fill(DS.Gradients.accent)
                        .overlay(Capsule().stroke(.white.opacity(0.55), lineWidth: 1))
                        .shadow(color: DS.Colors.lavender.opacity(0.38), radius: 18, x: 0, y: 10)
                }
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(primaryTitle)

            HStack(spacing: 12) {
                if viewModel.isBreak {
                    GlassActionButton(title: "Skip break", icon: "forward.fill", style: .secondary, isWide: true) {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                            viewModel.skipBreak()
                        }
                    }
                } else if viewModel.currentElapsed > 0 {
                    GlassActionButton(title: "End & save", icon: "checkmark", style: .secondary, isWide: true) {
                        Task {
                            await viewModel.endAndSave()
                            Haptics.success()
                            dismiss()
                        }
                    }
                }

                if !viewModel.isRunning && viewModel.currentElapsed > 0 {
                    GlassIconButton(icon: "arrow.counterclockwise", size: 52, accessibilityLabel: "Reset timer") {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                            viewModel.reset()
                        }
                    }
                }
            }
        }
    }

    private var primaryTitle: String {
        if viewModel.didJustFinish { return "Back to Home" }
        return viewModel.isRunning ? "Pause" : (viewModel.currentElapsed > 0 ? "Resume" : "Start \(viewModel.mode.title)")
    }

    // MARK: - Lifecycle
    private func configure() {
        appState.hideTabBar = true
        viewModel.onSessionCompleted = { [appState] subject, started, ended, duration, mode in
            await appState.saveCompletedSession(
                subject: subject,
                startedAt: started,
                endedAt: ended,
                durationSeconds: duration,
                mode: mode
            )
        }
    }

    private func tearDown() {
        viewModel.teardown()
        appState.hideTabBar = false
        UIApplication.shared.isIdleTimerDisabled = false
        Task { await appState.setNotStudying() }
    }
}

#Preview {
    TimerView()
        .environment(AppState.shared)
}
