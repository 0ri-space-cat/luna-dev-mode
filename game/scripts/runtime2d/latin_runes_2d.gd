extends RefCounted
## Fixed Latin alphabet. Private-use tokens are rendered as authored strokes.
const FIRST := 0xE000
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
# Author-approved Stone Grid. Six-by-six coordinate span, continuous stroke;
# after the semicolon, square chisel marks sit on that same stroke.
# Indices are stable A–Z and so are the private-use encoded values.
const GLYPHS := [
	"01 41 45 15 13 33;33", # A
	"00 50 53 33 36 06;06", # B
	"06 02 20 40 56 06 36 33;33", # C
	"01 21 25 45 41 61 62;62", # D
	"05 55 51 21 23 43;43", # E
	"01 51 56 06 01 03 33;33", # F
	"00 30 33 63 65 15;15", # G
	"02 52 54 34 36;02 36", # H
	"20 25 05 25 23 43 40 43 63;20", # I
	"00 06 36 33 63 61 51;51", # J
	"00 03 63 60 63 33 36;36", # K
	"00 60 64 34 36 06 00 04 24 22;22", # L
	"01 51 53 13 15 65;65", # M
	"10 40 44 14 10 14 34 36 66 64;64", # N
	"00 60 66 06 00 30 36 34 14;14", # O
	"01 21 26 66 62 60 40;01 40", # P
	"00 60 66 46 44 04 00 60 62 22;22", # Q
	"10 50 54 34 36 06 02 32;06 32", # R
	"00 03 23 25 65 61 41 43;00 43", # S
	"00 50 52 32 34 64 66 16;16", # T
	"00 40 46 06 00 02 62;62", # U
	"00 40 42 62 66 26 24 04 00;62", # V
	"10 50 55 15 10 50 30 36;36", # W
	"00 03 43 40 60 40 43 46 66 64;00", # X
	"01 61 21 25 55 53;01 53", # Y
	"00 50 55 35 33 13 15 05 06;06", # Z
]
const ADVANCE := 14.0
const GRID_STEP := Vector2(10.0 / 6.0, 14.0 / 6.0)
static var _glyph_geometry: Dictionary = {}


static func encode(source: String) -> String:
	var result := ""
	for character in source:
		var index := ALPHABET.find(character)
		if index >= 0:
			result += String.chr(FIRST + index)
		elif character in " _0123456789":
			result += character
		else:
			return ""
	return result


static func _grid_point(token: String) -> Vector2:
	return Vector2(int(token[0]), int(token[1])) * GRID_STEP


static func _geometry(index: int) -> Array:
	if not _glyph_geometry.has(index):
		var spec: PackedStringArray = GLYPHS[index].split(";")
		var points := PackedVector2Array()
		var joints := PackedVector2Array()
		for token in spec[0].split(" ", false):
			points.append(_grid_point(token))
		for token in spec[1].split(" ", false):
			joints.append(_grid_point(token))
		_glyph_geometry[index] = [points, joints]
	return _glyph_geometry[index]


static func glyph(canvas: Node2D, index: int, point: Vector2, color: Color, scale_factor: float = 1.0) -> void:
	if index < 0 or index >= GLYPHS.size() or scale_factor <= 0.0:
		return
	var spec := _geometry(index)
	var points := PackedVector2Array()
	for step: Vector2 in spec[0]:
		points.append(point + step * scale_factor)
	var width := 1.55 * scale_factor
	canvas.draw_polyline(points, color, width, true)
	var notch := Vector2.ONE * (2.9 * scale_factor)
	for step: Vector2 in spec[1]:
		canvas.draw_rect(Rect2(point + step * scale_factor - notch * .5, notch), color)


static func encoded_width(encoded: String, scale_factor: float = 1.0) -> float:
	return (encoded.length() * ADVANCE + encoded.count("_") * 4.0) * scale_factor


static func draw_encoded(canvas: Node2D, encoded: String, origin: Vector2, color: Color, scale_factor: float = 1.0) -> void:
	var point := origin
	for character in encoded:
		var index := character.unicode_at(0) - FIRST
		if index >= 0 and index < GLYPHS.size():
			glyph(canvas, index, point, color, scale_factor)
		elif character == "_":
			var low := point + Vector2(2, 14) * scale_factor
			canvas.draw_line(low, low + Vector2(8, 0) * scale_factor, color, 1.55 * scale_factor, true)
			point.x += 4.0 * scale_factor
		elif character != " ":
			canvas.draw_string(ThemeDB.fallback_font, point + Vector2(0, 13) * scale_factor, character, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(12.0 * scale_factor), color)
		point.x += ADVANCE * scale_factor
