# Большие луга · единый играбельный срез

Открыть `game/project.godot`, выбрать `res://scenes/meadows/meadow_session.tscn` и нажать **F6**. Это рабочая игровая сцена, не видеопревью или отдельный проект. F5 оставляет обычный вход Adventure. Для запуска из корня:

```sh
godot --path game res://scenes/meadows/meadow_session.tscn
```

- **WASD** / стрелки — движение, **Shift** — бег. Луна разворачивается по движению, а курсор задаёт направление заклинания. Близкий прицел не обрывает полёт у Луны.
- **1–4**, колёсико или значки — выбор стихии. **Q** выпускает заклинание в направлении курсора; ЛКМ не стреляет. **E** использует выбранный предмет, **Enter** открывает окно инструмента.
- **M** — большая карта (также клик по мини-карте). Колёсико или +/− меняют масштаб, ЛКМ с перетаскиванием перемещает атлас, Esc/M/× закрывают его. Маркер Луны отражает реальное положение, прочие подписи пока только географические ориентиры. Клик по слоту инструмента открывает круг; его центр — «Все артефакты». Одобренные арты можно выбрать и перетащить; способности остальных артефактов не выдаются за реализованные.
- Рюкзак открывается и закрывается на **I** или кликом по значку; перетаскивание меняет ячейку, выкладывает предмет или палочку на землю и позволяет подобрать обратно.
- **ЛКМ** по близкой подсвеченной цели применяет к ней палочку, Пульт или ноутбук. Клик по пустому месту не выбирает ближайшее существо. **Enter** открывает окно самого инструмента. Если у лисички разрешена езда, **R** садит верхом и спешивает. Если разрешена переноска, **F** берёт лисичку на руки и ставит обратно.

- **Дверь Луны:** выбери Дверь в «Все артефакты», поставь на сухую свободную опору ЛКМ или Q (либо перетащи из активного слота). Она раскрывается до размера настоящей двери. Подойди и нажми E или кликни по двери: в прототипе попадёшь во временную пустую комнату. Подойди к висящей двери, E/ЛКМ вернут на прежнее место; HOME — безопасный возврат из пробной комнаты. Снаружи перетащи дверь на новую точку или в активный слот. Это не сюжетная Белая Пустота и пока не настоящий адрес комнаты Луны.
- **Флейта:** выбери кристаллическую панфлейту в «Все артефакты», удерживай **Q** и сыграй стрелками ↑ ↓ ← →. Отпускание Q завершает фразу; пауза, карта, смена инструмента и прерванный жест отменяют её. Ноты слышимы и видимы, вне удержания стрелки остаются ходьбой. Часть мелодий воздействует на настоящих зверей; остальные не раскрываются до подключения их реальных мест и систем. Запись мелодии взломом — отдельный следующий этап.
- **Сканер и Штамп:** подойди к фонарному столбу, выбери Сканер и нажми ЛКМ/Q по нему. Перенеси «Свечение» мышкой в банк, фонарь погаснет. Выбери Штамп, Enter, перетащи карточку из банка в слот; ESC, наведи на близкое живое существо и нажми ЛКМ/Q. Модуль временно действует 90 игровых секунд, не становится постоянным свойством. После исчезновения всех отметок можно вернуть шаблон в банк. GLOW и FLY работают через общий движок; остальные способности добавляются по мере реализации.
- **Покебол**: наведись на подсвеченное существо и нажми **ЛКМ** или **Q**. Если шар полон, тем же действием выпусти зверька на свободную землю рядом с Луной. **Enter** ничего не открывает.
- **Тамагочи**: отдельный жёлто-оранжевый инструмент из банка. Выбери его и нажми **Enter**, чтобы открыть полный экран ухода за зверьком в Покеболе. Кормление лечит. Сам инструмент не открывается и ничего не требует.
- **Дневник:** нажми на лиловый блокнот под портретом. Первая запись появляется при входе в Луга, вторая — после близкой видимой встречи с лисой. Стрелки или кнопки страниц листают скетчбук, если записей стало больше двух; ESC/× возвращает в игру. События не повторяются, сохранение между запусками — отдельный этап.
- **V** закрывает и открывает глаза Луны. Мир становится монохромным и чуть мягче; интерфейс остаётся цветным. Надписи Призмы не читаются с закрытыми глазами. Камера и физика не меняются.

### Проверка палитры лисички

**Ctrl+Shift+P** в альфе переключает исходный окрас и голубую пробу. Это временная проверка арта до подключения Пульта Юки. Смена палитры не меняет ни исходный банк, ни поведение, ни размер лисы. Регрессия: `godot --headless --path game --fixed-fps 60 -s res://tests/test_meadows_fox_coat.gd`.

**Черепашка (только проба):** запустить ту же альфу с флагом ниже. Ползунок вверху смешивает соседние цвета по всему спектру и меняет только миниатюру. Кнопка «Применить» перекрашивает живую черепашку под «Розовым дождём». **Ctrl+Shift+R** проверяет быстрое применение будущего пульта: случайный цвет и размер без редактора, одной печатью. **Ctrl+Shift+O** остаётся прямым сравнением отдельных пресетов. Обычная альфа не получает панель или черепашку; полноценный артефакт и его редактор не подключены.

```sh
godot --path game res://scenes/meadows/interface_demo.tscn -- --qa-turtle-palette
godot --headless --path game --fixed-fps 60 -s res://tests/test_meadows_turtle_spectrum.gd
```

## Что расширяем дальше

Сцена использует те же тела, маршрутизацию, реестр параметров, зачарованную палочку, рюкзак и коллизии, что Adventure. Новые существа получают данные и собственные банки анимаций, а не новый экземпляр логики окна или инвентаря. Доступность полей берётся из общего реестра и политики палочки. Общие правила добавляются в общие системы; ландшафт, размещение и визуальные привязки остаются данными локации. Разработка продолжается в этом срезе, отдельные сцены ниже — стенды, а не отдельные игровые ветки.

`stroll_entry.tscn` проверяет перемещение и коллизии без HUD; `tool_showcase.tscn` оставлен совместимым входом той же игровой сцены; `spell_vfx_preview.tscn` нужен для просмотра рисунка эффектов без механик. F6 не меняет кампанию и сохраняется в собственном независимом профиле.

## Регрессия всей сцены

```sh
godot --headless --path game --fixed-fps 60 -s res://tests/test_meadows_unified_tour.gd
```

Один экземпляр F6, без подмены сцены: восемь живых клипов ходьбы, бег и шаг спиной вперёд, карта, круг и каталог, перенос предмета и палочки через границу рюкзака, Tab с реальной паузой воды, езда и переноска, четыре стихии и реакции настоящей лисы. С тем же тестом без `--headless` и переменной `MEADOWS_TOUR_CAPTURE`, указывающей на пустую абсолютную папку, сохраняются кадры **всего** viewport на 30 кадров/с. Тест управляет сценой, но не подменяет столкновения и реакции.

Боковые циклы сохранены. Для четырёх недостающих видов подключены цельные пусторучные циклы; западные диагонали используют отражение пусторучных, не предметных банков. Неутверждённые атласы с поднятым кулаком по-прежнему в `review/`. Где ещё нет отдельного безопасного спринта, при беге используется проверенный шаг с беговым темпом. Идущий с палочкой персонаж — отдельный банк на ревью; во время каста используются существующие направленные позы с палочкой.

### Luna sprite consistency check

Use the approved idle in the same facing as the visual reference. The GL audit renders all active idle, walk, profile run and cast cels at a fixed size and foot anchor; compare at 100%, then overlay the head/hat region to check registration. The stride and pose do not have to overlap. The original source sprites and their scales, timing, contacts, and tip anchors are unchanged. Soft/sharp and heavy/light ink need different adjustments: the selective edge finish uses the **active pose bank**, not the palette donor, and is off on the reference idle and accepted east/southeast cast masters. Atlas samples stay in their own cel. Do not blanket-sharpen the HUD or alternate sprite banks.

Run from the repo root with a display and the GL Compatibility renderer:

```sh
LUNA_PROOF=/tmp/luna-sprite-proof godot --path game --rendering-method gl_compatibility \
  -s res://tools/qa_meadows_sprite_finish.gd
```

### Prism sandbox

Select **Призма** in the existing wheel or artifact catalog. F6's two rune
inscriptions are world-mounted and become visible with the Prism selected and
carried. Switch tools or drop it via the open backpack to hide them; picking it
up restores the lens. With a clear sight line only, this displays information,
not invisible geometry, wildlife, or any activation or automatic translation.

To place another sample, add a Node2D with `prism_inscription_2d.gd` under
`PrismInscriptions`, set `parameter_id`, and place its sight point on the accessible
side of the surface. The shared rune renderer is the approved Stone Grid A–Z:
one continuous mark per letter, attached square notches, updated V and S.
The selected Prism displays the generated front-facing variant of the approved
handheld artifact below the HUD, using the same two highlight lozenges and colored facets.
The optical face uses translucent saturated blue (first F6 color sheet, 06),
with a softened outer ink and a matching rune aperture. Highlights and
facets use the generated sprite; no world color pass is applied.
Wheel up/down enlarges/reduces the pane, not the camera or the physical scene.
Hold LMB on the glass to drag it with a small inertial tilt; release to ease back
to center. The same transform moves the rune aperture, never their world anchors.
World inscriptions are clipped to that same pane and rendered white, with a tiny
whole-line shimmer and a soft pulsing halo. Underscores receive extra horizontal room. The alphabet and encoded parameter identifiers are
shared with Adventure's rune key, not redefined per map.

QA: `godot --headless --path game --fixed-fps 60 -s res://tests/test_meadows_prism.gd`.
For full scene PNGs, use GL Compatibility and set `MEADOWS_PRISM_PROOF` to an
existing writable directory.


### Проба Изнанки

На обычном входе геометрия сцены прежняя. Для отдельного просмотра можно запустить:
```sh
godot --path game res://scenes/meadows/interface_demo.tscn -- --qa-underside
```
Оставьте палочку через рюкзак и отойдите из её поля. Профиль показывает берег и небольшой проверочный уступ в перспективной 3D-камере, не отдельную карту или сюжетный тайник. Вокруг палочки сохраняется сужающийся цветной круг, а за ним рисованного фона нет. Уступ имеет реальную высоту. Смена картинки не перебрасывает физические тела. Наведение других артефактов в этой камере пока не доводилось. Для воспроизведения подбора, перекрытия поля второй палочкой и выхода из закрывающегося прохода:
```sh
godot --headless --path game --fixed-fps 60 -s res://tests/test_meadows_underside_probe.gd
```
Для кадра из реального OpenGL-прохода уберите `--headless` и передайте существующую папку через `MEADOWS_UNDERSIDE_PROOF`.

### Меню альфы

Для старта через заставку открыть `alpha_title.tscn` и нажать F6.
Для упаковки: `bash game/ci/build_macos_alpha.sh /absolute/path/LUNA-Meadows.zip meadows`. Прямой вход в
`interface_demo.tscn` оставлен прямым входом мира для регрессионных проверок; обычный вход `meadow_session.tscn` включает настоящий виртуальный рабочий стол. В ESC → Настройки «Экран: оконный/полный» переключает внутриигровую рамку без изменения окна ОС. Adventure (F5) не меняется.
Esc закрывает верхний открытый интерфейс, а в свободной игре открывает паузу.
В паузе справа краткая памятка по реальным действиям без скрытых жестов.

R — езда, F — переноска, ЛКМ по цели — взлом, Q — заклинание по курсору или быстрое действие другого инструмента,
E — применение выбранного предмета, Enter — окно инструмента.
