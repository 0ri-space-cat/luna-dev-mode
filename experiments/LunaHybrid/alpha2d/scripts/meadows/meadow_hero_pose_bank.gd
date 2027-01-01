extends RefCounted
## A named hero's visual registrations. A complete artistic group becomes
## usable together, not a few directions plus a disguised foreign sprite.
const ROOT:="res://alpha2d/assets/meadows_slice/characters/hero_locomotion/"
const DIRECTIONS:=["south","south_east","east","north_east","north"]
const PROFILE_HERO:={"ORI":"ori","LEIA":"leya","TOFFI":"toffi","MIA":"miya","YUKI":"yuki","ONI":"oni"}
const SPECIAL_COUNTS:={"ride":2,"knockdown":4,"weightless":2,"carry":5,"flute":2,"peek":4}
# Relative illustrated stature at SIZE 1, common to NPCs and avatar profiles.
# Original source cels, proportions, registration and physics stats are intact.
# Luna's hat is not the reference for head size. Toffi is deliberately tallest;
# Chibi retains her existing separate (non-playable) scale.
const WORLD_STATURE:={"ori":1.10,"leya":1.12,"miya":1.10,"yuki":1.08,"oni":1.10,"toffi":1.25,"chibi":1.0}

static func stature(hero:String)->float:
	return WORLD_STATURE.get(hero,1.0)

static func world_unit(hero:String,source_unit:float)->float:
	return source_unit*stature(hero)

const RUN_SLOTS:=4
const PROFILE_REQUIREMENTS:=["air","run","hold","eyes","ride","knockdown","weightless","carry","flute","peek","swim","portrait","integration"]

# Only confirmed mismatched native cels. RGB offsets, then ink shoulder
# strength, plus pigment family (1 = blue, 2 = orange). All other cels
# remain byte-for-byte rendered as before. Original drawings are untouched.
const CEL_PALETTE:={
	"miya/run/south-3.webp":[1,Vector4(-.025,-.030,-.022,.12)],
	"miya/hold/south-run-0.webp":[1,Vector4(0.,-.035,-.010,.08)],
	"miya/hold/south-run-3.webp":[1,Vector4(-.050,-.068,-.020,.22)],
	"miya/hold/south_east-run-0.webp":[1,Vector4(-.055,-.075,-.015,.22)],
	"toffi/swim/north-2.webp":[2,Vector4(-.005,-.015,.008,.48)],
	"toffi/swim/north_east-2.webp":[2,Vector4(-.008,-.035,.075,.65)],
	"toffi/hold/north-swim-2.webp":[2,Vector4(0.,-.004,0.,.25)],
	"toffi/hold/north_east-swim-2.webp":[2,Vector4(0.,-.005,0.,.31)],
}
static func palette_for_file(file:String)->Array:
	return CEL_PALETTE.get(file,[0,Vector4.ZERO])


static func _finite(value:Variant)->bool:
	return (value is float or value is int) and is_finite(float(value))

static func read(path:String)->Dictionary:
	# Callers supply only registry-derived hero and fixed directory names.
	if not FileAccess.file_exists(path):return {}
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary and data.get("schema")==1 else {}

static func frame_valid(cel:Variant,base_dir:String,check_bounds:=false)->bool:
	if not cel is Dictionary or not cel.get("file") is String or not cel.file.ends_with(".webp"):return false
	if cel.file.get_base_dir()!=base_dir or cel.file.contains("..") or not ResourceLoader.exists(ROOT+cel.file):return false
	if not cel.get("rect") is Array or cel.rect.size()!=4 or not cel.get("pivot") is Array or cel.pivot.size()!=2:return false
	for q:Variant in cel.rect+cel.pivot:
		if not _finite(q):return false
	if cel.rect[0]<0 or cel.rect[1]<0 or cel.rect[2]<=0 or cel.rect[3]<=0:return false
	if not _finite(cel.get("unit")) or float(cel.unit)<=0.:return false
	if check_bounds:
		var texture:=load(ROOT+cel.file) as Texture2D
		if texture==null:return false
		var r:=Rect2(Vector2(cel.rect[0],cel.rect[1]),Vector2(cel.rect[2],cel.rect[3]))
		if not Rect2(Vector2.ZERO,texture.get_size()).encloses(r):return false
		if not Rect2(Vector2.ZERO,r.size+Vector2.ONE).has_point(Vector2(cel.pivot[0],cel.pivot[1])):return false
	return true

static func motion_group(hero:String,doc:Dictionary,group:String,check_bounds:=false)->Dictionary:
	if not doc.get("frames") is Dictionary or group not in ["air","run","swim"]:return {}
	var phases:=["air","crouch"] if group=="air" else []
	if group!="air":
		for i in RUN_SLOTS:phases.append("%s-%d"%[group,i])
	var directory:="jump" if group=="air" else group
	var result:Dictionary={}
	for face:String in DIRECTIONS:
		for phase:String in phases:
			var key:=face+"/"+phase
			var cel:Variant=doc.frames.get(key)
			if not frame_valid(cel,hero+"/"+directory,check_bounds):return {}
			result[key]=cel
	return result

static func motion_document(hero:String)->Dictionary:
	return read(ROOT+hero+"/motion/manifest.json")

static func positive_setting(doc:Dictionary,key:String,default:float,lo:float,hi:float)->float:
	var value:Variant=doc.get(key,default)
	return float(value) if _finite(value) and float(value)>=lo and float(value)<=hi else default

static func hold_frame(cel:Variant,hero:String,check_bounds:=false)->bool:
	if not frame_valid(cel,hero+"/hold",check_bounds) or not cel.get("grip") is Array or cel.grip.size()!=2:return false
	for q:Variant in cel.grip:
		if not _finite(q):return false
	return Rect2(Vector2.ZERO,Vector2(cel.rect[2],cel.rect[3])).has_point(Vector2(cel.grip[0],cel.grip[1]))

static func special_frames(hero:String,bank:String,check_bounds:=false)->Array:
	if not SPECIAL_COUNTS.has(bank):return []
	var doc:=read(ROOT+hero+"/"+bank+"/manifest.json")
	if not doc.get("frames") is Array or doc.frames.size()!=SPECIAL_COUNTS[bank]:return []
	for cell:Variant in doc.frames:
		if not frame_valid(cell,hero+"/"+bank,check_bounds):return []
		var required_pins:=["head","neck","palm"] if bank=="peek" else (["grip"] if bank=="carry" else [])
		for name:String in required_pins:
			var pin:Variant=cell.get(name)
			if not pin is Array or pin.size()!=2 or not _finite(pin[0]) or not _finite(pin[1]) or not Rect2(Vector2.ZERO,Vector2(cell.rect[2],cell.rect[3])).has_point(Vector2(pin[0],pin[1])):return []
	return doc.frames

# Closed-eye artwork is registered to the exact source rectangle. A
# deliberately rear-facing/no-visible-eye or already closed cel must be
# listed explicitly as eye_free rather than inventing additional eyes.
static func _eye_key(frame:Dictionary)->String:
	return "%s:%d:%d"%[frame.file,roundi(frame.rect[0]),roundi(frame.rect[1])]

static func _rect_value(value:Variant)->Rect2:
	if not value is Array or value.size()!=4:return Rect2()
	for v:Variant in value:
		if not _finite(v):return Rect2()
	return Rect2(Vector2(value[0],value[1]),Vector2(value[2],value[3]))

static func eyes_complete(hero:String,base:Dictionary,doc:Dictionary,hold_rows:Dictionary)->bool:
	var eye_doc:=read(ROOT+hero+"/eyes/manifest.json")
	var atlas_path:=ROOT+hero+"/eyes/closed-lenses.webp"
	if not eye_doc.get("frames") is Dictionary or eye_doc.frames.is_empty() or not ResourceLoader.exists(atlas_path):return false
	var atlas:=load(atlas_path) as Texture2D
	if atlas==null:return false
	var free:Variant=eye_doc.get("eye_free",[])
	if not free is Array:return false
	var required:Dictionary={}
	for direction:String in DIRECTIONS:
		var view:Dictionary=base.get("views",{}).get(direction,{})
		if not frame_valid(view.get("idle"),hero,true) or not view.get("walk") is Array:return false
		for frame:Dictionary in [view.idle]+view.walk:
			if not frame_valid(frame,hero,true):return false
			required[_eye_key(frame)]=frame
	for group:String in ["air","run","swim"]:
		for frame:Dictionary in motion_group(hero,doc,group,true).values():required[_eye_key(frame)]=frame
	for frame:Variant in hold_rows.values():
		if not hold_frame(frame,hero,true):return false
		required[_eye_key(frame)]=frame
	for bank:String in SPECIAL_COUNTS:
		for frame:Dictionary in special_frames(hero,bank,true):required[_eye_key(frame)]=frame
	var used_patches:=0
	for key:String in required:
		if free.has(key):
			if eye_doc.frames.has(key):return false
			continue
		var frame:Dictionary=required[key]
		var patch:Variant=eye_doc.frames.get(key)
		if not patch is Dictionary or patch.get("source_rect")!=frame.rect:return false
		var p:=_rect_value(patch.get("patch_rect"))
		var a:=_rect_value(patch.get("atlas_rect"))
		if p.size.x<=0. or p.size.y<=0. or p.size!=a.size or not Rect2(Vector2.ZERO,Vector2(frame.rect[2],frame.rect[3])).encloses(p) or not Rect2(Vector2.ZERO,atlas.get_size()).encloses(a):return false
		used_patches+=1
	# At minimum the three forward/profile stationary views must really
	# contain a patch. An all-"eye_free" bank cannot pass release readiness.
	for direction:String in ["south","south_east","east"]:
		if not eye_doc.frames.has(_eye_key(base.views[direction].idle)):return false
	return used_patches>0

# Readiness is an engineering release gate, not a player unlock. There is
# deliberately no approved release manifest for incomplete main heroes.
# Chibi is NEVER a main player profile, even if all her NPC art exists.
static func missing_profile_banks(key:String)->Array[String]:
	var missing:Array[String]=[]
	if not PROFILE_HERO.has(key):
		missing.assign(PROFILE_REQUIREMENTS)
		return missing
	var hero:String=PROFILE_HERO[key]
	var doc:=motion_document(hero)
	for group:String in ["air","run","swim"]:
		if motion_group(hero,doc,group,true).is_empty():missing.append(group)
	var locomotion:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	var base:Dictionary=locomotion.get("heroes",{}).get(hero,{}) if locomotion is Dictionary else {}
	var holds:=read(ROOT+hero+"/hold/manifest.json")
	var held_rows:Dictionary=holds.get("frames",{}) if holds.get("frames") is Dictionary else {}
	var hold_ok:=true
	for direction:String in DIRECTIONS:
		var view:Dictionary=base.get("views",{}).get(direction,{})
		if not view.get("walk") is Array or view.walk.is_empty():
			hold_ok=false
			continue
		var phases:=["idle","air","crouch"]
		for i:int in view.walk.size():phases.append("walk-%d"%i)
		for i:int in RUN_SLOTS:
			phases.append("run-%d"%i)
			phases.append("swim-%d"%i)
		for phase:String in phases:
			if not hold_frame(held_rows.get(direction+"/"+phase),hero,true):hold_ok=false
	if not hold_ok:missing.append("hold")
	if not eyes_complete(hero,base,doc,held_rows):missing.append("eyes")
	for bank:String in SPECIAL_COUNTS:
		if special_frames(hero,bank,true).is_empty():missing.append(bank)
	# Explicit integration sign-off is distinct from merely finding files:
	# registered eyes on all visible cels, actual rift contacts and noise,
	# swimming and every profile interaction must be exercised in Godot.
	var release:=read(ROOT+hero+"/profile-release.json")
	if release.get("profile")!=key or release.get("integration_verified")!=true:missing.append("integration")
	var portraits=preload("res://alpha2d/ui/meadows_slice/meadow_dialogue_portraits.gd")
	if portraits.expression(key,"smile")==null:missing.append("portrait")
	return missing

static var _ready_cache:Dictionary={}

static func ready_profile(key:String)->bool:
	# Fast reject while the release gate is absent; the complete asset
	# audit runs only for a deliberately issued release manifest.
	if not PROFILE_HERO.has(key):return false
	var release:=read(ROOT+PROFILE_HERO[key]+"/profile-release.json")
	if release.get("profile")!=key or release.get("integration_verified")!=true:return false
	# Packaged art is immutable for a running scene. Repeated UI hover/commit,
	# portrait refresh and snapshot validation must not reload 169 textures.
	if not _ready_cache.has(key):_ready_cache[key]=missing_profile_banks(key).is_empty()
	return _ready_cache[key]
