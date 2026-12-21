import SwiftUI
import PhotosUI

struct ProfileView: View {
    @Environment(AppState.self) private var appState

    @State private var showEdit = false
    @State private var showAnnouncements = false
    @State private var showVersion = false
    @State private var showFeedback = false
    @State private var photoItem: PhotosPickerItem?
    @State private var cropImage: UIImage?
    @State private var showCrop = false
    @State private var showPhotoOptions = false
    @State private var isUploadingPhoto = false

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Metrics.sectionSpacing) {
                    header
                    identityCard
                    statsGrid
                    menuSection
                    aboutCard
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, DS.Metrics.contentBottomInset)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showEdit) {
            EditProfileSheet(profile: appState.currentUser)
                .environment(appState)
                .presentationDetents([.large])
                .presentationBackground(.clear)
        }
        .sheet(isPresented: $showAnnouncements) {
            AnnouncementsView()
                .environment(appState)
                .presentationDetents([.large])
                .presentationBackground(.clear)
        }
        .sheet(isPresented: $showFeedback) {
            FeedbackSheet()
                .environment(appState)
                .presentationDetents([.large])
                .presentationBackground(.clear)
        }
        .sheet(isPresented: $showVersion) {
            if let version = appState.latestVersion {
                VersionUpdateSheet(version: version) {
                    showVersion = false
                }
                .presentationDetents([.medium, .large])
                .presentationBackground(.clear)
            }
        }
        .confirmationDialog("Profile photo", isPresented: $showPhotoOptions, titleVisibility: .visible) {
            PhotosPicker(selection: $photoItem, matching: .images) {
                Text("Change photo")
            }
            if appState.currentUser.avatarURL != nil {
                Button("Remove photo", role: .destructive) {
                    Task { await removePhoto() }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("No inappropriate photos. Photos that break the community rules will be removed.")
        }
        .onChange(of: photoItem) { _, newItem in
            guard let newItem else { return }
            Task { await loadPickedPhoto(newItem) }
        }
        .fullScreenCover(isPresented: $showCrop) {
            if let cropImage {
                AvatarCropSheet(image: cropImage) {
                    showCrop = false
                    self.cropImage = nil
                } onDone: { cropped in
                    showCrop = false
                    self.cropImage = nil
                    Task { await uploadPhoto(cropped) }
                }
            }
        }
    }

    // MARK: - Header
    private var header: some View {
        HStack(alignment: .center) {
            Text("Profile")
                .font(.system(size: 34, weight: .bold, design: .rounded))
            Spacer()
            Button {
                Haptics.selection()
                showFeedback = true
            } label: {
                Image(systemName: "envelope.fill")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())
            .liquidGlass(in: Circle(), interactive: true)
            .accessibilityLabel("Send feedback")

            NavigationLink {
                SettingsView()
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle())
            .liquidGlass(in: Circle(), interactive: true)
            .accessibilityLabel("Settings")
        }
    }

    // MARK: - Identity
    private var identityCard: some View {
        GlassCard(cornerRadius: DS.Radius.largeCard) {
            VStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    Button {
                        Haptics.selection()
                        showPhotoOptions = true
                    } label: {
                        ZStack {
                            AvatarView(
                                emoji: appState.currentUser.avatarEmoji,
                                colorHex: appState.currentUser.avatarColor,
                                url: appState.currentUser.avatarURL,
                                size: 96
                            )
                            .shadow(color: Color(hex: appState.currentUser.avatarColor).opacity(0.4), radius: 20, x: 0, y: 8)
                            if isUploadingPhoto {
                                Circle()
                                    .fill(.black.opacity(0.25))
                                    .frame(width: 96, height: 96)
                                ProgressView().tint(.white)
                            }
                        }
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Change profile photo")
                    MedalView(tier: appState.currentTier, size: 34, animated: true)
                        .offset(x: 10, y: 4)
                }

                VStack(spacing: 3) {
                    Text(appState.currentUser.displayName)
                        .font(DS.font(.title2, weight: .bold))
                    Text("@\(appState.currentUser.username)")
                        .font(DS.font(.subheadline))
                        .foregroundStyle(.secondary)
                }

                Button {
                    Haptics.light()
                    showEdit = true
                } label: {
                    Label("Edit profile", systemImage: "pencil")
                        .font(DS.font(.caption, weight: .semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .contentShape(Capsule())
                }
                .buttonStyle(PressableButtonStyle())
                .liquidGlass(in: Capsule(), interactive: true)

                Divider().opacity(0.3)

                HStack(spacing: 0) {
                    VStack(spacing: 2) {
                        Text(String(format: "%.1f", appState.totalHoursAllTime))
                            .font(DS.font(.headline, weight: .bold))
                            .contentTransition(.numericText())
                        Text("hours")
                            .font(DS.font(.caption2))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    VStack(spacing: 2) {
                        Text(appState.currentTier.name)
                            .font(DS.font(.headline, weight: .bold))
                            .foregroundStyle(appState.currentTier.primaryColor)
                        Text("medal")
                            .font(DS.font(.caption2))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    VStack(spacing: 2) {
                        Text("\(appState.streakDays)")
                            .font(DS.font(.headline, weight: .bold))
                        Text("day streak")
                            .font(DS.font(.caption2))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Stats
    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            statCard(icon: "clock.fill", value: formatDuration(seconds: appState.totalSecondsThisWeek), label: "This week", tint: DS.Colors.babyBlue)
            statCard(icon: "flame.fill", value: "\(appState.powerHourCount)", label: "Power hours", tint: DS.Colors.peach)
            statCard(icon: "checkmark.seal.fill", value: "\(appState.sessions.count)", label: "Sessions", tint: DS.Colors.mint)
            statCard(icon: "target", value: String(format: "%.0fh", appState.profile?.weeklyGoalHours ?? 10), label: "Weekly goal", tint: DS.Colors.lavender)
        }
    }

    private func statCard(icon: String, value: String, label: String, tint: Color) -> some View {
        GlassCard(cornerRadius: 24, padding: 14) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(tint)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(tint.opacity(0.16)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(value)
                        .font(DS.font(.headline, weight: .bold))
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(label)
                        .font(DS.font(.caption2))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Menu
    private var menuSection: some View {
        VStack(spacing: 10) {
            NavigationLink {
                MedalsView()
            } label: {
                menuRow(icon: "medal.fill", tint: DS.Colors.gold, title: "Medal shelf", detail: "\(appState.currentTier.name)", badge: nil)
            }
            .buttonStyle(PressableButtonStyle())

            Button {
                Haptics.selection()
                appState.markAnnouncementsSeen()
                showAnnouncements = true
            } label: {
                menuRow(
                    icon: "bell.fill",
                    tint: DS.Colors.lavender,
                    title: "Announcements",
                    detail: "\(appState.announcementUnreadCount) unread",
                    badge: appState.announcementUnreadCount > 0
                )
            }
            .buttonStyle(PressableButtonStyle())

            Button {
                Haptics.selection()
                showFeedback = true
            } label: {
                menuRow(icon: "envelope.fill", tint: DS.Colors.peach, title: "Send feedback", detail: "Report a bug or share an idea", badge: nil)
            }
            .buttonStyle(PressableButtonStyle())

            NavigationLink {
                SettingsView()
            } label: {
                menuRow(icon: "gearshape.fill", tint: DS.Colors.babyBlue, title: "Settings", detail: "Notifications, theme, privacy", badge: nil)
            }
            .buttonStyle(PressableButtonStyle())

            if appState.isAdmin {
                NavigationLink {
                    AdminView()
                } label: {
                    menuRow(icon: "shield.lefthalf.filled", tint: DS.Colors.danger, title: "Admin", detail: "Versions, announcements, reports", badge: nil)
                }
                .buttonStyle(PressableButtonStyle())
            }

            Button {
                Haptics.selection()
                if appState.isUpdateAvailable { showVersion = true }
            } label: {
                menuRow(
                    icon: "arrow.down.circle.fill",
                    tint: DS.Colors.success,
                    title: "App version",
                    detail: appState.isUpdateAvailable ? "Update available" : "\(Config.appVersion) (\(Config.appBuild))",
                    badge: appState.isUpdateAvailable
                )
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(!appState.isUpdateAvailable)
        }
    }

    private func menuRow(icon: String, tint: Color, title: String, detail: String, badge: Bool?) -> some View {
        GlassCard(cornerRadius: 22, padding: 14, interactive: true) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(tint.opacity(0.15)))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(DS.font(.subheadline, weight: .semibold))
                    Text(detail)
                        .font(DS.font(.caption2))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if badge == true {
                    BadgeDot()
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary.opacity(0.6))
            }
        }
    }

    // MARK: - About
    private var aboutCard: some View {
        GlassCard(cornerRadius: DS.Radius.card) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(DS.Gradients.accent.opacity(0.4))
                    Text("SR")
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .foregroundStyle(DS.Colors.primaryText)
                }
                .frame(width: 48, height: 48)

                VStack(alignment: .leading, spacing: 4) {
                    Text("StudyRace")
                        .font(DS.font(.headline, weight: .semibold))
                    Text("Version \(Config.appVersion) (\(Config.appBuild))")
                        .font(DS.font(.caption))
                        .foregroundStyle(.secondary)
                    Text("Still developing — AuraFrameStudio Creation")
                        .font(DS.font(.caption2))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - Photo
    private func loadPickedPhoto(_ item: PhotosPickerItem) async {
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                await MainActor.run { appState.showToast(.error("Couldn't load that photo.")) }
                return
            }
            await MainActor.run {
                cropImage = image
                showCrop = true
                photoItem = nil
            }
        } catch {
            await MainActor.run {
                appState.showToast(.error("Couldn't load that photo."))
                photoItem = nil
            }
        }
    }

    private func uploadPhoto(_ image: UIImage) async {
        guard let data = AvatarImageProcessor.prepareAvatarData(from: image) else {
            await MainActor.run { appState.showToast(.error("Couldn't prepare that photo.")) }
            return
        }
        await MainActor.run { isUploadingPhoto = true }
        do {
            try await appState.uploadAvatar(imageData: data)
            await MainActor.run {
                isUploadingPhoto = false
                Haptics.success()
                appState.showToast(.success("Profile photo updated."))
            }
        } catch {
            await MainActor.run {
                isUploadingPhoto = false
                Haptics.error()
                appState.showToast(.error(AppError.from(error).localizedDescription))
            }
        }
    }

    private func removePhoto() async {
        await MainActor.run { isUploadingPhoto = true }
        do {
            try await appState.removeAvatar()
            await MainActor.run {
                isUploadingPhoto = false
                Haptics.success()
                appState.showToast(.success("Profile photo removed."))
            }
        } catch {
            await MainActor.run {
                isUploadingPhoto = false
                Haptics.error()
                appState.showToast(.error(AppError.from(error).localizedDescription))
            }
        }
    }
}

// MARK: - Edit profile
struct EditProfileSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var draft: UserProfile
    @State private var isSaving = false
    @State private var errorMessage: String?

    private let emojis = ["🌱", "🌟", "📚", "🎧", "🌙", "🍵", "🪐", "🌿", "🦋", "✨", "🔥", "🎯"]
    private let colors = ["#B8A9F0", "#A7C7FF", "#B8F0D8", "#FFD6B8", "#F7D6E8", "#FFE8A3"]

    init(profile: UserProfile) {
        _draft = State(initialValue: profile)
    }

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    HStack {
                        Text("Edit profile")
                            .font(DS.font(.title2, weight: .bold))
                        Spacer()
                        GlassIconButton(icon: "xmark", accessibilityLabel: "Close") { dismiss() }
                    }

                    VStack(spacing: 10) {
                        AvatarView(emoji: draft.avatarEmoji, colorHex: draft.avatarColor, url: draft.avatarURL, size: 88)
                        Text("@\(draft.username)")
                            .font(DS.font(.subheadline))
                            .foregroundStyle(.secondary)
                    }

                    GlassCard {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Display name")
                                .font(DS.font(.caption, weight: .semibold))
                                .foregroundStyle(.secondary)
                            GlassTextField(title: "Display name", icon: "person.fill", text: $draft.displayName)

                            Text("Study buddy")
                                .font(DS.font(.caption, weight: .semibold))
                                .foregroundStyle(.secondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(emojis, id: \.self) { emoji in
                                        Button {
                                            Haptics.selection()
                                            draft.avatarEmoji = emoji
                                        } label: {
                                            Text(emoji)
                                                .font(.system(size: 21))
                                                .frame(width: 40, height: 40)
                                                .background(Circle().fill(draft.avatarEmoji == emoji ? Color(hex: draft.avatarColor).opacity(0.4) : Color.primary.opacity(0.05)))
                                                .overlay(Circle().stroke(.white.opacity(draft.avatarEmoji == emoji ? 0.7 : 0.2), lineWidth: 1))
                                        }
                                        .buttonStyle(PressableButtonStyle())
                                    }
                                }
                            }
                            .scrollClipDisabled()

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(colors, id: \.self) { color in
                                        Button {
                                            Haptics.selection()
                                            draft.avatarColor = color
                                        } label: {
                                            Circle()
                                                .fill(Color(hex: color))
                                                .frame(width: 30, height: 30)
                                                .overlay(Circle().stroke(.white.opacity(draft.avatarColor == color ? 0.95 : 0.2), lineWidth: draft.avatarColor == color ? 2 : 1))
                                                .padding(3)
                                        }
                                        .buttonStyle(PressableButtonStyle())
                                    }
                                }
                            }
                            .scrollClipDisabled()

                            Divider().opacity(0.3)

                            HStack {
                                Text("Weekly goal")
                                    .font(DS.font(.caption, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("\(Int(draft.weeklyGoalHours)) hours")
                                    .font(DS.font(.caption, weight: .bold))
                                    .contentTransition(.numericText())
                            }
                            Slider(value: $draft.weeklyGoalHours, in: 2...40, step: 1)
                                .tint(DS.Colors.lavender)

                            HStack {
                                Text("Timezone")
                                    .font(DS.font(.caption, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(draft.timezone)
                                    .font(DS.font(.caption2))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(DS.font(.footnote))
                            .foregroundStyle(DS.Colors.danger)
                            .multilineTextAlignment(.center)
                    }

                    GlassActionButton(title: isSaving ? "Saving…" : "Save changes", icon: "checkmark", style: .primary) {
                        save()
                    }
                    .disabled(isSaving)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, 28)
            }
        }
    }

    private func save() {
        let name = draft.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorMessage = "Your display name can't be empty."
            return
        }
        draft.displayName = name
        isSaving = true
        Task {
            do {
                try await appState.updateProfile(draft)
                Haptics.success()
                showToastAndClose()
            } catch {
                errorMessage = AppError.from(error).localizedDescription
                isSaving = false
            }
        }
    }

    private func showToastAndClose() {
        isSaving = false
        appState.showToast(.success("Profile updated."))
        dismiss()
    }
}

#Preview {
    NavigationStack {
        ProfileView()
            .environment(AppState.shared)
    }
}
