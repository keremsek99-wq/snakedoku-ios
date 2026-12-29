#!/usr/bin/env python3
"""Draft App Store screenshots 1-3 for Purl's search card (search-card draft, 29.12.2026).

The first three portrait screenshots are what the App Store search result shows next to the
icon, title and subtitle. These three are built to be read at that size: one short headline,
one big visual from the game, and a yarn thread that runs across all three frames so they read
as one strip.

Inputs are CI screenshots (the build workflow publishes them to ci-screenshots-<ref>, full size
under full/). Fonts are open-licensed stand-ins for the app's system fonts: Fraunces (OFL) for
New York, Nunito (OFL) for SF Rounded. They are downloaded from github.com/google/fonts if missing.

    python3 store/tools/search_card.py --shots <ci-screenshots checkout>/full --out store/screenshots/search-card-draft

Output: <out>/<lang>/0N-*.png at 1320 x 2868 (6.9" iPhone), plus <out>/review/card-preview-<lang>.png
(how the three sit in a search result; not for upload).
Every claim in COPY must stay true in the app; see store/aso-search-card-draft.md.
"""
import argparse
import math
import os
import urllib.request

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1320, 2868
SS = 2  # shapes and text are drawn at 2x, then scaled down, for smooth edges

TERRA_TOP = (0xCF, 0x5E, 0x45)
TERRA_BOTTOM = (0xBF, 0x4D, 0x36)
TERRA_DARK = (0x9C, 0x3E, 0x2B)
CREAM = (0xFF, 0xF8, 0xEC)
PAPER = (0xF7, 0xF1, 0xE6)
LINEN = (0xE9, 0xDC, 0xC6)
MUSTARD = (0xD9, 0xA4, 0x41)
MUSTARD_DARK = (0xA8, 0x7A, 0x22)
BUTTON_TEXT = (0x3A, 0x2A, 0x12)
NEEDLE = (0x9A, 0xA3, 0xAD)

FONT_SOURCES = {
    "Fraunces[SOFT,WONK,opsz,wght].ttf":
        "https://raw.githubusercontent.com/google/fonts/main/ofl/fraunces/Fraunces%5BSOFT,WONK,opsz,wght%5D.ttf",
    "Nunito[wght].ttf":
        "https://raw.githubusercontent.com/google/fonts/main/ofl/nunito/Nunito%5Bwght%5D.ttf",
}

# Crops from the CI screenshots (1320 x 2868), found by where the paper background ends.
CROPS = {
    "board": ("18-midway.png", (60, 910, 1260, 2110)),       # Level 64, half sewn, Purl's head on the line
    "patch": ("05-patch.png", (60, 678, 1260, 1878)),         # the same board finished: a quilt patch
    "home": ("{home}", (0, 360, 1320, 2290)),                 # today's patch card + the chapter quilt
}

# Headline lines, sub line, chip. "{badges}" in a headline draws 1 -> 2 -> 3 as in-game buttons.
COPY = {
    "en": {
        "home": "01-home.png",
        "frames": [
            (["Connect", "{badges}"], "Fill every hole with one line", "Every puzzle has one solution"),
            (["Each solve", "sews a quilt"], "Your patches fill Nine's quilt", "10 quilts tell Nine's story"),
            (["A new puzzle", "every day"], "Keep your daily streak going", "1,000+ levels · Plays offline"),
        ],
        "names": ["01-connect", "02-quilt", "03-daily"],
    },
    "tr": {
        "home": "l10n-tr-01-home.png",
        "frames": [
            (["Sırayla bağla", "{badges}"], "Tek çizgiyle her deliği doldur", "Her bulmacanın tek çözümü var"),
            (["Her çözüm", "bir yama olur"], "Yamalar Nine'nin yorganını doldurur", "10 yorgan Nine'nin hikâyesini anlatır"),
            (["Her gün yeni", "bir bulmaca"], "Günlük serini koru", "1.000+ seviye · İnternetsiz oynanır"),
        ],
        "names": ["01-bagla", "02-yorgan", "03-gunluk"],
    },
}

# Vertical layout (1x pixels).
HEAD_TOP = 190
HEAD_LINE = 200
HEAD_SIZE = 186
SUB_Y = 660
SUB_SIZE = 64
VISUAL_TOP, VISUAL_BOTTOM = 790, 2180
CHIP_Y = 2250
THREAD_Y, THREAD_AMP, THREAD_PERIOD = 2560, 34, 660   # period divides W, so frames join


def fonts(folder):
    os.makedirs(folder, exist_ok=True)
    for name, url in FONT_SOURCES.items():
        path = os.path.join(folder, name)
        if not os.path.exists(path):
            urllib.request.urlretrieve(url, path)
    out = {}
    for key, src, loc in [("head", "Fraunces[SOFT,WONK,opsz,wght].ttf", {"wght": 700, "opsz": 96, "SOFT": 50, "WONK": 0}),
                          ("ui", "Nunito[wght].ttf", {"wght": 800})]:
        path = os.path.join(folder, f"{key}-static.ttf")
        if not os.path.exists(path):
            instantiateVariableFont(TTFont(os.path.join(folder, src)), loc).save(path)
        out[key] = path
    return out


def font(path, size):
    return ImageFont.truetype(path, size * SS)


def fit(draw, text, path, size, max_width):
    """Largest size up to `size` at which `text` fits in max_width (1x pixels)."""
    while size > 20:
        f = font(path, size)
        if draw.textlength(text, font=f) <= max_width * SS:
            return f
        size -= 2
    return font(path, size)


def background():
    img = Image.new("RGB", (W * SS, H * SS))
    px = ImageDraw.Draw(img)
    for y in range(H * SS):
        t = y / (H * SS - 1)
        c = tuple(round(a + (b - a) * t) for a, b in zip(TERRA_TOP, TERRA_BOTTOM))
        px.line([(0, y), (W * SS, y)], fill=c)
    return img


def thread(draw, last):
    """Cream yarn across the bottom; same height and phase at both edges of every frame."""
    pts = []
    end = 1080 if last else W + 2
    for x in range(-2, end + 1, 2):
        y = THREAD_Y + THREAD_AMP * math.sin(2 * math.pi * x / THREAD_PERIOD)
        pts.append((x * SS, y * SS))
    draw.line(pts, fill=CREAM, width=24 * SS, joint="curve")
    # running stitch on the yarn
    for i in range(0, len(pts) - 12, 20):
        draw.line(pts[i:i + 10], fill=LINEN, width=6 * SS)
    if last:  # the thread ends in a knot
        x, y = pts[-1]
        r = 30 * SS
        draw.ellipse((x - r, y - r, x + r, y + r), fill=CREAM)
        draw.arc((x - r * 0.55, y - r * 0.55, x + r * 0.55, y + r * 0.55), 200, 520, fill=LINEN, width=6 * SS)


def badges(draw, ui_path, cy):
    """1 -> 2 -> 3 drawn like the game's mustard buttons."""
    r = 82
    gap = 330
    xs = [W / 2 - gap, W / 2, W / 2 + gap]
    f = font(ui_path, 104)
    for i, x in enumerate(xs):
        draw.ellipse(((x - r) * SS, (cy - r + 9) * SS, (x + r) * SS, (cy + r + 9) * SS), fill=MUSTARD_DARK)
        draw.ellipse(((x - r) * SS, (cy - r) * SS, (x + r) * SS, (cy + r) * SS), fill=MUSTARD)
        draw.text((x * SS, cy * SS + 4 * SS), str(i + 1), font=f, fill=BUTTON_TEXT, anchor="mm")
        if i < 2:  # arrow as a shape: the fonts have no arrow glyph
            ax0, ax1 = x + r + 34, x + gap - r - 34
            draw.line((ax0 * SS, cy * SS, (ax1 - 18) * SS, cy * SS), fill=CREAM, width=16 * SS)
            draw.polygon([((ax1 - 34) * SS, (cy - 28) * SS), (ax1 * SS, cy * SS), ((ax1 - 34) * SS, (cy + 28) * SS)], fill=CREAM)


def chip(draw, text, ui_path, y):
    f = fit(draw, text, ui_path, 50, 1080)
    w = draw.textlength(text, font=f) / SS
    pad_x, h = 46, 96
    x0, x1 = (W - w) / 2 - pad_x, (W + w) / 2 + pad_x
    draw.rounded_rectangle((x0 * SS, y * SS, x1 * SS, (y + h) * SS), radius=h / 2 * SS, fill=CREAM)
    draw.text((W / 2 * SS, (y + h / 2) * SS + 2 * SS), text, font=f, fill=TERRA_DARK, anchor="mm")


def card(base, src, box, max_w, max_h, top, bottom, radius=56):
    """Pastes a crop on the frame as a rounded card with a soft shadow, centred in [top, bottom]."""
    crop = Image.open(src).convert("RGB").crop(box)
    scale = min(max_w / crop.width, max_h / crop.height)
    w, h = round(crop.width * scale), round(crop.height * scale)
    crop = crop.resize((w, h), Image.LANCZOS)
    pad = 22
    cw, ch = w + 2 * pad, h + 2 * pad
    x = (W - cw) // 2
    y = top + (bottom - top - ch) // 2
    shadow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shadow).rounded_rectangle((x, y + 26, x + cw, y + ch + 26), radius=radius, fill=110)
    shadow = shadow.filter(ImageFilter.GaussianBlur(34))
    base.paste(Image.new("RGB", (W, H), TERRA_DARK), (0, 0), shadow)
    mask = Image.new("L", (cw * SS, ch * SS), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, cw * SS, ch * SS), radius=radius * SS, fill=255)
    mask = mask.resize((cw, ch), Image.LANCZOS)
    panel = Image.new("RGB", (cw, ch), PAPER)
    panel.paste(crop, (pad, pad))
    base.paste(panel, (x, y), mask)


def frame(lang, i, spec, shots, fpaths, home_file):
    heads, sub, chip_text = spec
    img = background()
    d = ImageDraw.Draw(img)
    y = HEAD_TOP
    for line in heads:
        if line == "{badges}":
            badges(d, fpaths["ui"], y + 104)
        else:
            f = fit(d, line, fpaths["head"], HEAD_SIZE, 1200)
            d.text((W / 2 * SS, y * SS), line, font=f, fill=CREAM, anchor="ma")
        y += HEAD_LINE
    f = fit(d, sub, fpaths["ui"], SUB_SIZE, 1200)
    d.text((W / 2 * SS, SUB_Y * SS), sub, font=f, fill=CREAM, anchor="ma")
    chip(d, chip_text, fpaths["ui"], CHIP_Y)
    thread(d, last=(i == 2))
    out = img.resize((W, H), Image.LANCZOS)
    key = ["board", "patch", "home"][i]
    name, box = CROPS[key]
    src = os.path.join(shots, name.format(home=home_file))
    if key == "home":
        card(out, src, box, 1100, VISUAL_BOTTOM - VISUAL_TOP - 44, VISUAL_TOP, VISUAL_BOTTOM)
    else:
        card(out, src, box, 1240, VISUAL_BOTTOM - VISUAL_TOP - 44, VISUAL_TOP, VISUAL_BOTTOM)
    return out


def preview(frames, icon, title, subtitle, fpaths, path):
    """How the three frames sit in a search result (iPhone, light mode), at 3x of 390 pt."""
    pw = 1170
    margin = 48
    gap = 24
    tw = (pw - 2 * margin - 2 * gap) // 3
    th = round(tw * H / W)
    ph = 330 + th + 60
    img = Image.new("RGB", (pw, ph), (255, 255, 255))
    ic = Image.open(icon).convert("RGB").resize((192, 192), Image.LANCZOS)
    m = Image.new("L", (192 * 2, 192 * 2), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, 384, 384), radius=86, fill=255)
    img.paste(ic, (margin, 60), m.resize((192, 192), Image.LANCZOS))
    d = ImageDraw.Draw(img)
    d.text((margin + 228, 92), title, font=ImageFont.truetype(fpaths["ui"], 50), fill=(0, 0, 0))
    d.text((margin + 228, 160), subtitle, font=ImageFont.truetype(fpaths["ui"], 40), fill=(110, 110, 115))
    for k, fr in enumerate(frames):
        t = fr.resize((tw, th), Image.LANCZOS)
        mk = Image.new("L", (tw, th), 0)
        ImageDraw.Draw(mk).rounded_rectangle((0, 0, tw, th), radius=36, fill=255)
        img.paste(t, (margin + k * (tw + gap), 300), mk)
    img.save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shots", required=True, help="CI screenshots, full size (ci-screenshots-<ref>/full)")
    ap.add_argument("--out", default="store/screenshots/search-card-draft")
    ap.add_argument("--fonts", default=os.path.expanduser("~/.cache/purl-fonts"))
    ap.add_argument("--icon", default="Snakedoku/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")
    args = ap.parse_args()
    fpaths = fonts(args.fonts)
    titles = {"en": ("Purl: Number Path Puzzle", "Connect numbers, sew a quilt"),
              "tr": ("Purl: Sayı Yolu Bulmacası", "Sayıları bağla, yorganı dik")}
    for lang, spec in COPY.items():
        folder = os.path.join(args.out, lang)
        os.makedirs(folder, exist_ok=True)
        frames = []
        for i, fs in enumerate(spec["frames"]):
            fr = frame(lang, i, fs, args.shots, fpaths, spec["home"])
            fr.save(os.path.join(folder, f"{spec['names'][i]}-{lang}.png"))
            frames.append(fr)
        os.makedirs(os.path.join(args.out, "review"), exist_ok=True)
        preview(frames, args.icon, *titles[lang], fpaths, os.path.join(args.out, "review", f"card-preview-{lang}.png"))
        print("wrote", folder)


if __name__ == "__main__":
    main()
