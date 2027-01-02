# LUNA · Студия персонажей

Запуск из корня репозитория

```sh
godot --path experiments/LunaHybrid res://cast/studio.tscn
```

В редакторе откройте `cast/studio.tscn` и нажмите F6. Вверх и вниз выбирают группу, влево и вправо вращают её. Пробел переключает стойку и шаг. У Оракула пока только спокойная стойка, у Администратора — парение.

| Группа | Идентификаторы слева направо |
| --- | --- |
| Луна и лабораторная копия | `luna`, `chibi` |
| Горожане | `headphones`, `ponytail`, `courier`, `beanie`, `reader` |
| Ори, Мия, Юки | `ori`, `miya`, `yuki` |
| Они, Тоффи, Лея | `oni`, `toffi`, `leya` |
| Оракул и Администратор | `oracle`, `administrator` |

## Подключение

```gdscript
var visual = preload("res://cast/actor.gd").new()
visual.character = "miya"
body.add_child(visual)
visual.scale = world.girl.scale
```

Задайте `character` до входа в дерево. Позиция узла соответствует стопам, локальное направление вперёд +Z. Владелец управляет физикой и вызывает `motion_pose` с фазой шага, интенсивностью, временем, долей бега, фазой прыжка, подъёмом, dt, скоростью и контактом с землёй, как у Луны. Для простой демонстрации есть `pose`. У копий могут быть разные фазы. Сценарий Q04b, расписания и заселение мира не включены.

В основе лежат `luna/build.gd`, `luna/luna.gd`, штатные материалы `cel` и `line`. Модели сверены с рисованным банком `game/assets/meadows_slice/characters/hero_locomotion` ветки `work/meadows-playable-slice` на `ecd0804`. Концепт Оракула и одежда горожан — варианты для художественной приёмки.

## Проверка

```sh
cd experiments/LunaHybrid
godot --headless --editor --import --quit
CAST_MEADOW=1 godot --headless --fixed-fps 30 --script res://qa/cast_3d.gd
mkdir -p /tmp/luna-cast
CAST_MEADOW=1 CAST_MOVIE=1 CAST_PROOF=/tmp/luna-cast godot --resolution 1280x720 --fixed-fps 30 --script res://qa/cast_3d.gd
```

Последняя команда требует графического сервера. Получаются ракурсы в студии, 480 кадров для ролика 24 кадра/с и постановочные кадры в реальной сцене Больших лугов. Только тест добавляет модели на поляну.
