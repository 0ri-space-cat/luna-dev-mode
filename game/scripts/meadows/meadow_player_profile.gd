extends RefCounted
## One persistent cosmetic player profile, never an entity or a separate
## inventory. The real campaign unlocks are outside the F6 engine fixture.
const LUNA:="LUNA"
const CHIBI:="LUNA_CHIBI"
const NAMES:={LUNA:"Луна",CHIBI:"Чиби-Луна"}
var active:=LUNA

static func valid(value:Variant)->bool:
	return value is String and NAMES.has(value)

static func available(qa_skin_fixture:bool)->Array[String]:
	# Runtime art is not promoted until held tools and other action banks
	# pass the actual scene. Test fixture is explicit and has its own save.
	return [LUNA,CHIBI] if qa_skin_fixture else [LUNA]

func permitted(value:Variant,qa_skin_fixture:bool)->bool:
	return valid(value) and value in available(qa_skin_fixture)

func set_active(value:String,qa_skin_fixture:bool)->bool:
	if not permitted(value,qa_skin_fixture):return false
	active=value
	return true
