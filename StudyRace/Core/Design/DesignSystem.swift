import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Design tokens
enum DS {
    enum Colors {
        static let lavender = Color(red: 0.74, green: 0.68, blue: 0.96)
        static let babyBlue = Color(red: 0.67, green: 0.82, blue: 0.98)
        static let mint = Color(red: 0.68, green: 0.92, blue: 0.84)
        static let peach = Color(red: 1.00, green: 0.80, blue: 0.72)
        static let softPink = Color(red: 0.98, green: 0.76, blue: 0.86)
        static let cream = Color(red: 0.99, green: 0.97, blue: 0.95)

        static let deepIndigo = Color(red: 0.10, green: 0.10, blue: 0.22)
        static let midnight = Color(red: 0.06, green: 0.07, blue: 0.16)
        static let darkPlum = Color(red: 0.18, green: 0.12, blue: 0.28)

        static let gold = Color(red: 1.00, green: 0.84, blue: 0.45)
        static let success = Color(red: 0.43, green: 0.82, blue: 0.65)
        static let warning = Color(red: 1.00, green: 0.72, blue: 0.40)
        static let danger = Color(red: 0.95, green: 0.44, blue: 0.50)

        static let primaryText = Color(red: 0.15, green: 0.14, blue: 0.22)
        static let secondaryText = Color(red: 0.38, green: 0.37, blue: 0.47)

        static func text(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? .white : primaryText
        }

        static func secondary(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? .white.opacity(0.68) : secondaryText
        }
    }

    enum Gradients {
        static let accent = LinearGradient(
            colors: [Colors.lavender, Colors.babyBlue],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        static let warm = LinearGradient(
            colors: [Colors.peach, Colors.softPink],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        static let fresh = LinearGradient(
            colors: [Colors.mint, Colors.babyBlue],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        static let gold = LinearGradient(
            colors: [Color(red: 1.0, green: 0.93, blue: 0.70), Color(red: 0.98, green: 0.72, blue: 0.32)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    enum Metrics {
        static let screenHorizontal: CGFloat = 20
        static let cardPadding: CGFloat = 20
        static let sectionSpacing: CGFloat = 24
        static let itemSpacing: CGFloat = 16
        static let smallSpacing: CGFloat = 10
        static let topPadding: CGFloat = 8
        static let tabBarHeight: CGFloat = 68
        static let tabBarBottomInset: CGFloat = 12
        static let tabBarSideMargin: CGFloat = 16
        /// Tab bar height + bottom offset + breathing room. Content adds this inside the safe area.
        static let contentBottomInset: CGFloat = tabBarHeight + tabBarBottomInset + 16
    }

    enum Radius {
        static let card: CGFloat = 30
        static let largeCard: CGFloat = 34
        static let control: CGFloat = 22
        static let capsule: CGFloat = 100
    }

    static func font(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .rounded, weight: weight)
    }
}

// MARK: - Calm animated background
/// A slow drifting pastel mesh with two soft light orbs.
/// Uses MeshGradient on iOS 18+ (updated by TimelineView at display refresh) and a
/// lightweight static gradient fallback on iOS 17.
struct CalmBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppState.self) private var appState

    private var motionPaused: Bool { reduceMotion || scenePhase != .active }
    private var staticOnly: Bool { appState.reduceEffects }

    var body: some View {
        ZStack {
            base
            if staticOnly {
                fallbackWash
            } else if #available(iOS 18.0, *) {
                MeshBackground(scheme: scheme, reduceMotion: reduceMotion, paused: motionPaused)
            } else {
                fallbackWash
            }
            if !staticOnly {
                orbs
            }
            Color.white.opacity(scheme == .dark ? 0.0 : 0.10)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var base: some View {
        Group {
            if scheme == .dark {
                LinearGradient(
                    colors: [DS.Colors.midnight, DS.Colors.deepIndigo, DS.Colors.darkPlum],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.97, green: 0.95, blue: 1.0),
                        Color(red: 0.94, green: 0.97, blue: 1.0),
                        Color(red: 0.95, green: 0.99, blue: 0.97)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    @ViewBuilder
    private var fallbackWash: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [DS.Colors.lavender.opacity(scheme == .dark ? 0.30 : 0.42), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: geo.size.width * 0.55
                        )
                    )
                    .frame(width: geo.size.width, height: geo.size.width)
                    .offset(x: -geo.size.width * 0.24, y: -geo.size.height * 0.20)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [DS.Colors.babyBlue.opacity(scheme == .dark ? 0.24 : 0.36), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: geo.size.width * 0.5
                        )
                    )
                    .frame(width: geo.size.width * 0.95, height: geo.size.width * 0.95)
                    .offset(x: geo.size.width * 0.30, y: geo.size.height * 0.05)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [DS.Colors.mint.opacity(scheme == .dark ? 0.18 : 0.30), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: geo.size.width * 0.45
                        )
                    )
                    .frame(width: geo.size.width * 0.9, height: geo.size.width * 0.9)
                    .offset(x: -geo.size.width * 0.1, y: geo.size.height * 0.40)
            }
            .drawingGroup()
        }
    }

    private var orbs: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [DS.Colors.peach.opacity(scheme == .dark ? 0.12 : 0.26), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: geo.size.width * 0.42
                        )
                    )
                    .frame(width: geo.size.width * 0.9, height: geo.size.width * 0.9)
                    .offset(x: geo.size.width * 0.34, y: geo.size.height * 0.58)
                    .blur(radius: 12)

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [DS.Colors.softPink.opacity(scheme == .dark ? 0.10 : 0.20), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: geo.size.width * 0.36
                        )
                    )
                    .frame(width: geo.size.width * 0.8, height: geo.size.width * 0.8)
                    .offset(x: -geo.size.width * 0.32, y: geo.size.height * 0.76)
                    .blur(radius: 14)
            }
        }
    }
}

@available(iOS 18.0, *)
private struct MeshBackground: View {
    let scheme: ColorScheme
    let reduceMotion: Bool
    let paused: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: (reduceMotion || paused) ? 10 : 1.0 / 30.0, paused: reduceMotion || paused)) { timeline in
            let t = (reduceMotion || paused) ? 0 : timeline.date.timeIntervalSinceReferenceDate
            MeshGradient(
                width: 3,
                height: 3,
                points: points(t),
                colors: colors,
                smoothsColors: true
            )
            .opacity(scheme == .dark ? 0.70 : 0.86)
            .drawingGroup()
        }
    }

    private func points(_ t: TimeInterval) -> [SIMD2<Float>] {
        let a = Float(sin(t / 31.0) * 0.10)
        let b = Float(cos(t / 37.0) * 0.10)
        let c = Float(sin(t / 43.0) * 0.08)
        let d = Float(cos(t / 41.0) * 0.08)
        return [
            SIMD2(0, 0), SIMD2(0.5 + a, 0), SIMD2(1, 0),
            SIMD2(0, 0.48 + b), SIMD2(0.48 + c, 0.52 + d), SIMD2(1, 0.46 - b),
            SIMD2(0, 1), SIMD2(0.5 - a, 1), SIMD2(1, 1)
        ]
    }

    private var colors: [Color] {
        if scheme == .dark {
            return [
                DS.Colors.midnight,
                Color(red: 0.20, green: 0.16, blue: 0.38),
                DS.Colors.deepIndigo,
                Color(red: 0.12, green: 0.22, blue: 0.34),
                Color(red: 0.26, green: 0.18, blue: 0.32),
                Color(red: 0.10, green: 0.16, blue: 0.30),
                DS.Colors.darkPlum,
                Color(red: 0.16, green: 0.22, blue: 0.28),
                DS.Colors.midnight
            ]
        }
        return [
            DS.Colors.cream,
            DS.Colors.lavender.opacity(0.72),
            Color(red: 0.88, green: 0.94, blue: 1.0),
            DS.Colors.babyBlue.opacity(0.62),
            DS.Colors.mint.opacity(0.52),
            DS.Colors.peach.opacity(0.55),
            Color(red: 0.98, green: 0.93, blue: 0.97),
            DS.Colors.softPink.opacity(0.55),
            DS.Colors.mint.opacity(0.32)
        ]
    }
}

// MARK: - Liquid glass
/// One API for liquid glass. On iOS 26 with a 6.2+ compiler this uses the system
/// glass effect; everywhere else it renders the custom material fallback.
extension View {
    @ViewBuilder
    func liquidGlass<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        } else {
            modifier(LiquidGlassFallback(shape: shape))
        }
        #else
        modifier(LiquidGlassFallback(shape: shape))
        #endif
    }
}

struct LiquidGlassFallback<S: Shape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        content.background {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(Color.white.opacity(0.06))
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.20), location: 0),
                            .init(color: .white.opacity(0.02), location: 0.35),
                            .init(color: .clear, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                shape.fill(
                    LinearGradient(
                        colors: [DS.Colors.lavender.opacity(0.05), DS.Colors.babyBlue.opacity(0.04)],
                        startPoint: .bottomLeading,
                        endPoint: .topTrailing
                    )
                )
                shape.stroke(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.55), location: 0),
                            .init(color: .white.opacity(0.05), location: 0.55),
                            .init(color: .white.opacity(0.30), location: 1)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
                shape
                    .stroke(.white.opacity(0.14), lineWidth: 3)
                    .blur(radius: 2)
                    .clipShape(shape)
            }
            .compositingGroup()
            .shadow(color: .black.opacity(0.25), radius: 24, x: 0, y: 12)
            .shadow(color: DS.Colors.lavender.opacity(0.16), radius: 22, x: 0, y: 16)
        }
    }
}

// MARK: - Glass card
struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = DS.Radius.card
    var padding: CGFloat = DS.Metrics.cardPadding
    var interactive: Bool = false
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlass(in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous), interactive: interactive)
    }
}

// MARK: - Buttons
struct PressableButtonStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(response: 0.32, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct GlassActionButton: View {
    enum Style { case primary, secondary, destructive }

    let title: String
    var icon: String?
    var style: Style = .primary
    var isWide: Bool = true
    var isEnabled: Bool = true
    var action: () -> Void

    var body: some View {
        Button {
            guard isEnabled else { return }
            Haptics.light()
            action()
        } label: {
            HStack(spacing: 9) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                }
                Text(title)
                    .font(DS.font(.headline, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: isWide ? .infinity : nil)
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
            .background {
                if style == .primary {
                    Capsule(style: .continuous)
                        .fill(DS.Gradients.accent)
                        .overlay {
                            Capsule(style: .continuous)
                                .stroke(.white.opacity(0.55), lineWidth: 1)
                        }
                        .shadow(color: DS.Colors.lavender.opacity(0.35), radius: 16, x: 0, y: 9)
                }
            }
            .opacity(isEnabled ? 1 : 0.48)
        }
        .buttonStyle(PressableButtonStyle())
        .modifier(SecondaryGlassModifier(enabled: style != .primary))
        .accessibilityLabel(title)
    }

    private var foreground: Color {
        switch style {
        case .primary: return Color(red: 0.17, green: 0.15, blue: 0.28)
        case .secondary: return .primary
        case .destructive: return DS.Colors.danger
        }
    }
}

private struct SecondaryGlassModifier: ViewModifier {
    let enabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.liquidGlass(in: Capsule(style: .continuous), interactive: true)
        } else {
            content
        }
    }
}

struct GlassIconButton: View {
    let icon: String
    var size: CGFloat = 44
    var tint: Color?
    var accessibilityLabel: String?
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.light()
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(tint ?? .primary)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle())
        .liquidGlass(in: Circle(), interactive: true)
        .accessibilityLabel(accessibilityLabel ?? icon)
    }
}

// MARK: - Avatar
struct AvatarView: View {
    let emoji: String
    let colorHex: String
    var url: String? = nil
    var size: CGFloat = 44
    var showRing: Bool = true

    @Environment(\.displayScale) private var displayScale
    @State private var loadedImage: UIImage?
    @State private var failedURL: String?

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: colorHex).opacity(0.95), Color(hex: colorHex).opacity(0.50)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            if let url, !url.isEmpty, loadedImage == nil, failedURL != url {
                ShimmerBlock(height: size, cornerRadius: size / 2)
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .transition(.opacity)
            }

            if let loadedImage {
                Image(uiImage: loadedImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .transition(.opacity)
            } else {
                Text(emoji)
                    .font(.system(size: size * 0.46))
                    .minimumScaleFactor(0.5)
                    .transition(.opacity)
            }

            if showRing {
                Circle().stroke(.white.opacity(0.62), lineWidth: 1.5)
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .accessibilityLabel("Avatar \(emoji)")
        .task(id: cacheKey) {
            await loadImageIfNeeded()
        }
    }

    private var cacheKey: String {
        guard let url, !url.isEmpty else { return "none|\(Int(size))" }
        return AvatarImageCache.key(url: url, pointSize: size, scale: displayScale)
    }

    private func loadImageIfNeeded() async {
        guard let url, !url.isEmpty else {
            loadedImage = nil
            failedURL = nil
            return
        }
        if failedURL == url { return }
        let key = AvatarImageCache.key(url: url, pointSize: size, scale: displayScale)
        if let cached = AvatarImageCache.shared.cachedImage(for: key) {
            loadedImage = cached
            return
        }
        let image = await AvatarImageCache.shared.load(urlString: url, pointSize: size, scale: displayScale)
        if let image {
            withAnimation(.easeOut(duration: 0.22)) {
                loadedImage = image
            }
        } else {
            failedURL = url
        }
    }
}

// MARK: - Progress ring
struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 12
    var size: CGFloat = 120
    var gradient: LinearGradient = DS.Gradients.accent
    var showGlow: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: showGlow ? DS.Colors.lavender.opacity(0.35) : .clear, radius: 6)
                .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: progress)
            Circle()
                .trim(from: max(min(progress, 1) - 0.02, 0), to: min(max(progress, 0), 1))
                .stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: lineWidth * 0.4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: progress)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Progress \(Int(progress * 100)) percent")
    }
}

// MARK: - Pills and badges
struct StatPill: View {
    let icon: String
    let value: String
    let label: String
    var tint: Color = DS.Colors.lavender

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(Circle().fill(tint.opacity(0.18)))
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(DS.font(.subheadline, weight: .semibold))
                    .contentTransition(.numericText())
                    .lineLimit(1)
                Text(label)
                    .font(DS.font(.caption2))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .liquidGlass(in: Capsule(style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct BadgeDot: View {
    var count: Int = 0

    var body: some View {
        Group {
            if count > 0 {
                Text(count > 9 ? "9+" : "\(count)")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, count > 0 ? 4 : 0)
                    .frame(minWidth: 15, minHeight: 15)
                    .background(Capsule().fill(DS.Colors.danger))
                    .overlay(Capsule().stroke(.white.opacity(0.8), lineWidth: 1))
            } else {
                Circle()
                    .fill(DS.Colors.danger)
                    .frame(width: 8, height: 8)
            }
        }
        .accessibilityLabel(count > 0 ? "\(count) unread" : "New")
    }
}

// MARK: - Section header
struct SectionHeader: View {
    let title: String
    var subtitle: String?
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(DS.font(.title3, weight: .semibold))
                if let subtitle {
                    Text(subtitle)
                        .font(DS.font(.footnote))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle) {
                    Haptics.selection()
                    action()
                }
                .font(DS.font(.footnote, weight: .semibold))
                .buttonStyle(PressableButtonStyle())
            }
        }
    }
}

// MARK: - Shimmer
struct ShimmerBlock: View {
    var height: CGFloat = 16
    var cornerRadius: CGFloat = 10
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.primary.opacity(0.08))
            .overlay {
                if !reduceMotion {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [.clear, .white.opacity(0.38), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width * 0.55)
                        .offset(x: phase * geo.size.width * 1.6)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                }
            }
            .frame(height: height)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
    }
}

// MARK: - Empty state
struct EmptyStateView: View {
    let title: String
    let message: String
    var icon: String = "sparkles"
    var mascotMood: MascotMood = .sleepy

    var body: some View {
        VStack(spacing: DS.Metrics.itemSpacing) {
            MascotView(mood: mascotMood, size: 104)
            Image(systemName: icon)
                .font(.system(size: 21, weight: .medium, design: .rounded))
                .foregroundStyle(DS.Colors.lavender)
                .padding(.top, -10)
            Text(title)
                .font(DS.font(.title3, weight: .semibold))
                .multilineTextAlignment(.center)
            Text(message)
                .font(DS.font(.subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

// MARK: - Toast
struct ToastView: View {
    let toast: ToastMessage

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: toast.icon)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(toast.isError ? DS.Colors.danger : DS.Colors.success)
            Text(toast.text)
                .font(DS.font(.subheadline, weight: .medium))
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .liquidGlass(in: Capsule(style: .continuous), interactive: true)
        .padding(.horizontal, 24)
        .accessibilityAddTraits(.isStaticText)
    }
}

// MARK: - Field
struct GlassTextField: View {
    let title: String
    var icon: String?
    var isSecure: Bool = false
    var keyboard: UIKeyboardType = .default
    var textContentType: UITextContentType?
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
            }
            Group {
                if isSecure {
                    SecureField(title, text: $text)
                        .textContentType(textContentType)
                } else {
                    TextField(title, text: $text)
                        .keyboardType(keyboard)
                        .textContentType(textContentType)
                }
            }
            .font(DS.font(.body))
            .autocorrectionDisabled()
            .textInputAutocapitalization(keyboard == .emailAddress ? .never : .sentences)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Color helpers
extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 3:
            (a, r, g, b) = (255, (value >> 8) * 17, (value >> 4 & 0xF) * 17, (value & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, value >> 16, value >> 8 & 0xFF, value & 0xFF)
        case 8:
            (a, r, g, b) = (value >> 24, value >> 16 & 0xFF, value >> 8 & 0xFF, value & 0xFF)
        default:
            (a, r, g, b) = (255, 184, 169, 240)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }

    func toHex() -> String {
        #if canImport(UIKit)
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
        #else
        return "#B8A9F0"
        #endif
    }
}

// MARK: - Relative time
enum TimeText {
    static func relative(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    static func clock(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }

    static func dayHeader(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }
}
