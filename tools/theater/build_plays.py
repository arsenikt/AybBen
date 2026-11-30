# -*- coding: utf-8 -*-
"""Сценарии Театра языка в удобной для правки записи -> assets/data/theater/plays.json.

    py tools/theater/build_plays.py

Правьте тексты здесь и пересобирайте. Пары идут как (русский, английский). Крючки, подписи постов и теги
для Reels — маркетинговые материалы: они лежат вне репозитория, в AybBenManager/marketing/reels/reels.json.
Факты: Хюбшман 1875; Маштоц, 405, Притчи 1:2; Мшо Чарынтир 1200–1202, около 30 кг, предание о двух женщинах.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "data", "theater", "plays.json")
T = "theater/"


def two(key, pair):
    return {key: pair[0], key + "_en": pair[1]} if pair else {}


def word(hy, tr, ru, en, e):
    return {"hy": hy, "tr": tr, "ru": ru, "en": en, "e": e}


def beat(dur, bg, *layers, top=None, bottom=None, vo=None, note=None, question=None, choices=None, fx=None,
         cam=1.0, to=1.12, big=False, app_only=False):
    b = {"dur": dur, "bg": T + bg, "cam": {"s": cam}, "camTo": {"s": to}}
    for k, v in (("top", top), ("bottom", bottom), ("vo", vo), ("note", note), ("question", question)):
        b.update(two(k, v))
    if layers:
        b["layers"] = list(layers)
    if choices:
        b["choices"] = choices
    if fx:
        b["fx"] = fx
    if big:
        b["big"] = True
    if app_only:
        b["appOnly"] = True
    return b


def sprite(img, w, x, y, loop=None, enter=None):
    """Спрайт; enter = 'up' | 'left' | 'right' — откуда выезжает в начале бита."""
    layer = {"img": T + img, "w": w, "at": {"x": x, "y": y}}
    if enter:
        start = {"up": {"x": x, "y": y + .3, "o": 0}, "left": {"x": x - .5, "y": y, "o": 0},
                 "right": {"x": x + .5, "y": y, "o": 0}}[enter]
        layer["at"] = start
        layer["kf"] = [{"t": .1}, {"t": 1.0, "x": x, "y": y, "o": 1, "ease": "back"}]
    if loop:
        layer["loop"] = loop
    return layer


def actor(i, x, y, say=.5, w=.74, meaning=1.3):
    return {"word": i, "w": w, "at": {"x": x, "y": y}, "sayAt": say, "meaningAt": meaning}


def choice(label, react, ok=False):
    c = {**two("label", label), **two("react", react)}
    if ok:
        c["ok"] = True
    return c


def check(q, opts, opts_en, a):
    return {**two("q", q), "opts": opts, "opts_en": opts_en, "a": a}



# --- 2. Язык, принятый за персидский ----------------------------------------------------------------------
persian = {
    "id": "persian", "n": 2, "emoji": "🌹", "poster": T + "bgt_persian_court",
    **two("title", ("Язык, который приняли за персидский", "The language mistaken for Persian")),
    **two("era", ("Парфянская эпоха → 1875", "Parthian age → 1875")),
    **two("tagline", ("Что скрывалось под чужими словами?", "What was hiding under the borrowed words?")),
    **two("summary", (
        "Века соседства с Ираном оставили в армянском так много слов, что в XIX веке учёные считали его одним из "
        "иранских языков. В 1875 году лингвист Генрих Хюбшман отделил заимствования от собственных корней и "
        "показал: армянский образует самостоятельную ветвь индоевропейской семьи.",
        "Centuries next to Iran left so many words in Armenian that nineteenth-century scholars filed it among the "
        "Iranian languages. In 1875 the linguist Heinrich Hübschmann separated the loans from the native roots and "
        "showed that Armenian is an independent branch of the Indo-European family.")),
    "words": [
        word("վարդ", "vard", "роза", "rose", "🌹"),
        word("նամակ", "namak", "письмо", "letter", "✉️"),
        word("մայր", "mayr", "мать", "mother", "👩"),
        word("երկու", "yerku", "два", "two", "✌️"),
    ],
    "beats": [
        beat(5, "bgt_persian_court", sprite("th_scholar", .62, .5, .55, "float"), fx="sparkles", big=True,
             top=("Этот язык принимали\nза **персидский**", "Scholars took this\nlanguage for **Persian**"),
             bottom=("И долго ошибались", "And they were wrong for years"),
             vo=("Этот язык учёные долго принимали за персидский.", "For years, scholars took this language for Persian."),
             note=("Речь об армянском. До второй половины XIX века его часто относили к иранским языкам.",
                   "This is Armenian. Until the later nineteenth century it was often classed as an Iranian language.")),
        beat(6, "bgt_persian_court", sprite("th_rose", .34, .76, .74, "sway", "up"), actor(0, .5, .45),
             top=("Века рядом с **Ираном**", "Centuries beside **Iran**"),
             bottom=("Даже армянская роза\nпришла оттуда", "Even the Armenian rose\ncame from there"),
             vo=("Армения веками жила рядом с Ираном. Даже слово роза пришло оттуда.",
                 "Armenia lived beside Iran for centuries. Even the word for rose came from there."),
             note=("Династия Аршакидов, правившая Арменией в I–V веках, была парфянского происхождения. "
                   "Слово վարդ (vard) — иранское заимствование.",
                   "The Arsacid dynasty that ruled Armenia from the 1st to the 5th century was of Parthian origin. "
                   "The word վարդ (vard) is an Iranian loan.")),
        beat(6, "bgt_persian_court", sprite("th_letter", .36, .26, .73, "float", "left"), actor(1, .5, .45), cam=1.15, to=1.02,
             top=("И **письмо** тоже", "So did the **letter**"),
             bottom=("Таких слов — **сотни**", "There are **hundreds** like this"),
             vo=("И письмо тоже. Таких слов в армянском сотни.", "So did the word for letter. Armenian has hundreds of these."),
             note=("նամակ (namak) пришло из среднеиранского. Иранский слой — самый крупный среди древних заимствований.",
                   "նամակ (namak) comes from Middle Iranian. The Iranian layer is the largest among the ancient loans.")),
        beat(5, "bgt_persian_study", sprite("th_scholar", .46, .5, .36, "bob"),
             top=("Так что же это\nза язык?", "So what language\nis it?"),
             vo=("Так что же такое армянский? Выберите ответ.", "So what is Armenian? Make your guess."),
             question=("Ваша ставка?", "Your bet?"),
             choices=[
                 choice(("Диалект персидского", "A dialect of Persian"),
                        ("Слова похожи, но грамматика и древние корни другие.",
                         "The words look alike, but the grammar and oldest roots differ.")),
                 choice(("Отдельная индоевропейская ветвь", "Its own Indo-European branch"),
                        ("Да! Отдельная ветвь, как греческий.", "Yes! A branch of its own, like Greek."), True),
                 choice(("Родственник арабского", "A relative of Arabic"),
                        ("Арабский входит в другую семью — семитскую.", "Arabic belongs to another family, the Semitic one.")),
             ],
             note=("Родство языков определяют не по заимствованным словам, а по регулярным звуковым соответствиям "
                   "в самых древних корнях и по грамматике.",
                   "Languages are related not by borrowed words but by regular sound correspondences in their oldest "
                   "roots, and by grammar.")),
        beat(6, "bgt_persian_study", sprite("th_scholar", .66, .5, .55, "float", "right"), fx="dust",
             top=("**1875 год**", "The year **1875**"),
             bottom=("Генрих Хюбшман убрал\nзаимствования", "Heinrich Hübschmann peeled\naway the loanwords"),
             vo=("В тысяча восемьсот семьдесят пятом году Генрих Хюбшман убрал все заимствования.",
                 "In 1875, Heinrich Hübschmann peeled away the borrowed words."),
             note=("После отделения иранских заимствований остался слой из нескольких сотен собственных корней "
                   "с особыми, не иранскими звуковыми законами.",
                   "Once the Iranian loans were removed, a few hundred native roots remained, following their own, "
                   "non-Iranian sound laws.")),
        beat(7, "bgt_persian_roots", actor(2, .5, .38, .4, .66, 1.0), actor(3, .5, .64, 2.8, .66, 1.0), fx="sparkles",
             top=("А под ними —\n**свои корни**", "Underneath were\n**native roots**"),
             vo=("А под ними оказались собственные древние корни. Армянский — отдельная ветвь.",
                 "Underneath were ancient roots of its own. Armenian is a separate branch."),
             note=("մայր (mayr) родственно русскому «мать» и английскому mother. երկու (yerku) восходит к тому же корню, "
                   "что и «два»: знаменитый пример регулярного армянского изменения звуков.",
                   "մայր (mayr) is related to English mother. երկու (yerku) goes back to the same root as two: "
                   "a famous example of a regular Armenian sound change.")),
        beat(6, "bgt_persian_roots", sprite("th_mashtots", .66, .5, .55, "float", "up"), app_only=True,
             top=("Чужие слова\nне сделали его **чужим**", "Borrowed words did not\nmake it **foreign**"),
             bottom=("Язык берёт новое и остаётся собой", "A language borrows and stays itself"),
             note=("То же происходит и сегодня: в разговорной речи живут «мерси» и новые слова из интернета.",
                   "The same still happens today: colloquial speech is happy with «mersi» and new words from the internet.")),
    ],
    "checks": [
        check(("Кто в 1875 году показал, что армянский — отдельная ветвь?", "Who showed in 1875 that Armenian is its own branch?"),
              ["Генрих Хюбшман", "Месроп Маштоц", "Плутарх"], ["Heinrich Hübschmann", "Mesrop Mashtots", "Plutarch"], 0),
        check(("Почему армянский путали с иранскими языками?", "Why was Armenian confused with Iranian languages?"),
              ["Из-за множества заимствований", "Из-за персидского алфавита", "Из-за того, что на нём говорили только в Иране"],
              ["Because of the many loanwords", "Because it used the Persian alphabet", "Because it was only spoken in Iran"], 0),
    ],
}

# --- 5. Маштоц --------------------------------------------------------------------------------------------
mashtots = {
    "id": "mashtots", "n": 5, "emoji": "🪶", "poster": T + "bgt_mashtots_cell",
    **two("title", ("Человек, который дал языку буквы", "The man who gave a language its letters")),
    **two("era", ("405 год", "The year 405")),
    **two("tagline", ("У этого алфавита есть автор", "This alphabet has an author")),
    **two("summary", (
        "В конце IV века по-армянски говорили, а писали на чужих языках. Монах Месроп Маштоц при поддержке "
        "католикоса Саака и царя Врамшапуха создал около 405 года алфавит из 36 букв. Им армяне пишут и сегодня.",
        "Late in the 4th century people spoke Armenian but wrote in other languages. With the support of Catholicos "
        "Sahak and King Vramshapuh, the monk Mesrop Mashtots created an alphabet of 36 letters around the year 405. "
        "Armenians still write with it today.")),
    "words": [
        word("գիր", "gir", "письмо, буква", "writing, a letter", "🪶"),
        word("իմաստություն", "imastutyun", "мудрость", "wisdom", "🦉"),
        word("այբուբեն", "aybuben", "алфавит", "alphabet", "🔤"),
        word("գիրք", "girk", "книга", "book", "📖"),
    ],
    "beats": [
        beat(5, "bgt_mashtots_cell", sprite("th_mashtots", .76, .5, .55, "float"), fx="sparkles", big=True,
             top=("У этих букв\nесть **автор**", "These letters have\nan **author**"),
             bottom=("Мы знаем его имя", "And we know his name"),
             vo=("У этих букв есть автор. И мы знаем его имя.", "These letters have an author. And we know his name."),
             note=("Редкий случай: у алфавита есть известный создатель — Месроп Маштоц (ок. 362–440). "
                   "О нём написал его ученик Корюн.",
                   "A rare case: an alphabet with a known creator, Mesrop Mashtots (c. 362–440). "
                   "His student Koryun wrote his life.")),
        beat(6, "bgt_mashtots_road", sprite("th_king", .5, .28, .55, "bob", "left"),
             sprite("th_mashtots", .5, .74, .57, "bob", "right"),
             top=("Говорят по-армянски,\nа пишут **на чужих**", "They speak Armenian\nbut write in **other\ntongues**"),
             bottom=("Конец IV века", "Late 4th century"),
             vo=("Конец четвёртого века. Говорят по-армянски, а пишут на чужих языках.",
                 "Late fourth century. People speak Armenian but write in other languages."),
             note=("Для письма использовали греческий, сирийский и персидский. Церковную службу народ понимал с трудом. "
                   "Царь Врамшапух и католикос Саак Партев поддержали поиск своей письменности.",
                   "Greek, Syriac and Persian served for writing, and people struggled to follow church services. "
                   "King Vramshapuh and Catholicos Sahak Partev backed the search for a native script.")),
        beat(6, "bgt_mashtots_road", sprite("th_mashtots", .46, .5, .38, "float"), actor(0, .5, .66), cam=1.05, to=1.2,
             top=("Маштоц отправляется\n**в путь**", "Mashtots sets out\non a **journey**"),
             vo=("Маштоц отправляется в путь, чтобы дать языку письмо.", "Mashtots sets out to give his language a script."),
             note=("Корюн рассказывает о поездке в Эдессу и Самосату. Греческий каллиграф Руфин помог придать буквам форму.",
                   "Koryun describes the journey to Edessa and Samosata. A Greek calligrapher, Rufinus, helped shape "
                   "the letters.")),
        beat(5, "bgt_mashtots_cell", sprite("th_scroll", .42, .5, .34, "float", "up"),
             top=("Что он написал\n**первым**?", "What did he\nwrite **first**?"),
             vo=("Что он написал новыми буквами первым?", "What did he write first with the new letters?"),
             question=("Ваша ставка?", "Your bet?"),
             choices=[
                 choice(("Имя царя", "The king's name"),
                        ("Нет, первой была не похвала власти.", "No, it was not praise for the crown.")),
                 choice(("Строку о мудрости", "A line about wisdom"),
                        ("Да! Начало Книги притчей о мудрости.", "Yes! The opening of Proverbs, about wisdom."), True),
                 choice(("Список букв", "A list of the letters"),
                        ("Он начал сразу с живого предложения.", "He started with a real sentence.")),
             ],
             note=("По преданию, первой записанной фразой стала Притч 1:2.",
                   "Tradition holds that the first sentence written was Proverbs 1:2.")),
        beat(7, "bgt_mashtots_cell", sprite("th_scroll", .38, .5, .33, "float"), actor(1, .5, .57, 1.4, .78),
             fx="sparkles",
             top=("«Познать **мудрость**\nи наставление…»", "“To know **wisdom**\nand instruction…”"),
             bottom=("Притчи 1:2", "Proverbs 1:2"),
             vo=("Познать мудрость и наставление. С этой строки начинается армянская письменность.",
                 "To know wisdom and instruction. Armenian writing begins with this line."),
             note=("Ճանաչել զիմաստութիւն եւ զխրատ — так начинается эта строка на древнеармянском (грабаре). "
                   "Сегодня слово пишется իմաստություն.",
                   "Ճանաչել զիմաստութիւն եւ զխրատ: so the line begins in Classical Armenian. "
                   "Today the word is spelled իմաստություն.")),
        beat(8, "bgt_mashtots_stone", sprite("th_mashtots", .34, .5, .33, "float", "up"), actor(2, .5, .56, 2.4, .8, 1.4),
             fx="sparkles",
             top=("**Айб** + **Бен** =\nалфавит", "**Ayb** + **Ben** =\nalphabet"),
             bottom=("36 букв Маштоца\nживут и сегодня", "Mashtots's 36 letters\nare still alive"),
             vo=("Первые буквы, Айб и Бен, дали название алфавиту. Теперь вы знаете, почему приложение зовут Айб Бен.",
                 "The first letters, Ayb and Ben, named the alphabet. Now you know why the app is called Ayb Ben."),
             note=("Позже добавились Օ и Ֆ, а в современном письме есть ещё знак և.",
                   "Օ and Ֆ were added later, and modern spelling also has the sign և.")),
        beat(6, "bgt_mashtots_stone", actor(3, .5, .55), app_only=True,
             top=("Буквы открыли дорогу\n**книгам**", "Letters opened the way\nto **books**"),
             bottom=("V век называют золотым", "The 5th century is called golden"),
             note=("Сразу началась большая переводческая работа: Библию и труды античных и христианских авторов "
                   "перевели на армянский.",
                   "A great translation effort began at once: the Bible and works of classical and Christian authors.")),
    ],
    "checks": [
        check(("Около какого года создан армянский алфавит?", "Around what year was the Armenian alphabet created?"),
              ["405", "782 до н. э.", "1512"], ["405", "782 BC", "1512"], 0),
        check(("Сколько букв было у Маштоца?", "How many letters did Mashtots create?"),
              ["36", "26", "50"], ["36", "26", "50"], 0),
    ],
}

# --- 8. Книга, разделённая пополам ------------------------------------------------------------------------
msho = {
    "id": "msho", "n": 8, "emoji": "📖", "poster": T + "bgt_msho_monastery",
    **two("title", ("Книга, разделённая пополам", "The book split in two")),
    **two("era", ("1202 → 1915 → сегодня", "1202 → 1915 → today")),
    **two("tagline", ("Огромную рукопись спасали по частям", "A giant manuscript saved in halves")),
    **two("summary", (
        "Мшо Чарынтир — огромный сборник проповедей, переписанный и украшенный в 1200–1202 годах. По самому "
        "известному преданию, в 1915 году две женщины спасли его, разделив пополам: целиком унести было не по силам. "
        "Сегодня книга хранится в ереванском Матенадаране.",
        "The Homiliary of Mush is a giant collection of sermons, copied and illuminated in 1200–1202. In the best known "
        "account, two women saved it in 1915 by splitting it in two, as it was too heavy to carry whole. Today it is "
        "kept in the Matenadaran in Yerevan.")),
    "words": [
        word("ձեռագիր", "dzeragir", "рукопись", "manuscript", "📜"),
        word("կին", "kin", "женщина", "woman", "👩"),
        word("տուն", "tun", "дом", "home", "🏠"),
        word("գիրք", "girk", "книга", "book", "📖"),
    ],
    "beats": [
        beat(5, "bgt_msho_monastery", sprite("th_book", .76, .5, .55, "float"), fx="dust", big=True,
             top=("Эту книгу **разделили**,\nчтобы спасти", "This book was **split**\nto save it"),
             bottom=("Целиком её было не унести", "It was too heavy to carry whole"),
             vo=("Эту книгу разделили пополам, чтобы спасти.", "This book was split in two to save it."),
             note=("Речь о Мшо Чарынтире, крупнейшей из сохранившихся армянских рукописей.",
                   "This is the Homiliary of Mush, the largest surviving Armenian manuscript.")),
        beat(7, "bgt_msho_monastery", sprite("th_book", .44, .5, .36, "float"), actor(0, .5, .57, 1.0, .76),
             top=("**1202 год**", "The year **1202**"),
             bottom=("Около 30 кг пергамента,\nисписанного от руки", "About 30 kg of parchment,\ncopied by hand"),
             vo=("Тысяча двести второй год. Около тридцати килограммов пергамента, и всё написано от руки.",
                 "The year 1202. About thirty kilograms of parchment, all written by hand."),
             note=("ձեռագիր (dzeragir) складывается из ձեռք «рука» и գիր «письмо»: буквально «рукопись», как по-русски.",
                   "ձեռագիր (dzeragir) joins ձեռք «hand» and գիր «writing»: literally a manuscript.")),
        beat(7, "bgt_msho_road", sprite("th_women", .5, .5, .38, "bob", "left"), actor(1, .5, .62, 1.6, .56),
             top=("**1915 год.** Книгу находят\nдве женщины", "**1915.** Two women\nfind the book"),
             bottom=("Так говорит известное предание", "So the best known story goes"),
             vo=("Тысяча девятьсот пятнадцатый год. Посреди беды книгу находят две женщины.",
                 "1915. In the middle of catastrophe, two women find the book."),
             note=("1915 год — время геноцида армян. Люди, спасаясь, уносили с собой и рукописи. "
                   "Подробности этой истории в разных рассказах различаются.",
                   "1915 was the time of the Armenian genocide. People fleeing carried manuscripts with them. "
                   "Accounts of this story differ in their details.")),
        beat(5, "bgt_msho_road", sprite("th_book", .5, .5, .37),
             top=("Она слишком\n**тяжёлая**", "It is too\n**heavy**"),
             vo=("Книга слишком тяжёлая. Что бы сделали вы?", "The book is too heavy. What would you do?"),
             question=("Как поступить?", "What now?"),
             choices=[
                 choice(("Спрятать целиком", "Hide it whole"),
                        ("Прятали многое, но эту книгу, по преданию, понесли с собой.",
                         "Much was hidden, but this book, the story says, was carried away.")),
                 choice(("Разделить пополам", "Split it in two"),
                        ("Да. По преданию, женщины поступили именно так.", "Yes. In the story, that is what the women did."),
                        True),
                 choice(("Взять несколько страниц", "Take a few pages"),
                        ("Они не бросили ни одну из половин.", "They did not give up on either half.")),
             ],
             note=("Разделённую книгу можно было нести вдвоём.", "Split in two, the book could be carried.")),
        beat(6, "bgt_msho_road",
             {"img": T + "th_book_half", "w": .44, "at": {"x": .5, "y": .52},
              "kf": [{"t": .6}, {"t": 2.2, "x": .24, "r": -8}]},
             {"img": T + "th_book_half", "w": .44, "flip": True, "at": {"x": .5, "y": .52},
              "kf": [{"t": .6}, {"t": 2.2, "x": .76, "r": 8}]},
             top=("Две половины —\n**два пути**", "Two halves,\n**two roads**"),
             bottom=("Каждую спасали отдельно", "Each was saved separately"),
             vo=("Две половины, два пути. Каждую спасали отдельно.", "Two halves, two roads. Each was saved separately."),
             note=("Части попали в безопасное место разными дорогами.", "The parts reached safety by different roads.")),
        beat(7, "bgt_msho_museum",
             {"img": T + "th_book_half", "w": .44, "at": {"x": .16, "y": .37, "o": 0},
              "kf": [{"t": .2}, {"t": 1.7, "x": .36, "o": 1}, {"t": 2.2, "o": 0}]},
             {"img": T + "th_book_half", "w": .44, "flip": True, "at": {"x": .84, "y": .37, "o": 0},
              "kf": [{"t": .2}, {"t": 1.7, "x": .64, "o": 1}, {"t": 2.2, "o": 0}]},
             {"img": T + "th_book", "w": .64, "at": {"x": .5, "y": .37, "o": 0}, "kf": [{"t": 1.7}, {"t": 2.2, "o": 1}]},
             actor(2, .5, .62, 3.2, .56, 1.0), fx="sparkles",
             top=("И они **встретились**", "And they **met** again"),
             bottom=("Матенадаран, Ереван", "The Matenadaran, Yerevan"),
             vo=("Позже половины встретились снова. Сегодня книга дома, в Ереване.",
                 "Later the halves met again. Today the book is home, in Yerevan."),
             note=("Матенадаран — институт и музей древних рукописей имени Месропа Маштоца.",
                   "The Matenadaran is the Mesrop Mashtots Institute and Museum of Ancient Manuscripts.")),
        beat(6, "bgt_msho_museum", actor(3, .5, .55), app_only=True,
             top=("Одна **книга** —\nпамять многих людей", "One **book**,\nthe memory of many"),
             bottom=("Берегут то, что читают", "People save what they read"),
             note=("Матенадаран хранит тысячи армянских рукописей.",
                   "The Matenadaran keeps thousands of Armenian manuscripts.")),
    ],
    "checks": [
        check(("Где сегодня хранится Мшо Чарынтир?", "Where is the Homiliary of Mush kept today?"),
              ["В Матенадаране", "В крепости Эребуни", "В Британском музее"],
              ["In the Matenadaran", "At the Erebuni fortress", "In the British Museum"], 0),
        check(("Почему, по преданию, книгу разделили?", "Why, in the story, was the book split?"),
              ["Целиком она была слишком тяжёлой", "Чтобы продать по частям", "Чтобы переписать быстрее"],
              ["It was too heavy to carry whole", "To sell it in parts", "To copy it faster"], 0),
    ],
}

UPCOMING = [
    (1, "🏺", ("Город старше Рима", "A city older than Rome"), ("782 до н. э.", "782 BC")),
    (3, "👑", ("Тигран: от моря до моря", "Tigran: from sea to sea"), ("I век до н. э.", "1st century BC")),
    (4, "⛪", ("Вера и новые слова", "Faith and new words"), ("301 год", "The year 301")),
    (6, "📚", ("Королева переводов", "The queen of translations"), ("V век", "5th century")),
    (7, "🛡️", ("Аварайр", "Avarayr"), ("451 год", "The year 451")),
    (9, "🖨️", ("Первая печатная книга", "The first printed book"), ("1512 год", "The year 1512")),
    (10, "🌍", ("Два армянских", "Two Armenians"), ("XIX–XX века", "19th–20th century")),
    (11, "✍️", ("Реформа письма", "The spelling reform"), ("1922 год", "The year 1922")),
    (12, "📱", ("Мерси, джан!", "Mersi, jan!"), ("Сегодня", "Today")),
]


def main():
    plays = [persian, mashtots, msho]
    upcoming = [{"n": n, "emoji": e, **two("title", t), **two("era", era)} for n, e, t, era in UPCOMING]
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"plays": plays, "upcoming": upcoming}, f, ensure_ascii=False, indent=1)
        f.write("\n")
    for p in plays:
        total = sum(b["dur"] for b in p["beats"] if not b.get("appOnly"))
        print("%-9s битов: %d, в ролике около %d с" % (p["id"], len(p["beats"]), total + 4))


if __name__ == "__main__":
    main()
