extends RefCounted
## Shared physical knock-down presentation. Window inertia is one caller;
## a stomp, impact or other world event can use the same registered poses.
## None of the art changes collision size, health, or species identity.
const LENGTH := 1.12
const FALL_END := .28
const RISE := .32
const SETTLE_AT := .16
const DIR_KEY := &"knockdown_side"
const AGE_KEY := &"knockdown_age"
const TIMER := &"window_stagger" # existing control-lock contract
const ART := "res://alpha2d/assets/meadows_slice/characters/knockdown/"
const CELS := {
	"luna":[preload(ART+"luna-0.webp"),preload(ART+"luna-1.webp"),preload(ART+"luna-2.webp"),preload(ART+"luna-3.webp")],
	"fox":[preload(ART+"fox-0.webp"),preload(ART+"fox-1.webp"),preload(ART+"fox-2.webp"),preload(ART+"fox-3.webp")],
	"turtle":[preload(ART+"turtle-0.webp"),preload(ART+"turtle-1.webp"),preload(ART+"turtle-2.webp"),preload(ART+"turtle-3.webp")],
	"cat":[preload(ART+"cat-0.webp"),preload(ART+"cat-1.webp"),preload(ART+"cat-2.webp"),preload(ART+"cat-3.webp")],
}
const MASKS := {
	"fox":[preload(ART+"fox-mask-0.png"),preload(ART+"fox-mask-1.png"),preload(ART+"fox-mask-2.png"),preload(ART+"fox-mask-3.png")],
	"turtle":[preload(ART+"turtle-mask-0.png"),preload(ART+"turtle-mask-1.png"),preload(ART+"turtle-mask-2.png"),preload(ART+"turtle-mask-3.png")],
}
# All poses share a calibrated pixels/world scale, not height-normalized
# individually. Anchors are measured along each silhouette's ground contact.
const BASIS := {"luna":627.0,"fox":348.0,"turtle":286.0,"cat":470.0}
const ANCHORS := {
	"luna":[.53,.39,.45,.43],
	"fox":[.50,.51,.51,.51],
	"turtle":[.48,.46,.49,.50],
	"cat":[.50,.50,.51,.50],
}
static func active(body:Node) -> bool:
	return is_instance_valid(body) and body.has_meta(AGE_KEY) and float(body.get_meta(TIMER,0.0))>0.0

static func start(body:Node,side:float,duration:float=LENGTH) -> bool:
	if not is_instance_valid(body) or body.stowed or body.is_attached() or body.has_passenger() or not body.get_parameter("alive"): return false
	if not active(body):
		body.set_meta(AGE_KEY,0.0)
		body.set_meta(DIR_KEY,-1.0 if side<0.0 else 1.0)
	elif float(body.get_meta(TIMER,0.0))<RISE:
		# A fresh reversal during the climb knocks the same pose back down.
		body.set_meta(AGE_KEY,FALL_END)
	body.set_meta(TIMER,maxf(float(body.get_meta(TIMER,0.0)),maxf(duration,FALL_END+RISE)))
	return true

static func prolong(body:Node,seconds:float) -> void:
	if active(body):
		body.set_meta(TIMER,maxf(float(body.get_meta(TIMER,0.0)),seconds))

static func clear(body:Node) -> void:
	for key in [AGE_KEY,DIR_KEY,TIMER]:
		if body.has_meta(key): body.remove_meta(key)

static func tick(body:Node,dt:float) -> void:
	if not active(body):
		if body.has_meta(AGE_KEY): clear(body)
		return
	if body.stowed or body.is_attached() or not body.get_parameter("alive"):
		clear(body)
		return
	var remain:=maxf(0.0,float(body.get_meta(TIMER))-dt)
	if remain<=0.0:
		clear(body)
		return
	body.set_meta(TIMER,remain)
	body.set_meta(AGE_KEY,float(body.get_meta(AGE_KEY))+dt)

static func frame(body:Node) -> int:
	if not active(body): return -1
	var age:=float(body.get_meta(AGE_KEY,0.0))
	if age<.10: return 0
	if age<FALL_END: return 1
	return 3 if float(body.get_meta(TIMER,0.0))<=RISE else 2

static func side(body:Node) -> float:
	return float(body.get_meta(DIR_KEY,1.0))

static func squash(body:Node) -> Vector2:
	# A short soft landing keyed to the painted ground pose, not a spin.
	var age:=float(body.get_meta(AGE_KEY,0.0))
	if frame(body)!=2: return Vector2.ONE
	var impact:=clampf((age-FALL_END)/.13,0.0,1.0)
	var bounce:=sin(PI*impact)*.055
	return Vector2(1.0+bounce,1.0-bounce)
