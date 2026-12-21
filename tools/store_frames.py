#!/usr/bin/env python3
"""Ham simülatör görüntülerinden başlıklı App Store görüntüleri üretir.

Kullanım: store_frames.py <ham klasör> <çıktı klasörü>
Ham dosyalar: iphone-1-okuma.png … ipad-5-deneme.png (screenshots iş akışından).
Çıktı ham görüntüyle aynı boyuttadır (iPhone 1320×2868, iPad 2064×2752); PNG, alfa kanalsız.
"""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

CAPTIONS = {
    "1-okuma": ("Her gün bir akademik paragraf", "Kelimeye dokun, anlamı ve kalıbı açılsın"),
    "2-bolum": ("Sağlık, Fen, Sosyal ve YDS", "Alanına göre ayrı kelime listeleri"),
    "3-bugun": ("Sınav tarihine göre günlük plan", "Her gün kaç kelime çalışacağın hazır"),
    "4-tekrar": ("1-3-7-14-30 günde tekrar", "Unuttuğun kelime yeniden karşına çıkar"),
    "5-deneme": ("80 soruluk deneme sınavı", "Hesap yok, reklam yok, internetsiz"),
}
BG = (28, 84, 143)
INK = (255, 255, 255)
SUB = (214, 228, 245)
FONT_DIR = pathlib.Path("/usr/share/fonts/opentype/inter")


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_DIR / name), size)


def wrap(draw: ImageDraw.ImageDraw, text: str, f: ImageFont.FreeTypeFont, width: int) -> list[str]:
    lines, line = [], ""
    for word in text.split():
        trial = f"{line} {word}".strip()
        if draw.textlength(trial, font=f) <= width or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    lines.append(line)
    if len(lines) == 2:
        # İki satırı dengele: tek kelimelik ikinci satır kalmasın.
        words = text.split()
        best = min(range(1, len(words)), key=lambda i: max(
            draw.textlength(" ".join(words[:i]), font=f), draw.textlength(" ".join(words[i:]), font=f)))
        lines = [" ".join(words[:best]), " ".join(words[best:])]
    return lines


def frame(raw: pathlib.Path, out: pathlib.Path, title: str, subtitle: str) -> None:
    shot = Image.open(raw).convert("RGB")
    W, H = shot.size
    ipad = W / H > 0.6
    canvas = Image.new("RGB", (W, H), BG)
    draw = ImageDraw.Draw(canvas)

    margin = int(W * 0.08)
    title_font = font("InterDisplay-Bold.otf", int(W * (0.058 if ipad else 0.082)))
    sub_font = font("Inter-Medium.otf", int(W * (0.030 if ipad else 0.042)))
    y = int(H * 0.055)
    for line in wrap(draw, title, title_font, W - 2 * margin):
        w = draw.textlength(line, font=title_font)
        draw.text(((W - w) / 2, y), line, font=title_font, fill=INK)
        y += int(title_font.size * 1.12)
    y += int(sub_font.size * 0.45)
    for line in wrap(draw, subtitle, sub_font, W - 2 * margin):
        w = draw.textlength(line, font=sub_font)
        draw.text(((W - w) / 2, y), line, font=sub_font, fill=SUB)
        y += int(sub_font.size * 1.3)
    top = y + int(H * 0.035)

    # Görüntü: genişliğin %84'ü, alttan taşar; köşeler yuvarlak, yumuşak gölge.
    scale = (W * (0.80 if ipad else 0.84)) / W
    sw, sh = int(W * scale), int(H * scale)
    small = shot.resize((sw, sh), Image.LANCZOS)
    radius = int(sw * (0.035 if ipad else 0.085))
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw - 1, sh - 1), radius=radius, fill=255)
    x = (W - sw) // 2

    shadow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shadow).rounded_rectangle((x, top + 18, x + sw, top + sh + 18), radius=radius, fill=110)
    shadow = shadow.filter(ImageFilter.GaussianBlur(28))
    canvas.paste(Image.new("RGB", (W, H), (10, 30, 60)), (0, 0), shadow)

    border = int(W * 0.006)
    edge = Image.new("L", (sw + 2 * border, sh + 2 * border), 0)
    ImageDraw.Draw(edge).rounded_rectangle((0, 0, sw + 2 * border - 1, sh + 2 * border - 1), radius=radius + border, fill=255)
    canvas.paste(Image.new("RGB", edge.size, (14, 44, 80)), (x - border, top - border), edge)
    canvas.paste(small, (x, top), mask)
    canvas.save(out, "PNG")


def main() -> None:
    src, dst = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    dst.mkdir(parents=True, exist_ok=True)
    for raw in sorted(src.glob("*.png")):
        device, key = raw.stem.split("-", 1)
        if key not in CAPTIONS:
            continue
        frame(raw, dst / raw.name, *CAPTIONS[key])
        print(dst / raw.name)


if __name__ == "__main__":
    main()
