import SwiftUI

// MARK: - Shapes
/// The one clipped face shape used by every medal.
struct MedalShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path(ellipseIn: rect.insetBy(dx: rect.width * 0.01, dy: rect.height * 0.01))
    }
}

struct RibbonBandShape: Shape {
    enum Side { case left, right }
    let side: Side

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        if side == .left {
            path.move(to: CGPoint(x: w * 0.14, y: 0))
            path.addLine(to: CGPoint(x: w * 0.47, y: 0))
            path.addLine(to: CGPoint(x: w * 0.55, y: h * 0.33))
            path.addLine(to: CGPoint(x: w * 0.37, y: h * 0.30))
        } else {
            path.move(to: CGPoint(x: w * 0.86, y: 0))
            path.addLine(to: CGPoint(x: w * 0.53, y: 0))
            path.addLine(to: CGPoint(x: w * 0.45, y: h * 0.33))
            path.addLine(to: CGPoint(x: w * 0.63, y: h * 0.30))
        }
        path.closeSubpath()
        return path
    }
}

private struct LaurelLeaf: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.midX, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.midY)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.midX, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.midY)
        )
        return path
    }
}

private struct WingShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.minY),
            control: CGPoint(x: rect.midX, y: rect.minY * 0.2)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY),
            control: CGPoint(x: rect.midX, y: rect.maxY * 1.2)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.midY),
            control: CGPoint(x: rect.midX, y: rect.midY)
        )
        return path
    }
}

// MARK: - Palette
extension MedalTier {
    var faceCenter: Color {
        switch self {
        case .bronze: return Color(red: 0.98, green: 0.79, blue: 0.62)
        case .silver: return Color(red: 0.96, green: 0.98, blue: 1.0)
        case .gold: return Color(red: 1.0, green: 0.94, blue: 0.66)
        case .platinum: return Color(red: 0.88, green: 0.98, blue: 1.0)
        case .diamond: return Color(red: 0.80, green: 0.95, blue: 1.0)
        case .master: return Color(red: 0.91, green: 0.84, blue: 1.0)
        case .legend: return Color(red: 1.0, green: 0.88, blue: 0.88)
        }
    }

    var faceEdge: Color {
        switch self {
        case .bronze: return Color(red: 0.66, green: 0.40, blue: 0.24)
        case .silver: return Color(red: 0.49, green: 0.58, blue: 0.70)
        case .gold: return Color(red: 0.82, green: 0.55, blue: 0.12)
        case .platinum: return Color(red: 0.38, green: 0.68, blue: 0.78)
        case .diamond: return Color(red: 0.30, green: 0.59, blue: 0.87)
        case .master: return Color(red: 0.42, green: 0.26, blue: 0.72)
        case .legend: return Color(red: 0.76, green: 0.34, blue: 0.42)
        }
    }

    var rimColors: [Color] {
        switch self {
        case .bronze:
            return [Color(red: 0.99, green: 0.82, blue: 0.64), Color(red: 0.70, green: 0.42, blue: 0.26), Color(red: 0.92, green: 0.64, blue: 0.44)]
        case .silver:
            return [Color.white, Color(red: 0.62, green: 0.70, blue: 0.80), Color(red: 0.88, green: 0.93, blue: 1.0)]
        case .gold:
            return [Color(red: 1.0, green: 0.96, blue: 0.74), Color(red: 0.84, green: 0.55, blue: 0.10), Color(red: 1.0, green: 0.82, blue: 0.36)]
        case .platinum:
            return [Color.white, Color(red: 0.51, green: 0.82, blue: 0.89), Color(red: 0.79, green: 0.97, blue: 1.0)]
        case .diamond:
            return [Color(red: 0.92, green: 1.0, blue: 1.0), Color(red: 0.38, green: 0.74, blue: 1.0), Color(red: 0.72, green: 0.56, blue: 1.0)]
        case .master:
            return [Color(red: 0.96, green: 0.88, blue: 1.0), Color(red: 0.58, green: 0.34, blue: 0.95), Color(red: 0.87, green: 0.64, blue: 1.0)]
        case .legend:
            return [Color(red: 1.0, green: 0.98, blue: 0.86), Color(red: 0.98, green: 0.56, blue: 0.55), Color(red: 1.0, green: 0.76, blue: 0.54)]
        }
    }

    var ribbonLeft: Color {
        switch self {
        case .bronze, .gold, .legend: return primaryColor.opacity(0.98)
        case .silver, .platinum, .diamond, .master: return secondaryColor.opacity(0.92)
        }
    }

    var ribbonRight: Color {
        switch self {
        case .bronze, .gold, .legend: return deepColor.opacity(0.92)
        case .silver, .platinum, .diamond, .master: return primaryColor.opacity(0.92)
        }
    }

    var iconTint: Color {
        switch self {
        case .silver, .platinum: return Color(red: 0.33, green: 0.48, blue: 0.60)
        case .diamond: return Color(red: 0.20, green: 0.47, blue: 0.78)
        case .master: return Color(red: 0.46, green: 0.24, blue: 0.76)
        case .legend: return Color(red: 0.74, green: 0.28, blue: 0.34)
        default: return deepColor
        }
    }

    var hasFacets: Bool { self == .diamond }
    var hasLaurel: Bool { self == .master }
    var hasWings: Bool { self == .legend }
    var sparkleCount: Int {
        switch self {
        case .platinum: return 2
        case .diamond, .master, .legend: return 3
        default: return 0
        }
    }
}

// MARK: - Medal view
struct MedalView: View {
    let tier: MedalTier
    var size: CGFloat = 120
    var animated: Bool = true
    var locked: Bool = false
    var shineProgress: Double? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppState.self) private var appState
    @State private var shinePhase: Double = 0
    @State private var sparklePhase: Double = 0

    private var effectsEnabled: Bool { animated && !reduceMotion && !appState.reduceEffects }

    var body: some View {
        ZStack {
            ribbon
                .frame(width: size * 0.92, height: size * 0.56)
                .offset(y: -size * 0.28)
                .opacity(locked ? 0.35 : 1)

            if tier.hasWings {
                wings
                    .frame(width: size * 1.16, height: size * 0.62)
                    .offset(y: size * 0.04)
                    .opacity(locked ? 0.2 : 0.85)
            }

            face
                .frame(width: size * 0.9, height: size * 0.9)
                .offset(y: size * 0.08)
                .shadow(color: .black.opacity(0.28), radius: size * 0.10, x: 0, y: size * 0.07)

            if locked {
                Image(systemName: "lock.fill")
                    .font(.system(size: size * 0.20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                    .shadow(color: .black.opacity(0.35), radius: 4)
                    .offset(y: size * 0.08)
            }
        }
        .frame(width: size * 1.2, height: size * 1.2)
        .drawingGroup()
        .opacity(locked ? 0.62 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tier.name) medal, \(locked ? "locked" : "unlocked")")
    }

    // MARK: Ribbon
    private var ribbon: some View {
        GeometryReader { geo in
            let rect = CGRect(origin: .zero, size: geo.size)
            ZStack {
                RibbonBandShape(side: .left)
                    .fill(
                        LinearGradient(
                            colors: [tier.ribbonLeft, tier.ribbonLeft.opacity(0.72)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        RibbonBandShape(side: .left)
                            .stroke(.white.opacity(0.28), lineWidth: 0.8)
                    }
                RibbonBandShape(side: .right)
                    .fill(
                        LinearGradient(
                            colors: [tier.ribbonRight, tier.ribbonRight.opacity(0.70)],
                            startPoint: .topTrailing,
                            endPoint: .bottomLeading
                        )
                    )
                    .overlay {
                        RibbonBandShape(side: .right)
                            .stroke(.black.opacity(0.10), lineWidth: 1)
                    }

                // Fold shadow where the two bands meet.
                Path { path in
                    path.move(to: CGPoint(x: rect.width * 0.5, y: rect.height * 0.02))
                    path.addLine(to: CGPoint(x: rect.width * 0.53, y: rect.height * 0.36))
                    path.addLine(to: CGPoint(x: rect.width * 0.47, y: rect.height * 0.36))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [.black.opacity(0.18), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            .drawingGroup()
        }
    }

    private var wings: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                WingShape()
                    .fill(
                        LinearGradient(
                            colors: [tier.primaryColor.opacity(0.9), tier.secondaryColor.opacity(0.35)],
                            startPoint: .trailing,
                            endPoint: .leading
                        )
                    )
                    .frame(width: w * 0.44, height: h * 0.8)
                    .offset(x: -w * 0.27)
                WingShape()
                    .fill(
                        LinearGradient(
                            colors: [tier.primaryColor.opacity(0.9), tier.secondaryColor.opacity(0.35)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .scaleEffect(x: -1, y: 1)
                    .frame(width: w * 0.44, height: h * 0.8)
                    .offset(x: w * 0.27)
            }
            .blur(radius: 0.4)
        }
    }

    // MARK: Face
    private var face: some View {
        ZStack {
            // Contained aura (legend only).
            if tier == .legend {
                RadialGradient(
                    colors: [tier.primaryColor.opacity(0.55), .clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: size * 0.46
                )
            }

            // Face fill.
            RadialGradient(
                colors: [
                    tier.faceCenter,
                    tier.primaryColor,
                    tier.secondaryColor.opacity(0.92),
                    tier.faceEdge
                ],
                center: UnitPoint(x: 0.36, y: 0.30),
                startRadius: 0,
                endRadius: size * 0.56
            )

            if tier.hasFacets {
                facets
            }

            if tier.hasLaurel {
                laurel
            }

            // Inner bevel.
            MedalShape()
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.55), .white.opacity(0.05), .black.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: size * 0.035
                )
                .padding(size * 0.06)

            // Static specular.
            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white.opacity(0.42), .clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: size * 0.17
                    )
                )
                .frame(width: size * 0.42, height: size * 0.30)
                .offset(x: -size * 0.18, y: -size * 0.20)

            // Icon.
            Image(systemName: tier.icon)
                .font(.system(size: size * 0.28, weight: .bold, design: .rounded))
                .foregroundStyle(tier.iconTint)
                .shadow(color: .white.opacity(0.55), radius: 0, x: 0, y: -0.5)
                .shadow(color: tier.deepColor.opacity(0.35), radius: size * 0.015, x: 0, y: size * 0.012)

            if tier.sparkleCount > 0 {
                sparkles
            }

            // Angular rim, drawn last but inside the clipped face.
            MedalShape()
                .stroke(
                    AngularGradient(
                        colors: tier.rimColors + [tier.rimColors[0]],
                        center: .center
                    ),
                    lineWidth: size * 0.055
                )
                .padding(size * 0.015)

            // Rim light.
            Circle()
                .trim(from: 0.56, to: 0.84)
                .stroke(.white.opacity(0.75), style: StrokeStyle(lineWidth: size * 0.018, lineCap: .round))
                .rotationEffect(.degrees(90))
                .padding(size * 0.045)
        }
        .clipShape(MedalShape())
        .overlay { shine }
        .compositingGroup()
    }

    private var facets: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                ForEach(0..<6, id: \.self) { index in
                    let angle = Double(index) * 60.0
                    Path { path in
                        path.move(to: CGPoint(x: s * 0.5, y: s * 0.5))
                        path.addLine(to: CGPoint(x: s * 0.5 + s * 0.5 * cos(angle * .pi / 180), y: s * 0.5 + s * 0.5 * sin(angle * .pi / 180)))
                        path.addLine(to: CGPoint(x: s * 0.5 + s * 0.5 * cos((angle + 60) * .pi / 180), y: s * 0.5 + s * 0.5 * sin((angle + 60) * .pi / 180)))
                        path.closeSubpath()
                    }
                    .fill(index.isMultiple(of: 2) ? Color.white.opacity(0.12) : Color.white.opacity(0.02))
                }
                Circle()
                    .stroke(.white.opacity(0.22), lineWidth: 0.7)
                    .frame(width: s * 0.95, height: s * 0.95)
            }
        }
    }

    private var laurel: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                ForEach(0..<5, id: \.self) { index in
                    LaurelLeaf()
                        .fill(tier.deepColor.opacity(0.55))
                        .frame(width: s * 0.10, height: s * 0.16)
                        .offset(y: -s * 0.32)
                        .rotationEffect(.degrees(-48 + Double(index) * 14))
                        .rotationEffect(.degrees(-30))
                    LaurelLeaf()
                        .fill(tier.primaryColor.opacity(0.75))
                        .frame(width: s * 0.10, height: s * 0.16)
                        .offset(y: -s * 0.32)
                        .rotationEffect(.degrees(48 - Double(index) * 14))
                        .rotationEffect(.degrees(30))
                }
            }
            .frame(width: s, height: s)
            .offset(y: s * 0.02)
        }
    }

    @ViewBuilder
    private var sparkles: some View {
        if effectsEnabled {
            ForEach(Array(sparklePositions.prefix(tier.sparkleCount).enumerated()), id: \.offset) { index, position in
                let wave = sin(sparklePhase * 2 * .pi + Double(index))
                Image(systemName: "sparkle")
                    .font(.system(size: size * (index == 1 ? 0.075 : 0.055), weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
                    .position(x: size * position.x, y: size * position.y)
                    .opacity(0.35 + 0.65 * abs(wave))
                    .scaleEffect(0.8 + 0.3 * abs(wave))
            }
            .allowsHitTesting(false)
            .onAppear {
                sparklePhase = 0
                withAnimation(.linear(duration: 2.8).repeatForever(autoreverses: false)) {
                    sparklePhase = 1
                }
            }
        }
    }

    private var sparklePositions: [CGPoint] {
        [CGPoint(x: 0.28, y: 0.32), CGPoint(x: 0.72, y: 0.60), CGPoint(x: 0.62, y: 0.24)]
    }

    // MARK: Shine
    @ViewBuilder
    private var shine: some View {
        if locked || !effectsEnabled {
            EmptyView()
        } else if let shineProgress {
            shineBand(phase: shineProgress)
        } else {
            shineBand(phase: shinePhase)
                .onAppear(perform: startShine)
        }
    }

    /// A single 3.5-second diagonal sweep, driven by Core Animation instead of a
    /// per-frame TimelineView. This keeps a shelf of medals at 60 fps.
    private func startShine() {
        guard effectsEnabled else { return }
        shinePhase = 0
        withAnimation(.linear(duration: 3.5).repeatForever(autoreverses: false)) {
            shinePhase = 1
        }
    }

    private func shineBand(phase: Double) -> some View {
        GeometryReader { geo in
            let width = geo.size.width
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .white.opacity(0.02), location: 0.34),
                    .init(color: .white.opacity(0.75), location: 0.5),
                    .init(color: .white.opacity(0.02), location: 0.66),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: width * 0.55, height: width * 1.7)
            .rotationEffect(.degrees(28))
            .offset(x: -width * 0.9 + phase * width * 2.3, y: -width * 0.25)
            .blendMode(.plusLighter)
            .mask(MedalShape())
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Hour medal
struct HourMedalView: View {
    let hour: Int
    let tier: MedalTier
    var earned: Bool = true
    var size: CGFloat = 56

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    earned
                    ? AnyShapeStyle(
                        RadialGradient(
                            colors: [tier.faceCenter, tier.primaryColor, tier.secondaryColor],
                            center: UnitPoint(x: 0.36, y: 0.28),
                            startRadius: 0,
                            endRadius: size * 0.62
                        )
                    )
                    : AnyShapeStyle(Color.primary.opacity(0.022))
                )

            if earned {
                Circle()
                    .stroke(
                        AngularGradient(colors: tier.rimColors + [tier.rimColors[0]], center: .center),
                        lineWidth: size * 0.055
                    )
                Circle()
                    .stroke(.white.opacity(0.35), lineWidth: 1)
                    .padding(size * 0.09)
            } else {
                Circle()
                    .stroke(
                        Color.primary.opacity(0.20),
                        style: StrokeStyle(lineWidth: 1.2, dash: [3.5, 3.5])
                    )
            }

            VStack(spacing: 0) {
                Text("\(hour)")
                    .font(.system(size: size * 0.30, weight: .bold, design: .rounded))
                    .foregroundStyle(earned ? tier.iconTint : Color.primary.opacity(0.32))
                Text("h")
                    .font(.system(size: size * 0.16, weight: .semibold, design: .rounded))
                    .foregroundStyle(earned ? tier.iconTint.opacity(0.7) : Color.primary.opacity(0.22))
            }
        }
        .frame(width: size, height: size)
        .shadow(color: earned ? tier.primaryColor.opacity(0.28) : .clear, radius: size * 0.12, x: 0, y: size * 0.06)
        .accessibilityLabel(earned ? "Hour \(hour) studied" : "Hour \(hour) not yet studied")
    }
}
