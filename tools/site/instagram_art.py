# -*- coding: utf-8 -*-
"""Карусель 1080×1350 для Instagram: сцены из Gemini, настоящие фразы из курса и снимки игры.

    py tools/site/instagram_art.py     ->  docs/instagram/aybben-1.jpg … aybben-6.jpg
"""
import os

from PIL import Image, ImageDraw, ImageFilter

from linkedin_art import CREAM, GOLD, IMG, PLUM, ROOT, SHOTS, font, load, phone, shadow

RAW = os.path.join(ROOT, "art_src", "site")
OUT = os.path.join(ROOT, "docs", "instagram")
W, H = 1080, 1350
INK = (58, 24, 64)
GREEN = (118, 214, 140)


def scene(name, top_cut=1.0):
    """Картинка на весь слайд; лишнюю высоту срезаем в основном сверху."""
    im = Image.open(os.path.join(RAW, name)).convert("RGBA")
    k = max(W / im.width, H / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    x, y = (im.width - W) // 2, round((im.height - H) * top_cut)
    return im.crop((x, y, x + W, y + H))


def raised(name, up):
    """Сцена, поднятая на up пикселей: герои над вариантами ответов, низ уходит в фон."""
    im = scene(name, 0.5) if up == 0 else Image.open(os.path.join(RAW, name)).convert("RGBA")
    if up == 0:
        return im
    im = im.resize((W, round(im.height * W / im.width)), Image.LANCZOS)
    end = im.height - up
    fade = Image.new("L", (1, im.height), 255)
    for y in range(im.height - 150, im.height):
        fade.putpixel((0, y), round(255 * (im.height - 1 - y) / 150))
    im.putalpha(fade.resize(im.size))
    c = Image.new("RGBA", (W, max(H, end)), PLUM + (255,))
    c.alpha_composite(im.crop((0, up, W, im.height)))
    return c.crop((0, 0, W, H))


def gradient(canvas, stops):
    """Затемнение по высоте: stops — список (y, прозрачность 0..255)."""
    col = Image.new("L", (1, H), 0)
    for (y0, a0), (y1, a1) in zip(stops, stops[1:]):
        for y in range(y0, y1):
            col.putpixel((0, y), round(a0 + (a1 - a0) * (y - y0) / (y1 - y0)))
    layer = Image.new("RGBA", (W, H), PLUM + (0,))
    layer.putalpha(col.resize((W, H)))
    canvas.alpha_composite(layer)


def text(d, y, s, size, fill=CREAM, black=True, x=W // 2, anchor="ma"):
    while d.textlength(s, font=font(size, black)) > W - 110:
        size -= 2
    d.text((x, y), s, font=font(size, black), fill=fill, anchor=anchor, stroke_width=3, stroke_fill=PLUM)


def box(canvas, rect, fill, radius=34, outline=None):
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle(rect, radius, fill=fill, outline=outline, width=3)
    canvas.alpha_composite(layer)


def pill(canvas, y, s, size=40, fill=GOLD, ink=INK):
    f = font(size)
    wide = ImageDraw.Draw(canvas).textlength(s, font=f) + 90
    box(canvas, (W / 2 - wide / 2, y, W / 2 + wide / 2, y + size + 46), fill + (255,), (size + 46) // 2)
    ImageDraw.Draw(canvas).text((W // 2, y + (size + 46) // 2), s, font=f, fill=ink, anchor="mm")


def dots(canvas, n):
    d = ImageDraw.Draw(canvas)
    d.text((W - 50, 42), "%d/6" % n, font=font(28, False), fill=CREAM, anchor="ra",
           stroke_width=2, stroke_fill=PLUM)
    d.text((50, 42), "@doepic.ai", font=font(28, False), fill=CREAM, anchor="la",
           stroke_width=2, stroke_fill=PLUM)


def options(canvas, y, rows):
    for letter, hy, say in rows:
        box(canvas, (60, y, W - 60, y + 98), (24, 12, 32, 222), 30, (255, 203, 82, 110))
        box(canvas, (82, y + 15, 150, y + 83), GOLD + (255,), 34)
        d = ImageDraw.Draw(canvas)
        d.text((116, y + 49), letter, font=font(38), fill=INK, anchor="mm")
        d.text((178, y + 8), hy, font=font(38, False), fill=CREAM, anchor="la")
        d.text((178, y + 59), say, font=font(26, False), fill=GOLD, anchor="la")
        y += 110


def answer(canvas, s):
    pill(canvas, 98, s, 30, GREEN, (16, 48, 28))


def quiz(n, image, tag, ask, ask_en, rows, prev=None, up=0):
    c = raised(image, up)
    gradient(c, [(0, 215), (430, 150), (580, 0), (880, 0), (990, 150), (H, 235)])
    if prev:
        answer(c, prev)
    d = ImageDraw.Draw(c)
    text(d, 196, tag, 40, GOLD)
    text(d, 258, ask[0], 70)
    text(d, 346, ask[1], 70)
    text(d, 454, ask_en, 34, CREAM, False)
    options(c, 942, rows)
    d = ImageDraw.Draw(c)
    text(d, 1276, "Ваш вариант — в комментарии. Ответ дальше →", 32, CREAM, False)
    dots(c, n)
    return c


def slide1():
    c = scene("ig-hook.jpg", 0.6)
    gradient(c, [(0, 225), (400, 170), (640, 0), (1110, 0), (H, 215)])
    d = ImageDraw.Draw(c)
    text(d, 112, "Живёте в Ереване", 88)
    text(d, 222, "и всё ещё знаете", 88)
    text(d, 332, "только «мерси»?", 92, GOLD)
    text(d, 470, "Living in Yerevan on “mersi” alone?", 38, CREAM, False)
    pill(c, 1206, "Проверьте себя за 30 секунд →", 40)
    dots(c, 1)
    return c


def slide2():
    return quiz(2, "ig-taxi.jpg", "ТАКСИ  ·  TAXI", ("Как сказать", "«Остановите здесь»?"),
                "How do you say “Stop here, please”?",
                [("A", "Գնացեք ուղիղ", "гнацек ухих"),
                 ("B", "Կանգնեցրեք այստեղ, խնդրեմ", "кангнецрек айстех, хндрем"),
                 ("C", "Թեքվեք աջ", "теквек адж")], up=330)


def slide3():
    return quiz(3, "ig-market.jpg", "РЫНОК  ·  MARKET", ("Как спросить", "«Сколько стоит?»"),
                "How do you ask “How much is it?”",
                [("A", "Ինչքա՞ն արժե", "инчкан арже"),
                 ("B", "Շնորհակալություն", "шноракалутюн"),
                 ("C", "Շատ թանկ է", "шат танк э")],
                "Ответ про такси: B", up=250)


def slide4():
    return quiz(4, "ig-feast.jpg", "ЗАСТОЛЬЕ  ·  FEAST", ("Как отказаться от", "пятой тарелки долмы?"),
                "How do you say “I'm full, thanks”?",
                [("A", "Ապրես, ջան", "апрес, джан"),
                 ("B", "Լավ եմ", "лав эм"),
                 ("C", "Կուշտ եմ, մերսի", "кушт эм, мерси")],
                "Ответ про рынок: A", up=130)


def blurred(path, dim):
    im = Image.open(path).convert("RGBA")
    k = max(W / im.width, H / im.height)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    x, y = (im.width - W) // 2, (im.height - H) // 2
    c = im.crop((x, y, x + W, y + H)).filter(ImageFilter.GaussianBlur(5))
    c.alpha_composite(Image.new("RGBA", (W, H), PLUM + (dim,)))
    return c


def slide5():
    c = blurred(os.path.join(ROOT, "assets", "backgrounds", "bg_yerevan_street.webp"), 150)
    answer(c, "Ответ про долму: C (но это не поможет)")
    d = ImageDraw.Draw(c)
    text(d, 200, "Шпаргалка по Еревану", 70, GOLD)
    text(d, 292, "Сохраните — пригодится уже сегодня", 36, CREAM, False)
    rows = [("Բարև", "барев", "привет · hello"),
            ("Մերսի", "мерси", "спасибо · thanks"),
            ("Ինչքա՞ն արժե", "инчкан арже", "сколько стоит? · how much?"),
            ("Շատ թանկ է", "шат танк э", "очень дорого · too expensive"),
            ("Կանգնեցրեք այստեղ", "кангнецрек айстех", "остановите здесь · stop here"),
            ("Գնացեք ուղիղ", "гнацек ухих", "езжайте прямо · go straight"),
            ("Թեքվեք աջ", "теквек адж", "поверните направо · turn right"),
            ("Կուշտ եմ", "кушт эм", "я сыт · I'm full")]
    y = 368
    for hy, say, mean in rows:
        box(c, (60, y, W - 60, y + 104), (24, 12, 32, 225), 28, (255, 203, 82, 100))
        d = ImageDraw.Draw(c)
        d.text((90, y + 12), hy, font=font(38, False), fill=CREAM, anchor="la")
        d.text((90, y + 63), say, font=font(26, False), fill=GOLD, anchor="la")
        d.text((W - 90, y + 66), mean, font=font(25, False), fill=CREAM, anchor="ra")
        y += 116
    text(ImageDraw.Draw(c), 1306, "Откуда эти фразы? →", 30, CREAM, False)
    dots(c, 5)
    return c


def slide6():
    c = scene("hero.jpg", 0.5)
    gradient(c, [(0, 190), (300, 205), (700, 190), (H, 245)])
    logo = load("logo.webp", 470)
    shadow(c, logo, ((W - logo.width) // 2, 80))
    d = ImageDraw.Draw(c)
    text(d, 320, "Армянский в мини-играх", 62)
    text(d, 404, "по паре минут в день · RU / EN", 38, GOLD, False)
    for name, angle, x, top in [("ru_unit", 7, 70, 545), ("ru_vocab", -7, 690, 545), ("ru_home", 0, 374, 490)]:
        p = phone(os.path.join(SHOTS, name + ".png"), 310 if angle == 0 else 290, angle)
        shadow(c, p, (x, top))
    gradient(c, [(0, 0), (1040, 0), (1120, 235), (H, 255)])
    d = ImageDraw.Draw(c)
    text(d, 1104, "Бесплатно, без рекламы · Android и Windows", 34, CREAM, False)
    pill(c, 1160, "aybben.doepic.ai", 48)
    text(ImageDraw.Draw(c), 1278, "Отправьте тому, кто «с понедельника учит армянский»", 30, CREAM, False)
    dots(c, 6)
    return c


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    slides = [slide1(), slide2(), slide3(), slide4(), slide5(), slide6()]
    for i, s in enumerate(slides, 1):
        s.convert("RGB").save(os.path.join(OUT, "aybben-%d.jpg" % i), quality=94, subsampling=0)
    sheet = Image.new("RGB", (W * 3 // 2 + 20, H + 10), (255, 255, 255))
    for i, s in enumerate(slides):
        sheet.paste(s.convert("RGB").resize((W // 2, H // 2), Image.LANCZOS),
                    ((i % 3) * (W // 2 + 10), (i // 3) * (H // 2 + 10)))
    sheet.save(os.path.join(RAW, "ig-sheet.jpg"), quality=92)
    print("ok")
