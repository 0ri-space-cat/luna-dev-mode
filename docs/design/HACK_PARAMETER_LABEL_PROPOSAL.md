# Названия полей редактора · проба для выбора

**Статус: предложение, не миграция.** В F6 применены только явно выбранные подписи `PICK_ALLOWED`, `AI_AUTONOMY`, `IS_ALIVE`, `IS_ASLEEP` и `RIDE_ALLOWED`; остальное обсуждается. Колонка «На экране» не меняет ключи реестра, права, тип поля, старые сейвы и команды скриптов. Базовый источник — [мануал §03.6](../manual/00_LUNA_PRODUCTION_MANUAL.md#036-аркадное-окно-взлома-пересмотр-автора-24112026), конструкции инструментов — §§06.3–06.7, мета-системы — §08.30. [UI-манифест](INTERACTION_AND_UI_MANIFEST.md) сохраняет английскую системную нотацию как часть атмосферы. Короткая реплика Луны по-русски объясняет результат, а не расшифровывает буквы.

## Правило

Обычно два осмысленных английских слова с нижним подчёркиванием: объект или область, потом свойство. `IS_` только в паре `IS_ALIVE` и `IS_ASLEEP`. Не добавлять `CAN_` или `HAS_` ради равной длины. Для рубильника использовать утвердительное свойство: включено означает, что оно действует. `HEALTH`, `MANA`, `STAMINA`, `MASS` — исключения: по одному слову и так понятно. В значениях перечислений подчёркивания не нужны, если там не код.

Показывать только поля, которые можно изменить на выбранной цели. Недоступные строки скрываются, пустые вкладки и редакторы не открываются, режим просмотра с замками не используется. Кегль, межбуквенный интервал и левый край всех названий параметров общие.

## Общие поля

| Текущее имя / термин мануала | На экране | Что именно меняет |
|---|---|---|
| IS_ALIVE | IS_ALIVE | Факт жизни, не сон и не автономия |
| ASLEEP | IS_ASLEEP | Состояние сна; на цели без права редакции поле скрыто |
| HEALTH | HEALTH | Здоровье |
| RIDEABLE | RIDE_ALLOWED | Можно оседлать при выполнении остальных условий |
| PICKABLE | PICK_ALLOWED | Можно поднимать и переносить |
| EDIBLE | FOOD_ALLOWED | Разрешено съесть или выпить |
| PORTIONS | FOOD_PORTIONS | Остаток порций |
| SCALE | BODY_SIZE | Размер целого объекта |
| BASE_COLOR | BODY_COLOR | Базовый цвет |
| MASS | MASS | Сопротивление внешним импульсам; не сила тяжести |
| GRAVITY_SCALE | GRAVITY_FORCE | Насколько сильно тянет к земле |
| BOUNCINESS | BOUNCE_FORCE | Насколько отскакивает при ударе об опору |
| BUOYANCY | WATER_LIFT | Плавучесть, кандидат, не обещание демки |
| AUTONOMY | AI_AUTONOMY | Самостоятельно выбирает действия |
| CONTROL_SOURCE | CONTROL_SOURCE | Чьи команды принимает |
| SENSE_RANGE | SENSE_RANGE | С какой дистанции замечает цель |
| INTELLIGENCE | DECISION_SKILL | Умение выбирать, не скорость мышления |
| PERSONAL_SPACE | PERSONAL_SPACE | Дистанция комфорта, не дистанция следования |
| EMOTION | CURRENT_MOOD | Текущая эмоция и её видимые реакции |
| MOVE_SPEED | MOVE_SPEED | Скорость перемещения |
| DISPOSITION | BASE_TEMPER | Нрав по умолчанию |
| AGGRESSION | AGGRO_LEVEL | Склонность нападать; отдельная шкала только там, где действительно есть |
| BEHAVIOR_MODE | BEHAVIOR_MODE | Чем обычно занято: гуляет, следует, ждёт |
| TARGET / TARGET_GROUP | TARGET_ENTITY / TARGET_GROUP | Конкретная цель, либо группа целей |
| FOLLOW_DISTANCE | FOLLOW_DISTANCE | На каком расстоянии старается держаться следом |
| LUNA_RELATION / RELATION_ENTRIES | LUNA_RELATION / RELATION_LIST | Отношение к Луне либо список отношений |
| WALK / FLY / SWIM | WALK / FLY / SWIM | Названия модулей, не делать из них обычные системные флаги |

## Поля предметов, HUD и особых систем

| Текущее имя / понятие | На экране |
|---|---|
| MANA / STAMINA | MANA / STAMINA |
| ZOOM карты | MAP_ZOOM |
| TIME игрового мира | WORLD_TIME |
| LOCATION и TARGET_LOCATION | CURRENT_PLACE / DOOR_DESTINATION |
| SLOT_CAPACITY | SLOT_COUNT |
| COLLISION у ячейки | SLOT_SOLID |
| ACTIVE_TOOL | ACTIVE_TOOL |
| POWER / SPELL_POWER | SPELL_FORCE (или SPELL_RANGE / SPELL_DURATION, когда значение именно это) |
| ACCESS_LEVEL / SPELL_ENABLED / COOLDOWN | SPELL_ACCESS / SPELL_ENABLED / SPELL_COOLDOWN |
| TIME_DIRECTION / TEMPO | TIME_DIRECTION / WORLD_TEMPO |
| Применимость темпа или компаса | AFFECTED_TARGETS |
| CAMERA_MODE / FOLLOW_TARGET | CAMERA_MODE / CAMERA_TARGET |
| ALWAYS_SEE / OVERLAY_OPACITY | PRISM_ALWAYS / OVERLAY_OPACITY |
| Сила / направление компаса | GRAVITY_FORCE / GRAVITY_DIRECTION |
| REVERSE_PULL_THRESHOLD | REVERSE_THRESHOLD |
| Размер и цвет каждой стороны портала | PORTAL_SIZE / PORTAL_COLOR, A и B как метки рядом |
| DETECTABLE_BY_CREATURES | CREATURE_NOTICE |
| SHOW_UNDISCOVERED | SHOW_UNSEEN |
| Заряд предмета | ITEM_CHARGE |
| Состав / эффект зелья | POTION_MIX / POTION_EFFECT |
| Мелодия, способность штампа | FLUTE_TUNE / STAMP_ABILITY |
| LUNA_FORM | LUNA_FORM |
| YUKI_RULE_n | SCRIPT_RULE, номер рядом; «пуск/стоп» отдельное действие |
| GAME_FRAME | GAME_FRAME |
| Будущие действия курсора | CURSOR_DOUBLE_CLICK / CURSOR_DRAG / CURSOR_MARKER — только идеи названий, не новые права |

Уникальные строки-действия `GLITCH_WHERE`, `GLITCH_NOTICE`, `RETURN_PAST` не унифицировать как настройки: они уже звучат как вопросы и наблюдения. Предупреждения и скрытые `???` не раскрывать названиями полей. Текущее окно демки не показывает весь этот список и не получает новые функции от смены подписи.
