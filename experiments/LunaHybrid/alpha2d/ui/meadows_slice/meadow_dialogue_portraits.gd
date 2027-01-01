extends RefCounted
## Dialogue illustrations are different from tiny map/HUD stickers. Only
## explicitly authored expressions can be selected; never upscale pixel art.
const NAMES:={"LUNA":"Луна","YUKI":"Юки","ORI":"Ори","TOFFI":"Тоффи","LEIA":"Лея","MIA":"Мия","ONI":"Они"}
# Muted deep backgrounds, pastel accent and paper-white lettering.
const COLORS:={
	"LUNA":["#453257","#e6b9f4"],
	"YUKI":["#553344","#ffc6df"],
	"ORI":["#304c5d","#b8e4f6"],
	"TOFFI":["#4b4534","#fce2a9"],
	"LEIA":["#304e48","#b9edda"],
	"MIA":["#354858","#c0e0ec"],
	"ONI":["#373d59","#bfcaff"],
}
const BASE:="res://alpha2d/assets/dialogue/portraits/"
const FILES:={
	"LUNA":{"smile":"luna/01-smile.webp","sideeye":"luna/02-sideeye.webp","thoughtful":"luna/03-thoughtful.webp","delighted":"luna/04-eyes-closed.webp","surprised":"luna/05-surprised.webp"},
	"YUKI":{"smile":"yuki/01-smile.webp","delighted":"yuki/02-delighted.webp","stern":"yuki/03-stern.webp","surprised":"yuki/04-surprised.webp"},
	"ONI":{"smile":"oni/01-smile.webp","stern":"oni/02-stern.webp","thoughtful":"oni/03-thoughtful.webp","delighted":"oni/04-delighted.webp"},
	"ORI":{"smile":"ori/01-smile.webp","delighted":"ori/02-delighted.webp","concerned":"ori/03-concerned.webp","thoughtful":"ori/04-thoughtful.webp"},
	"TOFFI":{"smile":"toffi/01-smile.webp","delighted":"toffi/02-delighted.webp","concerned":"toffi/03-concerned.webp","thoughtful":"toffi/04-thoughtful.webp"},
	"LEIA":{"smile":"leya/01-smile.webp","delighted":"leya/02-delighted.webp","concerned":"leya/03-concerned.webp","thoughtful":"leya/04-thoughtful.webp"},
	"MIA":{"smile":"miya/01-smile.webp","delighted":"miya/02-delighted.webp","stern":"miya/03-stern.webp","thoughtful":"miya/04-thoughtful.webp"},
}
static func speaker_for_hero(key:String)->String:
	return {"miya":"MIA","leya":"LEIA","chibi":""}.get(key,key.to_upper())

static func has_expression(speaker:String,emotion:String)->bool:
	return FILES.has(speaker) and FILES[speaker].has(emotion)

static func expression(speaker:String,emotion:String)->Texture2D:
	return load(BASE+FILES[speaker][emotion]) as Texture2D if has_expression(speaker,emotion) else null
