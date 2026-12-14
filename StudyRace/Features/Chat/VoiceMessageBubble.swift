import SwiftUI
import AVFoundation

struct VoiceMessageBubble: View {
    @Environment(AppState.self) private var appState
    let message: ChatMessage
    let maxWidth: CGFloat
    @Bindable var playback: VoicePlaybackController

    @State private var localURL: URL?
    @State private var isLoading = false
    @State private var loadError = false
    @State private var durationText: String = "0:00"
    @State private var bars: [CGFloat] = []

    private var isActive: Bool { playback.playingMessageID == message.id }
    private var isPlaying: Bool { isActive && playback.isPlaying }
    private var progress: Double { isActive ? playback.progress : 0 }

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: 22,
            bottomLeadingRadius: message.isMine ? 22 : 6,
            bottomTrailingRadius: message.isMine ? 6 : 22,
            topTrailingRadius: 22,
            style: .continuous
        )

        HStack(spacing: 10) {
            Button {
                Task { await togglePlayback() }
            } label: {
                ZStack {
                    Circle()
                        .fill(message.isMine ? Color.white.opacity(0.28) : DS.Colors.lavender.opacity(0.18))
                    if isLoading {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(message.isMine ? Color(red: 0.16, green: 0.14, blue: 0.28) : DS.Colors.lavender)
                            .offset(x: isPlaying ? 0 : 1)
                    }
                }
                .frame(width: 38, height: 38)
            }
            .buttonStyle(.plain)
            .disabled(message.audioURL == nil || message.isDeleted)
            .accessibilityLabel(isPlaying ? "Pause voice message" : "Play voice message")

            VStack(alignment: .leading, spacing: 6) {
                waveform
                    .frame(height: 28)

                HStack(spacing: 6) {
                    Text(durationText)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(message.isMine ? Color(red: 0.24, green: 0.22, blue: 0.38).opacity(0.8) : .secondary)
                    if loadError {
                        Text("Tap to retry")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        cycleRate()
                    } label: {
                        Text(rateLabel)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.white.opacity(message.isMine ? 0.24 : 0.12)))
                            .foregroundStyle(message.isMine ? Color(red: 0.16, green: 0.14, blue: 0.28) : .secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Playback speed \(rateLabel)")
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(width: min(maxWidth, 280), alignment: .leading)
        .background {
            shape.fill(message.isMine ? AnyShapeStyle(DS.Gradients.accent) : AnyShapeStyle(.ultraThinMaterial))
                .overlay {
                    shape.stroke(
                        LinearGradient(colors: [.white.opacity(message.isMine ? 0.5 : 0.35), .white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1
                    )
                }
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
        }
        .opacity(message.isPending && !message.isFailed ? 0.72 : 1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Voice message, \(durationText)")
        .task(id: message.id) {
            durationText = formatVoiceDuration(ms: message.audioDurationMs)
            bars = Self.makeBars(seed: message.id)
        }
    }

    private var waveform: some View {
        GeometryReader { geo in
            let count = max(bars.count, 1)
            let spacing: CGFloat = 2
            let barWidth = max(2, (geo.size.width - CGFloat(count - 1) * spacing) / CGFloat(count))
            HStack(alignment: .center, spacing: spacing) {
                ForEach(Array(bars.enumerated()), id: \.offset) { index, level in
                    let threshold = Double(index) / Double(max(count - 1, 1))
                    Capsule()
                        .fill(barColor(active: progress > threshold))
                        .frame(width: barWidth, height: max(4, geo.size.height * level))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    private func barColor(active: Bool) -> Color {
        if message.isMine {
            return Color(red: 0.16, green: 0.14, blue: 0.28).opacity(active ? 0.9 : 0.28)
        }
        return DS.Colors.lavender.opacity(active ? 0.95 : 0.25)
    }

    private var rateLabel: String {
        if playback.rate == 1.0 { return "1x" }
        if playback.rate == 1.5 { return "1.5x" }
        return "2x"
    }

    private func cycleRate() {
        let next: Float
        switch playback.rate {
        case 1.0: next = 1.5
        case 1.5: next = 2.0
        default: next = 1.0
        }
        playback.setRate(next, url: localURL)
        Haptics.selection()
    }

    private func togglePlayback() async {
        guard let audioURL = message.audioURL, !message.isDeleted else { return }
        if let localURL {
            playback.toggle(messageID: message.id, url: localURL)
            return
        }
        isLoading = true
        loadError = false
        do {
            let url = try await VoiceFileCache.ensureLocalFile(for: audioURL)
            localURL = url
            isLoading = false
            playback.toggle(messageID: message.id, url: url)
        } catch {
            isLoading = false
            loadError = true
            appState.showToast(.error("Couldn't load that voice message."))
        }
    }

    private static func makeBars(seed: UUID) -> [CGFloat] {
        var rng = UInt64(bitPattern: Int64(seed.uuidString.hashValue))
        func next() -> CGFloat {
            rng = rng &* 2862933555777941757 &+ 3037000493
            let v = Double((rng >> 33) % 1000) / 1000.0
            return CGFloat(0.22 + v * 0.78)
        }
        return (0..<40).map { _ in next() }
    }

    private func formatVoiceDuration(ms: Int?) -> String {
        let seconds = max(Int(round(Double(ms ?? 0) / 1000.0)), 0)
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
