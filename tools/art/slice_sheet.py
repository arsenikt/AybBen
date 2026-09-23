# -*- coding: utf-8 -*-
"""Лист иконок Gemini (сетка NxN на хромакее) -> отдельные иконки assets/icons/<ячейка>.webp.

    py tools/art/slice_sheet.py                  # все листы из art_src/sheets/
    py tools/art/slice_sheet.py sheet_units1     # только указанные

Имена ячеек и размер сетки берутся из tools/art/jobs.py (поле "cells", слева направо, сверху вниз).
Gemini не рисует сетку идеально, поэтому границы ячеек ищутся по «просветам»: строки/столбцы, где меньше
всего непрозрачных пикселей, рядом с k/N. В каждой ячейке фон вырезается, поля обрезаются, иконка
вписывается в прозрачный квадрат SIZE x SIZE.
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from jobs import JOBS  # noqa: E402
from optimize import chroma_key  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "art_src", "sheets")
DST = os.path.join(ROOT, "assets", "icons")
SIZE = 256  # итоговый квадрат; в UI иконки 20–64 dp
PAD = 0.04  # поля внутри квадрата



def profile(alpha, axis):
    # Число непрозрачных пикселей в каждом столбце/строке (в масштабе «каждый второй», как раньше):
    # ресайз маски в полосу 1 px шириной даёт среднее, это быстро даже для 1024x1024.
    w, h = alpha.size
    mask = alpha.point(lambda v: 255 if v > 64 else 0)
    if axis == 0:  # по столбцам
        return [v * h / 2 / 255 for v in mask.resize((w, 1), Image.BOX).getdata()]
    return [v * w / 2 / 255 for v in mask.resize((1, h), Image.BOX).getdata()]


def cuts(prof, n):
    """Границы n полос: минимум профиля в окне ±12% около k/n (середина «просвета»)."""
    size = len(prof)
    out = [0]
    for k in range(1, n):
        c = size * k // n
        win = int(size * 0.12)
        lo, hi = c - win, c + win
        best = min(prof[lo:hi])
        idx = [i for i in range(lo, hi) if prof[i] == best]
        out.append((idx[0] + idx[-1]) // 2)
    out.append(size)
    return out


def magenta_key(img):
    """Как chroma_key, но для пурпурного фона #FF00FF (листы с зелёными предметами)."""
    r, g, b = img.convert("RGB").split()
    mag = ImageChops.subtract(ImageChops.darker(r, b), g)  # насколько R и B оба выше G
    alpha = mag.point(lambda v: 255 if v < 60 else max(0, 255 - (v - 60) * 4))
    # Пурпурный отсвет на полупрозрачной кромке: срезаем избыток R и B.
    spill = mag.point(lambda v: max(0, v - 10))
    edge = alpha.point(lambda v: 255 if v < 250 else 0)
    r = Image.composite(ImageChops.subtract(r, spill), r, edge)
    b = Image.composite(ImageChops.subtract(b, spill), b, edge)
    return Image.merge("RGBA", (r, g, b, alpha))


def keyed_full(img, magenta=False):
    """chroma_key из optimize.py обрезает поля; здесь нужна полная геометрия, поэтому ключуем с рамкой-маркером."""
    if magenta:
        return erase_grid_lines(magenta_key(img))
    rgb = img.convert("RGB")
    framed = rgb.copy()
    # Непрозрачные пиксели в углах не дают обрезать картинку: потом вернём им прозрачность.
    for x, y in ((0, 0), (rgb.width - 1, 0), (0, rgb.height - 1), (rgb.width - 1, rgb.height - 1)):
        framed.putpixel((x, y), (255, 0, 255))
    out = chroma_key(framed)
    for x, y in ((0, 0), (out.width - 1, 0), (0, out.height - 1), (out.width - 1, out.height - 1)):
        out.putpixel((x, y), (0, 0, 0, 0))
    return erase_grid_lines(out)


def erase_grid_lines(img):
    """Иногда Gemini всё же рисует линии сетки: столбцы/строки, непрозрачные на 95%+ длины, стираем."""
    a = img.split()[3]
    w, h = img.size
    cols, rows = profile(a, 0), profile(a, 1)
    clear = Image.new("L", img.size, 255)
    draw = ImageDraw.Draw(clear)
    for x in range(w):
        if cols[x] > 0.95 * h / 2:
            draw.rectangle((x - 2, 0, x + 2, h), fill=0)
    for y in range(h):
        if rows[y] > 0.95 * w / 2:
            draw.rectangle((0, y - 2, w, y + 2), fill=0)
    img.putalpha(ImageChops.multiply(a, clear))
    return img


def fit_square(icon):
    a = icon.split()[3]
    bbox = a.point(lambda v: 255 if v > 24 else 0).getbbox()
    if not bbox:
        return None
    icon = icon.crop(bbox)
    inner = round(SIZE * (1 - 2 * PAD))
    s = inner / max(icon.size)
    icon = icon.resize((max(1, round(icon.width * s)), max(1, round(icon.height * s))), Image.LANCZOS)
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    out.alpha_composite(icon, ((SIZE - icon.width) // 2, (SIZE - icon.height) // 2))
    return out


def slice_one(job, path):
    names = job["cells"]
    n = round(len(names) ** 0.5)
    img = keyed_full(Image.open(path), magenta=job["key"].startswith("sheet_wm"))
    alpha = img.split()[3]
    xs = cuts(profile(alpha, 0), n)
    ys = cuts(profile(alpha, 1), n)
    os.makedirs(DST, exist_ok=True)
    for r in range(n):
        for c in range(n):
            name = names[r * n + c]
            if name is None:  # ячейка-заполнитель
                continue
            cell = img.crop((xs[c], ys[r], xs[c + 1], ys[r + 1]))
            icon = fit_square(cell)
            if icon is None:
                print("  %-22s ПУСТО" % name)
                continue
            out = os.path.join(DST, name + ".webp")
            icon.save(out, "WEBP", quality=90, method=6)
            print("  %-22s %3d КБ" % (name, os.path.getsize(out) // 1024))


def main():
    only = set(a for a in sys.argv[1:] if not a.startswith("--"))
    jobs = {j["key"]: j for j in JOBS if j.get("cells")}
    done = 0
    for name in sorted(os.listdir(SRC)) if os.path.isdir(SRC) else []:
        key, ext = os.path.splitext(name)
        if ext.lower() not in (".png", ".jpg", ".jpeg", ".webp") or key not in jobs:
            continue
        if only and key not in only:
            continue
        print(key)
        slice_one(jobs[key], os.path.join(SRC, name))
        done += 1
    print("листов: %d" % done)


if __name__ == "__main__":
    main()
