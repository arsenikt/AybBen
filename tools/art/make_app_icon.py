# -*- coding: utf-8 -*-
"""Иконка приложения из art_src/app/app_icon.* -> Android mipmap + Windows .ico + iOS AppIcon.

    py tools/art/make_app_icon.py

Android: android/app/src/main/res/mipmap-*/ic_launcher.png (квадрат, для Android < 8).
Android 8+: адаптивная иконка (mipmap-anydpi-v26 + ic_launcher_background.png) — картинка на весь слой 108dp,
лаунчер сам вырезает из неё свою форму. Без неё лаунчер вписывает квадрат в белую подложку.
Windows: windows/runner/resources/app_icon.ico (16–256 px).
"""
import glob
import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ANDROID = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
ADAPTIVE_ART = 100 / 108  # доля слоя под картинку: чтобы гранат не обрезался круглой маской
ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@android:color/transparent" />
</adaptive-icon>
"""
ICO_SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]


def adaptive_layer(img, px):
    """Картинка по центру слоя px*px; узкие поля по краям — растянутые крайние пиксели."""
    pad = round(px * (1 - ADAPTIVE_ART) / 2)
    inner = px - 2 * pad
    art = img.resize((inner, inner), Image.LANCZOS)
    layer = Image.new("RGB", (px, px))
    xs = ((0, pad, 0, 1), (pad, inner, 0, inner), (pad + inner, pad, inner - 1, 1))
    for x, w, sx, sw in xs:
        for y, h, sy, sh in xs:
            layer.paste(art.resize((w, h), Image.NEAREST, box=(sx, sy, sx + sw, sy + sh)), (x, y))
    return layer


def main():
    src = sorted(glob.glob(os.path.join(ROOT, "art_src", "app", "app_icon.*")))
    if not src:
        print("нет art_src/app/app_icon.* (сгенерируй в Gemini и собери assemble_b64.py app_icon ...)")
        return 1
    img = Image.open(src[0]).convert("RGB")
    side = min(img.size)
    img = img.crop(((img.width - side) // 2, (img.height - side) // 2,
                    (img.width + side) // 2, (img.height + side) // 2))

    res = os.path.join(ROOT, "android", "app", "src", "main", "res")
    for density, px in ANDROID.items():
        out = os.path.join(res, "mipmap-" + density, "ic_launcher.png")
        if os.path.isdir(os.path.dirname(out)):
            img.resize((px, px), Image.LANCZOS).save(out, optimize=True)
            adaptive_layer(img, px * 108 // 48).save(
                os.path.join(os.path.dirname(out), "ic_launcher_background.png"), optimize=True)
            print("android %-8s %3d px" % (density, px))
    anydpi = os.path.join(res, "mipmap-anydpi-v26")
    if os.path.isdir(res):
        os.makedirs(anydpi, exist_ok=True)
        with open(os.path.join(anydpi, "ic_launcher.xml"), "w", encoding="utf-8", newline="\n") as f:
            f.write(ADAPTIVE_XML)

    ico = os.path.join(ROOT, "windows", "runner", "resources", "app_icon.ico")
    if os.path.isdir(os.path.dirname(ico)):
        img.resize((256, 256), Image.LANCZOS).save(ico, sizes=ICO_SIZES)
        print("windows app_icon.ico")
    icons = os.path.join(ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")
    if os.path.isdir(icons):
        with open(os.path.join(icons, "Contents.json"), encoding="utf-8") as f:
            entries = json.load(f)["images"]
        for e in entries:
            px = round(float(e["size"].split("x")[0]) * int(e["scale"][0]))
            img.resize((px, px), Image.LANCZOS).save(os.path.join(icons, e["filename"]), optimize=True)
        print("ios %d icons" % len(entries))
    return 0


if __name__ == "__main__":
    sys.exit(main())
