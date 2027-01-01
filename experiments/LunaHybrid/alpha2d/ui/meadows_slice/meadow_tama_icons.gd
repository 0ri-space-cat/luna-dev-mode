extends RefCounted

const ART := {
	"close": '<path stroke-width="5" d="m18 18 20 20m0-20-20 20"/>',
	"treat": '<path fill="#f3a448" d="M8 28c0-11 8-20 19-20s20 9 20 20-9 19-20 19S8 39 8 28Z"/><path fill="#ffd382" d="M11 23C13 13 24 8 34 12c6 2 11 8 10 14-1 6-7 6-10 3-4-4-7 4-12 2-4-1-4-5-7-4-3 1-5-1-4-4Z"/><path stroke-width="3" d="m20 18 2 2m10-4 1 2m3 17 2 1m-15 2 1 1"/>',
	"wash": '<path fill="#6ec7ee" d="M25 5C22 14 12 20 11 31a14 14 0 0 0 28 1C39 21 29 14 25 5Z"/><path stroke="#eafaff" stroke-width="3" d="M18 29c-2 5 1 8 4 9"/><circle fill="#a5e8ff" cx="44" cy="17" r="5"/><circle fill="#d2f3ff" cx="46" cy="34" r="3"/>',
	"play": '<circle fill="#a5d378" cx="26" cy="28" r="19"/><path fill="#f7cf72" d="M11 16c7-8 17-9 23-5 5 13 1 25-8 36-4 0-8-1-11-3 9-9 9-19-4-28Z"/><path fill="#fff5c9" d="M12 17c5 4 9 8 10 13l-9-3-6 4c0-5 2-10 5-14Z"/><path stroke="#eaf7ce" stroke-width="3" d="m42 33-3 5"/>',
	"sleep": '<path fill="#bdabd9" d="M44 36A18 18 0 1 1 22 9c-5 12 5 26 22 27Z"/><path fill="#ffda77" d="m40 7 2 5 5 2-5 2-2 5-2-5-5-2 5-2Z"/><path stroke="#fdf1ff" stroke-width="2.6" d="M16 20c-4 7-1 15 4 18"/>',
	"health": '<path fill="#e98794" d="M27 44 10 28C-1 15 17 5 27 16c10-11 28-1 16 12Z"/><path stroke="#ffe0db" stroke-width="3" d="M12 19c1-3 4-4 6-3"/>',
	"fullness": '<path fill="#f4cf77" d="M7 25h40l-6 11c-2 4-7 6-14 6s-12-2-14-6Z"/><path fill="#ffe2a5" d="M11 25c1-7 5-9 10-6 3-6 12-6 15 0 5-1 8 2 9 6Z"/><path stroke="#ffedc5" d="M17 32h17"/>',
	"energy": '<path fill="#ffd77a" d="M30 5 12 31h13l-2 19 20-29H30l4-16Z"/><path stroke="#fff3c0" stroke-width="2.7" d="m29 13-9 13"/>',
	"mood": '<circle fill="#ffce72" cx="27" cy="27" r="18"/><path stroke-width="3" d="M18 25h.2m17-.2h.2m-13 6c2 5 8 5 10 0"/>',
}
static var _cache := {}


static func get_icon(id: String) -> Texture2D:
	if not _cache.has(id):
		var xml := '<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56" viewBox="0 0 56 56"><g fill="none" stroke="#674338" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % ART[id]
		var pixels := Image.new()
		if pixels.load_svg_from_string(xml,2.0) != OK:
			return null
		_cache[id] = ImageTexture.create_from_image(pixels)
	return _cache[id]
