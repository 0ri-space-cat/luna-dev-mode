# Temporary authored turtle bank · Meadows F6
Four legacy presentation frames `turtle-0..3.webp` from the Meadows delivery. Preview art reused at its original 300×217 dimensions. Frame 0 is resting/idle, 1 and 2 alternate steps, 3 is a blink. These are QA cels, not a finished production turtle locomotion or revival bank. Physical speed, permissions, support and target identity are not embedded in the art.

## Проба зональной перекраски

Для четырёх расцветок одни и те же четыре маски `coat-mask-0…3.png`. Каналы RGB: кожа, пластины панциря, обод. Тон берётся из исходной текстуры; тёмные швы пластин, глаза и внешний контур не перекрашиваются. В `scripts/meadows/turtle_coat_profile.gd` только данные: на каждый из трёх материалов по три свотча. Для нового окраса добавить свотчи, не менять код рендера или маски. При замене исходных кадров выпустить маски заново и сравнить в движении: `python game/tools/build_meadow_turtle_coat_masks.py` (Pillow).

Покой переходит в сон через три рисованных промежуточных кадра, четвёртый кадр держит спящую позу. Пробуждение проходит по тем же кадрам назад. `settle-1…4.webp` сгенерированы по исходному спрайту и согласованной позе сна; `coat-mask-settle-1…4.png` привязаны к каждому кадру (обновление: `python game/tools/build_meadow_sleep_coat_masks.py`).
