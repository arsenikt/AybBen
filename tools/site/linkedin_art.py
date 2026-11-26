# -*- coding: utf-8 -*-
"""Картинки 1200×1500 для постов LinkedIn из графики Gemini и настоящих снимков игры.

    py tools/site/linkedin_art.py     ->  docs/linkedin/aybben-{ru,en}.png
"""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
IMG = os.path.join(ROOT, "site", "img")
SHOTS = os.path.join(ROOT, "art_src", "site", "shots")
OUT = os.path.join(ROOT, "docs", "linkedin")
W, H = 1200, 1500
GOLD, CREAM, PLUM = (255, 203, 82), (255, 244, 230), (28, 15, 36)

TEXT = {
    "ru": (["Армянский,", "который хочется учить"], "605 мини-игр · озвучка · словарь · без рекламы",
           "Android  ·  Windows"),
    "en": (["Armenian you will", "actually want to learn"], "605 mini-games · audio · dictionary · no ads",
           "Android  ·  Windows"),
}


def font(size, black=True):
    return ImageFont.truetype("C:/Windows/Fonts/" + ("seguibl.ttf" if black else "seguisb.ttf"), size)


def load(name, width):
    im = Image.open(os.path.join(IMG, name)).convert("RGBA")
    return im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)


def shadow(canvas, layer, xy, blur=26, alpha=150):
    s = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    a = layer.getchannel("A").point(lambda v: v * alpha // 255)
    s.paste((8, 2, 14, 255), (xy[0], xy[1] + 18), a)
    canvas.alpha_composite(s.filter(ImageFilter.GaussianBlur(blur)))
    canvas.alpha_composite(layer, xy)


def phone(path, width, angle):
    shot = Image.open(path).convert("RGBA")
    shot = shot.resize((width, round(shot.height * width / shot.width)), Image.LANCZOS)
    pad, radius = 11, 46
    body = Image.new("RGBA", (shot.width + 2 * pad, shot.height + 2 * pad), (0, 0, 0, 0))
    ImageDraw.Draw(body).rounded_rectangle((0, 0, body.width - 1, body.height - 1), radius, fill=(16, 7, 22, 255),
                                           outline=(255, 203, 82, 150), width=2)
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, shot.width - 1, shot.height - 1), radius - pad, fill=255)
    body.paste(shot, (pad, pad), mask)
    return body.rotate(angle, Image.BICUBIC, expand=True)


def make(lang):
    title, sub, platforms = TEXT[lang]
    hero = Image.open(os.path.join(IMG, "hero.webp")).convert("RGBA")
    hero = hero.resize((round(hero.width * 820 / hero.height), 820), Image.LANCZOS)
    canvas = Image.new("RGBA", (W, H), PLUM + (255,))
    canvas.alpha_composite(hero.crop(((hero.width - W) // 2, 0, (hero.width + W) // 2, 820)))
    # Панорама плавно уходит в тёмный фон.
    fade = Image.new("L", (1, H))
    for y in range(H):
        fade.putpixel((0, y), int(255 * min(1, 0.22 + max(0, y - 240) / 520)))
    dark = Image.new("RGBA", (W, H), PLUM + (0,))
    dark.putalpha(fade.resize((W, H)))
    canvas.alpha_composite(dark)

    logo = load("logo.webp", 560)
    shadow(canvas, logo, ((W - logo.width) // 2, 40))
    d = ImageDraw.Draw(canvas)
    y = 318
    for i, line in enumerate(title):
        d.text((W // 2, y), line, font=font(74), fill=CREAM if i == 0 else GOLD, anchor="ma",
               stroke_width=3, stroke_fill=PLUM)
        y += 88
    d.text((W // 2, y + 20), sub, font=font(34, False), fill=CREAM, anchor="ma", stroke_width=2, stroke_fill=PLUM)

    for name, angle, x, top in [("unit", 7, 62, 660), ("deck", -7, 760, 660), ("home", 0, 411, 590)]:
        p = phone(os.path.join(SHOTS, "%s_%s.png" % (lang, name)), 356 if angle == 0 else 330, angle)
        shadow(canvas, p, (x, top))

    # Нижняя плашка: платформы и адрес.
    bar = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    b = ImageDraw.Draw(bar)
    for y in range(1230, H):
        b.line((0, y, W, y), fill=PLUM + (min(255, int((y - 1230) * 2.4)),))
    canvas.alpha_composite(bar)
    d = ImageDraw.Draw(canvas)
    d.text((W // 2, 1346), platforms, font=font(32, False), fill=CREAM, anchor="mm")
    f = font(46)
    wide = d.textlength("aybben.doepic.ai", font=f) + 100
    d.rounded_rectangle((W / 2 - wide / 2, 1384, W / 2 + wide / 2, 1470), 43, fill=GOLD)
    d.text((W // 2, 1425), "aybben.doepic.ai", font=f, fill=(58, 24, 64), anchor="mm")

    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "aybben-%s.png" % lang)
    canvas.convert("RGB").save(path, optimize=True)
    print(path, os.path.getsize(path) // 1024, "KB")


if __name__ == "__main__":
    for lang in TEXT:
        make(lang)


PERSONAL = {
    "ru": ["Учите армянский", "играя"],
    "en": ["Learn Armenian", "the fun way"],
}


def personal(lang):
    """Пост от разработчика: персонажи крупно и один настоящий экран."""
    title = PERSONAL[lang]
    side = 1200
    hero = load("hero.webp", round(1376 * side / 768))
    hero = hero.resize((round(hero.width * side / hero.height), side), Image.LANCZOS)
    canvas = hero.crop(((hero.width - side) // 2, 0, (hero.width + side) // 2, side))
    shade = Image.new("L", (1, side))
    for y in range(side):
        shade.putpixel((0, y), int(255 * (0.5 + 0.4 * max(0, (y - 600) / 600))))
    dark = Image.new("RGBA", (side, side), PLUM + (0,))
    dark.putalpha(shade.resize((side, side)))
    canvas.alpha_composite(dark)
    d = ImageDraw.Draw(canvas)
    y = 62
    for i, line in enumerate(title):
        d.text((side // 2, y), line, font=font(76), fill=CREAM if i == 0 else GOLD, anchor="ma",
               stroke_width=3, stroke_fill=PLUM)
        y += 92
    shadow(canvas, phone(os.path.join(SHOTS, "%s_home.png" % lang), 340, -5), (770, 350))
    crew = load("crew.webp", 830)
    shadow(canvas, crew, (-10, side - crew.height - 120))
    logo = load("logo.webp", 330)
    bar = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    b = ImageDraw.Draw(bar)
    for y in range(990, side):
        b.line((0, y, side, y), fill=PLUM + (min(255, int((y - 990) * 3)),))
    canvas.alpha_composite(bar)
    shadow(canvas, logo, (50, 1035))
    d = ImageDraw.Draw(canvas)
    f = font(42)
    wide = d.textlength("aybben.doepic.ai", font=f) + 80
    d.rounded_rectangle((side - 60 - wide, 1078, side - 60, 1162), 42, fill=GOLD)
    d.text((side - 60 - wide / 2, 1118), "aybben.doepic.ai", font=f, fill=(58, 24, 64), anchor="mm")
    path = os.path.join(OUT, "aybben-me-%s.png" % lang)
    canvas.convert("RGB").save(path, optimize=True)
    print(path)


if __name__ == "__main__":
    for lang in PERSONAL:
        personal(lang)
