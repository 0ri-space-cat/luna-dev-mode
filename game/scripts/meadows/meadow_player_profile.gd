extends RefCounted
## One persistent cosmetic player profile, never an entity or a separate
## inventory. The real campaign unlocks are outside the sandbox fixture.
const LUNA:="LUNA"
const Bank=preload("res://scripts/meadows/meadow_hero_pose_bank.gd")
const RETIRED_CHIBI:="LUNA_CHIBI"
const NAMES:={LUNA:"Луна","ORI":"Ори","TOFFI":"Тоффи","LEIA":"Лея","MIA":"Мия","YUKI":"Юки","ONI":"Они"}
var active:=LUNA

# Chibi is a nonplayable independent character. Old isolated QA saves
# migrate the cosmetic key without touching the actual body or inventory.
static func canonical_saved(value:Variant)->Variant:
	return LUNA if value==RETIRED_CHIBI else value

static func valid(value:Variant)->bool:
	return value is String and NAMES.has(value)

static func available(qa_skin_fixture:bool)->Array[String]:
	var result:Array[String]=[LUNA]
	if qa_skin_fixture:
		for key:String in Bank.PROFILE_HERO:
			if Bank.ready_profile(key):result.append(key)
	return result

func permitted(value:Variant,qa_skin_fixture:bool)->bool:
	return valid(value) and value in available(qa_skin_fixture)

func set_active(value:String,qa_skin_fixture:bool)->bool:
	if not permitted(value,qa_skin_fixture):return false
	active=value
	return true
