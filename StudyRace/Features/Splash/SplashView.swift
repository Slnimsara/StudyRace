import SwiftUI

struct SplashView: View {
    var isReplay: Bool = false
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var logoVisible = false
    @State private var shine = false
    @State private var line1 = false
    @State private var line2 = false
    @State private var dots = false
    @State private var progress: CGFloat = 0
    @State private var exit = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Soft glow behind logo
            Circle()
                .fill(
                    RadialGradient(colors: [Color.white.opacity(0.18), Color(red: 0.6, green: 0.5, blue: 0.9).opacity(0.12), .clear],
                                   center: .center, startRadius: 10, endRadius: 220)
                )
                .frame(width: 420, height: 420)
                .blur(radius: 10)
                .offset(y: -40)

            VStack(spacing: 28) {
                Spacer()

                logo
                    .scaleEffect(logoVisible ? 1.0 : 0.92)
                    .opacity(logoVisible ? 1.0 : 0.0)

                VStack(spacing: 8) {
                    Text("Still developing")
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.86))
                        .opacity(line1 ? 1 : 0)
                        .offset(y: line1 ? 0 : 8)

                    Text("AuraFrameStudio Creation")
                        .font(.system(size: 13, weight: .regular, design: .rounded))
                        .foregroundStyle(.white.opacity(0.58))
                        .opacity(line2 ? 1 : 0)
                        .offset(y: line2 ? 0 : 8)
                }

                loadingBar
                    .padding(.top, 6)
                    .opacity(line2 ? 1 : 0)

                Spacer()
                Spacer()
            }
            .padding(.horizontal, 32)

            if isReplay {
                VStack {
                    Spacer()
                    Text("Tap anywhere to close")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.45))
                        .padding(.bottom, 40)
                }
            }
        }
        .opacity(exit ? 0 : 1)
        .scaleEffect(exit ? 1.03 : 1.0)
        .contentShape(Rectangle())
        .onTapGesture {
            if isReplay { dismiss() }
        }
        .onAppear { runAnimation() }
    }

    @ViewBuilder
    private var logo: some View {
        if UIImage(named: "AuraLogo") != nil {
            Image("AuraLogo")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 280)
                .overlay {
                    shineOverlay
                        .mask(
                            Image("AuraLogo")
                                .resizable()
                                .scaledToFit()
                        )
                }
                .accessibilityLabel("Aura Frame Studio logo")
        } else {
            drawnLogo
        }
    }

    private var drawnLogo: some View {
        VStack(spacing: 10) {
            ZStack {
                // AURA wordmark
                Text("AURA")
                    .font(.system(size: 72, weight: .black, design: .default).italic())
                    .kerning(2)
                    .foregroundStyle(.white)
                    .overlay {
                        shineOverlay
                            .mask(
                                Text("AURA")
                                    .font(.system(size: 72, weight: .black, design: .default).italic())
                                    .kerning(2)
                            )
                    }
                    .shadow(color: .white.opacity(0.18), radius: 18, x: 0, y: 0)

                // Subtle outline for punch
                Text("AURA")
                    .font(.system(size: 72, weight: .black, design: .default).italic())
                    .kerning(2)
                    .foregroundStyle(.clear)
            }

            // Ribbon / banner
            ZStack {
                RibbonShape()
                    .fill(Color.white)
                    .frame(width: 250, height: 38)
                    .shadow(color: .white.opacity(0.12), radius: 10, x: 0, y: 4)

                Text("FRAME STUDIO")
                    .font(.system(size: 17, weight: .black, design: .default))
                    .tracking(3)
                    .foregroundStyle(.black)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Aura Frame Studio")
    }

    private var shineOverlay: some View {
        LinearGradient(
            colors: [.clear, .white.opacity(0.0), .white.opacity(0.85), .white.opacity(0.0), .clear],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(width: 80)
        .rotationEffect(.degrees(20))
        .offset(x: shine ? 220 : -220)
        .blendMode(.screen)
        .allowsHitTesting(false)
    }

    private var loadingBar: some View {
        ZStack(alignment: .leading) {
            Capsule(style: .continuous)
                .fill(Color.white.opacity(0.12))
                .frame(width: 180, height: 4)

            Capsule(style: .continuous)
                .fill(
                    LinearGradient(colors: [.white.opacity(0.95), Color(red: 0.75, green: 0.70, blue: 0.98)],
                                   startPoint: .leading, endPoint: .trailing)
                )
                .frame(width: 180 * progress, height: 4)
        }
        .frame(width: 180, height: 4)
        .accessibilityLabel("Loading")
    }

    private func runAnimation() {
        if reduceMotion {
            logoVisible = true
            line1 = true
            line2 = true
            progress = 1
            shine = true
            scheduleFinish(delay: 1.2)
            return
        }

        withAnimation(.spring(response: 0.7, dampingFraction: 0.78)) {
            logoVisible = true
        }
        withAnimation(.easeInOut(duration: 0.9).delay(0.25)) {
            shine = true
        }
        withAnimation(.easeOut(duration: 0.45).delay(0.45)) {
            line1 = true
        }
        withAnimation(.easeOut(duration: 0.45).delay(0.60)) {
            line2 = true
        }
        withAnimation(.easeInOut(duration: 2.1).delay(0.35)) {
            progress = 1
        }

        scheduleFinish(delay: 2.6)
    }

    private func scheduleFinish(delay: Double) {
        guard !isReplay else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            dismiss()
        }
    }

    private func dismiss() {
        if reduceMotion {
            onFinished()
            return
        }
        withAnimation(.easeOut(duration: 0.35)) {
            exit = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            onFinished()
        }
    }
}

private struct RibbonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let notch: CGFloat = 14
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - notch, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + notch, y: rect.midY))
        p.closeSubpath()
        return p
    }
}

#Preview {
    SplashView(isReplay: false, onFinished: {})
}
