#!/usr/bin/env python3
"""App Store pictures for Shoebox (1.0.1 item F): five captioned 6.9-inch iPhone screenshots, in order.

Reads the simulator screenshots that Scripts/screens.sh wrote to screens/, and writes screens/appstore/1-5.png at
1320 x 2868 (the 6.9-inch size App Store Connect asks for). Fails, writing nothing it doubts, when a source screenshot
is missing, a single flat color (the blank cream picture 1.0 shipped with), or an output is the wrong size.

Captions are Opus's words, approved with the release (docs/appstore/1.0.1-text.md). Sample data only: no real
child's name, face or school.

Usage: python3 Scripts/appstore_shots.py [screens-dir]
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont, ImageStat

W, H = 1320, 2868
PLUM = (0x3B, 0x22, 0x40)
BONE = (0xF1, 0xE9, 0xD8)
SUNFLOWER = (0xF9, 0xC9, 0x3A)
SHADE = (0x1A, 0x10, 0x20)

# (source screenshot, headline, second line or None). The order is the listing's order.
SHOTS = [
    # Dark: Today posts are full-bleed photos in both modes, and this run leads with the school concert.
    ("dark-today", "School dates come back\nbefore the day.", None),
    ("light-away", "Flick up for the next.\nPull down when it's done.", None),
    ("light-box", "Everything you kept,\nand search.", None),
    ("light-dates", "Forward a newsletter.\nEach date is a post.", "With Shoebox Plus, bought once."),
    ("light-clear", "A few a day.\nThen it ends.", None),
]

FONT_CANDIDATES = [
    "/System/Library/Fonts/SFNS.ttf",              # SF Pro, on the Mac runner
    "/System/Library/Fonts/Helvetica.ttc",
    "/usr/share/fonts/opentype/inter/Inter-SemiBold.otf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]


def font(size, weight="Semibold"):
    for path in FONT_CANDIDATES:
        if not os.path.exists(path):
            continue
        try:
            f = ImageFont.truetype(path, size)
        except OSError:
            continue
        try:
            f.set_variation_by_name(weight)
        except Exception:
            pass  # not a variable font, or no such weight: the regular face is fine
        return f
    return ImageFont.load_default(size)


def flat(img):
    """True for a picture that is one color, give or take (the blank screenshot 1.0 shipped with)."""
    stat = ImageStat.Stat(img.convert("L"))
    return stat.stddev[0] < 6


def rounded(img, radius):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, img.size[0] - 1, img.size[1] + radius], radius=radius, fill=255)
    out = Image.new("RGBA", img.size)
    out.paste(img, (0, 0), mask)
    return out


def make(src, headline, second):
    canvas = Image.new("RGB", (W, H), PLUM)
    draw = ImageDraw.Draw(canvas)
    big = font(96, "Semibold")
    top = 150
    draw.multiline_text((W // 2, top), headline, font=big, fill=BONE, anchor="ma", align="center", spacing=18)
    box = draw.multiline_textbbox((W // 2, top), headline, font=big, anchor="ma", align="center", spacing=18)
    y = box[3]
    if second:
        y += 34
        small = font(52, "Medium")
        draw.text((W // 2, y), second, font=small, fill=SUNFLOWER, anchor="ma")
        y = draw.textbbox((W // 2, y), second, font=small, anchor="ma")[3]
    # The phone screen below the words, running off the bottom edge, top corners rounded.
    shot_w = 1100
    shot = src.convert("RGB").resize((shot_w, round(src.height * shot_w / src.width)), Image.LANCZOS)
    shot_top = max(y + 80, 600)
    shot = shot.crop((0, 0, shot_w, min(shot.height, H - shot_top)))
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([(W - shot_w) // 2 - 4, shot_top + 10, (W + shot_w) // 2 + 4, H + 80],
                                              radius=84, fill=SHADE + (150,))
    canvas.paste(shadow, (0, 0), shadow)
    canvas.paste(rounded(shot, 80), ((W - shot_w) // 2, shot_top), rounded(shot, 80))
    return canvas


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "screens"
    out_dir = os.path.join(root, "appstore")
    os.makedirs(out_dir, exist_ok=True)
    problems = []
    made = []
    for i, (name, headline, second) in enumerate(SHOTS, start=1):
        path = os.path.join(root, name + ".png")
        if not os.path.exists(path):
            problems.append(f"{name}: no screenshot")
            continue
        src = Image.open(path)
        if flat(src):
            problems.append(f"{name}: a single flat color")
            continue
        img = make(src, headline, second)
        if img.size != (W, H):
            problems.append(f"{name}: {img.size}, not {W}x{H}")
            continue
        dest = os.path.join(out_dir, f"{i}.png")
        img.save(dest, optimize=True)
        made.append(dest)
    for p in problems:
        print(f"::error::App Store picture {p}")
    print("\n".join(made))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
