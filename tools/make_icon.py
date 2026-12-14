#!/usr/bin/env python3
"""Generate the 1024x1024 StudyRace app icon.

Primary renderer: Pillow (PIL), drawn at 4x and downsampled for clean edges.
Fallback renderer: a temporary SwiftUI ImageRenderer script, used only when
Pillow is unavailable. The output always lands in the AppIcon asset.

Usage:
    python3 tools/make_icon.py
    python3 tools/make_icon.py --output path/to/icon.png
"""

from __future__ import annotations

import argparse
import math
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUTPUT = ROOT / "StudyRace/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
SIZE = 1024
SCALE = 4


def lerp(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def mix(color: tuple[int, int, int], other: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return lerp(color, other, t)


def render_with_pillow(output: Path) -> None:
    from PIL import Image, ImageDraw, ImageFilter

    width = SIZE * SCALE
    image = Image.new("RGB", (width, width), "#C9BCF4")
    draw = ImageDraw.Draw(image)

    # Diagonal pastel gradient background.
    top_left = (203, 188, 247)
    bottom_right = (168, 204, 255)
    for y in range(width):
        t = y / (width - 1)
        color = lerp(top_left, bottom_right, t)
        draw.line([(0, y), (width, y)], fill=color)

    # Soft mint and pink orbs, blurred for a calm mesh feel.
    orbs = Image.new("RGBA", (width, width), (0, 0, 0, 0))
    orb_draw = ImageDraw.Draw(orbs)
    orb_draw.ellipse(
        (width * 0.48, -width * 0.20, width * 1.28, width * 0.62),
        fill=(185, 242, 221, 150),
    )
    orb_draw.ellipse(
        (-width * 0.28, width * 0.52, width * 0.42, width * 1.26),
        fill=(255, 208, 226, 120),
    )
    orb_draw.ellipse(
        (width * 0.62, width * 0.58, width * 1.26, width * 1.22),
        fill=(255, 227, 168, 90),
    )
    orbs = orbs.filter(ImageFilter.GaussianBlur(width * 0.09))
    image = Image.alpha_composite(image.convert("RGBA"), orbs)
    draw = ImageDraw.Draw(image)

    # Top glass highlight.
    highlight = Image.new("RGBA", (width, width), (0, 0, 0, 0))
    hd = ImageDraw.Draw(highlight)
    hd.ellipse(
        (width * 0.10, -width * 0.36, width * 0.90, width * 0.30),
        fill=(255, 255, 255, 78),
    )
    highlight = highlight.filter(ImageFilter.GaussianBlur(width * 0.05))
    image = Image.alpha_composite(image, highlight)
    draw = ImageDraw.Draw(image)

    cx = width // 2
    coin_cy = int(width * 0.595)
    coin_r = int(width * 0.265)

    # Ribbon behind the medal: two-tone V with a folded shadow.
    def ribbon(points: list[tuple[float, float]], color: tuple[int, int, int], alpha: int = 255):
        layer = Image.new("RGBA", (width, width), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.polygon(points, fill=(*color, alpha))
        return layer

    left_ribbon = ribbon(
        [
            (cx - width * 0.20, width * 0.075),
            (cx, width * 0.105),
            (cx - width * 0.145, width * 0.520),
            (cx - width * 0.310, width * 0.470),
        ],
        (139, 122, 217),
    )
    right_ribbon = ribbon(
        [
            (cx + width * 0.20, width * 0.075),
            (cx, width * 0.105),
            (cx + width * 0.145, width * 0.520),
            (cx + width * 0.310, width * 0.470),
        ],
        (117, 158, 232),
    )
    for layer in (left_ribbon, right_ribbon):
        image = Image.alpha_composite(image, layer)
    draw = ImageDraw.Draw(image)

    # Medal drop shadow.
    shadow = Image.new("RGBA", (width, width), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.ellipse(
        (cx - coin_r - width * 0.02, coin_cy - coin_r + width * 0.035,
         cx + coin_r + width * 0.02, coin_cy + coin_r + width * 0.08),
        fill=(52, 39, 98, 110),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(width * 0.035))
    image = Image.alpha_composite(image, shadow)
    draw = ImageDraw.Draw(image)

    # Coin base, rim and inner bevel.
    def ellipse_layer(box, fill, outline=None, outline_width=0):
        layer = Image.new("RGBA", (width, width), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.ellipse(box, fill=fill, outline=outline, width=outline_width)
        return layer

    coin_box = (cx - coin_r, coin_cy - coin_r, cx + coin_r, coin_cy + coin_r)
    image = Image.alpha_composite(
        image,
        ellipse_layer(coin_box, (231, 166, 55, 255), (120, 78, 22, 90), int(width * 0.004)),
    )

    rim_r = int(coin_r * 0.895)
    rim_box = (cx - rim_r, coin_cy - rim_r, cx + rim_r, coin_cy + rim_r)
    image = Image.alpha_composite(
        image,
        ellipse_layer(rim_box, (250, 205, 102, 255), (255, 244, 197, 190), int(width * 0.006)),
    )

    # Radial warm sheen inside the face.
    face_r = int(coin_r * 0.77)
    face = Image.new("RGBA", (width, width), (0, 0, 0, 0))
    fd = ImageDraw.Draw(face)
    steps = 120
    for i in range(steps, 0, -1):
        t = i / steps
        rr = int(face_r * t)
        color = mix((255, 236, 170), (255, 205, 98), t)
        fd.ellipse((cx - rr, coin_cy - rr, cx + rr, coin_cy + rr), fill=(*color, 255))
    image = Image.alpha_composite(image, face)
    draw = ImageDraw.Draw(image)

    # Embossed letter S, with a subtle deep shadow and light top edge.
    font = None
    font_candidates = [
        "/System/Library/Fonts/Supplemental/Arial Black.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
        "/System/Library/Fonts/Supplemental/Verdana Bold.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
    ]
    for candidate in font_candidates:
        if os.path.exists(candidate):
            try:
                from PIL import ImageFont
                font = ImageFont.truetype(candidate, int(face_r * 1.28))
                break
            except Exception:
                continue

    if font is None:
        from PIL import ImageFont
        font = ImageFont.load_default()

    text = "S"
    bbox = draw.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = cx - tw / 2 - bbox[0]
    ty = coin_cy - th / 2 - bbox[1]

    draw.text((tx, ty + width * 0.010), text, font=font, fill=(120, 72, 16, 130))
    draw.text((tx, ty), text, font=font, fill=(255, 250, 232, 255))
    draw.text((tx - width * 0.002, ty - width * 0.004), text, font=font, fill=(255, 255, 255, 90))

    # Two small sparkles for the achievement feel.
    def sparkle(center_x: float, center_y: float, radius: float, color: tuple[int, int, int], alpha: int):
        layer = Image.new("RGBA", (width, width), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        points = []
        for i in range(8):
            angle = math.pi / 4 * i
            r = radius if i % 2 == 0 else radius * 0.28
            points.append((center_x + math.cos(angle) * r, center_y + math.sin(angle) * r))
        ld.polygon(points, fill=(*color, alpha))
        return layer

    image = Image.alpha_composite(image, sparkle(width * 0.795, width * 0.285, width * 0.055, (255, 255, 255), 220))
    image = Image.alpha_composite(image, sparkle(width * 0.845, width * 0.385, width * 0.026, (255, 255, 255), 190))
    image = Image.alpha_composite(image, sparkle(width * 0.195, width * 0.745, width * 0.032, (255, 255, 255), 180))

    # Soft vignette to keep the edges calm.
    vignette = Image.new("L", (width, width), 0)
    vd = ImageDraw.Draw(vignette)
    vd.ellipse(
        (-width * 0.18, -width * 0.18, width * 1.18, width * 1.18),
        fill=255,
    )
    vignette = vignette.filter(ImageFilter.GaussianBlur(width * 0.10))
    black = Image.new("RGBA", (width, width), (38, 26, 74, 70))
    image = Image.composite(image, Image.alpha_composite(image, black), vignette)

    image = image.convert("RGB").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output, "PNG", optimize=True)
    print(f"Wrote {output} with Pillow")


SWIFT_FALLBACK = r'''
import SwiftUI
import AppKit

struct IconView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.796, green: 0.737, blue: 0.969),
                         Color(red: 0.659, green: 0.800, blue: 1.0)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle().fill(Color(red: 0.725, green: 0.949, blue: 0.867).opacity(0.55))
                .frame(width: 700, height: 700).offset(x: 260, y: -260).blur(radius: 90)
            Circle().fill(Color(red: 1.0, green: 0.816, blue: 0.886).opacity(0.50))
                .frame(width: 620, height: 620).offset(x: -300, y: 320).blur(radius: 90)

            ZStack {
                Capsule().fill(Color(red: 0.545, green: 0.478, blue: 0.851))
                    .frame(width: 150, height: 440)
                    .rotationEffect(.degrees(18))
                    .offset(x: -95, y: -170)
                Capsule().fill(Color(red: 0.459, green: 0.620, blue: 0.910))
                    .frame(width: 150, height: 440)
                    .rotationEffect(.degrees(-18))
                    .offset(x: 95, y: -170)
                Circle().fill(Color(red: 0.906, green: 0.651, blue: 0.216))
                    .frame(width: 560, height: 560)
                    .offset(y: 100)
                    .shadow(color: Color.black.opacity(0.22), radius: 40, y: 28)
                Circle().fill(
                    RadialGradient(
                        colors: [Color(red: 1.0, green: 0.925, blue: 0.667),
                                 Color(red: 1.0, green: 0.804, blue: 0.384)],
                        center: .topLeading,
                        startRadius: 10,
                        endRadius: 300
                    )
                )
                .frame(width: 455, height: 455)
                .offset(y: 100)
                Text("S")
                    .font(.system(size: 320, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: Color(red: 0.47, green: 0.28, blue: 0.06).opacity(0.30), radius: 0, y: 12)
                    .offset(y: 76)
            }
        }
        .frame(width: 1024, height: 1024)
        .clipped()
    }
}

let renderer = ImageRenderer(content: IconView())
renderer.scale = 1
guard let cgImage = renderer.cgImage else {
    FileHandle.standardError.write(Data("ImageRenderer failed\n".utf8))
    exit(1)
}
let bitmap = NSBitmapImageRep(cgImage: cgImage)
guard let data = bitmap.representation(using: .png, properties: [:]) else {
    FileHandle.standardError.write(Data("PNG encoding failed\n".utf8))
    exit(1)
}
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("Wrote \(CommandLine.arguments[1]) with SwiftUI ImageRenderer")
'''


def render_with_swiftui(output: Path) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        script = Path(tmp) / "StudyRaceIcon.swift"
        script.write_text(SWIFT_FALLBACK, encoding="utf-8")
        output.parent.mkdir(parents=True, exist_ok=True)
        result = subprocess.run(
            ["swift", str(script), str(output)],
            text=True,
            capture_output=True,
        )
        if result.returncode != 0:
            raise RuntimeError(
                "SwiftUI fallback failed:\n" + result.stdout + result.stderr
            )
        print(result.stdout.strip())


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate the StudyRace app icon.")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    output = args.output.expanduser().resolve()

    try:
        import PIL  # noqa: F401
    except Exception:
        print("Pillow not found; using SwiftUI ImageRenderer fallback.")
        render_with_swiftui(output)
        return

    render_with_pillow(output)


if __name__ == "__main__":
    main()
