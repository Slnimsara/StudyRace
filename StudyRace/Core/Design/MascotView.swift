import SwiftUI

enum MascotMood {
    case idle
    case sleepy
    case studying
    case celebrating
}

struct MascotView: View {
    var mood: MascotMood = .idle
    var size: CGFloat = 140

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var blink = false
    @State private var float = false
    @State private var bounce = false
    @State private var sparkle = false

    var body: some View {
        ZStack {
            // Glow
            Circle()
                .fill(
                    RadialGradient(colors: [glowColor.opacity(0.55), .clear],
                                   center: .center, startRadius: size * 0.1, endRadius: size * 0.65)
                )
                .frame(width: size * 1.3, height: size * 1.3)
                .scaleEffect(bounce ? 1.06 : 0.96)

            // Little stars around when celebrating
            if mood == .celebrating {
                ForEach(0..<6, id: \.self) { i in
                    Image(systemName: "sparkle")
                        .font(.system(size: size * 0.12, weight: .bold))
                        .foregroundStyle(DS.Colors.gold)
                        .offset(y: -size * 0.62)
                        .rotationEffect(.degrees(Double(i) * 60))
                        .opacity(sparkle ? 1 : 0.2)
                        .scaleEffect(sparkle ? 1.1 : 0.6)
                }
            }

            // Cloud body
            cloudBody
                .frame(width: size, height: size * 0.78)
                .offset(y: float ? -4 : 4)

            // Face
            face
                .offset(y: float ? -4 : 4)

            // Tiny blush cheeks
            HStack(spacing: size * 0.42) {
                Circle()
                    .fill(DS.Colors.softPink.opacity(mood == .sleepy ? 0.35 : 0.6))
                    .frame(width: size * 0.12, height: size * 0.08)
                Circle()
                    .fill(DS.Colors.softPink.opacity(mood == .sleepy ? 0.35 : 0.6))
                    .frame(width: size * 0.12, height: size * 0.08)
            }
            .offset(y: size * 0.08 + (float ? -4 : 4))
        }
        .frame(width: size * 1.4, height: size * 1.2)
        .onAppear { startAnimations() }
        .onChange(of: mood) { _, _ in startAnimations() }
        .task(id: mood) { await blinkLoop() }
        .accessibilityLabel(accessibilityText)
    }

    private var cloudBody: some View {
        ZStack {
            // Main puff
            RoundedRectangle(cornerRadius: size * 0.35, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.98), DS.Colors.lavender.opacity(0.35), DS.Colors.babyBlue.opacity(0.35)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
                .frame(width: size * 0.88, height: size * 0.56)
                .offset(y: size * 0.08)

            // Top bumps
            Circle()
                .fill(LinearGradient(colors: [.white, DS.Colors.lavender.opacity(0.25)], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.38, height: size * 0.38)
                .offset(x: -size * 0.2, y: -size * 0.1)
            Circle()
                .fill(LinearGradient(colors: [.white, DS.Colors.babyBlue.opacity(0.25)], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.44, height: size * 0.44)
                .offset(x: size * 0.05, y: -size * 0.16)
            Circle()
                .fill(LinearGradient(colors: [.white, DS.Colors.mint.opacity(0.2)], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.34, height: size * 0.34)
                .offset(x: size * 0.28, y: -size * 0.06)

            // Outline shine
            RoundedRectangle(cornerRadius: size * 0.35, style: .continuous)
                .stroke(.white.opacity(0.8), lineWidth: 1.5)
                .frame(width: size * 0.88, height: size * 0.56)
                .offset(y: size * 0.08)
        }
        .shadow(color: DS.Colors.lavender.opacity(0.25), radius: 12, x: 0, y: 8)
    }

    private var face: some View {
        VStack(spacing: size * 0.04) {
            // Eyes
            HStack(spacing: size * 0.26) {
                eye
                eye
            }
            // Mouth
            mouth
        }
        .offset(y: size * 0.02)
    }

    @ViewBuilder
    private var eye: some View {
        if mood == .sleepy || (blink && mood != .celebrating) {
            Capsule()
                .fill(Color(red: 0.25, green: 0.24, blue: 0.35))
                .frame(width: size * 0.1, height: size * 0.025)
        } else if mood == .celebrating {
            // Happy closed eyes ^_^
            HappyEye()
                .stroke(Color(red: 0.25, green: 0.24, blue: 0.35), style: StrokeStyle(lineWidth: size * 0.022, lineCap: .round))
                .frame(width: size * 0.11, height: size * 0.06)
        } else {
            ZStack {
                Circle()
                    .fill(Color(red: 0.25, green: 0.24, blue: 0.35))
                    .frame(width: size * 0.095, height: size * 0.095)
                Circle()
                    .fill(.white)
                    .frame(width: size * 0.032, height: size * 0.032)
                    .offset(x: -size * 0.018, y: -size * 0.018)
            }
        }
    }

    @ViewBuilder
    private var mouth: some View {
        switch mood {
        case .celebrating:
            // Big smile
            SmileShape()
                .stroke(Color(red: 0.25, green: 0.24, blue: 0.35), style: StrokeStyle(lineWidth: size * 0.022, lineCap: .round))
                .frame(width: size * 0.18, height: size * 0.09)
        case .sleepy:
            // Small "o"
            Circle()
                .stroke(Color(red: 0.25, green: 0.24, blue: 0.35), lineWidth: size * 0.018)
                .frame(width: size * 0.06, height: size * 0.06)
        case .studying:
            SmileShape()
                .stroke(Color(red: 0.25, green: 0.24, blue: 0.35), style: StrokeStyle(lineWidth: size * 0.02, lineCap: .round))
                .frame(width: size * 0.14, height: size * 0.07)
        case .idle:
            SmileShape()
                .stroke(Color(red: 0.25, green: 0.24, blue: 0.35), style: StrokeStyle(lineWidth: size * 0.02, lineCap: .round))
                .frame(width: size * 0.12, height: size * 0.06)
        }
    }

    private var glowColor: Color {
        switch mood {
        case .celebrating: return DS.Colors.gold
        case .studying: return DS.Colors.mint
        case .sleepy: return DS.Colors.lavender
        case .idle: return DS.Colors.babyBlue
        }
    }

    private var accessibilityText: String {
        switch mood {
        case .idle: return "Mascot cloud smiling"
        case .sleepy: return "Mascot cloud sleeping"
        case .studying: return "Mascot cloud happy while studying"
        case .celebrating: return "Mascot cloud cheering"
        }
    }

    private func startAnimations() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
            float = true
        }
        withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
            bounce = true
        }
        if mood == .celebrating {
            withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                sparkle = true
            }
        } else {
            sparkle = false
        }
    }

    /// SwiftUI cancels this task when the mascot leaves the screen or the mood
    /// changes, so no blink timers outlive their view.
    private func blinkLoop() async {
        guard !reduceMotion, mood != .sleepy, mood != .celebrating else { return }
        while !Task.isCancelled {
            do {
                try await Task.sleep(for: .seconds(Double.random(in: 2.0...4.0)))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.12)) { blink = true }
                try await Task.sleep(for: .milliseconds(160))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.12)) { blink = false }
            } catch {
                return
            }
        }
    }
}

private struct SmileShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY),
                       control: CGPoint(x: rect.midX, y: rect.maxY))
        return p
    }
}

private struct HappyEye: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY),
                       control: CGPoint(x: rect.midX, y: rect.minY))
        return p
    }
}

#Preview {
    ZStack {
        CalmBackground()
        VStack(spacing: 20) {
            MascotView(mood: .idle)
            MascotView(mood: .studying, size: 100)
            MascotView(mood: .celebrating, size: 100)
            MascotView(mood: .sleepy, size: 100)
        }
    }
}
