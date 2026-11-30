# -*- coding: utf-8 -*-
"""Картинки, звук и данные сайта aybben.doepic.ai из исходников игры.

    py tools/site/build_assets.py

Берёт:  art_src/site/  (картинки Gemini через receiver.py и shots/ — снимки tools/shots),
        assets/        (логотип, иконки разделов, картинки слов, озвучка, курс).
Пишет:  site/img/, site/audio/, site/data.js.
"""
import json
import os
import shutil

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "art_src", "site")
ASSETS = os.path.join(ROOT, "assets")
SITE = os.path.join(ROOT, "site")
IMG = os.path.join(SITE, "img")

# Слова для «попробуйте прямо здесь»: (раздел-файл, армянское слово).
WORDS = ["բարև", "շնորհակալություն", "հաց", "ջուր", "սուրճ", "ծիրան", "նուռ", "տատիկ"]
LETTERS = "ԱԲԳԴԵԶԷԸԹԺԻԼ"


def path(*p):
    full = os.path.join(*p)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    return full


def save(img, name, width=None, quality=84):
    if width and img.width > width:
        img = img.resize((width, round(img.height * width / img.width)), Image.LANCZOS)
    img.save(path(IMG, name), "WEBP", quality=quality, method=6)
    print("%-28s %4dx%-4d %4d КБ" % (name, img.width, img.height, os.path.getsize(path(IMG, name)) // 1024))


def unblue(img):
    """Синий хромакей → прозрачность. Режется только фон, связанный с краем, и крупные «дыры»."""
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    blue = b - np.maximum(r, g)
    key = (blue > 70) & (b > 120)
    labels, n = ndimage.label(key)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    sizes = ndimage.sum_labels(np.ones_like(blue), labels, np.arange(n + 1))
    keep = np.isin(labels, border[border > 0]) | ((sizes > 250)[labels] & key)
    near = ndimage.binary_dilation(keep, iterations=3)
    alpha = np.ones_like(blue)
    alpha[near] = np.clip(1 - (blue[near] - 12) / 90, 0, 1)
    alpha[keep] = 0
    # Синий отсвет на кромке убираем.
    edge = ndimage.binary_dilation(keep, iterations=5)
    b2 = np.where(edge, np.minimum(b, np.maximum(r, g)), b)
    out = np.dstack([r, g, b2, alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def trim(img, pad=8):
    box = img.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()
    if not box:
        return img
    l, t, r, b = box
    return img.crop((max(0, l - pad), max(0, t - pad), min(img.width, r + pad), min(img.height, b + pad)))


def theater():
    """Афиши Театра языка из его фонов (4:5)."""
    for play, key in (("persian", "bgt_persian_court"), ("mashtots", "bgt_mashtots_cell"), ("msho", "bgt_msho_monastery")):
        img = Image.open(os.path.join(ASSETS, "theater", key + ".webp"))
        h = round(img.width * 1.25)
        y = (img.height - h) // 2
        save(img.crop((0, y, img.width, y + h)), "theater-%s.webp" % play, 520, 82)


def art():
    hero = Image.open(os.path.join(SRC, "hero.jpg")).convert("RGB")
    save(hero, "hero.webp", quality=82)
    save(trim(unblue(Image.open(os.path.join(SRC, "crew.jpg")))), "crew.webp", 1100, 86)

    sheet = unblue(Image.open(os.path.join(SRC, "objects.jpg")))
    w, h = sheet.width // 2, sheet.height // 2
    for i, name in enumerate(["cards", "book", "voice", "trophy"]):
        x, y = (i % 2) * w, (i // 2) * h
        save(trim(sheet.crop((x, y, x + w, y + h))), "feat-%s.webp" % name, 420, 88)

    save(trim(Image.open(os.path.join(ASSETS, "ui", "ui_logo.webp")).convert("RGBA")), "logo.webp", 720, 90)

    icon = Image.open(os.path.join(ROOT, "art_src", "app", "app_icon.jpg")).convert("RGB")
    for px, name in [(512, "icon-512.png"), (180, "apple-touch-icon.png"), (48, "favicon.png")]:
        icon.resize((px, px), Image.LANCZOS).save(path(IMG, name), optimize=True)

    # Превью ссылки 1200×630: панорама и логотип.
    og = hero.resize((1200, round(hero.height * 1200 / hero.width)), Image.LANCZOS)
    top = (og.height - 630) // 2
    og = og.crop((0, top, 1200, top + 630)).convert("RGBA")
    shade = Image.new("RGBA", og.size, (0, 0, 0, 0))
    ImageDraw.Draw(shade).ellipse((260, -40, 940, 440), fill=(30, 12, 40, 120))
    from PIL import ImageFilter

    og.alpha_composite(shade.filter(ImageFilter.GaussianBlur(70)))
    logo = Image.open(path(IMG, "logo.webp")).convert("RGBA")
    logo = logo.resize((620, round(logo.height * 620 / logo.width)), Image.LANCZOS)
    og.alpha_composite(logo, ((1200 - logo.width) // 2, 40))
    og.convert("RGB").save(path(IMG, "social.jpg"), quality=86)

    shots = os.path.join(SRC, "shots")
    for f in sorted(os.listdir(shots)):
        if f.endswith(".png"):
            save(Image.open(os.path.join(shots, f)).convert("RGB"), "screens/%s.webp" % f[:-4], 430, 82)


def fnv(text):
    """Тот же ключ и хеш, что в lib/core/audio/voice.dart."""
    import re

    s = re.sub(r"\s+", " ", re.sub(r"[^ա-և՛՜՞\s]", " ", text.lower())).strip()
    parts = s.split(" ")
    if len(parts) == 2 and parts[0] == parts[1]:
        s = parts[0]
    h = 0x811C9DC5
    for byte in s.encode("utf-8"):
        h = ((h ^ byte) * 0x01000193) & 0xFFFFFFFF
    return "%08x" % h


def clip(text):
    folder = os.path.join(ASSETS, "voice", "f")
    for ext in (".mp3", ".ogg", ".m4a", ".wav"):
        src = os.path.join(folder, fnv(text) + ext)
        if os.path.exists(src):
            shutil.copyfile(src, path(SITE, "audio", fnv(text) + ext))
            return "audio/" + fnv(text) + ext
    raise SystemExit("нет озвучки для " + text)


def emoji_key(emoji):
    return "ico_w_" + "_".join("%x" % ord(c) for c in emoji if ord(c) != 0xFE0F)


def data():
    course = os.path.join(ASSETS, "data", "course")
    with open(os.path.join(course, "index.json"), encoding="utf-8") as f:
        files = json.load(f)["sections"]
    sections, words = [], {}
    for name in files:
        with open(os.path.join(course, name), encoding="utf-8") as f:
            s = json.load(f)
        icon = "ico_s_%s" % s["id"]
        shutil.copyfile(os.path.join(ASSETS, "icons", icon + ".webp"), path(IMG, "sec", s["id"] + ".webp"))
        sections.append({
            "id": s["id"], "ru": s["title"], "en": s["title_en"],
            "dru": s["subtitle"], "den": s["subtitle_en"], "n": len(s["units"]),
        })
        for u in s["units"]:
            for w in u.get("words", []):
                words.setdefault(w["hy"], w)
    picked = []
    for i, hy in enumerate(WORDS):
        w = words[hy]
        picked.append({"hy": hy, "tr": w["tr"], "ru": w["ru"], "en": w["en"], "e": w.get("e", ""), "a": clip(hy)})
    letters = [{"hy": c, "a": clip(c)} for c in LETTERS]
    with open(path(SITE, "data.js"), "w", encoding="utf-8", newline="\n") as f:
        f.write("// Создано tools/site/build_assets.py из курса игры.\n")
        f.write("const SECTIONS=%s;\n" % json.dumps(sections, ensure_ascii=False))
        f.write("const WORDS=%s;\n" % json.dumps(picked, ensure_ascii=False))
        f.write("const LETTERS=%s;\n" % json.dumps(letters, ensure_ascii=False))
    print("data.js: %d разделов, %d слов, %d букв" % (len(sections), len(picked), len(letters)))


if __name__ == "__main__":
    art()
    theater()
    data()
