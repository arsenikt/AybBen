# -*- coding: utf-8 -*-
"""Контрольный лист: превью готовых ассетов одной папки в одну картинку (для быстрой проверки стиля).

    py tools/art/sheet.py characters out.jpg [--size=256] [--cols=6]
"""
import glob
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) < 2:
        print(__doc__)
        return 2
    size = int(next((a.split("=")[1] for a in sys.argv if a.startswith("--size=")), "256"))
    cols = int(next((a.split("=")[1] for a in sys.argv if a.startswith("--cols=")), "6"))
    files = sorted(glob.glob(os.path.join(ROOT, "assets", args[0], "*.webp")))
    if not files:
        print("пусто")
        return 1
    rows = (len(files) + cols - 1) // cols
    cols = min(cols, len(files))
    sheet = Image.new("RGB", (cols * size, rows * (size + 18)), (40, 30, 50))
    draw = ImageDraw.Draw(sheet)
    for i, f in enumerate(files):
        im = Image.open(f).convert("RGBA")
        im.thumbnail((size, size))
        bg = Image.new("RGBA", im.size, (90, 70, 110, 255))  # фон показывает прозрачность
        bg.alpha_composite(im)
        x, y = (i % cols) * size, (i // cols) * (size + 18)
        sheet.paste(bg.convert("RGB"), (x + (size - im.width) // 2, y + (size - im.height) // 2))
        draw.text((x + 4, y + size + 2), os.path.splitext(os.path.basename(f))[0], fill=(255, 220, 160))
    sheet.save(args[1], quality=85)
    print("%s: %d шт." % (args[1], len(files)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
