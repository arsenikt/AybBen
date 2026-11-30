# -*- coding: utf-8 -*-
"""Промпты Gemini для графики Театра языка.

    py tools/theater/jobs.py              # список ключей
    py tools/theater/jobs.py --json       # {ключ: {aspect, prompt}} для вставки во вкладку Gemini
    py tools/theater/jobs.py <ключ>       # один промпт

Правило раздела: палитра, тёплый свет и мягкие формы — общие для AybBen, а от эпохи берётся только
художественная техника (мозаика, миниатюра, гравюра). Проводник Маштоц везде один.

Конвейер: Gemini во встроенном браузере -> py tools/site/receiver.py 8793 theater -> art_src/theater/
-> py tools/art/optimize.py -> assets/theater/*.webp

Картинка передаётся так: вкладка Gemini рисует её на canvas и переходит по адресу
http://127.0.0.1:8793/recv.html#<ключ>.jpg.<base64url> — без загрузок и диалогов сохранения.
"""
import json
import sys

# Общий стиль AybBen (как в tools/art/jobs.py) — связывает все эпохи.
BRAND = ("Unified art direction: warm golden-hour lighting, rich saturated palette of apricot orange, pomegranate "
         "red, warm gold, dusty-pink Armenian tuff stone and dusk purple, soft rounded shapes, gentle rim light, "
         "friendly stylized game art, polished.")
NO_TEXT = "Absolutely no text, no letters, no numbers, no inscriptions, no watermark."
MOSAIC = ("Technique: an ancient late-antique stone mosaic, visible small tesserae tiles with gold glass accents, "
          "yet with depth and soft volumetric light.")
ENGRAVING = ("Technique: a 19th-century hand-tinted book engraving on warm paper, fine cross-hatching lines.")
MINIATURE = ("Technique: a medieval Armenian illuminated manuscript miniature, tempera and gold leaf on parchment, "
             "ornamental flat patterns with gentle depth.")
MODERN = "Technique: polished 3D stylized Pixar-like mobile game render."
BG = ("Vertical 9:16 full-bleed background illustration for a mobile animated story, no frame, no border. One "
      "seamless continuous painted scene filling the canvas edge to edge. Never add flat rectangles, horizontal "
      "bands, panels, letterbox bars or hard-edged overlays. ")
CHROMA = ("Single isolated subject, centered with generous padding, on a flat solid pure chroma-key green (#00FF00) "
          "background, no shadow or floor on the background, no green anywhere on the subject, no frame.")


def bg(technique, scene):
    return {"aspect": "9:16", "prompt": "%s%s %s %s %s" % (BG, scene, technique, BRAND, NO_TEXT)}


def cut(technique, subject):
    return {"aspect": "1:1", "prompt": "Square 1:1 game sprite. %s %s %s %s %s" % (subject, technique, BRAND, CHROMA, NO_TEXT)}


JOBS = {
    # Проводник: один на все спектакли.
    "th_mashtots": cut(MODERN, "Full body character of Mesrop Mashtots, a wise kind 5th-century Armenian monk: long "
                       "dark wavy beard with grey streaks, warm brown eyes, gentle smile, dark hooded robe with gold "
                       "embroidery, holding a feather quill with small golden sparkles."),
    # Язык, принятый за персидский
    "bgt_persian_court": bg(MOSAIC, "A palace garden of the Parthian era with blooming red roses, tall columns, a "
                            "reflecting pool and distant mountains under a sunset sky, no people."),
    "bgt_persian_study": bg(ENGRAVING, "The study of a 19th-century European linguist at night: tall bookshelves, a "
                            "large desk with open books and loose papers, a brass oil lamp, a globe, no people."),
    "bgt_persian_roots": bg(MOSAIC, "A mighty ancient apricot tree whose large glowing golden roots spread deep "
                            "underground, cross-section view of the earth, tree crown above, no people."),
    "th_scholar": cut(ENGRAVING, "Full body character of a friendly 19th-century German linguist with round glasses, "
                      "sideburns and a dark frock coat, holding a magnifying glass in one hand and a book in the other."),
    "th_rose": cut(MOSAIC, "One large blooming red rose with a stem and two leaves of olive-gold colour."),
    "th_letter": cut(MOSAIC, "A folded ancient parchment letter closed with a red wax seal and a golden cord."),
    # Маштоц
    "bgt_mashtots_cell": bg(MINIATURE, "A 5th-century Armenian monastery writing room: carved tuff arches, a wooden "
                            "writing desk with blank parchment, candles, a window with Mount Ararat, no people."),
    "bgt_mashtots_road": bg(MINIATURE, "A long winding road from Armenian mountains with Mount Ararat toward a distant "
                            "ancient walled city with domes in a sunny valley, cypress trees, no people."),
    "bgt_mashtots_stone": bg(MINIATURE, "Mount Ararat at golden sunrise with abstract swirls of golden light rising "
                             "into the sky, pomegranate branches and ornamental birds at the edges, no people."),
    "th_king": cut(MINIATURE, "Full body character of a benevolent 5th-century Armenian king with a golden crown, a "
                   "short dark beard and a purple and red royal cloak, one hand extended in blessing."),
    "th_scroll": cut(MINIATURE, "An unrolled blank parchment scroll with golden rollers and a feather quill resting "
                     "on it."),
    # Книга, разделённая пополам
    "bgt_msho_monastery": bg(MINIATURE, "A medieval Armenian stone monastery with a conical dome high in the Taron "
                             "mountains at dusk, calm and solemn, no people."),
    "bgt_msho_road": bg(MINIATURE, "A narrow mountain path at twilight under a deep purple sky with the first stars, "
                        "a distant monastery silhouette, quiet and solemn, a faint warm glow on the horizon, no people, "
                        "no violence."),
    "bgt_msho_museum": bg(MODERN, "The grand hall of a museum of ancient manuscripts in Yerevan: warm tuff stone "
                          "walls, tall arches, softly lit glass display cases, a beam of golden light in the centre, "
                          "no people."),
    "th_book": cut(MINIATURE, "A single enormous closed medieval manuscript codex, very thick parchment pages, a "
                   "worn dark leather cover with ornamental metal corners and clasps, three-quarter view."),
    "th_book_half": cut(MINIATURE, "One half of an enormous medieval manuscript: a thick stack of unbound parchment "
                        "pages with illuminated margins, tied with a woven red cord, three-quarter view."),
    "th_women": cut(MINIATURE, "Full body of two dignified Armenian village women in traditional early 20th century "
                    "dress and headscarves, standing side by side, calm and determined, together holding a large heavy "
                    "bundle wrapped in cloth."),
}


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    if len(sys.argv) < 2:
        for k, j in JOBS.items():
            print("%-22s %s" % (k, j["aspect"]))
    elif sys.argv[1] == "--json":
        print(json.dumps(JOBS, ensure_ascii=False))
    else:
        print(JOBS[sys.argv[1]]["prompt"])


if __name__ == "__main__":
    main()
