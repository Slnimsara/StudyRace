import SwiftUI

// MARK: - Medal View
struct MedalView: View {
    let tier: MedalTier
    var size: CGFloat = 120
    var animated: Bool = true
    var showLabel: Bool = false
    var locked: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shineOffset: CGFloat = -1.2
    @State private var pulse = false
    @State private var sparkle = false
    @State private var aura = false

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                if tier == .legend && !locked {
                    legendAura
                }

                if tier == .legend && !locked {
                    wings
                }

                if tier == .master && !locked {
                    laurel
                }

                medalCore

                if tier == .diamond && !locked {
                    diamondFacets
                }

                if (tier == .platinum || tier == .diamond || tier == .legend) && !locked {
                    sparklesOverlay
                }
            }
            .frame(width: size * 1.35, height: size * 1.45)
            .scaleEffect(pulse && tier == .legend && !locked ? 1.02 : 1.0)

            if showLabel {
                VStack(spacing: 2) {
                    Text(tier.name)
                        .font(DS.font(.subheadline, weight: .semibold))
                    Text("\(tier.hoursRequired)h")
                        .font(DS.font(.caption2))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .onAppear { startAnimations() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tier.name) medal, \(tier.hoursRequired) hours\(locked ? ", locked" : "")")
    }

    private var medalCore: some View {
        ZStack {
            // Ribbon
            ribbon
                .offset(y: -size * 0.52)

            // Drop shadow base
            Circle()
                .fill(Color.black.opacity(locked ? 0.08 : 0.18))
                .frame(width: size, height: size)
                .blur(radius: 8)
                .offset(y: size * 0.06)

            // Outer rim
            Circle()
                .fill(
                    AngularGradient(
                        colors: locked ? lockedMetal : metalColors,
                        center: .center
                    )
                )
                .frame(width: size, height: size)

            // Inner bevel ring
            Circle()
                .stroke(
                    LinearGradient(colors: [.white.opacity(locked ? 0.25 : 0.85), .clear, .black.opacity(0.15)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: size * 0.05
                )
                .frame(width: size * 0.92, height: size * 0.92)

            // Inner face
            Circle()
                .fill(
                    LinearGradient(
                        colors: locked
                            ? [Color.gray.opacity(0.25), Color.gray.opacity(0.12)]
                            : [tier.primaryColor, tier.secondaryColor],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
                .frame(width: size * 0.78, height: size * 0.78)
                .overlay {
                    Circle()
                        .fill(
                            RadialGradient(colors: [.white.opacity(locked ? 0.12 : 0.45), .clear],
                                           center: .topLeading, startRadius: 2, endRadius: size * 0.5)
                        )
                        .padding(size * 0.06)
                }

            // Inner decorative ring
            Circle()
                .stroke(.white.opacity(locked ? 0.15 : 0.45), lineWidth: 1.5)
                .frame(width: size * 0.66, height: size * 0.66)

            // Center icon / number
            VStack(spacing: size * 0.02) {
                Image(systemName: locked ? "lock.fill" : tier.icon)
                    .font(.system(size: size * 0.22, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(locked ? 0.5 : 0.95))
                    .shadow(color: .black.opacity(0.15), radius: 2, x: 0, y: 1)
                if !locked {
                    Text("\(tier.hoursRequired)h")
                        .font(.system(size: size * 0.13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.95))
                }
            }

            // Rim highlight
            Circle()
                .trim(from: 0.05, to: 0.35)
                .stroke(.white.opacity(locked ? 0.15 : 0.7), style: StrokeStyle(lineWidth: size * 0.025, lineCap: .round))
                .frame(width: size * 0.93, height: size * 0.93)
                .rotationEffect(.degrees(-20))

            // Moving shine sweep
            if animated && !locked && !reduceMotion {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.0), .white.opacity(0.55), .white.opacity(0.0), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: size * 0.78, height: size * 0.78)
                    .mask(Circle().frame(width: size * 0.78, height: size * 0.78))
                    .rotationEffect(.degrees(25))
                    .offset(x: shineOffset * size)
            }
        }
        .frame(width: size, height: size)
    }

    private var ribbon: some View {
        ZStack {
            // Left ribbon tail
            RibbonTailShape()
                .fill(
                    LinearGradient(colors: [tier.secondaryColor.opacity(locked ? 0.3 : 0.9), tier.primaryColor.opacity(locked ? 0.2 : 0.7)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .frame(width: size * 0.28, height: size * 0.32)
                .offset(x: -size * 0.12, y: size * 0.06)
                .rotationEffect(.degrees(-12))

            RibbonTailShape()
                .fill(
                    LinearGradient(colors: [tier.primaryColor.opacity(locked ? 0.3 : 0.9), tier.secondaryColor.opacity(locked ? 0.2 : 0.7)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .frame(width: size * 0.28, height: size * 0.32)
                .scaleEffect(x: -1, y: 1)
                .offset(x: size * 0.12, y: size * 0.06)
                .rotationEffect(.degrees(12))

            // Ribbon ring
            Circle()
                .fill(
                    LinearGradient(colors: [tier.primaryColor.opacity(locked ? 0.3 : 0.95), tier.secondaryColor.opacity(locked ? 0.2 : 0.8)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(width: size * 0.3, height: size * 0.3)
                .overlay(Circle().stroke(.white.opacity(0.4), lineWidth: 1))
        }
    }

    private var diamondFacets: some View {
        ZStack {
            ForEach(0..<6, id: \.self) { i in
                DiamondFacet()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.35), DS.Colors.babyBlue.opacity(0.15), .clear],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .frame(width: size * 0.18, height: size * 0.34)
                    .offset(y: -size * 0.18)
                    .rotationEffect(.degrees(Double(i) * 60))
            }
        }
        .frame(width: size * 0.78, height: size * 0.78)
        .mask(Circle().frame(width: size * 0.76, height: size * 0.76))
        .allowsHitTesting(false)
    }

    private var laurel: some View {
        ZStack {
            LaurelBranch()
                .stroke(
                    LinearGradient(colors: [Color(red: 0.62, green: 0.82, blue: 0.58), Color(red: 0.38, green: 0.68, blue: 0.52)],
                                   startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round)
                )
                .frame(width: size * 0.35, height: size * 0.9)
                .offset(x: -size * 0.52)

            LaurelBranch()
                .stroke(
                    LinearGradient(colors: [Color(red: 0.62, green: 0.82, blue: 0.58), Color(red: 0.38, green: 0.68, blue: 0.52)],
                                   startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round)
                )
                .frame(width: size * 0.35, height: size * 0.9)
                .scaleEffect(x: -1, y: 1)
                .offset(x: size * 0.52)
        }
        .opacity(0.95)
    }

    private var wings: some View {
        HStack(spacing: size * 0.72) {
            WingShape()
                .fill(
                    LinearGradient(colors: [DS.Colors.softPink.opacity(0.9), DS.Colors.lavender.opacity(0.4)],
                                   startPoint: .leading, endPoint: .trailing)
                )
                .frame(width: size * 0.55, height: size * 0.38)
                .scaleEffect(x: -1, y: 1)
                .offset(y: -size * 0.05)

            WingShape()
                .fill(
                    LinearGradient(colors: [DS.Colors.lavender.opacity(0.4), DS.Colors.softPink.opacity(0.9)],
                                   startPoint: .leading, endPoint: .trailing)
                )
                .frame(width: size * 0.55, height: size * 0.38)
                .offset(y: -size * 0.05)
        }
    }

    private var legendAura: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(colors: [DS.Colors.softPink.opacity(0.55), DS.Colors.lavender.opacity(0.2), .clear],
                                   center: .center, startRadius: size * 0.3, endRadius: size * 0.9)
                )
                .frame(width: size * 1.8, height: size * 1.8)
                .scaleEffect(aura ? 1.08 : 0.92)
                .opacity(aura ? 1 : 0.7)

            // Floating particles
            ForEach(0..<8, id: \.self) { i in
                Circle()
                    .fill([DS.Colors.gold, DS.Colors.softPink, DS.Colors.babyBlue, .white][i % 4].opacity(0.9))
                    .frame(width: size * 0.04, height: size * 0.04)
                    .offset(y: -size * (0.72 + CGFloat(i % 3) * 0.1))
                    .rotationEffect(.degrees(Double(i) * 45 + (aura ? 20 : -20)))
                    .opacity(aura ? 0.9 : 0.2)
            }
        }
    }

    private var sparklesOverlay: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                Image(systemName: "sparkle")
                    .font(.system(size: size * 0.1, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
                    .offset(x: sparkleOffsets[i].x * size, y: sparkleOffsets[i].y * size)
                    .opacity(sparkle ? 1 : 0.2)
                    .scaleEffect(sparkle ? 1 : 0.5)
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }

    private var sparkleOffsets: [CGPoint] {
        [CGPoint(x: -0.35, y: -0.38), CGPoint(x: 0.38, y: -0.28), CGPoint(x: 0.42, y: 0.2), CGPoint(x: -0.42, y: 0.18), CGPoint(x: 0.0, y: -0.48)]
    }

    private var metalColors: [Color] {
        [tier.primaryColor, .white.opacity(0.8), tier.secondaryColor, tier.primaryColor, .white.opacity(0.6), tier.secondaryColor, tier.primaryColor]
    }

    private var lockedMetal: [Color] {
        [Color.gray.opacity(0.35), Color.white.opacity(0.25), Color.gray.opacity(0.2), Color.gray.opacity(0.35)]
    }

    private func startAnimations() {
        guard animated, !locked, !reduceMotion else { return }
        // Shine sweep every few seconds
        shineOffset = -1.2
        withAnimation(.easeInOut(duration: 1.8).delay(0.5).repeatForever(autoreverses: false)) {
            shineOffset = 1.2
        }
        if tier == .platinum || tier == .diamond || tier == .legend {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                sparkle = true
            }
        }
        if tier == .legend {
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                aura = true
                pulse = true
            }
        }
    }
}

// MARK: - Shapes
private struct RibbonTailShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.25))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

private struct DiamondFacet: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        p.closeSubpath()
        return p
    }
}

private struct LaurelBranch: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY),
                       control: CGPoint(x: rect.minX, y: rect.midY))
        // leaves
        for i in 0..<5 {
            let t = CGFloat(i) / 4.0
            let y = rect.maxY - t * rect.height * 0.85
            let x = rect.midX - (1 - t) * rect.width * 0.35
            p.move(to: CGPoint(x: x, y: y))
            p.addQuadCurve(to: CGPoint(x: x - rect.width * 0.25, y: y - rect.height * 0.05),
                           control: CGPoint(x: x - rect.width * 0.18, y: y - rect.height * 0.09))
        }
        return p
    }
}

private struct WingShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.15),
                       control: CGPoint(x: rect.midX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX * 0.85, y: rect.maxY * 0.7),
                       control: CGPoint(x: rect.maxX, y: rect.midY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.midY),
                       control: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Medal Detail View (tilt)
struct MedalDetailView: View {
    let tier: MedalTier
    let isUnlocked: Bool
    let totalHours: Double

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGSize = .zero

    var body: some View {
        ZStack {
            CalmBackground()
            VStack(spacing: DS.Spacing.lg) {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .padding(12)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .buttonStyle(PressScaleStyle())
                }
                .padding(.horizontal)

                Spacer()

                Text(isUnlocked ? "You earned this!" : "Keep going!")
                    .font(DS.font(.title2, weight: .semibold))
                    .foregroundStyle(.secondary)

                tiltMedal

                VStack(spacing: 8) {
                    Text(tier.name)
                        .font(DS.font(.largeTitle, weight: .bold))
                    Text(tier.subtitle)
                        .font(DS.font(.body))
                        .foregroundStyle(.secondary)
                    Text(isUnlocked ? "Unlocked at \(tier.hoursRequired) hours" : "\(tier.hoursRequired) hours to unlock")
                        .font(DS.font(.headline, weight: .semibold))
                        .foregroundStyle(DS.Colors.lavender)
                        .padding(.top, 4)
                }

                if !isUnlocked {
                    let remaining = max(Double(tier.hoursRequired) - totalHours, 0)
                    GlassCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("You're getting closer")
                                .font(DS.font(.headline, weight: .semibold))
                            ProgressView(value: min(totalHours / Double(tier.hoursRequired), 1))
                                .tint(DS.Colors.lavender)
                            Text(String(format: "%.1f hours to go. You can do it!", remaining))
                                .font(DS.font(.subheadline))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal)
                }

                Spacer()
                Text("Drag the medal to tilt it")
                    .font(DS.font(.footnote))
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
    }

    private var tiltMedal: some View {
        let xTilt = Double(drag.height / 12)
        let yTilt = Double(-drag.width / 12)
        return ZStack {
            // reflection following tilt
            Circle()
                .fill(
                    RadialGradient(colors: [.white.opacity(0.35), .clear],
                                   center: UnitPoint(x: 0.5 - drag.width / 300, y: 0.5 - drag.height / 300),
                                   startRadius: 5, endRadius: 140)
                )
                .frame(width: 240, height: 240)
                .blur(radius: 2)

            MedalView(tier: tier, size: 180, animated: true, showLabel: false, locked: !isUnlocked)
                .rotation3DEffect(.degrees(xTilt), axis: (x: 1, y: 0, z: 0))
                .rotation3DEffect(.degrees(yTilt), axis: (x: 0, y: 1, z: 0))
                .shadow(color: DS.Colors.lavender.opacity(0.35), radius: 24, x: -yTilt, y: xTilt)
        }
        .gesture(
            DragGesture()
                .onChanged { value in
                    guard !reduceMotion else { return }
                    drag = value.translation
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                        drag = .zero
                    }
                }
        )
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: drag)
    }
}

// MARK: - Celebration Overlay
struct MedalCelebrationView: View {
    let tier: MedalTier
    var onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var show = false
    @State private var confetti: [ConfettiPiece] = []

    var body: some View {
        ZStack {
            Color.black.opacity(0.25)
                .ignoresSafeArea()
                .onTapGesture { onDismiss() }

            // Confetti
            ForEach(confetti) { piece in
                ConfettiPieceView(piece: piece, animate: show)
            }

            VStack(spacing: 18) {
                Spacer()
                MascotView(mood: .celebrating, size: 120)
                    .scaleEffect(show ? 1 : 0.5)
                    .opacity(show ? 1 : 0)

                Text("New medal unlocked!")
                    .font(DS.font(.title2, weight: .bold))
                    .foregroundStyle(.white)

                MedalView(tier: tier, size: 160, animated: true)
                    .scaleEffect(show ? 1 : 0.3)
                    .opacity(show ? 1 : 0)

                Text(tier.name)
                    .font(DS.font(.largeTitle, weight: .bold))
                    .foregroundStyle(.white)
                Text(tier.subtitle)
                    .font(DS.font(.body))
                    .foregroundStyle(.white.opacity(0.85))

                Text("Tap anywhere to continue")
                    .font(DS.font(.footnote))
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(.top, 12)
                Spacer()
            }
            .padding()
        }
        .onAppear {
            confetti = (0..<28).map { _ in ConfettiPiece.random() }
            if reduceMotion {
                show = true
            } else {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                    show = true
                }
            }
            Haptics.success()
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                onDismiss()
            }
        }
    }
}

private struct ConfettiPiece: Identifiable {
    let id = UUID()
    let x: CGFloat
    let delay: Double
    let size: CGFloat
    let color: Color
    let rotation: Double
    let drift: CGFloat

    static func random() -> ConfettiPiece {
        let colors: [Color] = [DS.Colors.lavender, DS.Colors.babyBlue, DS.Colors.mint, DS.Colors.peach, DS.Colors.softPink, DS.Colors.gold, .white]
        return ConfettiPiece(
            x: CGFloat.random(in: 0.05...0.95),
            delay: Double.random(in: 0...0.6),
            size: CGFloat.random(in: 6...12),
            color: colors.randomElement() ?? .white,
            rotation: Double.random(in: 0...360),
            drift: CGFloat.random(in: -40...40)
        )
    }
}

private struct ConfettiPieceView: View {
    let piece: ConfettiPiece
    let animate: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(piece.color)
                .frame(width: piece.size, height: piece.size * 1.6)
                .rotationEffect(.degrees(animate ? piece.rotation + 180 : piece.rotation))
                .position(
                    x: geo.size.width * piece.x + (animate ? piece.drift : 0),
                    y: animate ? geo.size.height + 40 : -40
                )
                .opacity(animate ? 0.9 : 0)
                .animation(
                    reduceMotion ? .none : .easeIn(duration: 2.6).delay(piece.delay),
                    value: animate
                )
        }
        .allowsHitTesting(false)
    }
}

#Preview("Medals") {
    ZStack {
        CalmBackground()
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140))], spacing: 20) {
                ForEach(MedalTier.allCases) { tier in
                    MedalView(tier: tier, size: 110, showLabel: true)
                }
            }
            .padding()
        }
    }
}
