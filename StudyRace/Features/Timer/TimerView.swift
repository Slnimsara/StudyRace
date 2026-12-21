import SwiftUI

struct TimerView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedMode: TimerMode = .focus
    @State private var focusMinutes: Int = 25
    @State private var selectedSubject: StudySubject?
    @State private var showEndConfirmation = false
    @State private var showHistory = false
    @State private var now = Date()
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    @Namespace private var modeNamespace

    private var store: TimerStore { .shared }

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
                    historyCard
                    Spacer(minLength: 16)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 28)
            }
        }
        .onAppear {
            appState.hideTabBar = true
            syncFromStore()
        }
        .onDisappear {
            appState.hideTabBar = false
        }
        .onReceive(ticker) { date in
            now = date
            _ = store.tickNow
        }
        .onChange(of: store.isActive) { _, _ in
            syncFromStore()
        }
        .confirmationDialog("End this session?", isPresented: $showEndConfirmation, titleVisibility: .visible) {
            Button("End & Save") {
                Task {
                    await store.finishAndSave()
                    Haptics.success()
                    dismiss()
                }
            }
            Button("Keep studying", role: .cancel) {}
        } message: {
            Text("Your focus time so far will be saved.")
        }
        .sheet(isPresented: $showHistory) {
            HistorySheet()
                .environment(appState)
        }
    }

    private var activeMode: TimerMode { store.isActive ? store.mode : selectedMode }

    private var topBar: some View {
        HStack(spacing: 12) {
            GlassIconButton(icon: "xmark", accessibilityLabel: "Close timer") {
                if store.isActive && store.elapsedSeconds >= Config.minimumSessionSeconds {
                    showEndConfirmation = true
                } else if store.isActive {
                    Task {
                        await store.finishAndSave()
                        dismiss()
                    }
                } else {
                    dismiss()
                }
            }
            Spacer()
            VStack(spacing: 1) {
                Text("StudyRace Timer")
                    .font(DS.font(.headline, weight: .semibold))
                Text(store.statusLabel)
                    .font(DS.font(.caption))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            GlassIconButton(icon: "clock.arrow.circlepath", accessibilityLabel: "History") {
                showHistory = true
            }
        }
    }

    private var modePicker: some View {
        HStack(spacing: 4) {
            ForEach(TimerMode.allCases) { mode in
                Button {
                    Haptics.selection()
                    guard !store.isActive else { return }
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) {
                        selectedMode = mode
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: mode.icon)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                        Text(mode.title)
                            .font(DS.font(.caption, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(activeMode == mode ? Color(red: 0.17, green: 0.15, blue: 0.28) : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if activeMode == mode {
                            Capsule(style: .continuous)
                                .fill(DS.Gradients.accent)
                                .matchedGeometryEffect(id: "timerMode", in: modeNamespace)
                                .overlay(Capsule().stroke(.white.opacity(0.55), lineWidth: 1))
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(store.isActive)
                .opacity(store.isActive && activeMode != mode ? 0.5 : 1)
            }
        }
        .padding(5)
        .liquidGlass(in: Capsule(style: .continuous))
    }

    private var timerHero: some View {
        VStack(spacing: 18) {
            ZStack {
                ProgressRing(
                    progress: store.isActive ? store.progress : 0,
                    lineWidth: 18,
                    size: 286,
                    gradient: ringGradient,
                    showGlow: true
                )

                Circle()
                    .fill(.white.opacity(0.06))
                    .frame(width: 214, height: 214)
                    .overlay { Circle().stroke(.white.opacity(0.20), lineWidth: 1) }

                VStack(spacing: 8) {
                    MascotView(mood: mascotMood, size: 64)
                        .frame(height: 76)
                    Text(displayTime)
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: activeMode != .stopwatch))
                        .animation(.snappy(duration: 0.25), value: displayTime)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(store.isActive ? store.phaseLabel : (selectedMode == .stopwatch ? "Stopwatch" : "Focus session"))
                        .font(DS.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 8) {
                Image(systemName: store.isBreak ? "cup.and.saucer.fill" : "sparkles")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DS.Colors.lavender)
                Text(store.isActive ? store.progressCaption : "Ready when you are")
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

    private var displayTime: String {
        if store.isActive {
            _ = now
            return store.formattedTime
        }
        if selectedMode == .stopwatch { return formatTimeHMS(seconds: 0) }
        return formatTimeHMS(seconds: focusMinutes * 60)
    }

    private var ringGradient: LinearGradient {
        if store.isBreak { return DS.Gradients.fresh }
        if activeMode == .pomodoro { return DS.Gradients.warm }
        return DS.Gradients.accent
    }

    private var mascotMood: MascotMood {
        if store.didJustFinish && !store.isActive { return .celebrating }
        if store.isBreak { return .sleepy }
        if store.isRunning { return .studying }
        return .idle
    }

    private var subjectAndPresets: some View {
        VStack(spacing: DS.Metrics.itemSpacing) {
            HStack(spacing: 10) {
                Menu {
                    Button {
                        if store.isActive { store.updateSubject(nil) } else { selectedSubject = nil }
                    } label: {
                        Label("General Study", systemImage: "book.closed.fill")
                    }
                    ForEach(appState.subjects) { subject in
                        Button {
                            if store.isActive { store.updateSubject(subject) } else { selectedSubject = subject }
                        } label: {
                            Label("\(subject.emoji)  \(subject.name)", systemImage: "book.fill")
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text(currentSubjectEmoji)
                            .font(.system(size: 18))
                        Text(currentSubjectName)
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

                Spacer(minLength: 0)

                if store.completedPomodoros > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "leaf.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("\(store.completedPomodoros)")
                            .font(DS.font(.caption, weight: .bold))
                    }
                    .foregroundStyle(DS.Colors.success)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .liquidGlass(in: Capsule())
                }
            }

            if activeMode != .stopwatch, !store.isRunning {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach([5, 15, 25, 45, 60], id: \.self) { minutes in
                            Button {
                                Haptics.selection()
                                withAnimation(.snappy) {
                                    focusMinutes = minutes
                                    store.updateFocusMinutes(minutes)
                                }
                            } label: {
                                Text("\(minutes)m")
                                    .font(DS.font(.footnote, weight: .semibold))
                                    .foregroundStyle(focusMinutes == minutes ? Color(red: 0.17, green: 0.15, blue: 0.28) : Color.primary)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 9)
                                    .background {
                                        if focusMinutes == minutes {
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

            if store.didJustFinish && !store.isActive {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(DS.Colors.success)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Session saved")
                            .font(DS.font(.subheadline, weight: .semibold))
                        Text("\(formatDuration(seconds: store.lastSavedSeconds)) of focus added.")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(store.syncStatus)
                        .font(DS.font(.caption2, weight: .semibold))
                        .foregroundStyle(store.syncStatus == "Synced" ? DS.Colors.success : .secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.primary.opacity(0.06)))
                }
                .padding(14)
                .liquidGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    private var currentSubjectName: String {
        if store.isActive { return store.subjectName }
        return selectedSubject?.name ?? "General Study"
    }
    private var currentSubjectEmoji: String {
        if store.isActive { return store.subjectEmoji }
        return selectedSubject?.emoji ?? "📚"
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Button {
                if store.isActive {
                    store.toggleStartPause(mode: activeMode, focusMinutes: focusMinutes, subject: selectedSubject)
                } else {
                    store.start(mode: selectedMode, focusMinutes: focusMinutes, subject: selectedSubject)
                }
            } label: {
                HStack(spacing: 11) {
                    Image(systemName: store.isRunning ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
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

            HStack(spacing: 12) {
                if store.isBreak {
                    GlassActionButton(title: "Skip break", icon: "forward.fill", style: .secondary, isWide: true) {
                        store.skipBreak()
                    }
                } else if store.isActive {
                    GlassActionButton(title: "End & save", icon: "checkmark", style: .secondary, isWide: true) {
                        Task {
                            await store.finishAndSave()
                            Haptics.success()
                            dismiss()
                        }
                    }
                }

                if store.isActive && !store.isRunning {
                    GlassIconButton(icon: "arrow.counterclockwise", size: 52, accessibilityLabel: "Reset timer") {
                        Task { await store.resetDiscard() }
                    }
                }
            }

            if store.isActive {
                Text("Leaving this screen won't stop your timer.")
                    .font(DS.font(.caption))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var primaryTitle: String {
        if !store.isActive { return "Start \(selectedMode.title)" }
        return store.isRunning ? "Pause" : "Resume"
    }

    private var historyCard: some View {
        GlassCard(cornerRadius: DS.Radius.card, padding: 16, interactive: true) {
            Button {
                showHistory = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(DS.Colors.lavender)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(DS.Colors.lavender.opacity(0.14)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("History")
                            .font(DS.font(.headline, weight: .semibold))
                        Text("See your study sessions and daily totals")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func syncFromStore() {
        if let s = store.active {
            selectedMode = s.mode
            focusMinutes = s.focusMinutes
            if let id = s.subjectId {
                selectedSubject = StudySubject(id: id, name: s.subjectName, emoji: s.subjectEmoji, colorHex: "#B8A9F0")
            } else {
                selectedSubject = nil
            }
        }
    }
}
