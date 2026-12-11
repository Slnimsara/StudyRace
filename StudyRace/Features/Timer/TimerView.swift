import SwiftUI

struct TimerView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var vm: TimerViewModel
    @State private var showSummary = false
    @State private var completedSession: StudySession?
    @State private var previousTier: MedalTier = .bronze

    init(userId: UUID, subjects: [StudySubject]) {
        _vm = State(initialValue: TimerViewModel(userId: userId, subjects: subjects))
    }

    var body: some View {
        @Bindable var vm = vm
        ZStack {
            CalmBackground()

            VStack(spacing: 0) {
                topBar
                ScrollView(showsIndicators: false) {
                    VStack(spacing: DS.Spacing.lg) {
                        modePicker
                        subjectPicker
                        timerRing
                        phaseInfo
                        controls
                        strictFocusToggle
                        if let warning = vm.strictFocusWarning {
                            warningBanner(warning)
                        }
                    }
                    .padding(.horizontal, DS.Spacing.md)
                    .padding(.top, DS.Spacing.sm)
                    .padding(.bottom, 40)
                }
            }
        }
        .onAppear {
            previousTier = appState.currentTier()
            vm.onSessionCompleted = { session in
                completedSession = session
                appState.addCompletedSession(session)
                showSummary = true
            }
            vm.configureForMode()
        }
        .onChange(of: scenePhase) { _, newPhase in
            vm.handleScenePhase(newPhase)
        }
        .onChange(of: vm.mode) { _, _ in
            vm.configureForMode()
        }
        .onChange(of: vm.focusDurationMinutes) { _, _ in
            if !vm.hasStarted { vm.configureForMode() }
        }
        .alert("Finish this session?", isPresented: $vm.showFinishConfirm) {
            Button("Finish", role: .destructive) {
                vm.finishSession()
            }
            Button("Keep going", role: .cancel) {}
        } message: {
            let seconds = vm.totalCountedSeconds()
            if seconds < Config.minimumSessionSeconds {
                Text("This session is under 1 minute, so it won't be counted. Want to finish anyway?")
            } else {
                Text("You'll save \(formatDuration(seconds: seconds)) of focused study.")
            }
        }
        .sheet(isPresented: $showSummary, onDismiss: {
            dismiss()
        }) {
            if let session = completedSession {
                SessionSummaryView(
                    session: session,
                    previousTier: previousTier,
                    newTier: appState.currentTier(),
                    totalHours: appState.totalHoursAllTime()
                )
                .presentationDetents([.large])
                .presentationBackground(.ultraThinMaterial)
            }
        }
        .sheet(isPresented: $vm.showSubjectCreator) {
            subjectCreatorSheet
                .presentationDetents([.medium])
                .presentationBackground(.ultraThinMaterial)
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                if vm.hasStarted && vm.totalCountedSeconds() >= Config.minimumSessionSeconds {
                    vm.showFinishConfirm = true
                } else {
                    vm.discardIfTooShort()
                    dismiss()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel("Close timer")

            Spacer()

            Text("Study time")
                .font(DS.font(.headline, weight: .semibold))

            Spacer()

            // Spacer to balance layout
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, DS.Spacing.md)
        .padding(.top, DS.Spacing.sm)
    }

    private var modePicker: some View {
        GlassCard(cornerRadius: DS.Radius.xl, padding: 8) {
            HStack(spacing: 6) {
                ForEach(TimerMode.allCases) { mode in
                    Button {
                        guard !vm.hasStarted else { return }
                        Haptics.selection()
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                            vm.mode = mode
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 13, weight: .semibold))
                            Text(mode.title)
                                .font(DS.font(.subheadline, weight: .semibold))
                        }
                        .foregroundStyle(vm.mode == mode ? Color(red: 0.18, green: 0.16, blue: 0.30) : .primary.opacity(0.75))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background {
                            if vm.mode == mode {
                                Capsule(style: .continuous)
                                    .fill(DS.Gradients.accent)
                                    .matchedGeometryEffect(id: "mode", in: modeNamespace)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(vm.hasStarted)
                    .opacity(vm.hasStarted && vm.mode != mode ? 0.5 : 1)
                }
            }
        }
    }
    @Namespace private var modeNamespace

    private var subjectPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Subject")
                    .font(DS.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    vm.showSubjectCreator = true
                } label: {
                    Label("Add", systemImage: "plus")
                        .font(DS.font(.caption, weight: .semibold))
                }
                .buttonStyle(PressScaleStyle())
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(vm.availableSubjects) { subject in
                        let isSelected = vm.selectedSubject.id == subject.id
                        Button {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                                vm.selectedSubject = subject
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text(subject.emoji)
                                Text(subject.name)
                                    .font(DS.font(.subheadline, weight: .medium))
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background {
                                Capsule(style: .continuous)
                                    .fill(isSelected ? Color(hex: subject.colorHex).opacity(0.55) : Color.white.opacity(0.12))
                                    .overlay {
                                        Capsule(style: .continuous)
                                            .stroke(isSelected ? Color(hex: subject.colorHex) : .white.opacity(0.2), lineWidth: 1)
                                    }
                            }
                        }
                        .buttonStyle(PressScaleStyle())
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var timerRing: some View {
        VStack(spacing: DS.Spacing.md) {
            ZStack {
                // Breathing glow
                Circle()
                    .fill(
                        RadialGradient(colors: [DS.Colors.lavender.opacity(vm.isRunning ? 0.35 : 0.15), .clear],
                                       center: .center, startRadius: 20, endRadius: 180)
                    )
                    .frame(width: 320, height: 320)
                    .scaleEffect(vm.isRunning ? 1.05 : 0.95)
                    .animation(reduceMotion ? .none : .easeInOut(duration: 2.2).repeatForever(autoreverses: true), value: vm.isRunning)

                ProgressRing(progress: vm.progress, lineWidth: 16, size: 280, gradient: ringGradient, showGlow: true)

                VStack(spacing: 10) {
                    MascotView(mood: mascotMood, size: 88)

                    Text(vm.displayTime)
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: vm.displaySeconds)

                    Text(vm.phaseLabel)
                        .font(DS.font(.subheadline, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(.ultraThinMaterial))
                }
            }

            if vm.mode == .focus && !vm.hasStarted {
                focusDurationPicker
            }

            if vm.mode == .pomodoro && !vm.hasStarted {
                pomodoroInfo
            }
        }
        .padding(.vertical, DS.Spacing.sm)
    }

    private var ringGradient: LinearGradient {
        switch vm.mode {
        case .stopwatch:
            return DS.Gradients.accent
        case .focus:
            return DS.Gradients.warmAccent
        case .pomodoro:
            return vm.pomodoroPhase == .focus ? DS.Gradients.mintAccent : DS.Gradients.warmAccent
        }
    }

    private var mascotMood: MascotMood {
        if vm.isRunning { return .studying }
        if vm.hasStarted && !vm.isRunning { return .sleepy }
        return .idle
    }

    private var focusDurationPicker: some View {
        VStack(spacing: 10) {
            Text("How long do you want to focus?")
                .font(DS.font(.footnote, weight: .medium))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                ForEach(vm.focusPresets, id: \.self) { mins in
                    let selected = vm.focusDurationMinutes == mins
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                            vm.focusDurationMinutes = mins
                        }
                    } label: {
                        Text("\(mins)m")
                            .font(DS.font(.subheadline, weight: .semibold))
                            .foregroundStyle(selected ? Color(red: 0.18, green: 0.16, blue: 0.30) : .primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background {
                                Capsule().fill(selected ? AnyShapeStyle(DS.Gradients.accent) : AnyShapeStyle(Color.white.opacity(0.12)))
                            }
                            .overlay {
                                Capsule().stroke(selected ? .clear : .white.opacity(0.2), lineWidth: 1)
                            }
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }

            HStack {
                Text("Custom: \(vm.focusDurationMinutes) min")
                    .font(DS.font(.footnote))
                    .foregroundStyle(.secondary)
                Slider(value: Binding(
                    get: { Double(vm.focusDurationMinutes) },
                    set: { vm.focusDurationMinutes = Int($0) }
                ), in: 5...120, step: 5)
                .tint(DS.Colors.lavender)
            }
            .padding(.horizontal, 4)
        }
        .padding(.horizontal, DS.Spacing.sm)
    }

    private var pomodoroInfo: some View {
        GlassCard(cornerRadius: DS.Radius.md, padding: DS.Spacing.md) {
            HStack(spacing: 16) {
                Label("25 min focus", systemImage: "brain.head.profile")
                Spacer()
                Label("5 min break", systemImage: "cup.and.saucer.fill")
            }
            .font(DS.font(.footnote, weight: .medium))
            .foregroundStyle(.secondary)
        }
    }

    private var phaseInfo: some View {
        HStack(spacing: 12) {
            if vm.mode == .pomodoro {
                StatPill(icon: "flame.fill", value: "\(vm.pomodoroCompletedFocusSessions)", label: "Rounds", tint: DS.Colors.peach)
            }
            StatPill(icon: "clock.fill", value: formatDuration(seconds: vm.totalCountedSeconds()), label: "Counted", tint: DS.Colors.babyBlue)
            StatPill(icon: vm.selectedSubject.emoji == "" ? "book.fill" : "tag.fill", value: vm.selectedSubject.emoji, label: vm.selectedSubject.name, tint: Color(hex: vm.selectedSubject.colorHex))
        }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                if vm.hasStarted {
                    GlassButton(title: "Finish", icon: "checkmark.circle.fill", kind: .secondary, isWide: true) {
                        vm.showFinishConfirm = true
                    }
                    .simultaneousGesture(LongPressGesture(minimumDuration: 0.8).onEnded { _ in
                        Haptics.medium()
                        vm.showFinishConfirm = true
                    })
                }

                GlassButton(title: vm.primaryButtonTitle, icon: vm.primaryButtonIcon, kind: .primary, isWide: true) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                        vm.startOrToggle()
                    }
                }
            }

            if vm.hasStarted && vm.totalCountedSeconds() < Config.minimumSessionSeconds {
                Text("Sessions under 1 minute aren't counted. You've got this.")
                    .font(DS.font(.caption))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var strictFocusToggle: some View {
        GlassCard(cornerRadius: DS.Radius.md, padding: DS.Spacing.md) {
            Toggle(isOn: Binding(get: { vm.strictFocusEnabled }, set: { vm.strictFocusEnabled = $0 })) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Strict focus")
                        .font(DS.font(.subheadline, weight: .semibold))
                    Text("Gently pauses if you leave the app.")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                }
            }
            .tint(DS.Colors.lavender)
        }
    }

    private func warningBanner(_ text: String) -> some View {
        GlassCard(cornerRadius: DS.Radius.md, padding: DS.Spacing.md) {
            HStack(spacing: 10) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(DS.Colors.peach)
                Text(text)
                    .font(DS.font(.footnote))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var subjectCreatorSheet: some View {
        ZStack {
            CalmBackground()
            VStack(alignment: .leading, spacing: DS.Spacing.md) {
                Text("New subject")
                    .font(DS.font(.title2, weight: .bold))
                Text("Give it a name and an emoji.")
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)

                GlassCard {
                    VStack(spacing: 14) {
                        TextField("Subject name", text: $vm.newSubjectName)
                            .font(DS.font(.body))
                            .textInputAutocapitalization(.words)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.12)))

                        TextField("Emoji (like 📚)", text: $vm.newSubjectEmoji)
                            .font(DS.font(.body))
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.12)))
                    }
                }

                GlassButton(title: "Add subject", icon: "plus.circle.fill", kind: .primary) {
                    vm.addCustomSubject()
                }

                Spacer()
            }
            .padding(DS.Spacing.lg)
        }
    }
}

// MARK: - Session Summary
struct SessionSummaryView: View {
    let session: StudySession
    let previousTier: MedalTier
    let newTier: MedalTier
    let totalHours: Double

    @Environment(\.dismiss) private var dismiss
    @State private var appear = false

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView {
                VStack(spacing: DS.Spacing.lg) {
                    Capsule()
                        .fill(Color.secondary.opacity(0.3))
                        .frame(width: 44, height: 5)
                        .padding(.top, 10)

                    MascotView(mood: .celebrating, size: 120)
                        .scaleEffect(appear ? 1 : 0.7)
                        .opacity(appear ? 1 : 0)

                    Text("Lovely work!")
                        .font(DS.font(.largeTitle, weight: .bold))
                    Text(encouragement)
                        .font(DS.font(.body))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    GlassCard {
                        VStack(spacing: 16) {
                            summaryRow(icon: "clock.fill", tint: DS.Colors.babyBlue, label: "Time studied", value: session.formattedDuration)
                            Divider().opacity(0.3)
                            summaryRow(icon: "tag.fill", tint: DS.Colors.peach, label: "Subject", value: "\(session.subjectEmoji) \(session.subjectName)")
                            Divider().opacity(0.3)
                            summaryRow(icon: "medal.fill", tint: DS.Colors.gold, label: "Current medal", value: newTier.name)
                            Divider().opacity(0.3)
                            summaryRow(icon: "arrow.up.circle.fill", tint: DS.Colors.mint, label: "To next medal", value: nextMedalText)
                        }
                    }
                    .padding(.horizontal)

                    if newTier != previousTier {
                        GlassCard {
                            HStack(spacing: 14) {
                                MedalView(tier: newTier, size: 72, animated: true)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("You moved up!")
                                        .font(DS.font(.headline, weight: .semibold))
                                    Text("You're now at \(newTier.name). Keep the momentum going.")
                                        .font(DS.font(.subheadline))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.horizontal)
                    }

                    GlassButton(title: "Done", icon: "heart.fill", kind: .primary) {
                        dismiss()
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 30)
                }
            }
        }
        .onAppear {
            Haptics.success()
            withAnimation(.spring(response: 0.6, dampingFraction: 0.75)) {
                appear = true
            }
        }
    }

    private func summaryRow(icon: String, tint: Color, label: String, value: String) -> some View {
        HStack {
            Label(label, systemImage: icon)
                .font(DS.font(.subheadline))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(DS.font(.subheadline, weight: .semibold))
        }
    }

    private var nextMedalText: String {
        if let next = MedalTier.nextTier(forTotalHours: totalHours) {
            let remaining = max(Double(next.hoursRequired) - totalHours, 0)
            return String(format: "%.1fh to %@", remaining, next.name)
        }
        return "You're a Legend!"
    }

    private var encouragement: String {
        let messages = [
            "Every minute you studied today is a win.",
            "You're on a roll. Your future self is smiling.",
            "Small steps, big progress. Proud of you.",
            "That was time well spent. Keep it gentle and steady."
        ]
        let index = abs(session.id.uuidString.hashValue) % messages.count
        return messages[index]
    }
}
