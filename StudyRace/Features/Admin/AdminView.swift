import SwiftUI

struct AdminView: View {
    @Environment(AppState.self) private var appState

    @State private var latestVersion = ""
    @State private var minimumVersion = ""
    @State private var releaseNotes = ""
    @State private var downloadURL = ""
    @State private var forceUpdate = false
    @State private var isPublishing = false

    @State private var announcementTitle = ""
    @State private var announcementBody = ""
    @State private var announcementKind = "news"
    @State private var announcementLink = ""
    @State private var isPosting = false

    @State private var isLoadingReports = false
    @State private var deleteTarget: MessageReport?

    private let kinds = ["news", "update", "event"]

    var body: some View {
        ZStack {
            CalmBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: DS.Metrics.sectionSpacing) {
                    header
                    versionSection
                    announcementSection
                    reportsSection
                    feedbackSection
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, DS.Metrics.screenHorizontal)
                .padding(.top, DS.Metrics.topPadding)
                .padding(.bottom, DS.Metrics.contentBottomInset)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle("Admin")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            seedForms()
            await appState.loadReports()
            await appState.loadFeedbackInbox()
        }
        .alert("Remove this message?", isPresented: Binding(
            get: { deleteTarget != nil },
            set: { if !$0 { deleteTarget = nil } }
        )) {
            Button("Remove", role: .destructive) {
                if let target = deleteTarget {
                    Task {
                        await appState.adminDeleteMessage(id: target.messageId)
                        deleteTarget = nil
                    }
                }
            }
            Button("Cancel", role: .cancel) { deleteTarget = nil }
        } message: {
            Text("It will disappear for everyone in the chat room.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 11) {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 25, weight: .semibold, design: .rounded))
                    .foregroundStyle(DS.Colors.lavender)
                Text("StudyRace admin")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
            }
            Text("Publish versions, post announcements and keep the study rooms kind.")
                .font(DS.font(.subheadline))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Versions
    private var versionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "App version", subtitle: "Everyone is checked against the latest row")

            GlassCard {
                VStack(spacing: 13) {
                    GlassTextField(
                        title: "Latest version (for example 1.1.0)",
                        icon: "arrow.up.circle.fill",
                        text: $latestVersion
                    )
                    GlassTextField(
                        title: "Minimum supported version",
                        icon: "lock.shield.fill",
                        text: $minimumVersion
                    )
                    GlassTextField(
                        title: "Download URL",
                        icon: "link",
                        keyboard: .URL,
                        text: $downloadURL
                    )

                    VStack(alignment: .leading, spacing: 7) {
                        Text("Release notes")
                            .font(DS.font(.caption, weight: .semibold))
                            .foregroundStyle(.secondary)
                        TextEditor(text: $releaseNotes)
                            .font(DS.font(.subheadline))
                            .frame(minHeight: 92)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(Color.primary.opacity(0.05))
                            )
                    }

                    Toggle(isOn: $forceUpdate) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Force update")
                                .font(DS.font(.subheadline, weight: .semibold))
                            Text("Older versions cannot continue until updated.")
                                .font(DS.font(.caption2))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(DS.Colors.danger)

                    GlassActionButton(
                        title: isPublishing ? "Publishing…" : "Publish version",
                        icon: "paperplane.fill",
                        style: .primary
                    ) {
                        publish()
                    }
                    .disabled(isPublishing)
                }
            }
        }
    }

    // MARK: - Announcements
    private var announcementSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Announcements", subtitle: "Posted to the inbox and pushed to signed-in studiers")

            GlassCard {
                VStack(spacing: 13) {
                    GlassTextField(title: "Title", icon: "textformat", text: $announcementTitle)

                    VStack(alignment: .leading, spacing: 7) {
                        Text("Message")
                            .font(DS.font(.caption, weight: .semibold))
                            .foregroundStyle(.secondary)
                        TextEditor(text: $announcementBody)
                            .font(DS.font(.subheadline))
                            .frame(minHeight: 100)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(Color.primary.opacity(0.05))
                            )
                    }

                    HStack(spacing: 6) {
                        ForEach(kinds, id: \.self) { kind in
                            Button {
                                Haptics.selection()
                                announcementKind = kind
                            } label: {
                                Text(kind.capitalized)
                                    .font(DS.font(.caption, weight: .semibold))
                                    .foregroundStyle(announcementKind == kind ? Color(red: 0.17, green: 0.15, blue: 0.28) : Color.secondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background {
                                        if announcementKind == kind {
                                            Capsule().fill(DS.Gradients.accent)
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
                        title: "Optional link",
                        icon: "link",
                        keyboard: .URL,
                        text: $announcementLink
                    )

                    GlassActionButton(
                        title: isPosting ? "Sending…" : "Post announcement",
                        icon: "megaphone.fill",
                        style: .primary
                    ) {
                        postAnnouncement()
                    }
                    .disabled(isPosting)
                }
            }
        }
    }

    // MARK: - Reports
    private var reportsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Reported messages",
                subtitle: appState.reportRows.isEmpty ? "Nothing waiting for review" : "\(appState.reportRows.count) awaiting review",
                actionTitle: isLoadingReports ? nil : "Refresh",
                action: {
                    Task {
                        isLoadingReports = true
                        await appState.loadReports()
                        isLoadingReports = false
                    }
                }
            )

            if isLoadingReports && appState.reportRows.isEmpty {
                ShimmerBlock(height: 96, cornerRadius: 24)
            } else if appState.reportRows.isEmpty {
                GlassCard(cornerRadius: 24) {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(DS.Colors.success)
                        Text("All clear. Reported messages will appear here for review.")
                            .font(DS.font(.footnote))
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                VStack(spacing: 10) {
                    ForEach(appState.reportRows) { report in
                        GlassCard(cornerRadius: 24, padding: 16) {
                            VStack(alignment: .leading, spacing: 9) {
                                HStack {
                                    Label(report.reason.capitalized, systemImage: "flag.fill")
                                        .font(DS.font(.caption, weight: .semibold))
                                        .foregroundStyle(DS.Colors.danger)
                                    Spacer()
                                    Text(TimeText.relative(report.createdAt))
                                        .font(DS.font(.caption2))
                                        .foregroundStyle(.secondary)
                                }
                                Text(report.messageBody ?? "Message unavailable")
                                    .font(DS.font(.subheadline))
                                    .italic(report.messageBody == nil)
                                    .fixedSize(horizontal: false, vertical: true)
                                HStack {
                                    Text(report.messageAuthor.map { "@\($0)" } ?? "Unknown author")
                                        .font(DS.font(.caption2))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Button("Remove") {
                                        deleteTarget = report
                                    }
                                    .font(DS.font(.caption, weight: .semibold))
                                    .foregroundStyle(DS.Colors.danger)
                                    .buttonStyle(PressableButtonStyle())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .liquidGlass(in: Capsule(), interactive: true)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Feedback
    private var feedbackSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Feedback inbox",
                subtitle: appState.feedbackItems.isEmpty ? "No feedback yet" : "\(appState.feedbackItems.count) latest items",
                actionTitle: appState.isLoadingFeedback ? nil : "Refresh",
                action: {
                    Task { await appState.loadFeedbackInbox() }
                }
            )

            if appState.isLoadingFeedback && appState.feedbackItems.isEmpty {
                ShimmerBlock(height: 96, cornerRadius: 24)
            } else if appState.feedbackItems.isEmpty {
                GlassCard(cornerRadius: 24) {
                    HStack(spacing: 12) {
                        Image(systemName: "tray.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(DS.Colors.lavender)
                        Text("No feedback yet. New feedback will appear here.")
                            .font(DS.font(.footnote))
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                VStack(spacing: 10) {
                    ForEach(appState.feedbackItems) { item in
                        GlassCard(cornerRadius: 24, padding: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    Label(item.category.title, systemImage: item.category.icon)
                                        .font(DS.font(.caption, weight: .semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(DS.Colors.lavender.opacity(0.14)))
                                    if let rating = item.rating {
                                        HStack(spacing: 2) {
                                            ForEach(1...5, id: \.self) { star in
                                                Image(systemName: star <= rating ? "star.fill" : "star")
                                                    .font(.system(size: 9, weight: .bold))
                                                    .foregroundStyle(star <= rating ? DS.Colors.gold : .secondary.opacity(0.4))
                                            }
                                        }
                                    }
                                    Spacer()
                                    Text(TimeText.relative(item.createdAt))
                                        .font(DS.font(.caption2))
                                        .foregroundStyle(.secondary)
                                }
                                Text(item.message)
                                    .font(DS.font(.subheadline))
                                    .fixedSize(horizontal: false, vertical: true)
                                HStack {
                                    Text(item.platform.uppercased())
                                        .font(DS.font(.caption2, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    if let v = item.appVersion, !v.isEmpty {
                                        Text("v\(v)")
                                            .font(DS.font(.caption2))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(item.userId.uuidString.prefix(8))
                                        .font(DS.font(.caption2))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Actions
    private func seedForms() {
        guard latestVersion.isEmpty else { return }
        latestVersion = appState.latestVersion?.latestVersion ?? Config.appVersion
        minimumVersion = appState.latestVersion?.minVersion ?? Config.appVersion
        downloadURL = appState.latestVersion?.downloadURL ?? ""
        releaseNotes = appState.latestVersion?.releaseNotes ?? ""
    }

    private func publish() {
        isPublishing = true
        Task {
            do {
                try await appState.publishVersion(
                    latest: latestVersion.trimmingCharacters(in: .whitespacesAndNewlines),
                    minimum: minimumVersion.trimmingCharacters(in: .whitespacesAndNewlines),
                    notes: releaseNotes.trimmingCharacters(in: .whitespacesAndNewlines),
                    downloadURL: downloadURL.trimmingCharacters(in: .whitespacesAndNewlines),
                    forceUpdate: forceUpdate
                )
            } catch {
                appState.showToast(.error(AppError.from(error).localizedDescription))
            }
            isPublishing = false
        }
    }

    private func postAnnouncement() {
        isPosting = true
        Task {
            do {
                let link = announcementLink.trimmingCharacters(in: .whitespacesAndNewlines)
                try await appState.postAnnouncement(
                    title: announcementTitle,
                    body: announcementBody,
                    kind: announcementKind,
                    link: link.isEmpty ? nil : link
                )
                announcementTitle = ""
                announcementBody = ""
                announcementLink = ""
            } catch {
                appState.showToast(.error(AppError.from(error).localizedDescription))
            }
            isPosting = false
        }
    }
}

#Preview {
    NavigationStack {
        AdminView()
            .environment(AppState.shared)
    }
}
