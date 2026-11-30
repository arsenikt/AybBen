# -*- coding: utf-8 -*-
"""Фабрика Reels: одна команда превращает спектакль Театра языка в готовые ролики.

    py tools/reels/build.py mashtots                       # ru и en, все крючки
    py tools/reels/build.py all --lang ru --hooks A        # быстрее: один язык, один крючок
    py tools/reels/build.py msho --music путь.mp3 --volume 0.25
    py tools/reels/build.py msho --no-voice                  # без диктора: только армянские слова и музыка

Что делает: озвучивает реплики диктора (edge-tts), подстраивает под них длину сцен, рендерит кадры
1080x1920 тестом Flutter, добавляет армянские слова голосом приложения и музыку, собирает mp4, обложку и
текст поста. Крючки, подписи и сами ролики — маркетинговые материалы, поэтому всё лежит вне репозитория:
<AybBenManager>/marketing/reels/ (другой путь папки задаёт переменная AYBBEN_MANAGER).

Нужны: py -m pip install edge-tts; ffmpeg и ffprobe в PATH; Flutter.
"""
import argparse
import asyncio
import json
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MANAGER = os.environ.get("AYBBEN_MANAGER") or os.path.join(os.path.dirname(ROOT), "AybBenManager")
BASE = os.path.join(MANAGER, "marketing", "reels")
sys.path.insert(0, os.path.join(ROOT, "tools", "voice"))
from build_voice import hash_of, key_of  # noqa: E402

FPS = 30
VOICES = {"ru": "ru-RU-DmitryNeural", "en": "en-US-AndrewMultilingualNeural"}
RATE = "+6%"
LEAD = .12            # пауза перед репликой
CHOICE_CARDS = 3.8    # kChoiceHold + .6 из lib/theater/reel.dart
URL = "aybben.doepic.ai"


def run(args, **kw):
    subprocess.run(args, check=True, **kw)


def seconds(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                         capture_output=True, text=True, check=True).stdout
    return float(out.strip())


async def speak(text, lang, folder):
    """Реплика диктора без тишины по краям; повторный запуск берёт готовый файл."""
    import edge_tts

    path = os.path.join(folder, hash_of(lang + RATE + text) + ".wav")
    if os.path.exists(path):
        return path
    raw = path[:-4] + ".raw.mp3"
    for attempt in range(8):  # сервис временами обрывает соединение
        try:
            await edge_tts.Communicate(text, VOICES[lang], rate=RATE).save(raw)
            break
        except Exception as e:
            if attempt == 7:
                raise SystemExit("озвучка недоступна, запустите позже (готовые реплики сохранены): %s" % e)
            await asyncio.sleep(2 + attempt * 3)
    trim = "silenceremove=start_periods=1:start_threshold=-48dB"
    run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-af", "%s,areverse,%s,areverse" % (trim, trim), "-ar", "48000", path])
    os.remove(raw)
    return path


def word_clip(hy):
    name = hash_of(key_of(hy)) + ".mp3"
    for folder in ("f", "m"):
        path = os.path.join(ROOT, "assets", "voice", folder, name)
        if os.path.exists(path):
            return path
    print("  нет озвучки слова %s (py tools/voice/build_voice.py)" % hy)
    return None


async def segment(play, beat, lang, audio, vo, narrate=True):
    """Длительность отрезка и звуки [(секунда, файл)]. Без диктора сцены идут по сценарным таймингам."""
    sounds, end = [], 0.0
    if vo and narrate:
        path = await speak(vo, lang, audio)
        sounds.append((LEAD, path))
        end = LEAD + seconds(path)
    if beat is None:
        return max(4.0, end + .9), sounds
    if beat.get("choices"):
        return round((max(end + .15, 1.4) + CHOICE_CARDS) * FPS) / FPS, sounds
    for layer in beat.get("layers", []):
        if "word" in layer:
            clip = word_clip(play["words"][layer["word"]]["hy"])
            if clip:
                at = max(layer.get("sayAt", .5), end + .12)
                sounds.append((at, clip))
                end = at + seconds(clip)
    return round(max(beat.get("dur", 5), end + .35) * FPS) / FPS, sounds


def assemble(parts, out, music, volume, work):
    """parts: [(video.mp4, длительность, звуки)] -> итоговый ролик."""
    listing = os.path.join(work, "concat.txt")
    with open(listing, "w", encoding="utf-8") as f:
        for video, _, _ in parts:
            f.write("file '%s'\n" % video.replace("\\", "/").replace("'", "'\\''"))
    silent = os.path.join(work, "silent.mp4")
    run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", listing, "-c", "copy", silent])

    clips, start = [], 0.0
    for _, dur, sounds in parts:
        clips += [(start + at, path) for at, path in sounds]
        start += dur
    total = start
    args = ["ffmpeg", "-v", "error", "-y", "-i", silent]
    if not clips:  # ни диктора, ни слов: тихая дорожка, чтобы звук в ролике был всегда
        silence = os.path.join(work, "silence.wav")
        run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo", "-t", "1", silence])
        clips = [(0.0, silence)]
    for _, path in clips:
        args += ["-i", path]
    graph = []
    for i, (at, _) in enumerate(clips):
        graph.append("[%d:a]aresample=48000,aformat=channel_layouts=stereo,adelay=%d:all=1[d%d]" % (i + 1, round(at * 1000), i))
    graph.append("".join("[d%d]" % i for i in range(len(clips))) +
                 "amix=inputs=%d:normalize=0:duration=longest,loudnorm=I=-15:TP=-1.5:LRA=9,aresample=48000,"
                 "apad,atrim=0:%.3f[voice]" % (len(clips), total))
    last = "voice"
    if music:
        args += ["-stream_loop", "-1", "-i", music]
        graph.append("[voice]asplit=2[v1][key]")
        graph.append("[%d:a]aresample=48000,aformat=channel_layouts=stereo,atrim=0:%.3f,volume=%s,"
                     "afade=t=in:d=0.4,afade=t=out:st=%.3f:d=1.5[bed]" % (len(clips) + 1, total, volume, total - 1.5))
        graph.append("[bed][key]sidechaincompress=threshold=0.03:ratio=4:attack=20:release=350[duck]")
        graph.append("[v1][duck]amix=inputs=2:normalize=0:duration=first,alimiter=limit=0.89:level=false[mix]")
        last = "mix"
    args += ["-filter_complex", ";".join(graph), "-map", "0:v", "-map", "[%s]" % last, "-c:v", "copy",
             "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-t", "%.3f" % total, "-movflags", "+faststart", out]
    run(args)
    return total


def caption(play, meta, lang, hooks, folder):
    t = lambda d, k: d.get(k if lang == "ru" else k + "_en", "")
    ru = lang == "ru"
    plain = lambda s: s.replace("**", "").replace("\n", " ")
    lines = [plain(t(meta, "caption")), ""]
    choice = next((b for b in play["beats"] if b.get("choices") and not b.get("appOnly")), None)
    if choice:
        lines.append(plain(t(choice, "top")))
        for letter, c in zip("АБВ" if ru else "ABC", choice["choices"]):
            lines.append("%s — %s" % (letter, t(c, "label")))
        lines += ["", "Пишите букву в комментариях 👇" if ru else "Comment your letter 👇", ""]
    lines.append("Армянские слова из ролика:" if ru else "Armenian words in this reel:")
    for w in play["words"]:
        lines.append("%s %s — %s (%s)" % (w["e"], w["hy"], w["ru" if ru else "en"], w["tr"]))
    lines += ["",
              "Сохраните, чтобы выучить 🔖" if ru else "Save it to learn later 🔖",
              ("AybBen: армянский в мини-играх, бесплатно → %s" if ru else
               "AybBen: Armenian in mini-games, free → %s") % URL,
              "", " ".join("#" + x for x in meta["tags" if ru else "tags_en"]),
              "", "---",
              ("Закреплённый комментарий: " if ru else "Pinned comment: ") + t(meta, "comment"),
              "", "Варианты крючка:" if ru else "Hook variants:"]
    for h in meta["hooks"]:
        if h["id"] in hooks:
            lines.append("%s — %s" % (h["id"], plain(t(h, "top"))))
    open(os.path.join(folder, "caption.md"), "w", encoding="utf-8").write("\n".join(lines) + "\n")


async def prepare(play, meta, lang, hook_ids, work, narrate):
    audio = os.path.join(BASE, "audio_cache")
    os.makedirs(audio, exist_ok=True)
    key = lambda d, k: d.get(k if lang == "ru" else k + "_en", "")
    beats = [b for b in play["beats"] if not b.get("appOnly")]
    hooks = [h for h in meta["hooks"] if h["id"] in hook_ids]
    if not hooks:
        raise SystemExit("нет крючков %s у спектакля %s" % (",".join(hook_ids), play["id"]))
    jobs = []

    async def add(name, index, beat, vo, hook=None):
        dur, sounds = await segment(play, beat, lang, audio, vo, narrate)
        job = {"name": name, "lang": lang, "beat": index, "dur": dur, "hook": hook, "sounds": sounds,
               "video": os.path.join(work, "%s_%s.mp4" % (lang, name))}
        jobs.append(job)

    for h in hooks:
        await add("hook_" + h["id"], 0, beats[0], key(h, "vo"), h["id"])
    for i, b in enumerate(beats[1:], 1):
        await add("beat_%02d" % i, i, b, key(b, "vo"))
    await add("cta", -1, None, key(meta, "ctaVo"))
    return jobs


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description="Фабрика Reels Театра языка")
    ap.add_argument("play", help="id спектакля или all")
    ap.add_argument("--lang", default="ru,en")
    ap.add_argument("--hooks", default="A,B,C")
    ap.add_argument("--music", help="фоновая музыка")
    ap.add_argument("--volume", default="0.18")
    ap.add_argument("--no-voice", action="store_true", help="без реплик диктора")
    a = ap.parse_args()

    meta_path = os.path.join(BASE, "reels.json")
    if not os.path.exists(meta_path):
        raise SystemExit("нет %s (крючки и подписи роликов)" % meta_path)
    metas = json.load(open(meta_path, encoding="utf-8"))
    plays = json.load(open(os.path.join(ROOT, "assets", "data", "theater", "plays.json"), encoding="utf-8"))["plays"]
    chosen = plays if a.play == "all" else [p for p in plays if p["id"] == a.play]
    if not chosen:
        raise SystemExit("спектакли: " + ", ".join(p["id"] for p in plays))
    flutter = shutil.which("flutter")
    if not flutter:
        raise SystemExit("flutter не найден в PATH")
    langs = a.lang.split(",")
    hook_ids = a.hooks.upper().split(",")

    for play in chosen:
        pid = play["id"]
        if pid not in metas:
            print("%s: нет записи в reels.json, пропускаю" % pid)
            continue
        out = os.path.join(BASE, "out", pid)
        work = os.path.join(out, "_work")
        shutil.rmtree(work, ignore_errors=True)
        os.makedirs(work)
        print("%s: озвучка…" % pid)
        jobs = []
        for lang in langs:
            jobs += asyncio.run(prepare(play, metas[pid], lang, hook_ids, work, not a.no_voice))
        plan = os.path.join(work, "plan.json")
        json.dump({"play": pid, "fps": FPS, "reels": meta_path, "jobs": jobs}, open(plan, "w", encoding="utf-8"),
                  ensure_ascii=False)
        print("%s: рендер кадров…" % pid)
        run([flutter, "test", "tools/reels/render_reel_test.dart", "--dart-define=PLAN=" + plan.replace("\\", "/")],
            cwd=ROOT)
        for lang in langs:
            folder = os.path.join(out, lang)
            os.makedirs(folder, exist_ok=True)
            mine = [j for j in jobs if j["lang"] == lang]
            tail = [(j["video"], j["dur"], j["sounds"]) for j in mine if not j["hook"]]
            for j in (j for j in mine if j["hook"]):
                name = "%s_%s_%s%s" % (pid, lang, j["hook"], "_novoice" if a.no_voice else "")
                total = assemble([(j["video"], j["dur"], j["sounds"])] + tail,
                                 os.path.join(folder, name + ".mp4"), a.music, a.volume, work)
                run(["ffmpeg", "-v", "error", "-y", "-ss", "2", "-i", j["video"], "-frames:v", "1", "-q:v", "2",
                     os.path.join(folder, "cover_%s.jpg" % j["hook"])])
                print("  %s.mp4  %.1f с" % (name, total))
            caption(play, metas[pid], lang, hook_ids, folder)
        shutil.rmtree(work, ignore_errors=True)
        print("готово: %s" % out)


if __name__ == "__main__":
    main()
