# LUNA: DEV MODE · начать здесь

**Единственная рабочая очередь:** [план прототипа «Большие луга», 25.12.2026](MEADOWS_PROTOTYPE_PLAN_RU.md), актуальный блок в начале. Следующий шаг — миграция SEE_INVISIBLE и общий самовзлом, затем последовательная QA инструментов. [Аудит 22.12](MEADOWS_PROTOTYPE_AUDIT_2026-12-22_RU.md) — историческое свидетельство, не новая очередь.

**Ветка:** `work/meadows-playable-slice`. **Рабочая сцена:** «Большие луга», F6. Это постоянный игровой прототип одного экрана — не альфа полной игры, не презентация и не новая игра. Обычный F5 по-прежнему запускает Adventure; не используй его, чтобы оценивать состояние Лугов. Не переключайся на `main` для этой задачи и не сливай ветки автоматически.

Открывай план, затем нужные разделы мануала/кода, один проверенный фикс за раз, push и проверка SHA. Старые очереди заменены короткими перенаправлениями; исходный текст доступен через Git по зафиксированной ревизии. Датированные QA и плейтесты — история, не задания.

## Запуск с нуля

Из корня свежего клона. Нужен Godot 4 с GL Compatibility; запуск и тесты проверены на 4.3 и 4.7.2 (Linux).

```sh
git clone --branch work/meadows-playable-slice https://github.com/0ri-space-cat/luna-dev-mode.git
cd luna-dev-mode
godot --headless --path game --editor --import --quit
godot --path game res://scenes/meadows/meadow_session.tscn
```

Или импортируй [game/project.godot](../../game/project.godot) в редакторе, открой [meadow_session.tscn](../../game/scenes/meadows/meadow_session.tscn) и нажми **F6**. Это исходники рабочей демки, не подписанный установщик. Для запуска ничего не нужно доставать из архива или чата.

**Короткая проверка руками:** WASD/Shift, Луна смотрит по движению, мышь задаёт направление заклинания; карта на M; выбери стихию колесом или 1–4, выпусти заклинание через Q; E использует выбранный предмет. Подойди к цели, наведи курсор и кликни по цветному контуру. Enter открывает окно самого инструмента; скрытый выбор интерфейса сейчас не назначен. Включи нужные поля у лисы, затем R для езды и спешивания, F для переноски и постановки на землю. I открывает и закрывает рюкзак. Короткий клик по активному слоту открывает круг; удержи полсекунды, чтобы перетащить инструмент на пол. Перетащи его с пола обратно в слот: он станет активным, а прежний останется в банке. В круге выбери Призму и поищи надписи у водопада. Колесо меняет размер голубого стекла, ЛКМ двигает его с лёгким наклоном, отпускание возвращает в центр. [Все управление и регрессии F6](../../game/scenes/meadows/README.md).

## Где что лежит

| Если ищешь | Открывай |
|---|---|
| Канон, правила и сюжет | [Производственный мануал](../manual/00_LUNA_PRODUCTION_MANUAL.md), [главы сценария](../scenario/README.md), [интерфейс и взаимодействие](../design/INTERACTION_AND_UI_MANIFEST.md), [скрытые слои](../design/HIDDEN_LAYERS_EXPERIENCE_MANIFEST.md). Исторические планы не доказательство реализации. |
| Сцена, код и HUD | [Вход F6 с виртуальным экраном](../../game/scenes/meadows/meadow_session.tscn), [прямой игровой мир для регрессий](../../game/scenes/meadows/interface_demo.tscn), [слой сцены](../../game/scripts/meadows/stroll_interface.gd), [HUD/редактор](../../game/ui/meadows_slice/), [игровые ресурсы](../../game/assets/meadows_slice/). |
| Луна и ростер | [Манифест игрового банка Луны](../../game/assets/meadows_slice/characters/luna/manifest.json), [позы рук](../../game/assets/meadows_slice/characters/luna/hand_states.json), [аудит рук](../../game/assets/meadows_slice/characters/luna/HAND_POSE_AUDIT.md), [палитра](../../game/assets/meadows_slice/characters/luna/luna_palette.json), [исходники и статусы ростера](../../assets/production/characters/). `review/` не подставлять в игру. |
| HUD, карта, дневник, портреты | [Рисовка мини-карты и стиль маркеров](../design/MEADOWS_MINIMAP_MARKER_ETALON.md), [мини-карта F6](../../game/assets/meadows_slice/ui/minimap/), [дневник](../../game/assets/meadows_slice/ui/diary/), [диалоговые стикеры и мастера](../design/media/dialogue-stickers/). Часы в игре — цифры под мини-картой, без панорамы. |
| Артефакты и магия | [Аудит и каталог арт-вариантов](../design/MEADOWS_TOOL_ART_AUDIT.md), [утверждённые варианты](../design/media/tools/), [16 игровых изображений в селекторе](../../game/assets/meadows_slice/ui/tools/showcase/), [общие VFX](../../game/scripts/meadows/element_vfx.gd), [эталоны огня и молнии](../../assets/approved/hud/references/spell-vfx-v1/) и [льда и ветра](../../DEVELOPMENT%20HISTORY/archive/meadows-handoff/references/). «Призыв пламенного зверя» отменён автором 29.12; действующий каталог из 12 заклинаний оставить. |
| Взлом и заморозка | [Редактор F6](../../game/ui/meadows_slice/meadow_editor.gd), [куб выбора](../../game/ui/meadows_slice/meadow_hack_selection.gd), [графика окна](../../game/assets/meadows_slice/ui/hack/), [редактируемый оригинал](../../assets/approved/hud/references/hack-neon-v1/), [экспорт из оригинала](../../assets/approved/hud/references/hack-transfer/README.md), [отчёт переноса v36/v42](MEADOWS_HACK_RUNTIME_QA.md), [шейдер CRT](../../game/assets/meadows_slice/fx/crt_pause.gdshader). Точное совпадение подтверждено только для проверенного статического слоя прежнего сравнения, не для всего современного окна и всех кадров. |
| Лиса, Призма и письменность | [Банк лисы](../../game/assets/meadows_slice/characters/fox/), [проекция надписи](../../game/scripts/runtime2d/prism_inscription_2d.gd), [алфавит «Каменная сетка»](../../game/scripts/runtime2d/latin_runes_2d.gd), [арт стекла](../../game/assets/meadows_slice/fx/prism_lens_generated.webp), [движение стекла](../../game/scripts/meadows/prism_pane_motion.gd). |
| Ранние версии, сравнения и редактируемые пакеты | [Архив работы над Лугами](../../DEVELOPMENT%20HISTORY/archive/meadows-handoff/README.md), [пакеты и контрольные суммы](../../DEVELOPMENT%20HISTORY/archive/meadows-handoff/packages/manifest.json). [Итоговые карточки и индекс ранней ревизии ростера](../../DEVELOPMENT%20HISTORY/archive/meadows-handoff/sprite-review/README.md). Архив нужен как источник и история, не для запуска. |

## Историческая точка проверки (018aceeb; не текущий статус)

На игровом снимке [018aceeb](https://github.com/0ri-space-cat/luna-dev-mode/commit/018aceebaa01bde500890ace4467699707c35353) из свежего клона: сцена F6 запускается в GL Compatibility; 21 проверка `test_meadows_*.gd` прошла на каждой из версий Godot 4.3 и 4.7.2 (Linux); 10 архивных пакетов восстановлены с проверкой SHA-256 и ZIP CRC. При выходе графического процесса Godot сообщает об освобождении одной GL-текстуры; это не мешает запуску и тестам. Отдельный экспорт для macOS здесь не проверен.

Работают движение и прицеливание, четыре стихии по реальным целям, пауза мира и выбор цели, часть редактируемых параметров, ездовая/переносимая лиса, её маркер на мини-карте, инвентарь, выбор/бросок/подбор артефактов и Призма. Не у каждого артефакта есть сила, не весь мир/HUD взламываем, большие карты и сохранения F6 не готовы. Внешний вид Изнанки, музыкальные пазлы, полноценная портальная механика на Лугах, перетаскивание существ через мини-карту и телепорт по M не относятся к этой приёмке.

```sh
# После импорта, из корня репозитория
for t in game/tests/test_meadows_*.gd; do
  godot --headless --path game --fixed-fps 60 -s "res://tests/${t##*/}" || exit
done
# Читай вывод: Godot может напечатать SCRIPT ERROR, не вернув ненулевой код.
python3 "DEVELOPMENT HISTORY/archive/meadows-handoff/packages/restore.py" all --out /tmp/luna-archive
```

## Передача в Astra / новый рабочий чат

- [Единая актуальная очередь](MEADOWS_PROTOTYPE_PLAN_RU.md). Для всех исполнителей, без отдельного старого промпта.
- [Отдельный покадровый аудит](WORK_SPRITE_AUDIT_RU.md) — специализированный контракт визуальной проверки, не очередь.
- [Исторический бриф переноса взлома](WORK_HACK_PARITY_RU.md) и [результат](MEADOWS_HACK_RUNTIME_QA.md). Не выполнять исходный бриф как новую реализацию.

Каждый утверждённый этап выгружай в эту же ветку: код, игровые ресурсы, исходники/манифест, проверка и короткая запись о состоянии. Не публикуй личные вложения, кеши, локальную конфигурацию и дубликаты прогонов. Публикуй реальный SHA и не сливай в `main` без решения автора.

### Исторические результаты и старые очереди

- [Плейтест 17.12](MEADOWS_PLAYTEST_2026-12-17.md), [QA Астры 19.12](ASTRA_MEADOWS_QA_2026-12-19_RU.md), [аудит 22.12](MEADOWS_PROTOTYPE_AUDIT_2026-12-22_RU.md) — сохраняем результаты и SHA, не исполняем старые приоритеты.
- [Прежняя очередь альфы](https://github.com/0ri-space-cat/luna-dev-mode/blob/a392a24c624c32729aa702bbb384c82181113f8d/docs/handoff/MEADOWS_ROADMAP_RU.md), [промпт](https://github.com/0ri-space-cat/luna-dev-mode/blob/a392a24c624c32729aa702bbb384c82181113f8d/docs/handoff/WORK_GAME_RU.md), [передача Астре](https://github.com/0ri-space-cat/luna-dev-mode/blob/a392a24c624c32729aa702bbb384c82181113f8d/docs/handoff/ASTRA_ALPHA_CONTINUATION_RU.md) — полные исторические оригиналы на a392a24.
