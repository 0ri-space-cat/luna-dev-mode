# Temporary authored turtle bank · Meadows F6
Four legacy presentation frames `turtle-0..3.webp` from the Meadows delivery. Preview art reused at its original 300×217 dimensions. Frame 0 is resting/idle, 1 and 2 alternate steps, 3 is a blink. These are QA cels, not a finished production turtle locomotion or revival bank. Physical speed, permissions, support and target identity are not embedded in the art.

## Проба зональной перекраски

Для четырёх расцветок одни и те же четыре маски `coat-mask-0…3.png`. Каналы RGB: кожа, пластины панциря, обод. Тон берётся из исходной текстуры; тёмные швы пластин, глаза и внешний контур не перекрашиваются. В `scripts/meadows/turtle_coat_profile.gd` только данные: на каждый из трёх материалов по три свотча. Для нового окраса добавить свотчи, не менять код рендера или маски. При замене исходных кадров выпустить маски заново и сравнить в движении: `python game/tools/build_meadow_turtle_coat_masks.py` (Pillow).

`sleep.svg` — отдельная лежачая поза, с поджатыми лапами и низко опущенной головой. Это сон, не способность «Панцирь». Работает и у черепашки из Каталога, сохраняя перекраску.
