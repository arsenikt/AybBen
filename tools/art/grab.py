# -*- coding: utf-8 -*-
"""Забрать свежую загрузку браузера и положить её ассетом игры (перенесено из XenoGrid).

    py tools/art/grab.py <ключ> [--age=180] [--from=<папка загрузок>]

    py tools/art/grab.py char_mashtots   -> assets/characters/char_mashtots.png
    py tools/art/grab.py bg_home         -> assets/backgrounds/bg_home.png
    py tools/art/grab.py pop_apricot     -> assets/ui/pop_apricot.png
    py tools/art/grab.py meme_akhpers    -> assets/memes/meme_akhpers.png

Встроенный браузер Claude кладёт картинку Gemini в ~/Downloads как <uuid>.tmp ещё до того, как
диалог сохранения подтверждён, и байты в нём уже все — поэтому диалог можно не трогать.
Chrome кладёт готовый файл в Downloads (или C:\\Download). Скрипт берёт самый свежий файл младше
--age секунд, определяет настоящий формат по сигнатуре и переносит его в папку ассета.
Исходник сырой; оптимизация в .webp — tools/art/optimize.py.
"""
import os
import shutil
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DIRS = [os.path.join(os.path.expanduser("~"), "Downloads"), r"C:\Download"]

# Префикс ключа -> папка в assets/. Совпадает с AppAssets в lib/core/assets/app_assets.dart.
FOLDERS = {
    "bg_": "backgrounds",
    "char_": "characters",
    "ui_": "ui",
    "pop_": "ui",
    "meme_": "memes",
    "sheet_": "sheets",  # листы иконок 3x3 — нарезает tools/art/slice_sheet.py в assets/icons/
    "app_": "app",  # иконка приложения — не ассет Flutter, её раскладывает tools/art/make_app_icon.py
}

# Сырые исходники (до optimize.py) лежат вне бандла, чтобы не раздувать APK.
RAW_DIR = os.path.join(ROOT, "art_src")


def folder_for(key):
    for prefix, folder in FOLDERS.items():
        if key.startswith(prefix):
            return folder
    raise SystemExit("неизвестный префикс ключа: %s (ожидается %s)" % (key, ", ".join(FOLDERS)))


def newest(dirs, max_age):
    best, when = None, 0
    for d in dirs:
        if not os.path.isdir(d):
            continue
        for name in os.listdir(d):
            path = os.path.join(d, name)
            if not os.path.isfile(path) or os.path.getsize(path) < 20000:
                continue
            t = os.path.getmtime(path)
            if t > when and time.time() - t < max_age:
                best, when = path, t
    return best


def extension(path):
    with open(path, "rb") as f:
        head = f.read(16)
    if head[:3] == b"\xff\xd8\xff":
        return ".jpg"
    if head[:8] == b"\x89PNG\r\n\x1a\n":
        return ".png"
    if head[:4] == b"RIFF" and head[8:12] == b"WEBP":
        return ".webp"
    return ".bin"


def wait_stable(path, timeout=20):
    """Ждём, пока файл перестанет расти (загрузка могла ещё идти)."""
    last, t0 = -1, time.time()
    while time.time() - t0 < timeout:
        size = os.path.getsize(path)
        if size == last:
            return
        last = size
        time.sleep(0.5)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not args:
        print(__doc__)
        return 2
    key = os.path.splitext(args[0])[0]
    folder = folder_for(key)
    dirs = [a.split("=", 1)[1] for a in sys.argv if a.startswith("--from=")] or DIRS
    age = float(next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--age=")), "180"))

    src = None
    for _ in range(40):  # до ~20 с ждём, пока загрузка появится
        src = newest(dirs, age)
        if src:
            break
        time.sleep(0.5)
    if not src:
        print("свежей загрузки нет в: %s" % ", ".join(dirs))
        return 1
    wait_stable(src)
    ext = extension(src)
    if ext == ".bin":
        print("не картинка: %s" % src)
        return 1
    out_dir = os.path.join(RAW_DIR, folder)
    os.makedirs(out_dir, exist_ok=True)
    for old in os.listdir(out_dir):  # заменяем прошлую версию с любым расширением
        if os.path.splitext(old)[0] == key:
            os.remove(os.path.join(out_dir, old))
    dst = os.path.join(out_dir, key + ext)
    shutil.move(src, dst)
    print("%s -> %s (%d КБ)" % (os.path.basename(src), os.path.relpath(dst, ROOT), os.path.getsize(dst) // 1024))
    return 0


if __name__ == "__main__":
    sys.exit(main())
