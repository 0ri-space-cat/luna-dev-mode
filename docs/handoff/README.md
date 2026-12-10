# LUNA: DEV MODE · перенос разработки

**Начало работы:** ветка `work/meadows-playable-slice`, проект Godot в `game/`. Это продолжение Adventure, а не новый проект. `main` без слияния не обновлялся.

- [Промпт «Работа»: прототип, интерфейс, заклинания, расширение игры](WORK_GAME_RU.md)
- [Отдельный промпт «Работа»: полный аудит спрайтов](WORK_SPRITE_AUDIT_RU.md)
- [Отдельный промпт «Работа»: перенести взлом без перерисовки и проверить совпадение (v36/v42/CRT)](WORK_HACK_PARITY_RU.md)
- [План играбельного среза](../design/MEADOWS_PLAYABLE_SLICE.md), [манифест интерфейса](../design/INTERACTION_AND_UI_MANIFEST.md), [мануал](../manual/00_LUNA_PRODUCTION_MANUAL.md), [сценарии](../scenario/).

## Что открывать в первую очередь

| Содержание | Где живёт | Статус |
|---|---|---|
| Сборка Adventure | [`game/project.godot`](../../game/project.godot), [`adventure.tscn`](../../game/scenes/skeleton/adventure.tscn) | Обычный F5; не подменять Лугами |
| Игровые Большие луга | [`interface_demo.tscn`](../../game/scenes/meadows/interface_demo.tscn), [слой игры](../../game/scripts/meadows/stroll_interface.gd), [HUD](../../game/ui/meadows_slice/) | F6 в тестовой сцене. Ходьба, бег, коллизии, карта, рюкзак, круг инструментов, длинный Tab, шкалы, вода |
| Четыре стихии | [Игровой выпуск](../../game/scripts/meadows/meadow_fire_cast.gd), [тест огня](../../game/tests/test_meadows_fire.gd), [тест остальных стихий](../../game/tests/test_meadows_elements.gd) | В игровом входе: `1–4`, цель справа, `E`. Настоящие контакты, реакции, мана и пауза. Другие направления выпуска и ледяная опора на водном объёме пока не заявлены |
| Облик четырёх стихий | [`spell_vfx_preview.tscn`](../../game/scenes/meadows/spell_vfx_preview.tscn), [общий визуальный эффект](../../game/scripts/meadows/element_vfx.gd), [огонь/молния](../../assets/approved/hud/references/spell-vfx-v1/), [лёд/ветер](../../DEVELOPMENT%20HISTORY/archive/meadows-handoff/references/) | Выбранный облик, не четыре реализованных заклинания |
| Рисовка, вода, карта, HUD и спрайты | [Игровые ресурсы](../../game/assets/meadows_slice/), [канонический банк Луны](../../game/assets/meadows_slice/characters/luna/), [ростер](../../assets/production/characters/), [прочие утверждённые слои](../../assets/approved/) | Визуал не заменяет проверку; учитывай manifest, hand states и статусы review. Карта M пока схема, не финальный рисованный атлас |
| Окно взлома и выбор цели | [Неоновый эталон окна](../../assets/approved/hud/references/hack-neon-v1/), [визуальные пробы и редактируемые источники](../../DEVELOPMENT%20HISTORY/archive/meadows-handoff/) | В сцене работает упрощённый редактор; точный внешний вид и обычный Tab по существу ещё нужно подключить. Экранный CRT уже используется |
| Предыдущие решения и ранние версии | [Архив](../../DEVELOPMENT%20HISTORY/), история коммитов и существующие ветки | Не смешивать с работающим игровым входом |

## Проверка и публикация этапов

```sh
godot --headless --path game --editor --import --quit
godot --headless --path game --script res://tests/test_meadows_stroll_stage1.gd
godot --headless --path game --script res://tests/test_meadows_interface_demo.gd
godot --headless --path game --script res://tests/test_meadows_fire.gd
godot --headless --path game --script res://tests/test_meadows_elements.gd
godot --path game res://scenes/meadows/interface_demo.tscn
```

Эталонный цикл проекта: запустить сцену, внести одно небольшое изменение, проверить в игре и тестами, передать видео на приёмку. **Каждый утверждённый этап выгружать в тот же GitHub**, даже если разработка, рисунки или рендер делались локально. Хранить код, мастера ассетов, игровые атласы, описания и проверки рядом с индексом; публиковать реальные SHA. Не публиковать личные вложения, ключи, настройки среды, кэш `.godot` или дубликаты прогонов; экспериментальные банки хранить отдельно от runtime. Не менять `main` без явной задачи на слияние.
