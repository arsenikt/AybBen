# -*- coding: utf-8 -*-
"""Сырые картинки Gemini (art_src/) -> игровые ассеты (assets/) в .webp.

    py tools/art/optimize.py            # все ключи
    py tools/art/optimize.py bg_home    # только указанные

Что делает для каждого ключа (префикс -> правило в SPECS):
  * обрезает по центру до нужных пропорций и уменьшает до целевого размера;
  * у ключей из CHROMA вырезает хромакей-зелёный фон (#00FF00) в прозрачность, чистит зелёную кайму
    и обрезает пустые поля;
  * пишет assets/<папка>/<ключ>.webp и удаляет там же старые .png/.jpg с этим ключом.
"""
import os
import sys

from PIL import Image, ImageChops

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "art_src")
DST = os.path.join(ROOT, "assets")

# Ключи с прозрачным фоном: Gemini рисует их на зелёном хромакее.
CHROMA = {"ui_logo", "ui_coin", "ui_chest", "ui_freeze", "ui_fortress", "ui_qte_button", "ui_panel"}

# Доля полей, срезаемых с каждой стороны (объект нарисован с отступом, а в игре должен заполнять рамку).
INSET = {"ui_stone_tile": 0.085, "bgt_mashtots_road": 0.065, "bgt_msho_road": 0.06}  # у двух миниатюр срезается рамка

# (пропорции w:h или None — как есть, максимальная сторона в px, качество webp)
SPECS = {
    "bg_": ((9, 16), 1920, 82),
    "bgt_": ((9, 16), 1600, 80),  # фоны Театра языка
    "th_": (None, 768, 86),       # спрайты Театра языка (хромакей)
    "char_": ((1, 1), 768, 85),
    "meme_": ((1, 1), 768, 84),
    "pop_": ((1, 1), 256, 88),
    "ui_card_frame": ((3, 4), 1200, 86),
    "ui_stone_tile": ((1, 1), 256, 88),
    "ui_logo": (None, 1200, 90),
    "ui_": (None, 512, 90),
}


def spec_for(key):
    for prefix in sorted(SPECS, key=len, reverse=True):  # самое длинное совпадение важнее
        if key.startswith(prefix):
            return SPECS[prefix]
    raise SystemExit("нет правила для %s" % key)


def crop_to(img, ratio):
    if not ratio:
        return img
    w, h = img.size
    rw, rh = ratio
    if w * rh > h * rw:  # слишком широкая
        nw = h * rw // rh
        x = (w - nw) // 2
        return img.crop((x, 0, x + nw, h))
    nh = w * rh // rw
    y = (h - nh) // 2
    return img.crop((0, y, w, y + nh))


def chroma_key(img):
    """Зелёный #00FF00 -> прозрачность с мягкой кромкой и подавлением зелёного ореола."""
    rgb = img.convert("RGB")
    r, g, b = rgb.split()
    max_rb = ImageChops.lighter(r, b)
    greenness = ImageChops.subtract(g, max_rb)  # насколько зелёный доминирует
    alpha = greenness.point(lambda v: 255 if v < 50 else max(0, 255 - (v - 50) * 4))
    # Подавление зелёного отсвета: G не выше max(R,B)+8 по всей картинке (голубой и золото не страдают),
    # а на полупрозрачной кромке — строго не выше max(R,B), чтобы не было салатового ореола.
    g_fixed = ImageChops.darker(g, max_rb.point(lambda v: min(255, v + 8)))
    edge = alpha.point(lambda v: 255 if v < 250 else 0)
    g_fixed = Image.composite(ImageChops.darker(g_fixed, max_rb), g_fixed, edge)
    out = Image.merge("RGBA", (r, g_fixed, b, alpha))
    bbox = alpha.point(lambda v: 255 if v > 16 else 0).getbbox()
    if bbox:
        pad = 8
        bbox = (max(0, bbox[0] - pad), max(0, bbox[1] - pad), min(out.width, bbox[2] + pad),
                min(out.height, bbox[3] + pad))
        out = out.crop(bbox)
    return out


def process(key, path):
    ratio, max_side, quality = spec_for(key)
    img = Image.open(path)
    img.load()
    if key in CHROMA or key.startswith("th_"):
        img = chroma_key(img)
    else:
        img = img.convert("RGB")
        inset = INSET.get(key, 0)
        if inset:
            dx, dy = round(img.width * inset), round(img.height * inset)
            img = img.crop((dx, dy, img.width - dx, img.height - dy))
        img = crop_to(img, ratio)
    scale = max_side / max(img.size)
    if scale < 1:
        img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    folder = os.path.basename(os.path.dirname(path))
    out_dir = os.path.join(DST, folder)
    os.makedirs(out_dir, exist_ok=True)
    for old in os.listdir(out_dir):
        stem, ext = os.path.splitext(old)
        if stem == key and ext.lower() in (".png", ".jpg", ".jpeg", ".webp"):
            os.remove(os.path.join(out_dir, old))
    out = os.path.join(out_dir, key + ".webp")
    img.save(out, "WEBP", quality=quality, method=6)
    print("%-24s %4dx%-4d %4d КБ%s" % (key, img.width, img.height, os.path.getsize(out) // 1024,
                                       "  (альфа)" if img.mode == "RGBA" else ""))


def main():
    only = set(a for a in sys.argv[1:] if not a.startswith("--"))
    done = 0
    for folder in sorted(os.listdir(SRC)) if os.path.isdir(SRC) else []:
        if folder in ("app", "sheets"):  # иконка приложения — make_app_icon.py, листы — slice_sheet.py
            continue
        for name in sorted(os.listdir(os.path.join(SRC, folder))):
            key, ext = os.path.splitext(name)
            if ext.lower() not in (".png", ".jpg", ".jpeg", ".webp"):
                continue
            if only and key not in only:
                continue
            process(key, os.path.join(SRC, folder, name))
            done += 1
    print("готово: %d" % done)


if __name__ == "__main__":
    main()
