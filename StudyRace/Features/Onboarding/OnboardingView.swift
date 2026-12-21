import SwiftUI
import PhotosUI

struct OnboardingView: View {
    enum AuthMode: String, CaseIterable, Identifiable {
        case signIn = "Sign in"
        case signUp = "Create account"
        var id: String { rawValue }
    }

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var mode: AuthMode = .signIn
    @State private var email = ""
    @State private var password = ""
    @State private var username = ""
    @State private var displayName = ""
    @State private var emoji = "🌱"
    @State private var color = "#B8A9F0"
    @State private var goalHours: Double = 10
    @State private var errorMessage: String?
    @State private var confirmationPending = false
    @State private var showResetPassword = false
    @State private var resetEmail = ""
    @State private var appeared = false
    @State private var avatarPhotoItem: PhotosPickerItem?
    @State private var avatarCropImage: UIImage?
    @State private var showAvatarCrop = false
    @State private var pendingAvatarImage: UIImage?
    @Namespace private var authNamespace

    private let emojis = ["🌱", "🌟", "📚", "🎧", "🌙", "🍵", "🪐", "🌿", "🦋", "✨"]
    private let colors = ["#B8A9F0", "#A7C7FF", "#B8F0D8", "#FFD6B8", "#F7D6E8", "#FFE8A3"]

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    brand
                    if confirmationPending {
                        confirmationCard
                    } else {
                        authCard
                    }
                    footer
                    Spacer(minLength: 20)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .alert("Reset password", isPresented: $showResetPassword) {
            TextField("Email", text: $resetEmail)
                .textInputAutocapitalization(.never)
                .keyboardType(.emailAddress)
            Button("Send reset link") {
                Task {
                    do {
                        try await appState.resetPassword(email: resetEmail)
                    } catch {
                        errorMessage = AppError.from(error).localizedDescription
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("We'll email you a secure link to choose a new password.")
        }
        .onChange(of: avatarPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task { await loadPickedPhoto(newItem) }
        }
        .fullScreenCover(isPresented: $showAvatarCrop) {
            if let avatarCropImage {
                AvatarCropSheet(image: avatarCropImage) {
                    showAvatarCrop = false
                    self.avatarCropImage = nil
                } onDone: { cropped in
                    pendingAvatarImage = cropped
                    showAvatarCrop = false
                    self.avatarCropImage = nil
                }
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.86)) { appeared = true }
        }
    }

    // MARK: - Brand
    private var brand: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [DS.Colors.lavender.opacity(0.45), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 100
                        )
                    )
                    .frame(width: 190, height: 190)
                MascotView(mood: .idle, size: 126)
            }
            .frame(height: 150)

            Text("StudyRace")
                .font(.system(size: 38, weight: .black, design: .rounded))
                .tracking(-1)
            Text("Focus together. Grow gently.")
                .font(DS.font(.subheadline))
                .foregroundStyle(.secondary)
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 12)
    }

    // MARK: - Auth card
    private var authCard: some View {
        GlassCard(cornerRadius: DS.Radius.largeCard, padding: 20) {
            VStack(spacing: 16) {
                HStack(spacing: 4) {
                    ForEach(AuthMode.allCases) { item in
                        Button {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
                                mode = item
                                errorMessage = nil
                            }
                        } label: {
                            Text(item.rawValue)
                                .font(DS.font(.subheadline, weight: .semibold))
                                .foregroundStyle(mode == item ? Color(red: 0.17, green: 0.15, blue: 0.28) : Color.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background {
                                    if mode == item {
                                        Capsule()
                                            .fill(DS.Gradients.accent)
                                            .matchedGeometryEffect(id: "authMode", in: authNamespace)
                                            .overlay(Capsule().stroke(.white.opacity(0.5), lineWidth: 1))
                                    }
                                }
                                .contentShape(Capsule())
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(4)
                .liquidGlass(in: Capsule())

                GlassTextField(
                    title: "Email",
                    icon: "envelope.fill",
                    keyboard: .emailAddress,
                    textContentType: .emailAddress,
                    text: $email
                )

                GlassTextField(
                    title: "Password",
                    icon: "lock.fill",
                    isSecure: true,
                    textContentType: mode == .signIn ? .password : .newPassword,
                    text: $password
                )

                if mode == .signUp {
                    signUpFields
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if let errorMessage {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(DS.Colors.danger)
                        Text(errorMessage)
                            .font(DS.font(.footnote))
                            .foregroundStyle(DS.Colors.danger)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
                }

                GlassActionButton(
                    title: mode == .signIn ? "Sign in" : "Create my account",
                    icon: mode == .signIn ? "arrow.right.circle.fill" : "sparkles",
                    style: .primary
                ) {
                    submit()
                }
                .disabled(appState.authLoading)
                .overlay {
                    if appState.authLoading {
                        ProgressView()
                            .tint(.white)
                    }
                }

                if mode == .signIn {
                    Button("Forgot password?") {
                        resetEmail = email
                        showResetPassword = true
                    }
                    .font(DS.font(.footnote, weight: .medium))
                    .buttonStyle(PressableButtonStyle())
                }

                Text(mode == .signUp ? "By creating an account you agree to the community rules." : "By continuing you agree to our Terms and Privacy Policy.")
                    .font(DS.font(.caption2))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.86), value: mode)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 16)
    }

    private var signUpFields: some View {
        VStack(spacing: 14) {
            GlassTextField(
                title: "Username (3–20, letters, numbers, _)",
                icon: "at",
                textContentType: .username,
                text: $username
            )
            GlassTextField(
                title: "Display name",
                icon: "person.fill",
                textContentType: .name,
                text: $displayName
            )

            VStack(alignment: .leading, spacing: 8) {
                Text("Profile photo (optional)")
                    .font(DS.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                HStack(spacing: 14) {
                    ZStack {
                        if let pendingAvatarImage {
                            Image(uiImage: pendingAvatarImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 72, height: 72)
                                .clipShape(Circle())
                        } else {
                            AvatarView(emoji: emoji, colorHex: color, size: 72)
                        }
                        Circle().stroke(.white.opacity(0.6), lineWidth: 1.5)
                            .frame(width: 72, height: 72)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        PhotosPicker(selection: $avatarPhotoItem, matching: .images) {
                            Label("Change photo", systemImage: "photo")
                                .font(DS.font(.caption, weight: .semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .liquidGlass(in: Capsule(), interactive: true)

                        if pendingAvatarImage != nil {
                            Button("Remove photo") {
                                pendingAvatarImage = nil
                                avatarPhotoItem = nil
                            }
                            .font(DS.font(.caption, weight: .medium))
                            .foregroundStyle(.secondary)
                            .buttonStyle(.plain)
                        }
                    }
                    Spacer()
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Your study buddy")
                    .font(DS.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(emojis, id: \.self) { option in
                            Button {
                                Haptics.selection()
                                emoji = option
                            } label: {
                                Text(option)
                                    .font(.system(size: 22))
                                    .frame(width: 42, height: 42)
                                    .background(Circle().fill(emoji == option ? Color(hex: color).opacity(0.45) : Color.primary.opacity(0.05)))
                                    .overlay(Circle().stroke(.white.opacity(emoji == option ? 0.8 : 0.2), lineWidth: 1))
                            }
                            .buttonStyle(PressableButtonStyle())
                            .accessibilityLabel("Avatar \(option)")
                        }
                    }
                }
                .scrollClipDisabled()

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(colors, id: \.self) { option in
                            Button {
                                Haptics.selection()
                                color = option
                            } label: {
                                Circle()
                                    .fill(Color(hex: option))
                                    .frame(width: 30, height: 30)
                                    .overlay(Circle().stroke(.white.opacity(color == option ? 0.95 : 0.25), lineWidth: color == option ? 2 : 1))
                                    .padding(3)
                                    .background {
                                        if color == option {
                                            Circle().stroke(Color.primary.opacity(0.2), lineWidth: 1)
                                        }
                                    }
                            }
                            .buttonStyle(PressableButtonStyle())
                            .accessibilityLabel("Avatar colour")
                        }
                    }
                }
                .scrollClipDisabled()
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Weekly goal")
                        .font(DS.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(goalHours)) hours")
                        .font(DS.font(.caption, weight: .bold))
                        .contentTransition(.numericText())
                }
                Slider(value: $goalHours, in: 2...40, step: 1)
                    .tint(DS.Colors.lavender)
            }
        }
    }

    // MARK: - Confirmation
    private var confirmationCard: some View {
        GlassCard(cornerRadius: DS.Radius.largeCard) {
            VStack(spacing: 14) {
                Image(systemName: "envelope.badge.fill")
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .foregroundStyle(DS.Colors.lavender)
                Text("Check your inbox")
                    .font(DS.font(.title2, weight: .bold))
                Text("We sent a confirmation link to \(email). Tap it, then come back and sign in.")
                    .font(DS.font(.subheadline))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                GlassActionButton(title: "Back to sign in", icon: "arrow.left", style: .primary) {
                    confirmationPending = false
                    mode = .signIn
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Footer
    private var footer: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DS.Colors.success)
            Text("Your study data is private and secured by Supabase.")
                .font(DS.font(.caption2))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Submit
    private func submit() {
        errorMessage = nil
        Task {
            do {
                if mode == .signIn {
                    try await appState.signIn(email: email, password: password)
                } else {
                    let result = try await appState.signUp(
                        email: email,
                        password: password,
                        username: username,
                        displayName: displayName,
                        emoji: emoji,
                        color: color,
                        goalHours: goalHours
                    )
                    switch result {
                    case .signedIn:
                        await uploadPendingAvatarIfNeeded()
                    case .confirmationPending:
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
                            confirmationPending = true
                        }
                    }
                }
            } catch {
                withAnimation(.snappy) {
                    errorMessage = AppError.from(error).localizedDescription
                }
                Haptics.error()
            }

        }
    }

    private func loadPickedPhoto(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                await MainActor.run { errorMessage = "Couldn't load that photo." }
                return
            }
            await MainActor.run {
                avatarCropImage = image
                showAvatarCrop = true
                avatarPhotoItem = nil
            }
        } catch {
            await MainActor.run {
                errorMessage = "Couldn't load that photo."
                avatarPhotoItem = nil
            }
        }
    }

    private func uploadPendingAvatarIfNeeded() async {
        guard let pendingAvatarImage,
              let data = AvatarImageProcessor.prepareAvatarData(from: pendingAvatarImage) else { return }
        try? await appState.uploadAvatar(imageData: data)
    }
}

// MARK: - Notifications pre-permission
struct NotificationPermissionView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    var isOnboarding: Bool = false

    @State private var requesting = false
    @State private var denied = false

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    HStack {
                        Spacer()
                        GlassIconButton(icon: "xmark", accessibilityLabel: "Not now") {
                            appState.markNotificationsAsked()
                            dismiss()
                        }
                    }

                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [DS.Colors.lavender.opacity(0.45), .clear],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: 100
                                )
                            )
                            .frame(width: 180, height: 180)
                        Image(systemName: "bell.badge.fill")
                            .font(.system(size: 64, weight: .semibold, design: .rounded))
                            .foregroundStyle(DS.Colors.lavender)
                            .symbolEffect(.bounce, value: requesting)
                    }
                    .frame(height: 160)

                    VStack(spacing: 8) {
                        Text("A gentle nudge, never a nag")
                            .font(DS.font(.title2, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text("StudyRace only sends notifications you ask for: focus timer endings, a daily study reminder, new versions and announcements.")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        benefit(icon: "timer", text: "Know when your focus timer ends")
                        benefit(icon: "sun.max.fill", text: "One calm daily reminder at your chosen time")
                        benefit(icon: "arrow.down.circle.fill", text: "Hear about updates and announcements")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .liquidGlass(in: RoundedRectangle(cornerRadius: 24, style: .continuous))

                    if denied {
                        Text("Notifications are off in iOS Settings. You can enable them any time.")
                            .font(DS.font(.footnote))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    GlassActionButton(
                        title: requesting ? "Asking iOS…" : (denied ? "Open Settings" : "Enable reminders"),
                        icon: denied ? "gearshape.fill" : "bell.fill",
                        style: .primary
                    ) {
                        if denied {
                            openSettings()
                            return
                        }
                        requesting = true
                        Task {
                            let granted = await appState.requestNotificationPermission()
                            requesting = false
                            if granted {
                                dismiss()
                            } else {
                                denied = true
                                appState.markNotificationsAsked()
                            }
                        }
                    }
                    .disabled(requesting)

                    Button("Not now") {
                        appState.markNotificationsAsked()
                        dismiss()
                    }
                    .font(DS.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .buttonStyle(PressableButtonStyle())
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 28)
            }
        }
    }

    private func benefit(icon: String, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(DS.Colors.lavender)
                .frame(width: 30, height: 30)
                .background(Circle().fill(DS.Colors.lavender.opacity(0.15)))
            Text(text)
                .font(DS.font(.subheadline))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

#Preview {
    OnboardingView()
        .environment(AppState.shared)
}
