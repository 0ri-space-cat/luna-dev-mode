# Большие луга · единый играбельный срез

Открыть `game/project.godot`, выбрать `res://scenes/meadows/interface_demo.tscn` и нажать **F6**. Это рабочая игровая сцена, не видеопревью или отдельный проект. F5 оставляет обычный вход Adventure. Для запуска из корня:

```sh
godot --path game res://scenes/meadows/interface_demo.tscn
```

- **WASD** / стрелки — движение, **Shift** — бег. Курсор задаёт направление взгляда, не меняя направление движения.
- **1–4**, колёсико или значки — выбор стихии. **ЛКМ / E** — применение, **Enter** — окно заклинаний.
- **M** — карта. Удержание слота инструмента открывает круг; его центр — «Все артефакты». Одобренные арты можно выбрать и перетащить; способности остальных артефактов не выдаются за реализованные.
- Рюкзак открывается кликом; перетаскивание меняет ячейку, выкладывает предмет или палочку на землю и позволяет подобрать обратно.
- **Tab** с палочкой рядом с целью — выделение, пауза мира и доступные редактируемые поля. Если у лисички разрешены езда и переноска, **E** садит верхом, **Shift+E** берёт в руки, **E** отпускает.

## Что расширяем дальше

Сцена использует те же тела, маршрутизацию, реестр параметров, зачарованную палочку, рюкзак и коллизии, что Adventure. Новые существа получают данные и собственные банки анимаций, а не новый экземпляр логики окна или инвентаря. Доступность полей берётся из общего реестра и политики палочки. Общие правила добавляются в общие системы; ландшафт, размещение и визуальные привязки остаются данными локации. Разработка продолжается в этом срезе, отдельные сцены ниже — стенды, а не отдельные игровые ветки.

`stroll_entry.tscn` проверяет перемещение и коллизии без HUD; `tool_showcase.tscn` оставлен совместимым входом той же игровой сцены; `spell_vfx_preview.tscn` нужен для просмотра рисунка эффектов без механик. F6 не меняет кампанию и пока не пишет сохранения.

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
