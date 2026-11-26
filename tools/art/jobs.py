# -*- coding: utf-8 -*-
"""Промпты Gemini для всех графических слотов AybBen (единый источник; GEMINI_PROMPTS.md — описание).

    py tools/art/jobs.py              # таблица: ключ, пропорции
    py tools/art/jobs.py --json       # [{"key", "aspect", "prompt"}] для автоматизации
    py tools/art/jobs.py <ключ>       # один промпт целиком

Конвейер (без загрузок и диалогов сохранения): промпт -> Gemini во встроенном браузере («Создание изображений»,
модель Flash, нужные пропорции) -> tools/art/gemini_bridge.js отдаёт картинку base64-результатом javascript_tool
-> py tools/art/assemble_b64.py <ключ> <файл результата> -> py tools/art/optimize.py (-> assets/*.webp).
Иконка приложения: app_icon -> py tools/art/make_app_icon.py.
"""
import json
import sys

STYLE = ("3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden-hour lighting, "
         "rich saturated palette of apricot orange, pomegranate red, warm gold, dusty-pink Armenian tuff stone and "
         "dusk purple, gentle rim light, clean readable silhouette, polished render.")
CHAR = ("3D stylized mobile casual game character, Pixar-like style, big expressive eyes, soft rounded shapes, "
        "warm golden rim light, polished render.")
ICON = "3D stylized mobile casual game item icon, Pixar-like style, soft rounded shapes, warm lighting, glossy polished render."
MEME = ("Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions. " + STYLE)
NO_TEXT = "No text, no letters, no numbers, no watermark."
CHROMA = ("Centered with generous padding, isolated on a flat solid pure chroma-key green (#00FF00) background, "
          "no shadow on the background, no green anywhere on the object.")
WHITE = "Single object, centered with generous padding, on a plain solid white background."

JOBS = []


def job(key, aspect, prompt, cells=None):
    j = {"key": key, "aspect": aspect, "prompt": prompt}
    if cells:
        j["cells"] = cells
    JOBS.append(j)


# --- Фоны 9:16 -------------------------------------------------------------------------------------------
BG = "Vertical 9:16 mobile game background, no people. "
job("bg_home", "9:16", BG + "Panoramic view of Yerevan from the top of the Cascade stairs at golden hour: warm dusty-pink "
    "tuff buildings, terraced fountains and gardens in the foreground, the snow-capped twin peaks of Mount Ararat glowing "
    "on the horizon under a peach and lavender sky, soft haze. The lower half is calm and slightly darker so UI can sit on "
    "top. " + STYLE + " " + NO_TEXT)
job("bg_alphabet", "9:16", BG + "Interior of an ancient Armenian monastery scriptorium at dusk: tall carved pink tuff stone "
    "arches, a wooden writing desk with parchment scrolls, a quill and ink pot, flickering candles, abstract glowing golden "
    "calligraphic swirls floating like fireflies (decorative, not letters). Through an arched window, Mount Ararat under a "
    "purple twilight sky. The center of the image stays soft and uncluttered. " + STYLE + " " + NO_TEXT)
job("bg_battle", "9:16", BG + "The mighty walls and round towers of an ancient Armenian hilltop fortress built of warm pink "
    "and ochre tuff, red-and-gold banners on the towers, on the left side of the image; a wide open dusty plain in the "
    "middle where a battle will happen; snow-capped Mount Ararat in the distance under a dramatic orange sunset sky. Epic "
    "but friendly, kid-appropriate. " + STYLE + " " + NO_TEXT)
job("bg_feast", "9:16", BG + "A warm Armenian family feast in a cozy courtyard at night: a long wooden table with a white "
    "tablecloth, stacks of thin lavash bread, bowls of fresh herbs, cheese, bright red pomegranates, grapes, apricots, "
    "plates of dolma and skewers of khorovats barbecue, clay jugs, warm string lights and lanterns, a grapevine pergola, "
    "a hint of Mount Ararat silhouette in the dark blue sky. Empty chairs. " + STYLE + " " + NO_TEXT)
job("bg_yerevan_street", "9:16", BG + "A sunny morning on a pedestrian avenue in central Yerevan: elegant pink and apricot "
    "tuff buildings with arched windows and balconies, outdoor cafe tables with parasols, young plane trees, a yellow taxi "
    "parked at the side, Mount Ararat visible at the far end of the street in a clear pastel-blue sky. The center of the "
    "street is open and uncluttered. " + STYLE + " No text, no letters, no signs with writing, no watermark.")
job("bg_memes", "9:16", BG + "The colorful Vernissage open-air flea market in Yerevan on a bright day: stalls with hanging "
    "red-and-gold Armenian carpets, carved wooden souvenirs, ceramic pomegranates, painted plates, strings of churchkhela, "
    "warm sunlight through fabric awnings. Slightly soft and defocused so sticker cards can sit on top. " + STYLE + " " + NO_TEXT)

# --- Персонажи 1:1 ---------------------------------------------------------------------------------------
PORTRAIT = "Square 1:1 character portrait, head and shoulders, centered, facing the viewer. "
job("char_mashtots", "1:1", PORTRAIT + "Mesrop Mashtots, the wise and kind 5th-century Armenian monk who invented the "
    "Armenian alphabet: long dark wavy beard with a few grey streaks, warm brown eyes, gentle knowing smile, dark hooded "
    "monastic robe with subtle gold embroidery, holding a feather quill near his chest, small glowing golden sparkles "
    "around the quill. Friendly mentor energy. Plain soft warm apricot-to-purple gradient background. " + CHAR + " " + NO_TEXT)
job("char_tigran", "1:1", PORTRAIT + "King Tigran the Great of ancient Armenia as a heroic but friendly game character: "
    "curly dark beard, confident warm smile, tall Armenian royal tiara in gold and deep red decorated with an "
    "eight-pointed star between two eagles, rich red and gold royal cloak with a golden brooch, bronze armor details. "
    "Plain soft sunset orange gradient background. " + CHAR + " " + NO_TEXT)
job("char_legionary", "1:1", PORTRAIT + "A comical chubby ancient Roman legionary as a kid-friendly cartoon enemy: round "
    "face, grumpy pout with puffed cheeks, oversized shiny bronze helmet with a bright red crest slipping over his "
    "eyebrows, red tunic, segmented armor, small red rectangular shield. Funny and harmless, not scary. Plain soft "
    "dusty-pink gradient background. " + CHAR + " " + NO_TEXT)
job("char_tamada", "1:1", "Square 1:1 character portrait, waist up, centered. A jolly middle-aged Armenian toastmaster "
    "(tamada): thick black mustache, rosy cheeks, huge warm laughing smile, crisp white shirt with rolled sleeves, raising "
    "a glass high in a toast. Charismatic and funny. Plain warm night-orange gradient background. " + CHAR + " " + NO_TEXT)
job("char_tatik", "1:1", "Square 1:1 character portrait, waist up, centered. A loving Armenian grandmother (tatik): short "
    "silver curly hair, round glasses, rosy cheeks, huge caring smile, floral apron over a burgundy dress, proudly holding "
    "a big plate piled with grape-leaf dolma toward the viewer as if insisting you eat more. Plain soft apricot gradient "
    "background. " + CHAR + " " + NO_TEXT)
job("char_aram", "1:1", "Square 1:1 character portrait, waist up, centered. Aram, a cheerful modern young man from Yerevan "
    "in his mid-20s: dark curly hair, short trimmed beard, big friendly grin, denim jacket over a mustard hoodie, holding a "
    "small cup of Armenian coffee, giving a little wave. Plain soft sky-blue to apricot gradient background. " + CHAR + " " + NO_TEXT)

# --- Интерфейс -------------------------------------------------------------------------------------------
job("ui_logo", "16:9", "Wide 16:9 mobile game logo. The word \"AybBen\" in big chunky glossy 3D letters made of polished "
    "gold with a warm apricot-orange inner glow, playful bouncy letter shapes, a thin pomegranate-red outline, a small "
    "decorative Armenian eternity-sign rosette above the letters, tiny golden sparkles. " + CHROMA + " 3D stylized mobile "
    "casual game title logo, polished render. Only the text \"AybBen\", spelled exactly A-y-b-B-e-n, no other text, no watermark.")
job("ui_coin", "1:1", "Square 1:1 game icon. A single shiny thick gold coin seen from the front at a slight angle, with an "
    "embossed Armenian eternity-sign (arevakhach) rosette in the center, a beveled rim with tiny dots, bright specular "
    "highlights. " + CHROMA + " " + ICON + " " + NO_TEXT)
job("ui_chest", "1:1", "Square 1:1 game icon. A small treasure chest for a daily reward, warm wood with gold metal "
    "corners, decorated with red-and-gold Armenian carpet ornaments and a pomegranate motif, the lid slightly open with "
    "golden light and a few gold coins spilling out, sparkles. " + CHROMA + " " + ICON + " " + NO_TEXT)
job("ui_freeze", "1:1", "Square 1:1 game power-up icon. A glowing icy-blue snowflake crystal gem with six faceted arms, a "
    "frosty white core, tiny ice sparkles and a cold cyan glow, representing a freeze-time power-up. " + CHROMA + " " + ICON
    + " " + NO_TEXT)
job("ui_fortress", "1:1", "Square 1:1 game icon. A compact, cute ancient Armenian stone fortress in three-quarter front "
    "view: two round towers and a wall with battlements of warm pink tuff stone, a heavy wooden gate, small red-and-gold "
    "banners, standing on a small rocky base. Toy-like proportions. " + CHROMA + " " + ICON + " " + NO_TEXT)
job("ui_card_frame", "3:4", "Vertical 3:4 game card frame filling the whole image, front view, flat. A playing-card frame "
    "with a thick ornate golden border inspired by Armenian khachkar stone lace carving (interlaced knots, small rosettes "
    "in the corners), and a large completely empty smooth warm-cream parchment center taking about 75 percent of the card, "
    "soft paper texture, gentle inner shadow at the edges. 3D stylized mobile casual game UI, polished render. The center "
    "must be empty and light. No text, no letters, no symbols, no watermark.")
job("ui_stone_tile", "1:1", "Square 1:1 game UI tile filling the whole image, top-down front view. A single square letter "
    "tile carved from warm light-pink Armenian tuff stone, rounded beveled edges, subtle porous stone texture, a soft "
    "highlight on the top edge and a slightly darker bottom edge. The face is completely blank, flat and light so a dark "
    "letter can be placed on top. 3D stylized mobile casual game UI, polished render. No text, no letters, no symbols, "
    "no watermark.")
job("ui_qte_button", "1:1", "Square 1:1 game UI button. A big round glossy arcade push-button seen from the front: "
    "electric sky-blue dome with a bright white specular highlight, a thick polished gold ring with a subtle Armenian "
    "ornament pattern, soft cyan outer glow. The center of the dome is empty and smooth. " + CHROMA + " 3D stylized mobile "
    "casual game UI, polished render. " + NO_TEXT)

# --- Иконки «лови угощения» (внутри белого пузыря — белый фон подходит) ----------------------------------
POPS = {
    "pop_apricot": "A plump ripe Armenian apricot with a small green leaf, velvety orange skin with a rosy blush",
    "pop_grapes": "A juicy bunch of dark purple grapes with a curly vine tendril and one green leaf",
    "pop_lavash": "A soft folded sheet of thin Armenian lavash flatbread with golden baked spots",
    "pop_khorovats": "Two metal skewers of Armenian khorovats barbecue: grilled meat chunks, charred tomatoes and "
                     "peppers, a sprig of herbs",
    "pop_coffee": "A small traditional copper jazzve coffee pot next to a tiny ornate cup of Armenian coffee with thick foam",
    "pop_taxi": "A cute chunky yellow city taxi car in toy-like proportions, front three-quarter view",
    "pop_gata": "A round golden Armenian gata sweet bread with an ornate patterned glazed top, one slice cut out",
    "pop_sweets": "Two strings of Armenian sujukh (churchkhela) walnut sweets in deep red grape glaze, tied with a string",
    "pop_phone": "A modern smartphone buzzing with empty notification bubbles, with a small red warning glow",
    "pop_roadworks": "A red-and-white striped road construction barrier with an orange traffic cone and a small warning lamp",
}
for key, subject in POPS.items():
    job(key, "1:1", "Square 1:1 game item icon. " + subject + ". " + WHITE + " " + ICON + " " + NO_TEXT)

# --- Листы иконок 3x3 на хромакее (py tools/art/slice_sheet.py -> assets/icons/<ячейка>.webp) --------------
# Один запрос = девять иконок в одном стиле и масштабе. Порядок ячеек: слева направо, сверху вниз.
SHEET_STYLE = ("Every icon is a chunky glossy 3D object in three-quarter view, the same scale, soft rounded toy-like "
               "shapes, warm light from the top left, gentle golden rim light, rich saturated palette of apricot "
               "orange, pomegranate red, warm gold, turquoise, dusty-pink Armenian tuff stone and dusk purple, "
               "3D stylized mobile casual game icon set, Pixar-like style, polished volumetric 3D render with soft "
               "shading, no black outlines, not flat, not a 2D cartoon drawing.")


def sheet(key, items, grid=3):
    names = [n for n, _ in items]
    assert len(names) == grid * grid, key
    rows = []
    for r in range(grid):
        row = items[r * grid:(r + 1) * grid]
        rows.append("Row %d, left to right: %s." % (r + 1, "; ".join("(%d) %s" % (r * grid + i + 1, d)
                                                                     for i, (_, d) in enumerate(row))))
    word = {2: "four", 3: "nine"}[grid]
    prompt = ("Square 1:1 game icon sheet: a precise %dx%d grid of %s separate icons, each one centered in its own "
              "equal square cell with wide empty margins around it, nothing touching or crossing the cell borders, "
              "no overlapping between icons. %s %s Flat solid pure chroma-key green (#00FF00) background everywhere, "
              "no grid lines, no frames, no cast shadows on the background, no green on the objects. "
              "No text, no letters, no numbers, no digits, no watermark."
              % (grid, grid, word, " ".join(rows), SHEET_STYLE))
    job(key, "1:1", prompt, names)


sheet("sheet_sections", [
    ("ico_s_alphabet", "an open ancient parchment manuscript with a feather quill and glowing golden swirl sparkles"),
    ("ico_s_basics", "a pair of cute chunky red sneakers with white laces, the first steps of a journey"),
    ("ico_s_grammar1", "three interlocking jigsaw puzzle pieces in apricot, turquoise and pomegranate red"),
    ("ico_s_culture", "a traditional Armenian wooden duduk flute lying across a split-open ruby pomegranate"),
    ("ico_s_daily", "a cozy little house of pink tuff stone with a red roof and a warm glowing window"),
    ("ico_s_city", "a tiny city diorama of three pink and apricot tuff buildings with arched windows on a round base"),
    ("ico_s_modern", "a modern smartphone with glowing turquoise screen and small floating empty chat bubbles"),
    ("ico_s_grammar2", "two meshing polished golden cogwheels"),
    ("ico_lock", "a chunky closed golden padlock with a keyhole"),
])
sheet("sheet_units1", [
    ("ico_u_greet", "a chunky 3D toy-like open hand waving hello with small motion arcs"),
    ("ico_u_meet", "two chunky 3D toy-like hands in a warm handshake with a tiny heart sparkle"),
    ("ico_u_num1", "a small stack of three wooden toy counting blocks with painted dots like dice faces"),
    ("ico_u_num2", "a wooden abacus with colorful beads"),
    ("ico_u_family", "three cute round house-shaped birdhouses of different sizes standing together, big, medium and small"),
    ("ico_u_colors", "a painter's wooden palette with red, yellow, blue and purple paint blobs and a brush"),
    ("ico_u_g_be", "a golden balance scale in perfect equilibrium"),
    ("ico_u_g_pron", "a chunky 3D toy-like hand with the index finger pointing at a small shining gem"),
    ("ico_u_g_plural", "three identical cute yellow rubber ducklings in a row"),
])
sheet("sheet_units2", [
    ("ico_u_g_questions", "a big glossy pomegranate-red 3D question mark"),
    ("ico_u_food", "a wicker tray with folded lavash bread, a wedge of white cheese and two red radishes"),
    ("ico_u_cafe", "a tiny ornate cup of Armenian coffee with foam next to a copper jazzve pot"),
    ("ico_u_market", "a wicker basket full of apricots, grapes and a pomegranate"),
    ("ico_u_home", "a plump cozy armchair with a red-and-gold carpet-pattern cushion"),
    ("ico_u_clothes", "a folded apricot-colored sweater with a striped scarf on top"),
    ("ico_u_time", "a round retro alarm clock with two bells, the dial blank without numbers"),
    ("ico_u_days", "a tear-off desk calendar with a red ring binding, the pages blank"),
    ("ico_u_weather", "a smiling sun peeking from behind a fluffy cloud with a few raindrops"),
])
sheet("sheet_units3", [
    ("ico_u_city_nav", "a brass compass with a red needle"),
    ("ico_u_transport", "a cute toy-like subway metro train car, front three-quarter view"),
    ("ico_u_shopping", "two colorful paper shopping bags with rope handles"),
    ("ico_u_health", "a white first aid kit box with a red cross and a stethoscope draped over it"),
    ("ico_u_work", "a brown leather briefcase with golden clasps"),
    ("ico_u_study", "a graduation cap with a golden tassel sitting on a stack of two books"),
    ("ico_u_travel", "a vintage suitcase with round travel stickers and a leather strap"),
    ("ico_u_phone", "a smartphone with a glowing turquoise wifi signal symbol floating above it"),
    ("ico_u_social", "two overlapping chat bubbles, one turquoise and one pomegranate with a small heart"),
])
sheet("sheet_units4", [
    ("ico_u_apps", "a cute delivery scooter with a box on the back"),
    ("ico_u_bank", "a golden bank card leaning against a small stack of gold coins"),
    ("ico_u_sport", "a classic soccer ball next to a small golden medal"),
    ("ico_u_fun", "a movie clapperboard with a golden music note beside it"),
    ("ico_u_emotions", "a round glossy happy smiling face ball with rosy cheeks"),
    ("ico_u_feast", "two clinking glasses of red wine with a small bunch of grapes"),
    ("ico_u_slang", "a pair of cool dark sunglasses with a golden sparkle"),
    ("ico_u_holidays", "a festive party popper bursting with confetti and streamers"),
    ("ico_u_history", "an ancient round stone fortress tower of pink tuff with a small red banner"),
])
sheet("sheet_units5", [
    ("ico_u_g_present", "a glowing round turquoise gem with a white play triangle"),
    ("ico_u_g_neg", "a round red stop sign gem with a white horizontal bar"),
    ("ico_u_g_past", "an old brass pocket watch with an open lid"),
    ("ico_u_g_future", "a small cute rocket taking off with an apricot flame"),
    ("ico_u_g_modal", "an archery target with a dart in the bullseye"),
    ("ico_u_g_cases", "a red map location pin standing on a small folded map"),
    ("ico_review", "two glossy turquoise circular arrows forming a loop"),
    ("ico_crown", "a small golden crown with ruby gems"),
    ("ico_gift", "a gift box wrapped in pomegranate-red paper with a golden ribbon bow"),
])
sheet("sheet_kinds1", [
    ("ico_k_letters", "a stack of three blank pink tuff stone tiles with golden sparkles"),
    ("ico_k_sound", "a golden gramophone horn with small sound waves"),
    ("ico_k_name", "a blank luggage name tag with a red string"),
    ("ico_k_letterPairs", "two jigsaw puzzle pieces clicking together, gold and turquoise"),
    ("ico_k_mixed", "a swirling spiral candy-like gem in apricot, purple and turquoise"),
    ("ico_k_read", "a golden magnifying glass over an open book"),
    ("ico_k_learn", "an open storybook with a red ribbon bookmark and sparkles"),
    ("ico_k_quizRu", "a thought bubble with a small question mark inside"),
    ("ico_k_pairs", "two interlinked chain rings, one gold and one turquoise"),
])
sheet("sheet_kinds2", [
    ("ico_k_quizHy", "a turquoise speech bubble with three dots"),
    ("ico_k_phrases", "a golden megaphone with small sound waves"),
    ("ico_k_swipe", "a playing card tilted sideways with a curved turquoise arrow"),
    ("ico_k_spell", "two crossed short swords over a round red shield"),
    ("ico_k_gaps", "a yellow pencil with a pink eraser writing on a small paper"),
    ("ico_k_build", "a small wall of stacked toy bricks in pink tuff and apricot"),
    ("ico_k_scene", "a pair of theater comedy and tragedy masks in gold and red"),
    ("ico_k_boss", "a golden trophy cup with two handles and a ruby gem"),
    ("ico_k_review", "a glowing hourglass with turquoise sand and circular arrows around it"),
])
sheet("sheet_stats", [
    ("ico_flame", "a lively orange and yellow flame"),
    ("ico_star", "a plump glossy golden star"),
    ("ico_bolt", "a glossy yellow lightning bolt"),
    ("ico_check", "a round turquoise badge with a white check mark"),
    ("ico_bulb", "a glowing warm light bulb with sparkles"),
    ("ico_timer", "a small stopwatch with a red button, blank dial"),
    ("ico_calm", "a pink lotus flower floating on a small turquoise water ripple"),
    ("ico_books", "a stack of three colorful books"),
    ("ico_speech", "two small chat bubbles, one apricot and one turquoise"),
])
# Медальоны узлов тропы уроков: иконка урока кладётся сверху в пустой центр.
job("sheet_nodes", "1:1",
    "Square 1:1 game UI sheet: a precise 2x2 grid of four separate round medallion buttons seen straight from the "
    "front, each centered in its own equal square cell with wide empty margins, same size, nothing touching the cell "
    "borders. Each medallion is a thick beveled ring with a large completely empty smooth flat center disc. "
    "Row 1, left to right: (1) polished gold ring with tiny Armenian knot ornaments and a warm cream center; "
    "(2) glowing apricot-orange and pomegranate-red ring with a bright warm glow and a soft peach center. "
    "Row 2, left to right: (3) matte grey stone ring with a dark slate grey center, dull and inactive; "
    "(4) glossy turquoise ring with small gold rivets and a pale mint center. "
    "3D stylized mobile casual game UI, polished render. Flat solid pure chroma-key green (#00FF00) background, "
    "no grid lines, no cast shadows on the background, no green on the objects. " + NO_TEXT,
    ["node_done", "node_current", "node_locked", "node_review"])
# Подложка карточек: растягивается 9-slice (centerSlice), поэтому центр и прямые края однородные.
job("ui_panel", "1:1", "Square 1:1 game UI panel seen straight from the front, flat, filling about 90 percent of the "
    "image. A rounded-rectangle card with a deep plum-purple softly lit surface with a very subtle velvet texture, a "
    "thin polished gold border line, and small golden Armenian khachkar-style interlaced knot ornaments ONLY in the "
    "four corners. The straight edges between the corners are plain and uniform, and the whole center is empty, "
    "smooth and evenly colored. " + CHROMA + " 3D stylized mobile casual game UI, polished render. " + NO_TEXT)
job("bg_path", "9:16", BG + "A magical winding stone path of pink tuff slabs climbing up green terraced hills toward "
    "a distant ancient Armenian monastery and snow-capped Mount Ararat at dusk, glowing lanterns along the path, "
    "the sky a deep purple-to-apricot gradient with first stars. The whole image is soft, calm and fairly dark so "
    "bright UI cards can sit on top; the most interesting details are in the top third. " + STYLE + " " + NO_TEXT)

# --- Фоны тем 9:16: у каждой темы курса своя сцена (ключ bg_u_<id темы>) -------------------------------------
# Поверх фона игра кладёт заголовок, карточки и игровое поле, поэтому сцена спокойная: мягкий свет, приглушённый
# контраст, лёгкая дымка, крупные ровные плоскости в центре и снизу, детали по краям и в верхней трети.
UNIT_BG = ("The composition is calm and readable: soft diffused light, gentle muted contrast, slight atmospheric haze "
           "and a shallow depth of field; the center and the lower two thirds are simple with large smooth "
           "uncluttered areas, the interesting details sit near the top and the side edges. ")
UNIT_SCENES = {
    # Алфавит
    "abc1": "A monumental arched portal of an ancient Armenian manuscript library carved in grey-pink basalt at the "
            "top of wide stone stairs, blossoming apricot trees of early spring on both sides, snow-capped Mount Ararat "
            "floating in a pale morning sky",
    "abc2": "A cozy old Armenian village kitchen in the evening: a glowing red oil lamp on a rough wooden table, a wheel "
            "of white cheese on a board, a clay jug, strings of dried red peppers hanging from wooden beams, a small "
            "window with a violet dusk sky",
    "abc3": "A charming stone village courtyard in the Armenian countryside: a grapevine pergola, climbing pink roses on a "
            "tuff wall, a sleepy ginger cat on the stone steps of a small house, clay pots, warm late-afternoon light",
    "abc4": "A lush summer garden with a big old mulberry tree full of dark berries, red ladybugs on green leaves in the "
            "foreground corners, a glass teapot and two small tea glasses on a little table, the blue water of Lake Sevan "
            "shimmering far below",
    "abc5": "A green mountain valley with a clear shallow river over smooth pebbles, a few trout in the water, apple "
            "orchards with red apples on the slopes, a chestnut horse grazing far away and a fluffy white Armenian "
            "shepherd dog resting under a tree",
    "abc6": "Evening panorama of central Yerevan from above: the oval Republic Square of pink tuff with glowing blue and "
            "gold fountains, warm city lights, rooftops, Mount Ararat faintly visible under a deep violet sky",
    # Первые шаги
    "greet": "The open wooden front door of a welcoming old Yerevan house in the morning: sunlight streaming in, pots of "
             "red geraniums on the steps, a woven doormat, a grapevine over the doorway, birds in a soft blue sky",
    "meet": "A quiet green park in Yerevan with a small round pond, a curved wooden bench under tall plane trees, two "
            "cups of coffee left on the bench, dappled morning sunlight and soft bokeh",
    "num1": "A cozy wooden toy shop interior: shelves with rows of wooden counting blocks, stacking rings, marbles in "
            "glass jars, a rocking horse and a toy train, warm lamp light, everything soft and tidy",
    "num2": "An old-fashioned Armenian shop counter: a polished brass cash register, a big brass balance scale, neat "
            "stacks of shiny gold coins of different heights, a wooden abacus, warm light through a round window",
    "family": "A cozy living room of a big Armenian family home: a red-and-gold carpet hanging on the wall, a soft sofa "
              "with embroidered cushions, a long dining table with a lace tablecloth, framed landscape paintings, a "
              "bowl of fruit, warm evening light",
    "colors": "A bright artist's studio: wooden easels with abstract color splashes, jars of brushes, bright paint pots, "
              "folded colorful Armenian carpets and a big open window with a rainbow over green hills",
    # Грамматика: основа
    "g_be": "The ancient Greek-style Garni temple with tall stone columns standing on the edge of a basalt cliff at "
            "sunrise, a deep green gorge below, golden morning mist",
    "g_pron": "Khor Virap monastery with its stone walls and round-domed church on a small hill in the foreground, the "
              "enormous snow-capped Mount Ararat very close behind it, pink dawn light, green fields in the valley",
    "g_plural": "Many small colorful old houses of the Kond district of Yerevan climbing a hill, rows of balconies, "
                "many potted plants and several cats sitting on the rooftops, flocks of pigeons in a peach sky",
    "g_questions": "A cozy detective's study: a big antique globe, a brass magnifying glass on an old map, a leather "
                   "armchair, tall bookshelves, a green-shaded desk lamp glowing, mysterious purple evening light",
    # Быт
    "food": "Eye-level view inside a traditional Armenian village bakery: a round clay tonir oven glowing in the floor "
            "on the left, thin lavash sheets hanging over wooden poles along the back wall, a wooden counter with bowls "
            "of fresh green herbs, white cheese and red tomatoes on the right, warm steam, a small window with morning "
            "light, a clean stone floor in the foreground",
    "cafe": "A cozy Yerevan coffee house interior: a copper jazzve coffee pot on hot sand, tiny ornate cups, a glass "
            "display of pastries, warm pendant lamps, a big window onto a pink tuff street",
    "market": "A covered Yerevan food market: pyramids of dried apricots, figs and walnuts, garlands of churchkhela, "
              "bright pomegranates, piles of spices in bowls, sunlight falling through tall arched windows",
    "home": "A cozy apartment in an old Yerevan building: an open balcony door with a view of pink tuff rooftops, green "
            "houseplants, a soft armchair with a knitted blanket, a small carpet, afternoon sunlight",
    "clothes": "A stylish small clothing boutique: wooden racks of colorful shirts and dresses, stacks of folded "
               "sweaters, hats and scarves on hooks, a tall mirror with a warm frame, a soft velvet curtain",
    "time": "An antique clockmaker's workshop: many wall clocks and pendulum clocks with blank dials without numbers, "
            "brass gears on a wooden workbench, an hourglass, warm golden light through dusty air",
    "days": "A sunny weekend morning on a Yerevan balcony: a small breakfast table with coffee, apricot jam and bread, "
            "flower boxes, a view over tuff rooftops toward Mount Ararat, a clear soft blue sky",
    "weather": "Changeable spring weather over the green Armenian highlands: half of the sky sunny, half with soft rain "
               "clouds, a bright rainbow arching over the hills, a light snow cap on Mount Aragats",
    # Город и дела
    "city_nav": "The round Yerevan Opera and Ballet Theatre building of pale tuff surrounded by a green park with "
                "straight paths, a small lake with a fountain, lamp posts and plane trees, golden evening light",
    "transport": "A grand Soviet-era Yerevan metro station hall: arched pink stone vaults, ornate chandeliers, polished "
                 "granite floor, a blue metro train standing at the platform, soft warm light",
    "shopping": "A bright modern shopping gallery with glass shop windows, colorful paper shopping bags on a bench, "
                "potted palms, glowing warm lamps and a glass roof with soft daylight",
    "health": "A calm old-style pharmacy interior: tall wooden shelves with glass jars and bottles, dried herbs hanging, "
              "a marble counter with a mortar and pestle, green plants, soft clean daylight",
    "work": "A modern bright co-working office in Yerevan: laptops on long wooden desks, green plants, soft chairs, "
            "floor-to-ceiling windows with a view of the city and Mount Ararat, soft morning light",
    "study": "An old university library hall: long wooden reading tables with green lamps, tall bookshelves with "
             "ladders, stacks of books and notebooks, a blank chalkboard, sunlight through tall arched windows",
    "travel": "Lake Sevan in summer: the small Sevanavank monastery of dark stone on a green peninsula, deep turquoise "
              "water, a vintage suitcase and a straw hat on a wooden pier in the foreground corner, soft clouds",
    # Современная жизнь
    "phone": "A cozy bedroom at night: a smartphone with a softly glowing blank screen on the bed, a charging cable, "
             "warm fairy lights on the wall, a big window with twinkling night lights of Yerevan",
    "social": "A rooftop terrace in Yerevan at sunset: string lights, a ring light and a phone on a tripod, cushions and "
              "a low table with drinks, the city skyline and Mount Ararat in pink evening haze",
    # A plain roof light: with a "taxi" sign Gemini writes TAXI on it.
    "apps": "A quiet Yerevan residential street at night: a delivery scooter with a box parked at an apartment entrance, "
            "warm glowing windows, a yellow taxi car with a plain blank roof light and a checkered stripe waiting at "
            "the curb, soft street lamps",
    "bank": "A sleek modern bank lobby: glass walls, golden accents, a row of ATMs with blank glowing screens, a marble "
            "floor, green plants, soft cool daylight",
    "sport": "A sunny city park with a big outdoor chessboard with giant wooden pieces, a few chess tables under trees, "
             "a football pitch with a goal in the background, joggers' path, green lawns",
    "fun": "A vintage cinema hall: rows of red velvet seats, heavy stage curtains, a glowing blank screen, a popcorn box "
           "on a seat, an old film projector beam through dusty air, warm dim lights",
    "emotions": "A dreamy sky at sunset full of soft fluffy clouds in pink, apricot, lilac and gold, a few colorful "
                "balloons floating up, the silhouette of Yerevan rooftops at the very bottom",
    # Грамматика: глаголы
    "g_present": "The old town of Dilijan in a green forest: a clear mountain stream running under a small stone bridge, "
                 "wooden houses with carved balconies, fresh morning light, birds flying",
    "g_neg": "A foggy mysterious forest path in the Armenian mountains ending at an old closed wooden gate in a stone "
             "wall, fallen leaves, soft grey-violet mist, a single lantern on the gate",
    "g_past": "The ancient ruins of Zvartnots cathedral at sunset: tall broken stone columns with carved capitals, "
              "scattered stone blocks in golden grass, long soft shadows, Mount Ararat in the warm haze",
    "g_future": "A futuristic Yerevan of tomorrow at night: sleek glowing towers of pink tuff and glass, flying lights, "
                "green terraces, a small rocket climbing into a starry violet sky",
    "g_modal": "A mountain trail climbing toward the rocky summit of Mount Aragats: a small red flag on the top, a "
               "backpack and trekking poles by a stone marker in the foreground corner, wide blue sky",
    "g_cases": "A crossroads in a green mountain valley: a wooden signpost with blank arrow boards pointing in different "
               "directions, roads leading to a village, a monastery and a distant city, soft afternoon light",
    # Культура и разговорный
    "feast": "A festive table in a warm old Armenian home at night: crystal glasses, plates of dolma, lavash, herbs and "
             "fruit, a duduk lying on a chair, carpets on the walls, candles and a soft golden glow",
    "slang": "A narrow old Yerevan street in the Kond district at sunset: colorful wooden doors, laundry lines between "
             "balconies, a small table with a backgammon board and two tiny coffee cups, a cat on the steps",
    "holidays": "A snowy New Year's night on a Yerevan square seen at eye level: a huge decorated fir tree with golden "
                "lights in the distance, colorful fireworks bursting in a deep blue sky, garlands of lights between pink "
                "tuff buildings on both sides, a smooth empty snowy square in the foreground",
    "history": "The throne hall of an ancient Armenian king: massive stone columns, red-and-gold banners with an "
               "eight-pointed star, an ornate golden throne on steps, bronze braziers with warm fire, shafts of light",
}
for uid, scene in UNIT_SCENES.items():
    job("bg_u_" + uid, "9:16", BG + scene + ". " + UNIT_BG + STYLE + " No text, no letters, no numbers, "
        "no signs with writing, no watermark.")

# --- Иконки слов словаря: по одной на каждое уникальное эмоджи из курса (листы 4x4) ---------------------------
# Ключ иконки: w_<кодовые точки без FE0F> (как в lib/core/widgets/art_icon.dart, wordIconKey).
# Цифры-«кейкапы» и знак драма рисует игра на каменной плитке, их не генерируем.
# Зелёные предметы идут на пурпурный хромакей (#FF00FF), иначе вырезка съест их вместе с фоном.
GREEN = set("🌿🍏🥒🟢🌳🍵🥗🐢🌷🎄🍉🍇💵💸🏞🌍🗺🏖🚦🚥🧅🥕🍅🌹🍐🥦🏡🧪🌵🍂⛰🏜🏔🛣🦵")
WORD_SKIP_CP = {0x20E3, 0x058F, 0xFF05, 0x0023}


def word_key(e):
    return "w_" + "-".join("%x" % ord(c) for c in e if ord(c) not in (0xFE0F, 0x200D))


def word_emojis():
    import glob
    import os
    seen = {}
    root = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
                        "assets", "data", "course")
    for f in sorted(glob.glob(os.path.join(root, "0*.json"))):
        for u in json.load(open(f, encoding="utf-8"))["units"]:
            for k in ("words", "phrases"):
                for w in u.get(k, []):
                    e = w.get("e")
                    if e and e not in seen and not any(ord(c) in WORD_SKIP_CP for c in e):
                        seen[e] = w["ru"]
    return seen


# Там, где юникод-имя сбивает Gemini («heavy black heart» рисуется чёрным).
DESC = {"❤️": "a glossy red heart", "🔴": "a solid glossy red ball", "☀️": "a bright smiling yellow sun with rays",
        "🔵": "a solid glossy blue ball", "🟡": "a solid glossy yellow ball", "⚪": "a solid glossy white ball",
        "⚫": "a solid glossy black ball", "🟠": "a solid glossy orange ball", "🟣": "a solid glossy purple ball",
        "🟤": "a solid glossy brown ball", "🟢": "a solid glossy green ball"}


def emoji_desc(e):
    import unicodedata
    if e in DESC:
        return DESC[e]
    names = []
    for c in e:
        if ord(c) in (0xFE0F, 0x200D) or 0x1F3FB <= ord(c) <= 0x1F3FF:
            continue
        if 0x1F1E6 <= ord(c) <= 0x1F1FF:  # флаг: пара regional indicator
            names.append(chr(ord("A") + ord(c) - 0x1F1E6))
            continue
        names.append(unicodedata.name(c, "").lower())
    if all(len(n) == 1 for n in names):
        return "the national flag of " + {"AM": "Armenia", "RU": "Russia", "GB": "the United Kingdom"}.get(
            "".join(names), "".join(names)) + " waving on a short pole"
    return " + ".join(names)


WORD_STYLE = ("Every icon is a chunky glossy 3D object in three-quarter view, the same scale, soft rounded toy-like "
              "shapes, warm light from the top left, rich saturated colors, 3D stylized mobile casual game icon set, "
              "Pixar-like style, polished volumetric 3D render, no black outlines, not flat. People and faces are "
              "cute rounded 3D toy characters wearing warm-colored clothes (never green); abstract symbols become chunky glossy 3D objects.")


def word_sheets():
    items = list(word_emojis().items())
    for bg in ("green", "magenta"):
        pool = [(e, ru) for e, ru in items if (any(c in GREEN for c in e)) == (bg == "magenta")]
        for n, i in enumerate(range(0, len(pool), 16)):
            chunk = pool[i:i + 16]
            while len(chunk) < 16:  # добиваем лист, лишние ячейки не сохраняются
                chunk.append((None, None))
            rows = []
            for r in range(4):
                cells = []
                for c in range(4):
                    e, ru = chunk[r * 4 + c]
                    cells.append("(%d) %s" % (r * 4 + c + 1, "a small shiny gold star" if e is None else
                                              "%s %s (meaning \"%s\")" % (emoji_desc(e), e, ru)))
                rows.append("Row %d, left to right: %s." % (r + 1, "; ".join(cells)))
            key_color = "pure chroma-key green (#00FF00)" if bg == "green" else "pure chroma-key magenta (#FF00FF)"
            avoid = "no green on the objects" if bg == "green" else "no pink, magenta or purple on the objects"
            prompt = ("Square 1:1 game icon sheet: a precise 4x4 grid of sixteen separate icons, each one centered in "
                      "its own equal square cell with wide empty margins, nothing touching or crossing the cell "
                      "borders. %s %s Flat solid %s background everywhere, no grid lines, no frames, no cast "
                      "shadows on the background, %s. No text, no letters, no numbers, no watermark."
                      % (" ".join(rows), WORD_STYLE, key_color, avoid))
            job("sheet_w%s%02d" % ("m" if bg == "magenta" else "g", n + 1), "1:1", prompt,
                [word_key(e) if e else None for e, _ in chunk])


word_sheets()

# --- Иконка приложения (не ассет Flutter: tools/art/make_app_icon.py -> mipmap + .ico) -----------------------
job("app_icon", "1:1", "Square 1:1 mobile app icon artwork, full-bleed, no rounded corners, no border. A cute glossy 3D "
    "pomegranate split open with glowing ruby seeds, a small shiny golden Armenian eternity-sign (arevakhach) rosette "
    "emblem floating in front of it, tiny golden sparkles, centered with comfortable padding, on a rich smooth gradient "
    "background from deep dusk purple at the top to warm apricot orange at the bottom, soft radial glow behind the fruit. "
    "Bold, simple, instantly readable at small size. 3D stylized mobile casual game app icon, Pixar-like style, soft "
    "rounded shapes, warm golden rim light, polished render. " + NO_TEXT)

# --- Мемасики 1:1 (подпись накладывает игра) --------------------------------------------------------------
MEMES = {
    "meme_hogid_utem": "A loving Armenian grandmother with round glasses and silver curls hugging her little grandson "
                       "tightly and squishing his cheeks with both hands, eyes closed in pure adoration, pink hearts "
                       "floating around, a cozy Yerevan kitchen with a pot of dolma behind; the boy looks squished but happy.",
    "meme_tsavd_tanem": "A kind big-hearted Armenian uncle kneeling next to a little girl with a scraped knee, gently "
                        "pulling a tiny grumpy grey cartoon storm cloud (her pain) out of the knee into his own palm with "
                        "a heroic caring face, the girl already smiling again, sparkles, a sunny Yerevan courtyard.",
    "meme_jigyard_utem": "An over-the-top loving Armenian mom with sparkling giant heart-shaped eyes holding out a huge "
                         "steaming plate of dolma toward her embarrassed grown-up son, an explosion of pink and red hearts "
                         "and golden sparkles, a rare shiny magical glow framing the scene.",
    "meme_inch_ka_chka": "Two old friends bumping into each other on a pink tuff stone street in Yerevan, one spreading "
                         "his arms wide with a curious eager 'so what's new?!' face, the other laughing, several big glossy "
                         "3D question marks floating around them, a cafe table and a yellow taxi behind.",
    "meme_kefd_vonts_a": "A super relaxed cool young Armenian guy in sunglasses leaning on a shiny vintage white Soviet "
                         "Lada car on a sunny Yerevan avenue, giving a slow confident thumbs up, a tiny cup of coffee in "
                         "the other hand, little golden sparkles and musical notes floating around.",
    "meme_akhpers": "Two best friends doing an enthusiastic handshake that turns into a big back-slapping hug, both "
                    "grinning widely, in front of the Yerevan Cascade stairs at sunset, a golden glow around their hands.",
    # Версию «падает в обморок… подруга с телефоном» Gemini отклонил — «third-party content».
    "meme_vay_merra": "A young Armenian woman collapsing dramatically onto a cozy sofa, laughing so hard she is crying "
                      "happy tears, one hand on her forehead, her best friend beside her also bursting with laughter, "
                      "playful cartoon swirls and little stars around them, warm living room.",
    "meme_achkd_luys": "A happy Armenian grandfather with a white mustache receiving great news on the phone, his eyes "
                       "glowing with soft warm golden light beams of joy, the family around him cheering, balloons and "
                       "confetti, a cozy living room with a carpet on the wall.",
    "meme_shat_apres": "A proud Armenian grandmother pinning a big shiny golden star medal on the chest of a small boy who "
                       "just carried heavy grocery bags full of apricots and lavash, the boy puffing out his chest like a "
                       "hero, sparkles, a sunny kitchen doorway.",
    # Первая версия (птички + пузыри реплик) Gemini отклонил — «third-party content».
    "meme_glukhs_mi_tar": "A frazzled Armenian man clutching his head with both hands as if it might float away, dizzy "
                          "cartoon stars and swirly motion lines spinning around his head, a very talkative relative "
                          "leaning in from the side and gesturing mid-story; funny exhausted expression, cozy living room.",
    "meme_anush_lini": "A smiling Armenian host gracefully gesturing 'please enjoy' toward a table full of sweets: a "
                       "golden gata pastry, a jar of apricot jam, honeycomb, churchkhela and tiny cups of coffee, a guest "
                       "with sparkling happy eyes about to take the first bite, a soft golden glow and floating honey drops.",
    "meme_sirts_kotretsir": "A theatrical Armenian grandmother under a warm stage-like spotlight clutching a cracked red "
                            "ceramic heart ornament to her chest, gazing sadly at a half-finished plate of dolma, a single "
                            "sparkling tear; her little grandson beside the table looking guilty with a fork in his hand; "
                            "a magical pink and gold glow with sparkles around the scene.",
}
# Подпись (идиома, транслит, перевод) рисует игра под картинкой, поэтому пузырей реплик в сцене не нужно:
# пустые пузыри выглядят недоделанными.
for key, scene in MEMES.items():
    job(key, "1:1", scene + " " + MEME + " No text, no letters, no speech bubbles, no watermark.")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--json" in sys.argv:
        print(json.dumps(JOBS, ensure_ascii=False, indent=1))
    elif args:
        for j in JOBS:
            if j["key"] == args[0]:
                print(j["prompt"])
                return 0
        print("нет ключа %s" % args[0])
        return 1
    else:
        for j in JOBS:
            print("%-22s %s" % (j["key"], j["aspect"]))
        print("всего: %d" % len(JOBS))
    return 0


if __name__ == "__main__":
    sys.exit(main())
