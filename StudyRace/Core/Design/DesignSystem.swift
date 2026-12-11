import SwiftUI

// MARK: - Design Tokens
enum DS {
    // MARK: Colors
    enum Colors {
        static let lavender = Color(red: 0.74, green: 0.68, blue: 0.96)
        static let babyBlue = Color(red: 0.67, green: 0.82, blue: 0.98)
        static let mint = Color(red: 0.68, green: 0.92, blue: 0.84)
        static let peach = Color(red: 1.00, green: 0.80, blue: 0.72)
        static let softPink = Color(red: 0.98, green: 0.76, blue: 0.86)
        static let cream = Color(red: 0.99, green: 0.97, blue: 0.95)

        static let deepIndigo = Color(red: 0.10, green: 0.10, blue: 0.22)
        static let midnight = Color(red: 0.07, green: 0.08, blue: 0.18)
        static let darkPlum = Color(red: 0.18, green: 0.12, blue: 0.28)

        static let gold = Color(red: 1.00, green: 0.84, blue: 0.45)
        static let success = Color(red: 0.55, green: 0.86, blue: 0.72)
        static let warning = Color(red: 1.00, green: 0.78, blue: 0.55)
        static let danger = Color(red: 0.96, green: 0.60, blue: 0.62)

        static func adaptiveText(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? Color.white : Color(red: 0.18, green: 0.17, blue: 0.24)
        }
        static func secondaryText(_ scheme: ColorScheme) -> Color {
            scheme == .dark ? Color.white.opacity(0.72) : Color(red: 0.35, green: 0.34, blue: 0.42)
        }
    }

    // MARK: Gradients
    enum Gradients {
        static let calmLight = [Colors.lavender, Colors.babyBlue, Colors.mint, Colors.peach, Colors.softPink]
        static let calmDark = [Colors.deepIndigo, Colors.darkPlum, Color(red: 0.12, green: 0.18, blue: 0.35), Colors.midnight]

        static let accent = LinearGradient(
            colors: [Colors.lavender, Colors.babyBlue],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        static let warmAccent = LinearGradient(
            colors: [Colors.peach, Colors.softPink],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        static let mintAccent = LinearGradient(
            colors: [Colors.mint, Colors.babyBlue],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        static let goldAccent = LinearGradient(
            colors: [Color(red: 1.0, green: 0.92, blue: 0.65), Color(red: 0.98, green: 0.74, blue: 0.35)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    // MARK: Spacing
    enum Spacing {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 10
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 44
    }

    // MARK: Radius
    enum Radius {
        static let sm: CGFloat = 16
        static let md: CGFloat = 24
        static let lg: CGFloat = 30
        static let xl: CGFloat = 34
        static let capsule: CGFloat = 100
    }

    // MARK: Font
    static func font(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .rounded, weight: weight)
    }
}

// MARK: - Animated Background
struct CalmBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animate = false

    var body: some View {
        ZStack {
            baseColor
            blobs
        }
        .ignoresSafeArea()
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }

    private var baseColor: some View {
        Group {
            if scheme == .dark {
                LinearGradient(colors: DS.Gradients.calmDark, startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                LinearGradient(colors: [Color(red: 0.96, green: 0.94, blue: 0.99), Color(red: 0.92, green: 0.96, blue: 1.0), Color(red: 0.94, green: 0.98, blue: 0.96)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }

    private var blobs: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                Circle()
                    .fill(scheme == .dark ? DS.Colors.lavender.opacity(0.25) : DS.Colors.lavender.opacity(0.45))
                    .frame(width: w * 0.75, height: w * 0.75)
                    .blur(radius: 60)
                    .offset(x: animate ? -w * 0.15 : -w * 0.3, y: animate ? -h * 0.1 : -h * 0.2)

                Circle()
                    .fill(scheme == .dark ? DS.Colors.babyBlue.opacity(0.2) : DS.Colors.babyBlue.opacity(0.45))
                    .frame(width: w * 0.7, height: w * 0.7)
                    .blur(radius: 60)
                    .offset(x: animate ? w * 0.25 : w * 0.1, y: animate ? h * 0.05 : h * 0.15)

                Circle()
                    .fill(scheme == .dark ? DS.Colors.mint.opacity(0.18) : DS.Colors.mint.opacity(0.4))
                    .frame(width: w * 0.6, height: w * 0.6)
                    .blur(radius: 55)
                    .offset(x: animate ? -w * 0.1 : w * 0.1, y: animate ? h * 0.35 : h * 0.25)

                Circle()
                    .fill(scheme == .dark ? DS.Colors.peach.opacity(0.15) : DS.Colors.peach.opacity(0.35))
                    .frame(width: w * 0.55, height: w * 0.55)
                    .blur(radius: 50)
                    .offset(x: animate ? w * 0.2 : w * 0.35, y: animate ? h * 0.6 : h * 0.5)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Glass Card
struct GlassCard<Content: View>: View {
    var cornerRadius: CGFloat = DS.Radius.lg
    var padding: CGFloat = DS.Spacing.md
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(
                                LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0.1)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: .black.opacity(0.08), radius: 16, x: 0, y: 8)
            }
    }
}

// MARK: - Glass Modifier
struct GlassSurface: ViewModifier {
    var cornerRadius: CGFloat = DS.Radius.lg
    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(
                                LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0.1)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: .black.opacity(0.08), radius: 12, x: 0, y: 6)
            }
    }
}

extension View {
    func glassSurface(cornerRadius: CGFloat = DS.Radius.lg) -> some View {
        modifier(GlassSurface(cornerRadius: cornerRadius))
    }
}

// MARK: - Glass Button
enum GlassButtonStyleKind {
    case primary
    case secondary
    case icon
}

struct GlassButton: View {
    let title: String
    var icon: String? = nil
    var kind: GlassButtonStyleKind = .primary
    var isWide: Bool = true
    var action: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button {
            Haptics.light()
            action()
        } label: {
            HStack(spacing: 10) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .symbolEffect(.bounce, value: title)
                }
                if kind != .icon {
                    Text(title)
                        .font(DS.font(.headline, weight: .semibold))
                }
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: isWide && kind != .icon ? .infinity : nil)
            .padding(.horizontal, kind == .icon ? 16 : 24)
            .padding(.vertical, kind == .icon ? 14 : 16)
            .background {
                Group {
                    if kind == .primary {
                        Capsule(style: .continuous)
                            .fill(DS.Gradients.accent)
                            .overlay {
                                Capsule(style: .continuous)
                                    .stroke(.white.opacity(0.5), lineWidth: 1)
                            }
                    } else {
                        Capsule(style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay {
                                Capsule(style: .continuous)
                                    .stroke(.white.opacity(0.45), lineWidth: 1)
                            }
                    }
                }
                .shadow(color: DS.Colors.lavender.opacity(kind == .primary ? 0.35 : 0.1), radius: 12, x: 0, y: 6)
            }
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(title)
    }

    private var foreground: Color {
        if kind == .primary {
            return Color(red: 0.18, green: 0.16, blue: 0.30)
        }
        return DS.Colors.adaptiveText(scheme)
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.spring(response: 0.32, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

// MARK: - Avatar View
struct AvatarView: View {
    let emoji: String
    let colorHex: String
    var size: CGFloat = 44
    var showGlow: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: colorHex).opacity(0.9), Color(hex: colorHex).opacity(0.45)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
            Circle()
                .stroke(.white.opacity(0.6), lineWidth: 1.5)
            Text(emoji)
                .font(.system(size: size * 0.48))
        }
        .frame(width: size, height: size)
        .shadow(color: showGlow ? Color(hex: colorHex).opacity(0.6) : .clear, radius: 10, x: 0, y: 4)
        .accessibilityLabel("Avatar \(emoji)")
    }
}

// MARK: - Progress Ring
struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 14
    var size: CGFloat = 220
    var gradient: LinearGradient = DS.Gradients.accent
    var showGlow: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathe = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.18), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(
                    gradient,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: DS.Colors.lavender.opacity(showGlow ? (breathe ? 0.65 : 0.25) : 0), radius: breathe ? 14 : 6)
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: progress)

            if showGlow {
                Circle()
                    .trim(from: max(min(progress, 1) - 0.03, 0), to: min(max(progress, 0), 1))
                    .stroke(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: lineWidth * 0.45, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .blur(radius: 2)
                    .animation(.spring(response: 0.6, dampingFraction: 0.8), value: progress)
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            guard !reduceMotion, showGlow else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                breathe = true
            }
        }
        .accessibilityLabel("Progress \(Int(progress * 100)) percent")
    }
}

// MARK: - Stat Pill
struct StatPill: View {
    let icon: String
    let value: String
    let label: String
    var tint: Color = DS.Colors.lavender

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(Circle().fill(tint.opacity(0.18)))
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(DS.font(.subheadline, weight: .semibold))
                    .contentTransition(.numericText())
                Text(label)
                    .font(DS.font(.caption2, weight: .regular))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(Capsule(style: .continuous).stroke(.white.opacity(0.35), lineWidth: 1))
        }
    }
}

// MARK: - Section Header
struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(DS.font(.title3, weight: .semibold))
                if let subtitle {
                    Text(subtitle)
                        .font(DS.font(.footnote, weight: .regular))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(DS.font(.footnote, weight: .semibold))
                    .buttonStyle(PressScaleStyle())
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Shimmer (loading)
struct ShimmerBlock: View {
    var height: CGFloat = 18
    var cornerRadius: CGFloat = 10
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.white.opacity(0.18))
            .overlay {
                if !reduceMotion {
                    LinearGradient(colors: [.clear, .white.opacity(0.35), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .offset(x: phase * 200)
                }
            }
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
    }
}

// MARK: - Empty State
struct EmptyStateView: View {
    let title: String
    let message: String
    var icon: String = "sparkles"

    var body: some View {
        VStack(spacing: DS.Spacing.md) {
            MascotView(mood: .sleepy, size: 120)
            Image(systemName: icon)
                .font(.system(size: 24, weight: .medium, design: .rounded))
                .foregroundStyle(DS.Colors.lavender)
                .padding(.top, -8)
            Text(title)
                .font(DS.font(.title3, weight: .semibold))
            Text(message)
                .font(DS.font(.subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
        }
        .padding(DS.Spacing.xl)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Color Hex
extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 184, 169, 240)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: Double(a) / 255)
    }

    func toHex() -> String {
        #if canImport(UIKit)
        let ui = UIColor(self)
        var r: CGFloat = 0; var g: CGFloat = 0; var b: CGFloat = 0; var a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
        #else
        return "#B8A9F0"
        #endif
    }
}
