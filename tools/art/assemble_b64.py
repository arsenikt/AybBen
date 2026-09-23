# -*- coding: utf-8 -*-
"""Картинка Gemini из base64-результатов javascript_tool — без загрузки браузером и без диалога сохранения
(перенесено из XenoGrid).

    py tools/art/assemble_b64.py <ключ> <result1.txt> [result2.txt ...]

Во вкладке Gemini выполняется window.__b64(i) (см. tools/art/gemini_bridge.js): картинка чата рисуется
на canvas и отдаётся строкой data:image/...;base64. Большой результат инструмент сам сохраняет в файл
tool-results/*.txt (JSON [{type, text}]) — эти файлы и склеиваются здесь по порядку.
Результат — art_src/<папка>/<ключ>.<png|jpg> (папка по префиксу ключа, как в grab.py).
"""
import base64
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from grab import RAW_DIR, extension, folder_for  # noqa: E402


def read_text(path):
    raw = open(path, encoding="utf-8").read()
    try:
        doc = json.loads(raw)
        parts = [d.get("text", "") for d in doc] if isinstance(doc, list) else [doc.get("text", raw)]
    except ValueError:
        parts = [raw]
    # browser_batch кладёт несколько результатов подряд — берём тот, где data:image, иначе самый длинный.
    text = next((t for t in parts if "data:image" in t), max(parts, key=len))
    i = text.find("data:image")
    if i >= 0:
        text = text[text.index(",", i) + 1:]
    text = text.strip().lstrip('"')
    # base64 заканчивается на первом символе не из алфавита (кавычка, перевод строки, контекст вкладки).
    end = 0
    while end < len(text) and (text[end].isalnum() or text[end] in "+/=-_"):
        end += 1
    return text[:end]


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    key = os.path.splitext(sys.argv[1])[0]
    data = "".join(read_text(p) for p in sys.argv[2:])
    raw = base64.b64decode(data + "=" * (-len(data) % 4))
    out_dir = os.path.join(RAW_DIR, folder_for(key))
    os.makedirs(out_dir, exist_ok=True)
    tmp = os.path.join(out_dir, key + ".part")
    with open(tmp, "wb") as f:
        f.write(raw)
    ext = extension(tmp)
    if ext == ".bin":
        os.remove(tmp)
        print("не картинка: первые байты %r" % raw[:12])
        return 1
    for old in os.listdir(out_dir):
        if os.path.splitext(old)[0] == key and not old.endswith(".part"):
            os.remove(os.path.join(out_dir, old))
    dst = os.path.join(out_dir, key + ext)
    os.replace(tmp, dst)
    print("%s (%d КБ)" % (os.path.relpath(dst, os.path.dirname(RAW_DIR)), len(raw) // 1024))
    for p in sys.argv[2:]:  # временные результаты больше не нужны
        try:
            os.remove(p)
        except OSError:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
