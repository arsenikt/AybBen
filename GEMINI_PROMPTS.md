# AybBen: промпты для Gemini

Все 90 картинок игры (42 основных и 48 сцен тем) и иконка приложения **уже сгенерированы** и лежат в `assets/` в WebP. Этот файл описывает, как их перегенерировать или добавить новые.

**Единый источник промптов — [`tools/art/jobs.py`](tools/art/jobs.py)** (`py tools/art/jobs.py <ключ>` печатает промпт целиком): именно этими текстами сгенерированы текущие ассеты. Ниже — те же сцены для ручной работы, формулировки местами чуть отличаются.

## Автоматический конвейер (без диалогов сохранения)

Кнопка Gemini «Скачать в полном размере» запускает настоящую загрузку, и встроенный браузер показывает диалог сохранения. Поэтому конвейер обходится без загрузок вообще:

1. Во вкладке Gemini (инструмент «Создание изображений», модель **Flash**, нужные пропорции через чип «Соотношение сторон») выполняется [`tools/art/gemini_bridge.js`](tools/art/gemini_bridge.js). С моделью 3.1 Pro инструмент картинок недоступен (пункт серый).
2. `__prep(); __type(промпт)` → вкладку вывести на передний план (`tabs_select`) и нажать Enter или кнопку отправки настоящим кликом (JS-клик Gemini игнорирует, фоновая вкладка ввод не принимает) → `__waitFull()`: страница сама перезапрашивает превью только что созданной картинки с параметром `=s0` (исходное разрешение: 1024×1024 для 1:1, 768×1376 для 9:16) и возвращает её строкой `data:image/jpeg;base64,…`. Ответ «I seem to be encountering an error» временный: тот же промпт отправляется ещё раз. `__status()` показывает последний ответ Gemini.
3. Большой результат инструмент сохраняет в файл, и `py tools/art/assemble_b64.py <ключ> <файл>` собирает из него `art_src/<папка>/<ключ>.jpg` (перенесено из XenoGrid). Если `__waitFull()` отвечает `FETCH FAILED` (googleusercontent отказал всем запросам), `__canvasLast()` отдаёт последнюю картинку чата через canvas в том же разрешении (JPEG q=0.95).
4. `py tools/art/optimize.py` → `assets/<папка>/<ключ>.webp`: обрезка, уменьшение, у 6 иконок интерфейса вырезается зелёный хромакей.
5. `py tools/art/sheet.py <папка> out.jpg` — контрольный лист для проверки стиля; `py tools/art/make_app_icon.py` — иконка приложения (Android mipmap + Windows .ico).

Если Gemini ответил *«can't generate … third-party content providers»*, переформулируй сцену (так пришлось сделать с `meme_glukhs_mi_tar`, `meme_vay_merra` и `meme_sirts_kotretsir`) или начни новый чат.

## Вручную

1. Скопируй промпт целиком из блока (стиль уже вшит в каждый).
2. Сгенерируй картинку в Gemini (веб-интерфейс).
3. Сохрани её под указанным **именем файла** в `art_src/<папка>/` и запусти `py tools/art/optimize.py` — или сразу в `assets/<папка>/` (подходят `.png`, `.jpg`, `.webp`).
4. Сделай **полный перезапуск** приложения (hot restart или `flutter run`): после hot reload список ассетов не обновляется.

Если файла нет, на его месте рисуется градиентная заглушка с шиммером.

---

## Как держать стиль единым

- **Сначала персонажи.** Сгенерируй `char_mashtots` и остальных, выбери удачные варианты. Для последующих картинок с тем же героем (например, мемы с бабушкой) прикрепляй его портрет к сообщению и дописывай в конец промпта: `Use the attached image as the character reference.`
- **Один чат на категорию.** Фоны генерируй в одном чате, иконки в другом: Gemini лучше держит палитру внутри диалога.
- **Никакого текста на картинках.** Модели плохо рисуют армянские буквы, поэтому все подписи, буквы и идиомы игра накладывает сама. Во всех промптах, кроме логотипа, стоит `no text`.
- **Если Gemini не попал в пропорции**, допиши в начало `Vertical 9:16 image.` (или `Square 1:1 image.`) либо обрежь картинку после генерации.

### Прозрачный фон

Gemini не выдаёт прозрачность. Смотри колонку «Фон» в таблицах ниже:

| Значение | Что делать |
|---|---|
| **как есть** | Ничего: картинка занимает всю рамку или вырезается кругом в коде. |
| **хромакей** | Gemini рисует на зелёном `#00FF00`, `optimize.py` сам вырезает фон в прозрачность. |
| **белый ок** | Иконка лежит внутри белого «пузыря», белый фон сливается с ним. |

### Рекомендуемые размеры

| Тип | Пропорции | Размер после экспорта |
|---|---|---|
| Фоны | 9:16 | 1080×1920 |
| Персонажи, иконки, мемы | 1:1 | 1024×1024 (иконки можно ужать до 512) |
| Рамка карточки | 3:4 | 900×1200 |
| Логотип | 16:9 | 1600×900 |

Для APK удобнее `.webp` (в 3–5 раз меньше PNG).

---

## Общий стилевой якорь

Он уже встроен в каждый промпт ниже. Приведён здесь отдельно на случай, если захочешь придумать новые ассеты:

```text
3D stylized mobile casual game art, Pixar-like character style, soft rounded shapes, warm golden-hour lighting, rich saturated palette of apricot orange, pomegranate red, warm gold, dusty-pink Armenian tuff stone and dusk purple, gentle rim light, clean readable silhouette, high detail, polished render
```

---

## 1. Фоны: `assets/backgrounds/` (9:16)

Поверх фона игра кладёт затемнение, заголовок сверху и игровое поле в центре. Поэтому самые интересные детали лучше держать в верхней трети, а центр оставлять спокойным.

| Файл | Где используется | Фон |
|---|---|---|
| `bg_home` | Главное меню | как есть |
| `bg_alphabet` | Tinder-Алфавит | как есть |
| `bg_battle` | Слово-битва / Оборона | как есть |
| `bg_feast` | Застолье, «Ещё долмы?» | как есть |
| `bg_yerevan_street` | Северный проспект | как есть |
| `bg_memes` | Мемасик-Коллекция | как есть |

**`bg_home`**
```text
Vertical 9:16 mobile game background. Panoramic view of Yerevan from the top of the Cascade stairs at golden hour: warm dusty-pink tuff stone buildings, terraced fountains and gardens in the foreground, the snow-capped twin peaks of Mount Ararat (Masis and Sis) glowing majestically on the horizon under a peach and lavender sky, soft volumetric light and light haze. The lower half is calm and slightly darker so UI can sit on top. 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden-hour lighting, rich saturated palette of apricot orange, pomegranate red, warm gold, dusty-pink tuff and dusk purple, polished render. No people, no text, no letters, no logos, no watermark.
```

**`bg_alphabet`**
```text
Vertical 9:16 mobile game background. Interior of an ancient Armenian monastery scriptorium at dusk: tall carved stone arches of pink tuff, a wooden writing desk with parchment scrolls, a quill and ink pot, flickering candles, and abstract glowing golden calligraphic glyph shapes floating in the air like fireflies (decorative swirls, not readable letters). Through an arched window, Mount Ararat is visible under a purple twilight sky. Magical, cozy, scholarly mood. The center of the image stays soft and uncluttered. 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm candle and golden-hour lighting, rich palette of apricot orange, warm gold, dusty-pink tuff and deep dusk purple, polished render. No people, no readable text, no letters, no watermark.
```

**`bg_battle`**
```text
Vertical 9:16 mobile game background. The mighty walls and round towers of an ancient Armenian hilltop fortress (Tigranakert-inspired) built of warm pink and ochre tuff stone, colorful red-and-gold banners on the towers, a wide dusty plain below where a battle will happen, and snow-capped Mount Ararat in the distance under a dramatic orange sunset sky with scattered clouds. Epic but friendly, kid-appropriate. The fortress is on the left side, and the middle band of the image is an open, calm plain. 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden-hour lighting, rich saturated palette of apricot orange, pomegranate red, warm gold, dusty-pink tuff and dusk purple, polished render. No people, no text, no letters, no watermark.
```

**`bg_feast`**
```text
Vertical 9:16 mobile game background. A warm Armenian family feast (khnjuyk) in a cozy courtyard at night: a long wooden table covered with a white tablecloth, stacks of thin lavash bread, bowls of fresh green herbs, cheese, bright red pomegranates, grapes, apricots, plates of dolma and skewers of khorovats barbecue, clay jugs, warm string lights and hanging lanterns above, a grapevine pergola, and a hint of Mount Ararat silhouette in the dark blue sky. Joyful, festive, inviting. Empty chairs, no people. 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm lantern lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and deep dusk purple, polished render. No people, no text, no letters, no watermark.
```

**`bg_yerevan_street`**
```text
Vertical 9:16 mobile game background. A sunny morning on a pedestrian avenue in central Yerevan (Northern Avenue style): elegant pink and apricot tuff stone buildings with arched windows and balconies, outdoor cafe tables with parasols, young plane trees, a yellow taxi parked at the side, and Mount Ararat visible at the far end of the street in a clear pastel-blue sky. Fresh, modern, cheerful city vibe. The center of the street is open and uncluttered. 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, bright warm morning light, rich palette of apricot orange, dusty-pink tuff, warm gold and soft sky blue, polished render. No people, no text, no letters, no signs with writing, no watermark.
```

**`bg_memes`**
```text
Vertical 9:16 mobile game background. The colorful Vernissage open-air flea market in Yerevan on a bright day: rows of stalls with hanging Armenian carpets in red and gold patterns, carved wooden souvenirs, ceramic pomegranates, painted plates, strings of dried fruit and churchkhela, and warm sunlight through fabric awnings, with a soft pink tuff building in the background. Playful, collectible, treasure-hunt atmosphere. Slightly soft and defocused so sticker cards can sit on top. 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No people, no text, no letters, no watermark.
```

## 1а. Сцены тем: `assets/backgrounds/bg_u_<id>` (9:16)

У каждой из 48 тем курса своя сцена. Она стоит подложкой карточки темы на «Пути изучения» и на главной, в шапке и под списками экрана темы, в уроках ленты, в колоде словаря и в сессиях заучивания. Пока файла нет, тема берёт общий фон раздела из JSON.

Над сценой лежат заголовки и карточки, поэтому во всех промптах одна и та же приписка (`UNIT_BG` в `tools/art/jobs.py`): мягкий свет, приглушённый контраст, лёгкая дымка, ровные спокойные плоскости в центре и снизу, детали по краям и в верхней трети. Без людей и без надписей. Полный промпт: `py tools/art/jobs.py bg_u_<id>`.

| Раздел | Тема → сцена |
|---|---|
| Алфавит | `abc1` портал древнего книгохранилища, цветущие абрикосы, Арарат · `abc2` деревенская кухня с красной лампой и сыром · `abc3` дворик с виноградом, розами и рыжим котом · `abc4` шелковица, божьи коровки, чай, Севан вдали · `abc5` горная река, яблони, конь и гампр · `abc6` вечерний Ереван и площадь Республики |
| Первые шаги | `greet` открытая дверь старого дома · `meet` скамейка у пруда в парке · `num1` лавка деревянных игрушек · `num2` прилавок с кассой, весами и монетами · `family` гостиная большой семьи · `colors` мастерская художника и радуга |
| Грамматика: основа | `g_be` храм Гарни над ущельем · `g_pron` Хор Вирап и Арарат совсем рядом · `g_plural` домики Конда, коты и голуби · `g_questions` кабинет сыщика: глобус, лупа, карта |
| Быт | `food` пекарня с тониром и лавашом · `cafe` кофейня с джезве · `market` крытый рынок: сухофрукты, гранаты · `home` квартира с балконом на крыши · `clothes` бутик одежды · `time` мастерская часовщика (циферблаты без цифр) · `days` завтрак на балконе в выходной · `weather` полусолнце-полудождь и радуга над нагорьем |
| Город и дела | `city_nav` Оперный театр и парк · `transport` станция метро с люстрами · `shopping` торговая галерея · `health` старинная аптека · `work` коворкинг с видом на Арарат · `study` университетская библиотека · `travel` Севан и Севанаванк |
| Современная жизнь | `phone` спальня ночью, светящийся смартфон · `social` терраса на крыше с кольцевой лампой · `apps` ночная улица, скутер доставки и такси · `bank` холл банка с банкоматами · `sport` парк с большими шахматами · `fun` старый кинозал · `emotions` небо из разноцветных облаков и шары |
| Грамматика: глаголы | `g_present` Дилижан, ручей и мостик · `g_neg` туманная тропа к закрытым воротам · `g_past` руины Звартноца · `g_future` Ереван будущего и ракета · `g_modal` тропа к вершине Арагаца · `g_cases` развилка с пустыми указателями |
| Культура | `feast` праздничный стол дома · `slang` улочка Конда с нардами · `holidays` новогодняя площадь и салют · `history` тронный зал царя |

Что пришлось переформулировать: у `apps` на крыше такси появлялась надпись TAXI, помогла «plain blank roof light»; `food` и `holidays` получили явный ракурс «eye-level view», иначе Gemini рисовал пекарню сверху, а на площади ставил непонятные красные блоки.

---

## 2. Персонажи: `assets/characters/` (1:1)

Портреты по пояс или по грудь. В игре их вырезает круг, так что фон может быть любым однотонным.

| Файл | Роль | Фон |
|---|---|---|
| `char_mashtots` | Ведущий алфавита, маскот на главной | как есть |
| `char_tigran` | Ведущий битв | как есть |
| `char_legionary` | Враг (жетон, идущий к стене) | как есть |
| `char_tamada` | Ведущий застолья | как есть |
| `char_tatik` | Бабушка, «Ещё долмы?» | как есть |
| `char_aram` | Друг на Северном проспекте | как есть |

**`char_mashtots`**
```text
Square 1:1 character portrait, head and shoulders, centered, facing the viewer. Mesrop Mashtots, the wise and kind 5th-century Armenian monk who invented the Armenian alphabet: long dark wavy beard with a few grey streaks, warm brown eyes, gentle knowing smile, dark hooded monastic robe with subtle gold embroidery, holding a feather quill near his chest, a few small glowing golden sparkles around the quill. Friendly mentor energy. Plain soft warm apricot-to-purple gradient background. 3D stylized mobile casual game character, Pixar-like style, big expressive eyes, soft rounded shapes, warm golden rim light, polished render. No text, no letters, no watermark.
```

**`char_tigran`**
```text
Square 1:1 character portrait, head and shoulders, centered. King Tigran the Great of ancient Armenia as a heroic but friendly game character: curly dark beard, confident warm smile, the famous tall Armenian royal tiara (tall crown with an eight-pointed star between two eagles) in gold and deep red, rich red and gold royal cloak with a golden brooch, bronze armor details. Brave protector energy. Plain soft sunset orange gradient background. 3D stylized mobile casual game character, Pixar-like style, expressive eyes, soft rounded shapes, warm golden rim light, polished render. No text, no letters, no watermark.
```

**`char_legionary`**
```text
Square 1:1 character portrait, head and shoulders, centered, facing slightly to the left. A comical, chubby ancient Roman legionary as a kid-friendly cartoon enemy: round face, grumpy pouting expression with puffed cheeks, oversized shiny bronze helmet with a bright red crest slipping over his eyebrows, red tunic, segmented armor, small rectangular red shield with a gold emblem. Funny and harmless, not scary. Plain soft dusty-pink gradient background. 3D stylized mobile casual game character, Pixar-like style, big expressive eyes, soft rounded shapes, warm rim light, polished render. No text, no letters, no watermark.
```

**`char_tamada`**
```text
Square 1:1 character portrait, waist up, centered. A jolly middle-aged Armenian toastmaster (tamada) at a family feast: thick black mustache, rosy cheeks, huge warm laughing smile, slightly receding hair, crisp white shirt with rolled sleeves and an open collar, raising a glass high in a toast, festive string lights softly blurred behind him. Charismatic, generous, funny. Plain warm night-orange gradient background. 3D stylized mobile casual game character, Pixar-like style, expressive eyes, soft rounded shapes, warm lantern rim light, polished render. No text, no letters, no watermark.
```

**`char_tatik`**
```text
Square 1:1 character portrait, waist up, centered. A loving Armenian grandmother (tatik) in her kitchen: short silver curly hair, round glasses, rosy cheeks, huge caring smile, floral apron over a burgundy dress, proudly holding a big plate piled high with grape-leaf dolma toward the viewer as if insisting you eat more. Warm, funny, slightly over-caring. Plain soft apricot gradient background. 3D stylized mobile casual game character, Pixar-like style, big expressive eyes, soft rounded shapes, warm golden rim light, polished render. No text, no letters, no watermark.
```

**`char_aram`**
```text
Square 1:1 character portrait, waist up, centered. Aram, a cheerful modern young man from Yerevan in his mid-20s: dark curly hair, short trimmed beard, big friendly grin, trendy denim jacket over a mustard hoodie, holding a small cup of Armenian coffee, relaxed city vibe, giving a little wave. Plain soft morning sky-blue to apricot gradient background. 3D stylized mobile casual game character, Pixar-like style, expressive eyes, soft rounded shapes, warm sunny rim light, polished render. No text, no letters, no watermark.
```

---

## 3. Интерфейс: `assets/ui/`

| Файл | Где | Пропорции | Фон |
|---|---|---|---|
| `ui_logo` | Логотип на главной (вместо текста) | 16:9 | хромакей |
| `ui_coin` | Монета в HUD и наградах | 1:1 | хромакей |
| `ui_chest` | Сундук Daily Challenge | 1:1 | хромакей |
| `ui_freeze` | Кнопка «заморозка времени» | 1:1 | хромакей |
| `ui_fortress` | Крепость в Слово-битве | 1:1 | хромакей |
| `ui_card_frame` | Рамка карточки Tinder-Алфавита | 3:4 | как есть |
| `ui_stone_tile` | Плитка буквы в сетке | 1:1 | как есть |
| `ui_qte_button` | Большая QTE-кнопка «Վա՜յ!» | 1:1 | хромакей |

**`ui_logo`**
```text
Wide 16:9 mobile game logo. The word "AybBen" in big chunky glossy 3D letters made of polished gold with warm apricot-orange inner glow, slightly bouncy playful letter shapes, a thin pomegranate-red outline, small decorative Armenian ornamental swirl (eternity-sign style rosette) above the letters, tiny golden sparkles. Centered with generous padding, isolated on a flat solid pure chroma-key green (#00FF00) background, no shadow on the background, no green anywhere on the object. 3D stylized mobile casual game title logo, Pixar-like, soft rounded shapes, polished render. Only the text "AybBen", spelled exactly A-y-b-B-e-n, no other text, no watermark.
```

**`ui_coin`**
```text
Square 1:1 game icon. A single shiny thick gold coin seen slightly from the front at a small angle, with an embossed Armenian eternity-sign (arevakhach) rosette in the center, a beveled rim with tiny dots, bright specular highlights and a warm glow. Centered with generous padding, isolated on a flat solid pure chroma-key green (#00FF00) background, no shadow on the background, no green anywhere on the object. 3D stylized mobile casual game item icon, soft rounded shapes, polished render. No text, no letters, no watermark.
```

**`ui_chest`**
```text
Square 1:1 game icon. A small treasure chest for a daily reward, made of warm wood with gold metal corners, decorated with red-and-gold Armenian carpet ornaments and a pomegranate motif on the front, the lid slightly open with golden light and a few gold coins spilling out, sparkles around it. Centered with generous padding, isolated on a flat solid pure chroma-key green (#00FF00) background, no shadow on the background, no green anywhere on the object. 3D stylized mobile casual game item icon, Pixar-like style, soft rounded shapes, warm golden lighting, polished render. No text, no letters, no watermark.
```

**`ui_freeze`**
```text
Square 1:1 game power-up icon. A glowing icy-blue snowflake crystal gem with six faceted arms, a frosty white core, tiny ice sparkles and a cold cyan glow, representing a "freeze time" power-up. Centered with generous padding, isolated on a flat solid pure chroma-key green (#00FF00) background, no shadow on the background, no green anywhere on the object. 3D stylized mobile casual game icon, soft rounded shapes, polished glossy render. No text, no letters, no watermark.
```

**`ui_fortress`**
```text
Square 1:1 game icon. A compact, cute ancient Armenian stone fortress seen from a three-quarter front view: two round towers and a wall with battlements built from warm pink tuff stone, a heavy wooden gate, small red-and-gold banners on the towers, standing on a small rocky base. Sturdy and heroic, toy-like proportions. Centered with generous padding, isolated on a flat solid pure chroma-key green (#00FF00) background, no shadow on the background, no green anywhere on the object. 3D stylized mobile casual game building icon, Pixar-like style, soft rounded shapes, warm golden lighting, polished render. No text, no letters, no watermark.
```

**`ui_card_frame`**
```text
Vertical 3:4 game card frame. A playing-card-style frame with a thick ornate golden border inspired by Armenian khachkar stone lace carving (interlaced knots and small rosettes in the corners), and a large, completely empty, smooth warm-cream parchment center area that takes up about 75% of the card. Subtle soft paper texture, gentle inner shadow at the edges. Front view, flat, filling the whole image. 3D stylized mobile casual game UI, polished render. The center must be empty and light. No text, no letters, no symbols in the center, no watermark.
```

**`ui_stone_tile`**
```text
Square 1:1 game UI tile, filling the whole image. A single square letter tile carved from warm light-pink Armenian tuff stone, with rounded beveled edges, subtle porous stone texture, a soft highlight on the top edge and a slightly darker bottom edge for depth. The face is completely blank, flat and light-colored so a dark letter can be placed on top. Top-down front view. 3D stylized mobile casual game UI, polished render. No text, no letters, no symbols, no watermark.
```

**`ui_qte_button`**
```text
Square 1:1 game UI button. A big round glossy arcade push-button seen from the front: electric sky-blue dome with a bright white specular highlight, a thick polished gold ring around it decorated with a subtle Armenian ornament pattern, and a soft cyan outer glow. The center of the dome is empty and smooth so text can be placed on top. Centered with generous padding, isolated on a flat solid pure chroma-key green (#00FF00) background, no shadow on the background, no green anywhere on the object. 3D stylized mobile casual game UI, polished render. No text, no letters, no watermark.
```

### Иконки «лови угощения»: `assets/ui/pop_*.png` (1:1, белый фон подходит)

Иконки появляются внутри белых кружков в реакционной мини-игре. Имя файла совпадает с полем `icon` в `assets/data/levels.json`.

| Файл | Предмет |
|---|---|
| `pop_apricot` | Абрикос |
| `pop_grapes` | Виноград |
| `pop_lavash` | Лаваш |
| `pop_khorovats` | Хоровац (шашлык) |
| `pop_coffee` | Армянский кофе |
| `pop_taxi` | Такси |
| `pop_gata` | Гата |
| `pop_sweets` | Суджух (сладости) |
| `pop_phone` | Телефон (плохой предмет, тапать нельзя) |
| `pop_roadworks` | Дорожный барьер (плохой предмет) |

Шаблон: подставь описание предмета вместо `<ITEM>`.
```text
Square 1:1 game item icon. <ITEM>. Single object, centered with generous padding, on a plain solid white background. 3D stylized mobile casual game item icon, Pixar-like style, soft rounded shapes, warm golden lighting, bright saturated colors, glossy polished render. No text, no letters, no watermark.
```

Что подставить:

- **apricot:** `A plump ripe Armenian apricot with a small green leaf, velvety orange skin with a rosy blush`
- **grapes:** `A juicy bunch of dark purple grapes with a curly vine tendril and one green leaf`
- **lavash:** `A soft folded sheet of thin Armenian lavash flatbread with golden baked spots`
- **khorovats:** `Two metal skewers of Armenian khorovats barbecue: grilled meat chunks, charred tomatoes and peppers, a sprig of herbs`
- **coffee:** `A small traditional copper jazzve coffee pot next to a tiny ornate cup of Armenian coffee with a thick foam top`
- **taxi:** `A cute chunky yellow city taxi car in toy-like proportions, front three-quarter view`
- **gata:** `A round golden Armenian gata sweet bread with an ornate patterned glazed top, one slice cut out showing the buttery filling`
- **sweets:** `Two strings of Armenian sujukh (churchkhela) walnut sweets in deep red grape glaze, tied with a string`
- **phone:** `A modern smartphone buzzing with notification bubbles (bubbles are empty), slightly annoying look, with a small red warning glow`
- **roadworks:** `A red-and-white striped road construction barrier with an orange traffic cone and a small warning lamp`

---

## 4. Мемасик-Коллекция: `assets/memes/` (1:1)

Имя файла: `meme_<id>`. Текст идиомы, транслит и перевод игра подписывает сама, поэтому на картинке **только сцена, без пузырей реплик** (пустые пузыри выглядят недоделанными). Для бабушки, Арама и тамады прикладывай их портреты как референс.

| Файл | Идиома | Редкость |
|---|---|---|
| `meme_hogid_utem` | Հոգիդ ուտեմ, «Съем твою душу» | common |
| `meme_tsavd_tanem` | Ցավդ տանեմ, «Заберу твою боль» | common |
| `meme_jigyard_utem` | Ջիգյարդ ուտեմ, «Съем твою печень» | rare |
| `meme_inch_ka_chka` | Ի՞նչ կա, չկա, «Что есть, чего нет?» | common |
| `meme_kefd_vonts_a` | Քեֆդ ո՞նց ա, «Как твой кайф?» | common |
| `meme_akhpers` | Ախպերս, «Брат мой» | common |
| `meme_vay_merra` | Վա՜յ, մեռա, «Ой, я умер» | rare |
| `meme_achkd_luys` | Աչքդ լույս, «Свет твоим глазам» | common |
| `meme_shat_apres` | Շատ ապրես, «Живи долго» | common |
| `meme_glukhs_mi_tar` | Գլուխս մի տար, «Не уноси мою голову» | rare |
| `meme_anush_lini` | Անուշ լինի, «Пусть будет сладко» | common |
| `meme_sirts_kotretsir` | Սիրտս կոտրեցիր, «Ты разбил мне сердце» | legendary |

У всех мемов общий хвост промпта:
`Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.`
Ниже он уже подставлен.

**`meme_hogid_utem`**
```text
A loving Armenian grandmother with round glasses and silver curls hugging her little grandson tightly and squishing his cheeks with both hands, eyes closed in pure adoration, pink hearts floating around, a cozy Yerevan kitchen with a pot of dolma in the background; the boy looks squished but happy. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_tsavd_tanem`**
```text
A kind, big-hearted Armenian uncle kneeling next to a little girl with a scraped knee, gently "pulling" a tiny grumpy grey cartoon storm cloud (her pain) out of the knee into his own palm with a heroic caring face, the girl already smiling again, sparkles in the air, a sunny Yerevan courtyard behind them. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_jigyard_utem`**
```text
An over-the-top loving Armenian mom with sparkling giant heart-shaped eyes, holding out a huge steaming plate of dolma toward her embarrassed grown-up son, an explosion of pink and red hearts and golden sparkles behind them, a rare shiny magical glow framing the scene. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_inch_ka_chka`**
```text
Two old friends bumping into each other on a pink tuff stone street in Yerevan, one spreading his arms wide with a curious, eager "so, what's new?!" face, the other laughing, several big glossy 3D question marks floating around them, a cafe table and a yellow taxi in the background. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_kefd_vonts_a`**
```text
A super relaxed cool young Armenian guy in sunglasses and a gold chain, leaning on a shiny vintage white Soviet Lada car on a sunny Yerevan avenue, giving a slow confident thumbs up, a tiny cup of coffee in the other hand, little golden "chill" sparkles and musical notes floating around. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_akhpers`**
```text
Two best friends doing an enthusiastic bro handshake that turns into a big back-slapping hug, both grinning widely, in front of the Yerevan Cascade stairs at sunset, a small golden glow of friendship around their hands. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_vay_merra`**
```text
A young Armenian woman collapsing dramatically onto a cozy sofa, laughing so hard she is crying happy tears, one hand on her forehead, her best friend beside her also bursting with laughter, playful cartoon swirls and little stars around them, warm living room. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_achkd_luys`**
```text
A happy Armenian grandfather with a white mustache receiving great news on the phone, his eyes literally glowing with soft warm golden light beams of joy, the whole family around him cheering, balloons and confetti, a cozy living room with a carpet on the wall. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_shat_apres`**
```text
A proud Armenian grandmother pinning a big shiny golden star medal on the chest of a small boy who just carried heavy grocery bags full of apricots and lavash, the boy puffing out his chest like a hero, sparkles and a warm sunny kitchen doorway behind them. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_glukhs_mi_tar`**
```text
A frazzled Armenian man clutching his head with both hands as if it might float away, dizzy cartoon stars and swirly motion lines spinning around his head, a very talkative relative leaning in from the side and gesturing mid-story; funny exhausted expression, cozy living room. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_anush_lini`**
```text
A smiling Armenian host gracefully gesturing "please enjoy" toward a table full of sweets: a golden gata pastry, a jar of apricot jam, honeycomb, churchkhela and tiny cups of coffee, a guest with sparkling happy eyes about to take the first bite, a soft sweet golden glow and floating honey drops. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

**`meme_sirts_kotretsir`**
```text
A theatrical Armenian grandmother under a warm stage-like spotlight clutching a cracked red ceramic heart ornament to her chest, gazing sadly at a half-finished plate of dolma, a single sparkling tear; her little grandson beside the table looking guilty with a fork in his hand; a magical pink and gold glow with sparkles around the scene. Square 1:1 sticker-style illustration, expressive and funny, exaggerated emotions, 3D stylized mobile casual game art, Pixar-like style, soft rounded shapes, warm golden lighting, rich saturated palette of apricot orange, pomegranate red, warm gold and dusty-pink tuff, polished render. No text, no letters, no speech bubbles, no watermark.
```

---

## 5. Иконка приложения: `art_src/app/app_icon` (1:1)

Не ассет Flutter: `py tools/art/make_app_icon.py` раскладывает её в `android/app/src/main/res/mipmap-*/ic_launcher.png` и `windows/runner/resources/app_icon.ico`.

**`app_icon`**
```text
Square 1:1 mobile app icon artwork, full-bleed, no rounded corners, no border. A cute glossy 3D pomegranate split open with glowing ruby seeds, a small shiny golden Armenian eternity-sign (arevakhach) rosette emblem floating in front of it, tiny golden sparkles, centered with comfortable padding, on a rich smooth gradient background from deep dusk purple at the top to warm apricot orange at the bottom, soft radial glow behind the fruit. Bold, simple, instantly readable at small size. 3D stylized mobile casual game app icon, Pixar-like style, soft rounded shapes, warm golden rim light, polished render. No text, no letters, no numbers, no watermark.
```

---

## 6. Иконки интерфейса: `assets/icons/` (листы 3×3, хромакей)

Вместо эмоджи экраны курса показывают 3D-иконки: 8 разделов, 42 темы (у алфавитных тем буква на каменной плитке), 18 типов уроков, статистика (серия, звёзды, комбо…), медальоны узлов тропы. Экономнее и ровнее по стилю генерировать их **листами**: один запрос — сетка 3×3 из девяти иконок на зелёном `#00FF00`.

| Лист | Что внутри |
|---|---|
| `sheet_sections` | `ico_s_<раздел>` ×8, `ico_lock` |
| `sheet_units1…5` | `ico_u_<тема>` ×42, `ico_review`, `ico_crown`, `ico_gift` |
| `sheet_kinds1…2` | `ico_k_<LessonKind>` ×18 |
| `sheet_stats` | `ico_flame`, `ico_star`, `ico_bolt`, `ico_check`, `ico_bulb`, `ico_timer`, `ico_calm`, `ico_books`, `ico_speech` |
| `sheet_nodes` (2×2) | `node_done`, `node_current`, `node_locked`, `node_review` — пустые медальоны, иконка урока кладётся сверху |

**Иконки слов словаря** (`w_<кодовые точки эмоджи>`, 377 штук): по одной на каждое уникальное эмоджи из `"e"` в курсе. Листы `sheet_wg01…22` (4×4, зелёный хромакей) и `sheet_wm01…02` (пурпурный `#FF00FF` для зелёных предметов: огурец, ёлка, яблоко…) собираются в `jobs.py` автоматически из JSON курса, поэтому новое слово с новым эмоджи даёт новый лист при следующем запуске. Цифры-«кейкапы», `֏` и `％` игра рисует на каменной плитке. Если юникод-имя сбивает Gemini («heavy black heart» → чёрное сердце), описание задаётся в `DESC`.

Плюс два одиночных ассета: `ui_panel` (бархатная подложка карточек с золотыми узлами в углах, растягивается 9-slice через `centerSlice`) и `bg_path` (фон «Пути изучения», «Темы» и «Прогресса»).

Промпты и порядок ячеек — в `tools/art/jobs.py` (`sheet(...)`). Дальше: `assemble_b64.py sheet_<…>` → `art_src/sheets/`, затем `py tools/art/slice_sheet.py` режет лист по «просветам» между иконками, вырезает хромакей и стирает линии сетки, если Gemini их всё же нарисовал, → `assets/icons/<ячейка>.webp` (256×256).

Советы:

- **Ничего зелёного в объектах**: хромакей съест листья, зелёную краску, зелёные значки. Поэтому «бейдж с галочкой» бирюзовый, а у лотоса вода вместо листа.
- Если лист вышел плоским «мультяшным» с обводкой, перегенерируй: в стиле уже есть `no black outlines, not flat, not a 2D cartoon drawing`, но Gemini иногда съезжает в 2D после слов вроде `cartoon hand`.
- Нет файла — `ArtIcon` показывает эмоджи из JSON как запасной вариант, так что тема без иконки не ломается.

---

## 7. Звук: `assets/audio/` (не Gemini)

Gemini не генерирует звук, поэтому эти файлы нужно взять в другом месте. Пока их нет, игра просто вибрирует без звука. Подойдут короткие (0,1–1 с) `.mp3` или `.ogg`:

| Файл | Когда звучит | Характер |
|---|---|---|
| `sfx_tap` | Любая кнопка | мягкий «поп» |
| `sfx_swipe` | Свайп карточки | короткий «вжух» |
| `sfx_correct` | Верный ответ | светлый «динь» |
| `sfx_wrong` | Ошибка | глухой «бздынь» |
| `sfx_combo` | Комбо x3 / x5 / x8 | восходящее арпеджио |
| `sfx_coin` | Награда | звон монет |
| `sfx_win` | Победа | короткие фанфары |
| `sfx_lose` | Поражение | нисходящий «вомп-вомп» |
| `sfx_freeze` | Заморозка времени | ледяной звон |
| `sfx_hit` | Попадание / удар по стене | «бум» |

Где взять: freesound.org (фильтр CC0), генератор jsfxr (sfxr.me) или ElevenLabs Sound Effects.

---

## Чек-лист ассетов

Всего 90 картинок + иконка приложения (всё готово) и 10 звуков (их нужно добавить). Проверить, сколько ассетов игра уже нашла, можно на главном экране: иконка профиля, строка «🖼 Ассеты найдено».

- [x] backgrounds: `bg_home`, `bg_alphabet`, `bg_battle`, `bg_feast`, `bg_yerevan_street`, `bg_memes`
- [x] сцены тем: 48 × `bg_u_<id>`
- [x] characters: `char_mashtots`, `char_tigran`, `char_legionary`, `char_tamada`, `char_tatik`, `char_aram`
- [x] ui: `ui_logo`, `ui_coin`, `ui_chest`, `ui_freeze`, `ui_fortress`, `ui_card_frame`, `ui_stone_tile`, `ui_qte_button`
- [x] ui/pop: `pop_apricot`, `pop_grapes`, `pop_lavash`, `pop_khorovats`, `pop_coffee`, `pop_taxi`, `pop_gata`, `pop_sweets`, `pop_phone`, `pop_roadworks`
- [x] memes: 12 × `meme_<id>`
- [x] icons: 85 иконок из 10 листов (`ico_*`, `node_*`), `ui_panel`, `bg_path`
- [ ] audio: 10 × `sfx_*`
