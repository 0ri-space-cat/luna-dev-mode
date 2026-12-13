extends RefCounted
## Story library on the Meadows. Reference cards do not install any world rules.
## Sources: docs/scenario/03_LUMA.md (E022 and Q04) and historical chapter 26.
const CAT = preload("res://assets/meadows_slice/ui/minimap/clean/cat.svg")
const BENCH = preload("res://assets/meadows_slice/ui/notebook/bench.svg")
const MOUSE = preload("res://assets/meadows_slice/ui/notebook/mouse.svg")
const LIQUID = preload("res://assets/meadows_slice/ui/notebook/liquid_gate.svg")
const INDEX: Array[Dictionary] = [
	{"id":"cat_density","title":"Кошачья плотность","icon":CAT,
		"when":"Каждую игровую минуту","who":"Холодильник","action":"Создаёт кота",
		"description":"Пока холодильник работает, в Люме появляются новые коты."},
	{"id":"cat_sizes","title":"Коты всех размеров","icon":CAT,
		"when":"Появляется кот","who":"Новый кот","action":"Меняет размер",
		"description":"Коты из холодильника могут оказаться крошечными или огромными."},
	{"id":"bench","title":"Скамейка едет на остановку","icon":BENCH,
		"when":"Время отправляться","who":"Скамейка","action":"Едет к остановке",
		"description":"Скамейка сама отправляется к остановке и ждёт там рейса."},
	{"id":"cat_and_mouse","title":"Кошки и мыши","icon":MOUSE,
		"when":"Машина работает на площади","who":"Прохожие","action":"Становятся мышами",
		"description":"Некоторые прохожие на время становятся мышами и разбегаются от котов."},
	{"id":"liquid_gate","title":"Жидкости-порталы","icon":LIQUID,
		"when":"Скрипт включён","who":"Жидкости","action":"Становятся порталами",
		"description":"Идея Юки: жидкость может унести в случайную точку Этернии."}
]
