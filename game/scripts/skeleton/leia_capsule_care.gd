extends RefCounted
## Care values belong to one exact creature, not the species or the player.
const FEED_HEAL := 10
const WASH_ENERGY := .15
const SLEEP_ENERGY := .55
const PLAY_MOOD := .30
const MOOD_LOSS := 1.0/1800.0

var energy := .55
var mood := .66
var personal_id := ""


func adopt(identity: String) -> bool:
	if identity == personal_id: return false
	personal_id = identity
	energy = .55
	mood = .66
	return true


func interact(action: String) -> bool:
	match action:
		"treat": pass # Health belongs to the body; food doesn't refill energy.
		"wash": energy = minf(1.0,energy+WASH_ENERGY)
		"sleep": energy = minf(1.0,energy+SLEEP_ENERGY)
		"play": mood = minf(1.0,mood+PLAY_MOOD)
		_: return false
	return true


func advance(delta: float) -> void:
	mood = maxf(0.0,mood-maxf(0.0,delta)*MOOD_LOSS)


func snapshot() -> Dictionary:
	if personal_id.is_empty(): return {}
	return {"id":personal_id,"energy":energy,"mood":mood}


func restore(raw: Variant) -> bool:
	if not raw is Dictionary: return false
	if raw.is_empty(): return true
	var id: Variant = raw.get("id")
	if raw.size() != 3 or not id is String or not id.is_valid_identifier() or id.length() > 96: return false
	for key in ["energy","mood"]:
		var v: Variant = raw.get(key)
		if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(v)) or v < 0.0 or v > 1.0:
			return false
	personal_id = id
	energy = float(raw.energy)
	mood = float(raw.mood)
	return true
