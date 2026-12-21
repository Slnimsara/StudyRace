import SwiftUI

struct FeedbackSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var category: FeedbackCategory = .idea
    @State private var rating: Int = 0
    @State private var message = ""
    @State private var isSending = false
    @State private var sent = false
    @State private var errorText: String?

    private var trimmed: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSend: Bool { trimmed.count >= 3 && trimmed.count <= 1000 && !isSending }

    var body: some View {
        NavigationStack {
            ZStack {
                CalmBackground()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        if sent {
                            successView
                        } else {
                            formView
                        }
                    }
                    .padding(.horizontal, DS.Metrics.screenHorizontal)
                    .padding(.top, 12)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("Send feedback")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private var formView: some View {
        VStack(alignment: .leading, spacing: 16) {
            GlassCard(cornerRadius: DS.Radius.card, padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("What's this about?")
                        .font(DS.font(.headline, weight: .semibold))
                    HStack(spacing: 8) {
                        ForEach(FeedbackCategory.allCases) { item in
                            Button {
                                Haptics.selection()
                                category = item
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: item.icon)
                                        .font(.system(size: 12, weight: .semibold))
                                    Text(item.title)
                                        .font(DS.font(.caption, weight: .semibold))
                                }
                                .foregroundStyle(category == item ? Color(red: 0.17, green: 0.15, blue: 0.28) : .secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity)
                                .background {
                                    if category == item {
                                        Capsule().fill(DS.Gradients.accent)
                                    }
                                }
                                .contentShape(Capsule())
                            }
                            .buttonStyle(PressableButtonStyle())
                        }
                    }
                }
            }

            GlassCard(cornerRadius: DS.Radius.card, padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Rating (optional)")
                        .font(DS.font(.headline, weight: .semibold))
                    HStack(spacing: 8) {
                        ForEach(1...5, id: \.self) { star in
                            Button {
                                Haptics.selection()
                                rating = (rating == star) ? 0 : star
                            } label: {
                                Image(systemName: star <= rating ? "star.fill" : "star")
                                    .font(.system(size: 24, weight: .semibold))
                                    .foregroundStyle(star <= rating ? DS.Colors.gold : .secondary.opacity(0.5))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            GlassCard(cornerRadius: DS.Radius.card, padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Your message")
                        .font(DS.font(.headline, weight: .semibold))
                    TextEditor(text: $message)
                        .font(DS.font(.subheadline))
                        .frame(minHeight: 140)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.05)))
                    HStack {
                        if let errorText {
                            Text(errorText)
                                .font(DS.font(.caption))
                                .foregroundStyle(DS.Colors.danger)
                        }
                        Spacer()
                        Text("\(trimmed.count)/1000")
                            .font(DS.font(.caption2))
                            .foregroundStyle(trimmed.count > 1000 ? DS.Colors.danger : .secondary)
                    }
                }
            }

            GlassActionButton(title: isSending ? "Sending..." : "Send feedback", icon: "paperplane.fill", style: .primary) {
                send()
            }
            .disabled(!canSend)
            .opacity(canSend ? 1 : 0.6)
        }
    }

    private var successView: some View {
        VStack(spacing: 16) {
            Spacer().frame(height: 30)
            ZStack {
                Circle().fill(DS.Colors.mint.opacity(0.2)).frame(width: 120, height: 120)
                Image(systemName: "heart.fill")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(DS.Colors.mint)
            }
            Text("Thank you!")
                .font(.system(size: 30, weight: .bold, design: .rounded))
            Text("Your feedback helps make StudyRace better for everyone.")
                .font(DS.font(.subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
            GlassActionButton(title: "Done", icon: "checkmark", style: .primary) {
                dismiss()
            }
            .padding(.top, 10)
        }
        .frame(maxWidth: .infinity)
    }

    private func send() {
        errorText = nil
        isSending = true
        Task {
            do {
                try await appState.submitFeedback(category: category, message: trimmed, rating: rating == 0 ? nil : rating)
                withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                    sent = true
                }
                Haptics.success()
            } catch {
                errorText = AppError.from(error).localizedDescription
                Haptics.error()
            }
            isSending = false
        }
    }
}
