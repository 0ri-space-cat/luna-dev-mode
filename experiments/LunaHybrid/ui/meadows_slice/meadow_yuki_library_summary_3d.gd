extends RefCounted
## F6 library presentation only. The original notebook summary describes the
## first bound rule; remaining rules are shown as +N. Runtime stays untouched.
const Language=preload("res://mechanics/notebook_language_3d.gd")
const SmallArt=preload("res://scripts/meadows/meadow_small_art.gd")
const SHEET=preload("res://assets/meadows_slice/ui/notebook/glyphs.svg")
const FOX=preload("res://assets/meadows_slice/ui/minimap/stickers_02/fox.svg")
const TURTLE=preload("res://assets/meadows_slice/ui/minimap/stickers_02/turtle-gold.png")
const CAT=preload("res://assets/meadows_slice/ui/minimap/clean/cat.svg")
const CREATURES=preload("res://assets/meadows_slice/ui/notebook/approved/icons/creatures.png")
const KEYS=["asleep","size","color","gravity_scale","alive","health","mass","bounciness","speed","jump","time","cats","ai_enabled","control_source","sense_range","behavior_mode","target_group","follow_distance","run_up_distance","pounce_power","luna_relation","rideable","pickable","edible","portions","mana","stamina","zoom","slot_capacity","collision"]
const NAMES={"FOX":["Лисичка","Все лисички в Этернии","Все лисички на экране"],"TURTLE":["Черепашка","Все черепашки в Этернии","Все черепашки на экране"],"AXOLOTL":["Аксолотль","Все аксолотли в Этернии","Все аксолотли на экране"],"CAT":["Кошка","Все кошки в Этернии","Все кошки на экране"]}
const EVENTS={"JUMP":"Прыжок","LAND":"Приземление","HURT":"Потеря здоровья","HEAL":"Восстановление здоровья","SLEEP":"Засыпание","WAKE":"Пробуждение","DROP":"После броска","PICKUP":"Подбор предмета","THROW":"Начало броска"}
const TITLE={"size":"Размер","speed":"Скорость","gravity_scale":"Гравитация","mass":"Вес","asleep":"Сон","ai_enabled":"Своя воля","pickable":"Можно поднять","rideable":"Верхом","alive":"Жизнь","health":"Здоровье"}
static func event_text(p:Dictionary,r:Dictionary)->String:
	if r.event=="TIMER":
		if r.unit=="SECONDS":return "Интервал: %d сек"%int(r.period)
		return "Каждую минуту" if int(r.period)==1 else "Интервал: %d мин"%int(r.period)
	if r.event=="LAND" and p.get("carrier","NOTEBOOK")==r.source:return "Касание земли предметом"
	return EVENTS.get(r.event,r.event)
static func _number(v:Variant)->String:return String.num(float(v),4).replace(".",",")
static func describe(a:Dictionary)->String:
	if a.op=="WAIT":return "Подождать %d с"%int(a.value)
	if a.op=="HEAL":return "Лечится на %d"%int(a.value)
	if a.field=="asleep":return "Засыпает" if a.value else "Просыпается"
	var title:String=TITLE.get(a.field,a.field)
	if a.value is bool:return title+(" · Да" if a.value else " · Нет")
	if a.op!="=":return title+" "+str({"+":"+","-":"−","*":"×","/":"÷"}.get(a.op,a.op))+" "+_number(a.value)
	return title+(" = " if a.field=="size" else "  ")+_number(a.value)
static func _thumbnail(species:String,field:String)->Texture2D:
	match species:
		"FOX":return FOX
		"TURTLE":return TURTLE
		"CAT":return CAT
		"AXOLOTL":return CREATURES
	var key:="time" if field=="wait" else field
	var i:=KEYS.find(key)
	if i<0:i=KEYS.find("alive")
	var art:=AtlasTexture.new();art.atlas=SHEET;art.region=Rect2((i%6)*192,floori(i/6.)*192,192,192);art.filter_clip=true
	return SmallArt.sampling_texture(art)
static func row(p:Dictionary,runtime:Node)->Dictionary:
	var r:Dictionary=p.rules[0]
	var selected:Dictionary=Language.selector(r.target,p.bindings)
	var names:PackedStringArray=[];var first_species:=""
	for alias in selected.get("aliases",[]):
		var ref:Dictionary=p.subjects.get(alias,{})
		var body:Node=runtime.game.foxes.get(ref.get("id",""))
		if not is_instance_valid(body) or body.is_queued_for_deletion() or body.get_instance_id()!=ref.get("uid",0):continue
		var species:=str(body.species).to_upper()
		if first_species.is_empty():first_species=species
		names.append(NAMES[species][0] if NAMES.has(species) else str(body.species_label))
	for scope in selected.get("scopes",[]):
		var species:=str(scope).get_slice("(",1).trim_suffix(")")
		names.append(NAMES[species][1 if str(scope).begins_with("WORLD") else 2])
	var text:=event_text(p,r)+" · "+(", ".join(names)+" · " if not names.is_empty() else "")+", ".join(r.actions.map(describe))
	if int(r.get("repeat",1))>1:text+=" ×%d"%int(r.repeat)
	var otherwise:Array=r.get("otherwise",[])
	if not otherwise.is_empty():
		text+=" · Иначе: "+", ".join(otherwise.map(describe))
		if int(r.get("otherwise_repeat",1))>1:text+=" ×%d"%int(r.otherwise_repeat)
	if p.rules.size()>1:text+=" · +%d"%(p.rules.size()-1)
	var candy:=Color("#c1ead6") if r.event=="TIMER" else (Color("#bdeffc") if r.event=="JUMP" else Color("#ffe0ae"))
	return {"detail":text,"thumbnail":_thumbnail(first_species,str(r.actions[0].field)),"candy":candy}
