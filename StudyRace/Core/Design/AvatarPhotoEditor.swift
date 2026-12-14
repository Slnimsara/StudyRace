import SwiftUI
import PhotosUI
import UIKit

enum AvatarImageProcessor {
    static func prepareAvatarData(from image: UIImage) -> Data? {
        let normalized = image.normalizedOrientation()
        let resized = normalized.resized(to: CGSize(width: 512, height: 512))
        let qualities: [CGFloat] = [0.8, 0.72, 0.64, 0.56, 0.48, 0.4]
        for quality in qualities {
            if let data = resized.jpegData(compressionQuality: quality), data.count <= 300 * 1024 {
                return data
            }
        }
        var side: CGFloat = 448
        while side >= 256 {
            let smaller = resized.resized(to: CGSize(width: side, height: side))
            if let data = smaller.jpegData(compressionQuality: 0.45), data.count <= 300 * 1024 {
                return data
            }
            side -= 64
        }
        return resized.jpegData(compressionQuality: 0.35)
    }
}

extension UIImage {
    func normalizedOrientation() -> UIImage {
        if imageOrientation == .up { return self }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }

    func resized(to target: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }

    func croppedSquare(displaySide: CGFloat, scale: CGFloat, offset: CGSize) -> UIImage {
        let normalized = normalizedOrientation()
        let imageSize = normalized.size
        let baseScale = max(displaySide / imageSize.width, displaySide / imageSize.height)
        let visibleWidth = displaySide / (baseScale * scale)
        let visibleHeight = displaySide / (baseScale * scale)
        let centerX = imageSize.width / 2 - (offset.width / (baseScale * scale))
        let centerY = imageSize.height / 2 - (offset.height / (baseScale * scale))
        var rect = CGRect(
            x: centerX - visibleWidth / 2,
            y: centerY - visibleHeight / 2,
            width: visibleWidth,
            height: visibleHeight
        )
        rect.origin.x = min(max(rect.origin.x, 0), max(imageSize.width - rect.width, 0))
        rect.origin.y = min(max(rect.origin.y, 0), max(imageSize.height - rect.height, 0))
        rect = rect.integral.intersection(CGRect(origin: .zero, size: imageSize))
        guard let cg = normalized.cgImage?.cropping(to: rect) else { return normalized }
        return UIImage(cgImage: cg, scale: normalized.scale, orientation: .up)
    }
}

struct AvatarCropSheet: View {
    let image: UIImage
    let onCancel: () -> Void
    let onDone: (UIImage) -> Void

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 20) {
                HStack {
                    Button("Cancel") { onCancel() }
                        .font(DS.font(.body, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                    Spacer()
                    Text("Move and scale")
                        .font(DS.font(.headline, weight: .semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Button("Done") {
                        let side = cropSide
                        let cropped = image.croppedSquare(displaySide: side, scale: scale, offset: clampedOffset(for: side))
                        onDone(cropped)
                    }
                    .font(DS.font(.body, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.92), in: Capsule())
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)

                Spacer()

                GeometryReader { geo in
                    let side = min(geo.size.width - 40, geo.size.height - 40)
                    ZStack {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: side, height: side)
                            .scaleEffect(scale)
                            .offset(clampedOffset(for: side))
                            .frame(width: side, height: side)
                            .clipped()
                            .gesture(dragGesture(side: side))
                            .gesture(magnificationGesture(side: side))

                        CropOverlay(side: side)
                            .allowsHitTesting(false)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onAppear { cropSide = side }
                    .onChange(of: geo.size) { _, _ in cropSide = side }
                }
                .padding(.horizontal, 20)

                Text("Pinch to zoom, drag to move")
                    .font(DS.font(.footnote))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer(minLength: 20)
            }
        }
    }

    @State private var cropSide: CGFloat = 300

    private func clampedOffset(for side: CGFloat) -> CGSize {
        let maxOffset = (side * (scale - 1)) / 2 + 24
        return CGSize(
            width: min(max(offset.width, -maxOffset), maxOffset),
            height: min(max(offset.height, -maxOffset), maxOffset)
        )
    }

    private func dragGesture(side: CGFloat) -> some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(width: lastOffset.width + value.translation.width, height: lastOffset.height + value.translation.height)
            }
            .onEnded { _ in
                offset = clampedOffset(for: side)
                lastOffset = offset
            }
    }

    private func magnificationGesture(side: CGFloat) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                scale = min(max(lastScale * value, 1), 4)
            }
            .onEnded { _ in
                scale = min(max(scale, 1), 4)
                lastScale = scale
                offset = clampedOffset(for: side)
                lastOffset = offset
            }
    }
}

private struct CropOverlay: View {
    let side: CGFloat
    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color.black.opacity(0.45))
                .frame(width: side, height: side)
                .mask(
                    ZStack {
                        Rectangle()
                        Circle()
                            .frame(width: side, height: side)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                )
            Circle()
                .strokeBorder(Color.white.opacity(0.95), lineWidth: 2)
                .frame(width: side, height: side)
        }
        .frame(width: side, height: side)
    }
}
