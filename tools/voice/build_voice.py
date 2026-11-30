"""Renders Armenian speech for everything the app can read aloud.

    py tools/voice/build_voice.py            # render what's missing, drop stale clips
    py tools/voice/build_voice.py --list     # only print the texts
    py tools/voice/build_voice.py --force    # re-render everything

Collects every letter, word, phrase, sentence (and its word tiles), filled-in
gap sentence, scene line and meme idiom, then renders each with two Microsoft
neural voices (edge-tts, no key needed) into assets/voice/<f|m>/<hash>.mp3.

The file name is the FNV-1a hash of the normalised text, exactly as in
lib/core/audio/voice.dart (VoiceService.keyOf / hashOf) — keep them in sync.
Letters are keyed by the letter itself ("ա") but read as their name ("Այբ").

Needs: py -m pip install edge-tts, ffmpeg on PATH.
"""

import argparse
import asyncio
import glob
import json
import os
import re
import subprocess
import sys
import tempfile

import edge_tts

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'voice')

# Azure has no free Armenian voice, but the multilingual ones read Armenian
# text well; picked by a Whisper round-trip test over course samples
# (character error rate: Brian 0.24, Seraphina 0.26 ... Ava 0.55).
VOICES = {
    'f': 'de-DE-SeraphinaMultilingualNeural',
    'm': 'en-US-BrianMultilingualNeural',
}
FALLBACK = {'f': 'fr-FR-VivienneMultilingualNeural'}
RATE = '-8%'  # a touch slower than natural: this is for learners

# Eastern Armenian letter names, written the way they are pronounced.
LETTER_NAMES = {
    'Ա': 'Այբ', 'Բ': 'Բեն', 'Գ': 'Գիմ', 'Դ': 'Դա', 'Ե': 'Եչ', 'Զ': 'Զա', 'Է': 'Է', 'Ը': 'Ըթ',
    'Թ': 'Թո', 'Ժ': 'Ժե', 'Ի': 'Ինի', 'Լ': 'Լյուն', 'Խ': 'Խե', 'Ծ': 'Ծա', 'Կ': 'Կեն', 'Հ': 'Հո',
    'Ձ': 'Ձա', 'Ղ': 'Ղատ', 'Ճ': 'Ճե', 'Մ': 'Մեն', 'Յ': 'Հի', 'Ն': 'Նու', 'Շ': 'Շա', 'Ո': 'Վո',
    'Չ': 'Չա', 'Պ': 'Պե', 'Ջ': 'Ջե', 'Ռ': 'Ռա', 'Ս': 'Սե', 'Վ': 'Վեվ', 'Տ': 'Տյուն', 'Ր': 'Րե',
    'Ց': 'Ցո', 'Ւ': 'Հյուն', 'Փ': 'Փյուր', 'Ք': 'Քե', 'Օ': 'Օ', 'Ֆ': 'Ֆե', 'և': 'Եվ',
}

ARM = re.compile('[Ա-և]')
_JUNK = re.compile('[^ա-և՛՜՞\\s]')
_PUNCT = re.compile(r'^[,։.!?:«»"]+|[,։.!?:«»"]+$')


def key_of(text: str) -> str:
    """VoiceService.keyOf."""
    s = re.sub(r'\s+', ' ', _JUNK.sub(' ', text.lower()).strip())
    parts = s.split(' ')
    if len(parts) == 2 and parts[0] == parts[1]:
        return parts[0]
    return s


def hash_of(key: str) -> str:
    """VoiceService.hashOf: 32-bit FNV-1a over UTF-8."""
    h = 0x811C9DC5
    for b in key.encode('utf-8'):
        h ^= b
        h = (h * 0x01000193) & 0xFFFFFFFF
    return f'{h:08x}'


def sentence_tiles(s: str):
    """sentence_builder_game.dart: sentenceTiles."""
    return [w for w in (_PUNCT.sub('', w) for w in s.split()) if w]


def quoted_armenian(s: str):
    return [q for q in re.findall(r'«([^»]+)»', s) if ARM.search(q)]


def collect():
    """key -> text to render, in a stable order."""
    items = {}

    def add(text, speak=None):
        if not text or not ARM.search(text):
            return
        k = key_of(text)
        if k and k not in items:
            items[k] = speak or text.strip()

    alphabet = open(os.path.join(ROOT, 'lib', 'data', 'armenian_alphabet.dart'), encoding='utf-8').read()
    for upper, lower in re.findall(r"ArmLetter\('(.)', '(.)'", alphabet):
        add(lower, LETTER_NAMES[upper])
    add('և', LETTER_NAMES['և'])

    voice = open(os.path.join(ROOT, 'lib', 'core', 'audio', 'voice.dart'), encoding='utf-8').read()
    add(re.search(r"sample = '([^']+)'", voice).group(1))

    index = json.load(open(os.path.join(ROOT, 'assets', 'data', 'course', 'index.json'), encoding='utf-8'))
    for f in index['sections']:
        section = json.load(open(os.path.join(ROOT, 'assets', 'data', 'course', f), encoding='utf-8'))
        for u in section['units']:
            for w in u.get('words', []) + u.get('phrases', []):
                add(w['hy'])
            for s in u.get('sentences', []):
                add(s['hy'])
            for g in u.get('gaps', []):
                add(g['q'].replace('___', g['a']))
    # Word tiles last: they only matter when tapped in "Собери фразу".
    tiles = []
    for f in index['sections']:
        section = json.load(open(os.path.join(ROOT, 'assets', 'data', 'course', f), encoding='utf-8'))
        for u in section['units']:
            for s in u.get('sentences', []):
                tiles += sentence_tiles(s['hy'])

    levels = json.load(open(os.path.join(ROOT, 'assets', 'data', 'levels.json'), encoding='utf-8'))
    for lvl in levels['levels']:
        for w in lvl.get('words', []):
            add(w['hy'])
        for b in lvl.get('beats', []):
            for q in quoted_armenian(b.get('prompt', '')):
                add(q)
            for o in b.get('options', []):
                add(o['text'])
            add(b.get('word'))

    theater = json.load(open(os.path.join(ROOT, 'assets', 'data', 'theater', 'plays.json'), encoding='utf-8'))
    for p in theater['plays']:
        for w in p['words']:
            add(w['hy'])

    memes = open(os.path.join(ROOT, 'lib', 'data', 'memes.dart'), encoding='utf-8').read()
    for a in re.findall(r"armenian: '([^']+)'", memes):
        add(a)

    for t in tiles:
        add(t)
    return items


def clean(src, dst):
    """Trim leading/trailing silence, mono 24 kHz, small MP3."""
    trim = 'silenceremove=start_periods=1:start_threshold=-50dB'
    subprocess.run(
        ['ffmpeg', '-v', 'error', '-y', '-i', src, '-af', f'{trim},areverse,{trim},areverse,apad=pad_dur=0.08',
         '-ac', '1', '-ar', '24000', '-b:a', '32k', dst],
        check=True,
    )


async def render(items, force):
    sem = asyncio.Semaphore(8)
    todo = [(folder, voice, k, t) for folder, voice in VOICES.items() for k, t in items.items()
            if force or not os.path.exists(os.path.join(OUT, folder, hash_of(k) + '.mp3'))]
    done = 0
    tmp = tempfile.mkdtemp()

    async def one(folder, voice, key, text):
        nonlocal done
        h = hash_of(key)
        raw = os.path.join(tmp, f'{folder}_{h}.mp3')
        async with sem:
            for attempt in range(4):
                try:
                    # Отдельные короткие слова голос иногда не озвучивает — последние попытки берут запасной.
                    await edge_tts.Communicate(text, voice if attempt < 2 else FALLBACK.get(folder, voice), rate=RATE).save(raw)
                    break
                except Exception as e:  # network hiccups: retry
                    if attempt == 3:
                        print(f'  ! {folder} {text}: {e}', file=sys.stderr)
                        return
                    await asyncio.sleep(1 + attempt * 2)
            await asyncio.to_thread(clean, raw, os.path.join(OUT, folder, h + '.mp3'))
            os.remove(raw)
        done += 1
        if done % 100 == 0:
            print(f'  {done}/{len(todo)}')

    await asyncio.gather(*(one(*t) for t in todo))
    return len(todo)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--list', action='store_true')
    ap.add_argument('--force', action='store_true')
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding='utf-8')

    items = collect()
    hashes = {}
    for k in items:
        h = hash_of(k)
        if h in hashes:
            sys.exit(f'Hash collision: "{k}" vs "{hashes[h]}"')
        hashes[h] = k
    if args.list:
        for k, t in items.items():
            print(hash_of(k), k, '|', t)
        print(len(items), 'texts')
        return

    for folder in VOICES:
        os.makedirs(os.path.join(OUT, folder), exist_ok=True)
    n = asyncio.run(render(items, args.force))

    stale = 0
    for folder in VOICES:
        for f in glob.glob(os.path.join(OUT, folder, '*.mp3')):
            if os.path.basename(f)[:-4] not in hashes:
                os.remove(f)
                stale += 1
    size = sum(os.path.getsize(f) for f in glob.glob(os.path.join(OUT, '*', '*.mp3')))
    json.dump({hash_of(k): t for k, t in items.items()},
              open(os.path.join(os.path.dirname(__file__), 'voice_index.json'), 'w', encoding='utf-8'),
              ensure_ascii=False, indent=0)
    print(f'{len(items)} texts x {len(VOICES)} voices, rendered {n}, removed {stale} stale, {size / 1e6:.1f} MB')


if __name__ == '__main__':
    main()
