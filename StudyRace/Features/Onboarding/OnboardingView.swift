import SwiftUI
import UIKit

struct OnboardingView: View {
    @Environment(AppState.self) private var appState
    @State private var page = 0
    @State private var showAuth = false

    private let pages: [OnboardingPage] = [
        OnboardingPage(title: "Welcome to StudyRace", subtitle: "A calm, cute place to build your study habit one gentle session at a time.", icon: "sparkles", mascot: .idle),
        OnboardingPage(title: "Race with friends", subtitle: "See who's studying, cheer each other on, and climb the leaderboard together.", icon: "flag.checkered", mascot: .studying),
        OnboardingPage(title: "Earn beautiful medals", subtitle: "Every hour counts. Collect medals, grow your streak, and celebrate progress.", icon: "medal.fill", mascot: .celebrating)
    ]

    var body: some View {
        ZStack {
            CalmBackground()
            VStack(spacing: 0) {
                TabView(selection: $page) {
                    ForEach(Array(pages.enumerated()), id: \.offset) { index, item in
                        OnboardingPageView(page: item)
                            .tag(index)
                            .padding(.horizontal, DS.Spacing.lg)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.spring(response: 0.5, dampingFraction: 0.8), value: page)

                HStack(spacing: 8) {
                    ForEach(0..<pages.count, id: \.self) { i in
                        Capsule()
                            .fill(i == page ? DS.Colors.lavender : Color.white.opacity(0.25))
                            .frame(width: i == page ? 22 : 8, height: 8)
                            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: page)
                    }
                }
                .padding(.bottom, DS.Spacing.lg)

                VStack(spacing: 12) {
                    GlassButton(title: page < pages.count - 1 ? "Continue" : "Get started", icon: "arrow.right", kind: .primary) {
                        Haptics.light()
                        if page < pages.count - 1 {
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { page += 1 }
                        } else {
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { showAuth = true }
                        }
                    }

                    if page < pages.count - 1 {
                        Button("Skip") {
                            Haptics.light()
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) { showAuth = true }
                        }
                        .font(DS.font(.subheadline, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal, DS.Spacing.lg)
                .padding(.bottom, DS.Spacing.md)

                Text("Still developing • AuraFrameStudio Creation")
                    .font(DS.font(.caption2))
                    .foregroundStyle(.secondary)
                    .padding(.bottom, DS.Spacing.md)
            }
        }
        .fullScreenCover(isPresented: $showAuth) {
            AuthView()
                .environment(appState)
        }
    }
}

private struct OnboardingPage {
    let title: String
    let subtitle: String
    let icon: String
    let mascot: MascotMood
}

private struct OnboardingPageView: View {
    let page: OnboardingPage
    @State private var appear = false

    var body: some View {
        VStack(spacing: DS.Spacing.lg) {
            Spacer()
            MascotView(mood: page.mascot, size: 170)
                .scaleEffect(appear ? 1 : 0.85)
                .opacity(appear ? 1 : 0)

            ZStack {
                Circle()
                    .fill(DS.Colors.lavender.opacity(0.18))
                    .frame(width: 72, height: 72)
                Image(systemName: page.icon)
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .foregroundStyle(DS.Colors.lavender)
            }
            .opacity(appear ? 1 : 0)

            Text(page.title)
                .font(DS.font(.largeTitle, weight: .bold))
                .multilineTextAlignment(.center)

            Text(page.subtitle)
                .font(DS.font(.body))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)

            Spacer()
        }
        .onAppear {
            appear = false
            withAnimation(.spring(response: 0.7, dampingFraction: 0.8)) {
                appear = true
            }
        }
        .onChange(of: page.title) { _, _ in
            appear = false
            withAnimation(.spring(response: 0.7, dampingFraction: 0.8)) {
                appear = true
            }
        }
    }
}

// MARK: - Auth View
struct AuthView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var mode: AuthMode = .signUp
    @State private var email = ""
    @State private var password = ""
    @State private var displayName = ""
    @State private var username = ""
    @State private var selectedEmoji = "🌟"
    @State private var selectedColor = "#B8A9F0"
    @State private var weeklyGoal: Double = 10
    @State private var isWorking = false
    @State private var errorText: String?

    enum AuthMode: String, CaseIterable { case signUp = "Sign up"; case logIn = "Log in" }

    private let emojis = ["🌟", "🦊", "🐼", "🐸", "🦋", "🦁", "🐰", "🐻", "🐨", "🦄", "🐯", "🌸"]
    private let colors = ["#B8A9F0", "#A7C7FF", "#B8F0D8", "#FFD6B8", "#F7D6E8", "#FFE8A3", "#C7E8FF", "#D6C7FF"]

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Spacing.lg) {
                    topBar
                    MascotView(mood: .idle, size: 110)
                        .padding(.top, 10)

                    Text(mode == .signUp ? "Create your account" : "Welcome back")
                        .font(DS.font(.largeTitle, weight: .bold))
                    Text(mode == .signUp ? "Set up your cozy study space." : "Log in and keep your streak going.")
                        .font(DS.font(.subheadline))
                        .foregroundStyle(.secondary)

                    modePicker
                    formFields

                    if mode == .signUp {
                        avatarPicker
                        goalPicker
                    }

                    if let errorText {
                        Text(errorText)
                            .font(DS.font(.footnote))
                            .foregroundStyle(DS.Colors.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    GlassButton(title: mode == .signUp ? "Create account" : "Log in", icon: mode == .signUp ? "sparkles" : "arrow.right.circle.fill", kind: .primary) {
                        submit()
                    }
                    .disabled(isWorking)
                    .opacity(isWorking ? 0.7 : 1)

                    if Config.isDemoMode {
                        Text("Demo Mode is on. No real account needed — your data stays on this device until you add Supabase keys.")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }

                    Text("Still developing • AuraFrameStudio Creation")
                        .font(DS.font(.caption2))
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                        .padding(.bottom, 30)
                }
                .padding(.horizontal, DS.Spacing.lg)
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(PressScaleStyle())
            Spacer()
        }
        .padding(.top, 8)
    }

    private var modePicker: some View {
        GlassCard(cornerRadius: DS.Radius.xl, padding: 6) {
            HStack(spacing: 4) {
                ForEach(AuthMode.allCases, id: \.self) { item in
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { mode = item }
                    } label: {
                        Text(item.rawValue)
                            .font(DS.font(.subheadline, weight: .semibold))
                            .foregroundStyle(mode == item ? Color(red: 0.18, green: 0.16, blue: 0.30) : .primary.opacity(0.75))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background {
                                if mode == item { Capsule().fill(DS.Gradients.accent) }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var formFields: some View {
        GlassCard {
            VStack(spacing: 14) {
                if mode == .signUp {
                    field(title: "Display name", text: $displayName, icon: "person.fill", contentType: .name)
                    field(title: "Username", text: $username, icon: "at", contentType: .username)
                }
                field(title: "Email", text: $email, icon: "envelope.fill", contentType: .emailAddress, keyboard: .emailAddress)
                secureField(title: "Password", text: $password, icon: "lock.fill")
            }
        }
    }

    private func field(title: String, text: Binding<String>, icon: String, contentType: UITextContentType? = nil, keyboard: UIKeyboardType = .default) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(DS.Colors.lavender)
                .frame(width: 20)
            TextField(title, text: text)
                .font(DS.font(.body))
                .textContentType(contentType)
                .keyboardType(keyboard)
                .textInputAutocapitalization(contentType == .emailAddress || contentType == .username ? .never : .words)
                .autocorrectionDisabled()
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.12)))
    }

    private func secureField(title: String, text: Binding<String>, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(DS.Colors.lavender)
                .frame(width: 20)
            SecureField(title, text: text)
                .font(DS.font(.body))
                .textContentType(mode == .signUp ? .newPassword : .password)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.12)))
    }

    private var avatarPicker: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                Text("Pick your avatar")
                    .font(DS.font(.headline, weight: .semibold))

                HStack(spacing: 16) {
                    AvatarView(emoji: selectedEmoji, colorHex: selectedColor, size: 72, showGlow: true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(displayName.isEmpty ? "Your name" : displayName)
                            .font(DS.font(.headline, weight: .semibold))
                        Text("@\(username.isEmpty ? "username" : username.lowercased())")
                            .font(DS.font(.caption))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(emojis, id: \.self) { emoji in
                            Button {
                                Haptics.selection()
                                selectedEmoji = emoji
                            } label: {
                                Text(emoji)
                                    .font(.system(size: 26))
                                    .frame(width: 48, height: 48)
                                    .background(
                                        Circle().fill(selectedEmoji == emoji ? Color(hex: selectedColor).opacity(0.35) : Color.white.opacity(0.1))
                                    )
                                    .overlay {
                                        Circle().stroke(selectedEmoji == emoji ? DS.Colors.lavender : .clear, lineWidth: 2)
                                    }
                            }
                            .buttonStyle(PressScaleStyle())
                        }
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(colors, id: \.self) { color in
                            Button {
                                Haptics.selection()
                                selectedColor = color
                            } label: {
                                Circle()
                                    .fill(Color(hex: color))
                                    .frame(width: 34, height: 34)
                                    .overlay {
                                        Circle().stroke(.white, lineWidth: selectedColor == color ? 3 : 0)
                                    }
                                    .overlay {
                                        if selectedColor == color {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(PressScaleStyle())
                        }
                    }
                }
            }
        }
    }

    private var goalPicker: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Weekly goal")
                        .font(DS.font(.headline, weight: .semibold))
                    Spacer()
                    Text("\(Int(weeklyGoal)) hours")
                        .font(DS.font(.subheadline, weight: .semibold))
                        .foregroundStyle(DS.Colors.lavender)
                }
                Slider(value: $weeklyGoal, in: 1...40, step: 1)
                    .tint(DS.Colors.lavender)
                Text("A gentle target you can adjust anytime.")
                    .font(DS.font(.caption))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func submit() {
        errorText = nil
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedEmail.isEmpty, !trimmedPassword.isEmpty else {
            errorText = "Please enter your email and password."
            Haptics.warning()
            return
        }
        if mode == .signUp {
            let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty, !trimmedUsername.isEmpty else {
                errorText = "Please add a display name and username."
                Haptics.warning()
                return
            }
            isWorking = true
            if Config.isDemoMode {
                appState.signUpDemo(displayName: trimmedName, username: trimmedUsername, emoji: selectedEmoji, color: selectedColor, goalHours: weeklyGoal)
                Haptics.success()
                isWorking = false
            } else {
                Task {
                    do {
                        try await SupabaseService.shared.signUp(email: trimmedEmail, password: trimmedPassword, username: trimmedUsername.lowercased(), displayName: trimmedName)
                        var profile = UserProfile(id: UUID(), username: trimmedUsername.lowercased(), displayName: trimmedName, avatarEmoji: selectedEmoji, avatarColor: selectedColor, weeklyGoalHours: weeklyGoal, showOnLeaderboard: true, createdAt: Date())
                        if let id = await SupabaseService.shared.currentUserId() { profile.id = id }
                        appState.updateProfile(profile)
                        appState.isSignedIn = true
                        UserDefaults.standard.set(true, forKey: "studyrace.signedIn")
                        appState.loadLocalData()
                        Haptics.success()
                    } catch {
                        errorText = "Couldn't create your account. Please check your details and try again."
                        Haptics.error()
                    }
                    isWorking = false
                }
            }
        } else {
            isWorking = true
            if Config.isDemoMode {
                let ok = appState.signInDemo(email: trimmedEmail, password: trimmedPassword)
                if !ok { errorText = appState.errorMessage }
                isWorking = false
                if ok { Haptics.success() }
            } else {
                Task {
                    do {
                        try await SupabaseService.shared.signIn(email: trimmedEmail, password: trimmedPassword)
                        if let id = await SupabaseService.shared.currentUserId() {
                            var profile = appState.currentUser
                            profile.id = id
                            appState.updateProfile(profile)
                        }
                        appState.isSignedIn = true
                        UserDefaults.standard.set(true, forKey: "studyrace.signedIn")
                        appState.loadLocalData()
                        Haptics.success()
                    } catch {
                        errorText = "Couldn't log you in. Please check your email and password."
                        Haptics.error()
                    }
                    isWorking = false
                }
            }
        }
    }
}

#Preview {
    OnboardingView()
        .environment(AppState())
}
