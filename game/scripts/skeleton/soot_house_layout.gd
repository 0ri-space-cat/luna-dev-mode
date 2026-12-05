extends RefCounted
## F3a: ordinary optional forest interior. Temporary graybox, same forest ID.
const ROOM := Rect2(1700, -665, 340, 315)
const FLOOR := Rect2(1700, -665, 340, 350)
const ENTRY := Vector2(1870, -350)
const APPROACH := Vector2(1870, -300)
const CENTER := Vector2(1870, -490)
const GIFT_ID := "F3A_SOOT_TREAT"
const HOUSE_IDS := ["F3A_SOOT_01","F3A_SOOT_02","F3A_SOOT_03","F3A_SOOT_04","F3A_SOOT_05","F3A_SOOT_06","F3A_SOOT_07","F3A_SOOT_08","F3A_SOOT_09","F3A_SOOT_10","F3A_SOOT_11","F3A_SOOT_12","F3A_SOOT_13","F3A_SOOT_14","F3A_SOOT_15","F3A_SOOT_16","F3A_SOOT_17","F3A_SOOT_18"]
const OUTSIDE_IDS := ["C1_SOOT_A","C1_SOOT_B"]
const IDS := ["F3A_SOOT_01","F3A_SOOT_02","F3A_SOOT_03","F3A_SOOT_04","F3A_SOOT_05","F3A_SOOT_06","F3A_SOOT_07","F3A_SOOT_08","F3A_SOOT_09","F3A_SOOT_10","F3A_SOOT_11","F3A_SOOT_12","F3A_SOOT_13","F3A_SOOT_14","F3A_SOOT_15","F3A_SOOT_16","F3A_SOOT_17","F3A_SOOT_18","C1_SOOT_A","C1_SOOT_B"]
const WALLS := [
	{"bounds": Rect2(1700, -665, 340, 12), "height": 96.0, "layer": 2},
	{"bounds": Rect2(1700, -665, 12, 315), "height": 96.0, "layer": 2},
	{"bounds": Rect2(2028, -665, 12, 315), "height": 96.0, "layer": 2},
	{"bounds": Rect2(1700, -356, 130, 12), "height": 96.0, "layer": 2},
	{"bounds": Rect2(1920, -356, 120, 12), "height": 96.0, "layer": 2},
]
const BIRTHS := {
	"F3A_SOOT_01": Vector2(1740, -625),
	"F3A_SOOT_02": Vector2(1780, -625),
	"F3A_SOOT_03": Vector2(1820, -625),
	"F3A_SOOT_04": Vector2(1860, -625),
	"F3A_SOOT_05": Vector2(1900, -625),
	"F3A_SOOT_06": Vector2(1940, -625),
	"F3A_SOOT_07": Vector2(1980, -625),
	"F3A_SOOT_08": Vector2(1740, -580),
	"F3A_SOOT_09": Vector2(1740, -535),
	"F3A_SOOT_10": Vector2(1740, -490),
	"F3A_SOOT_11": Vector2(1740, -445),
	"F3A_SOOT_12": Vector2(1740, -400),
	"F3A_SOOT_13": Vector2(2000, -580),
	"F3A_SOOT_14": Vector2(2000, -535),
	"F3A_SOOT_15": Vector2(2000, -490),
	"F3A_SOOT_16": Vector2(2000, -445),
	"F3A_SOOT_17": Vector2(2000, -400),
	"F3A_SOOT_18": Vector2(1970, -390),
	"C1_SOOT_A": Vector2(5375, 565),
	"C1_SOOT_B": Vector2(5412, 565),
}


static func draw_on(canvas: Node2D) -> void:
	canvas.draw_rect(ROOM, Color("75665f"))
	canvas.draw_rect(ROOM.grow(-14.0), Color("9a8370"))
	for y in range(-638, -355, 26):
		canvas.draw_line(Vector2(1715, y), Vector2(2025, y), Color("887364"), 1.0)
	for wall in WALLS:
		canvas.draw_rect(wall["bounds"], Color("544954"))
	canvas.draw_rect(Rect2(1830, -356, 90, 12), Color("aa9077"))
	for identity in IDS:
		canvas.draw_circle(BIRTHS[identity], 19.0, Color(0.13, 0.10, 0.18, 0.22))
	# Ordinary exterior cue; no map marker or secret prompt.
	canvas.draw_rect(Rect2(1820, -328, 100, 8), Color("7e6555"))
