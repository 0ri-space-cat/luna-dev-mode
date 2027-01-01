extends RefCounted
## One persistent cosmetic player profile, never an entity or a separate
## inventory. The public F6 close-portrait edit is a prototype access law;
## final campaign unlocks remain a separate progression decision.
const LUNA:="LUNA"
const Bank=preload("res://alpha2d/scripts/meadows/meadow_hero_pose_bank.gd")
const RETIRED_CHIBI:="LUNA_CHIBI"
const NAMES:={LUNA:"Луна","ORI":"Ори","TOFFI":"Тоффи","LEIA":"Лея","MIA":"Мия","YUKI":"Юки","ONI":"Они"}
var active:=LUNA

# The generic entity registry predated authored hero art and stores lavender
# for a default body. This is the original artwork, not a second purple
# multiply pass. Non-default, explicitly changed pigments still persist.
static func visual_tint(base:Color)->Color:
	return Color.WHITE if base.is_equal_approx(Color("#b790dd")) else base

# Chibi is a nonplayable independent character. Old isolated QA saves
# migrate the cosmetic key without touching the actual body or inventory.
static func canonical_saved(value:Variant)->Variant:
	return LUNA if value==RETIRED_CHIBI else value

static func valid(value:Variant)->bool:
	return value is String and NAMES.has(value)

static func available(profile_access:bool)->Array[String]:
	var result:Array[String]=[LUNA]
	if profile_access:
		for key:String in Bank.PROFILE_HERO:
			if Bank.ready_profile(key):result.append(key)
	return result

func permitted(value:Variant,profile_access:bool)->bool:
	return valid(value) and value in available(profile_access)

func set_active(value:String,profile_access:bool)->bool:
	if not permitted(value,profile_access):return false
	active=value
	return true
