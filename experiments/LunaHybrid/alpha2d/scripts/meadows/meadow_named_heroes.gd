extends RefCounted
## Named identities are not fox skins. This registry is also the boundary
## between their physical wand fields and personality / story state.
const PREFIX:="MEADOWS_NAMED_"
const CATEGORY_PREFIX:="hero_"
const NAMES:={"ori":"Ори","leya":"Лея","miya":"Мия","yuki":"Юки","oni":"Они","toffi":"Тоффи","chibi":"Чиби-Луна"}
const FIELDS:=["size","speed","mass","bounciness","gravity_scale"]
const MAX_COPIES:=12
const SHADOW_WIDTH:={"ori":51.,"leya":53.,"miya":53.,"yuki":44.,"oni":45.,"toffi":63.,"chibi":35.}
const DELETE_LINES:={"ori":"Эй, полегче! Это уже лишнее.","leya":"Эй! Я ещё здесь!","miya":"Даже не думай туда лезть!","yuki":"Только попробуй это тронь!","oni":"Только попробуй это тронь!","toffi":"Погоди, а зачем меня удалять?","chibi":"Не-а!"}

static func key_for(category:String)->String:
	var key:=category.trim_prefix(CATEGORY_PREFIX)
	return key if category.begins_with(CATEGORY_PREFIX) and NAMES.has(key) else ""

static func is_named(category:String)->bool:
	return not key_for(category).is_empty()

static func base_id(key:String)->String:
	return PREFIX+key.to_upper()

static func copy_id(key:String,n:int)->String:
	return base_id(key)+"_COPY_%03d"%n

static func valid_identity(row:Dictionary)->bool:
	var key:=key_for(str(row.get("category","")))
	var identity:=str(row.get("id",""))
	if key.is_empty():
		return not identity.begins_with(PREFIX) and not str(row.get("category","")).begins_with(CATEGORY_PREFIX)
	if row.get("label")!=NAMES[key] or row.get("material")!="FABRIC":
		return false
	if identity==base_id(key):return true
	for n in range(1,MAX_COPIES+1):
		if identity==copy_id(key,n):return true
	return false

static func definition(key:String,identity:String)->Dictionary:
	return {"id":identity,"category":CATEGORY_PREFIX+key,"label":NAMES.get(key,""),"material":"FABRIC"}

static func portrait(key:String)->Texture2D:
	var file:="luna-chibi" if key=="chibi" else key
	return load("res://alpha2d/assets/dialogue/stickers-large/"+file+".png") as Texture2D if NAMES.has(key) else null
