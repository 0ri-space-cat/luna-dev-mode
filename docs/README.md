# Документация LUNA

**Редакция 25.12.2026.** Один канон, один актуальный сценарий и одна рабочая очередь. Начать с трёх документов:

1. [Производственный мануал, §00.0](manual/00_LUNA_PRODUCTION_MANUAL.md) — актуальная краткая спецификация, затем подробные §01–08. §09/11 — история контрактов и проверок; §12 указывает следующий этап.
2. [Поэкранный сценарий I–IX](scenario/README.md) — связная география, экранные постановки, обычные встречи и скрытые ветви.
3. [Текущий план разработки прототипа F6](handoff/MEADOWS_PROTOTYPE_PLAN_RU.md) — очередь, проверенный статус, не полный сценарий.

## Действующие спецификации

| Область | Источник истины / рабочий контракт |
|---|---|
| Познавательный каркас | [Карта семи основных законов, обходов и мета-финала](design/KNOWLEDGE_AND_PUZZLE_MAP_RU.md) |
| Скрытые слои | [Законы](manual/06_HIDDEN_LAYER_LAWS.md), [антимеметическая экология](scenario/ANTIMEMETIC_LAYER.md), [манифест опыта](design/HIDDEN_LAYERS_EXPERIENCE_MANIFEST.md) |
| Алхимия и магия | [Рецепты и 15 рун](manual/05_ALCHEMY_RECIPES_AND_RUNE_STUDY.md), [матрица приёмки](design/SPELL_ALCHEMY_MUSIC_ACCEPTANCE.md) |
| UI и игровой опыт | [Титры Этернии](design/LOCATION_TITLE_ART_DIRECTION_RU.md), [Взаимодействия](design/INTERACTION_AND_UI_MANIFEST.md), [движение](design/GAME_FEEL_AND_MOTION_CONTRACT.md), [путь игрока](design/PLAYER_JOURNEY_AND_DISCOVERY_AUDIT.md) |
| Ноутбук и язык | [Язык V2](design/ETERNIA_LANGUAGE_V2_DRAFT_RU.md), [выбранный дизайн ОС](design/YUKI_NOTEBOOK_REDESIGN_2026-12-24_RU.md), [редактор V1 — история](design/YUKI_NOTEBOOK_LANGUAGE_V1.md) |
| Мета-интерфейс | [Внешнее окно и курсор](design/ETERNIA_WINDOW_CURSOR_DESIGN_RU.md); не путать с ноутбуком Юки |
| Персонажи и мир | [Культурная библия](design/ETERNIA_CULTURE_AND_EMOTIONAL_BIBLE.md), [профили фауны](design/FAUNA_PRODUCTION_PROFILES.md), [редкие встречи](scenario/10_RARE_ENCOUNTERS.md), [реакции мира](scenario/ADMINISTRATOR_AND_WORLD_REACTIONS.md) |
| Производство экранов | [Реестр экранов](design/SCENE_PRODUCTION_REGISTER.md), [художественный атлас](art/ENVIRONMENT_REFERENCE_ATLAS_V1.md), [эталон Больших лугов](design/MEADOWS_VERTICAL_SLICE_CONTRACT.md) |
| Системная проверка | [Матрица экспериментов](design/SYSTEMIC_EXPERIMENT_MATRIX.md), [аудит 22.12](handoff/MEADOWS_PROTOTYPE_AUDIT_2026-12-22_RU.md), [игра и проверки](../game/README.md) |
| Арт | [Индекс ассетов](art/ASSET_INDEX.md), [производственный арт-мануал](art/VISUAL_PRODUCTION_PLAYBOOK.md), [слои и анимация](art/SCENE_ENVIRONMENT_LAYERING_AND_ANIMATION_V1.md), [шаблон сцены](art/SCENE_BRIEF_TEMPLATE.md), [утверждённые исходники](../assets/approved/README.md), [референсы](../references/README.md) |

## Граница между текущим и историческим

- Актуальное игровое направление: **F6, work/meadows-playable-slice**, один игровой прототип. F5/Adventure и main не изменять при работе в этом срезе. Игровая география I–IX задаёт будущее производство, не существование готовых уровней.
- Мануал §00.0 и новые тематические законы имеют приоритет над прежними датированными кандидатами; сценарий уточняет адреса и режиссуру. Специализированная матрица не создаёт новый канон. Открытые решения отмечены «рабочий кандидат».
- [История разработки и прежние варианты](../DEVELOPMENT%20HISTORY/README.md). Старые дата-аудиты, планы, отчёты, концепты и неподходящие версии сохраняются как доказательство/резерв, не очередь. Исходники не перерисовывать и не удалять ради уборки.
- [Индекс передачи F6](handoff/README.md) — запуск, ссылки на проверенные пакеты, устаревшие очереди. Не создавать альтернативный GDD или инструкции при смене чата.
- Документировать **проект** отдельно от **реализации**. При изменении автором правила обновлять общий раздел и все зависимые экранные постановки; фактические тесты и SHA только после проверок.

[Предыдущая редакция от 24.12](https://github.com/0ri-space-cat/luna-dev-mode/tree/4d84f1ede134dd77884f953bdfa3ff59b9d79d43/docs) сохраняет весь исходный текст и старые ссылки.
