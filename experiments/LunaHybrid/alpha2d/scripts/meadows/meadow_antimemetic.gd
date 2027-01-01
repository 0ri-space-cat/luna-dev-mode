extends Node
## Permanent prototype residents, not temporary spawn-on-reveal effects.
const Perception = preload("res://alpha2d/scripts/runtime2d/antimemetic_perception_2d.gd")
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Dinosaur = preload("res://alpha2d/scripts/meadows/meadow_dinosaur_body.gd")
const LampRound=preload("res://alpha2d/scripts/meadows/meadow_lamp_round.gd")
const Runes = preload("res://alpha2d/scripts/runtime2d/latin_runes_2d.gd")
const EMOT := "MEADOWS_AM_EMOT"
const EMOT_SIZE:=1.3
const EMOT_SPEED:=.6
const MONOLITH := "MEADOWS_AM_MONOLITH"
const EMOT_ART = preload("res://alpha2d/assets/meadows_slice/world/antimemetic/emot.webp")
const STONE_ART = preload("res://alpha2d/assets/meadows_slice/world/antimemetic/monolith.webp")
const COMMAND := "SET TIME NIGHT"
const MONOLITH_FORM := "antimemetic_monolith"
const ALPHABET_KEY := "ALPHABET"
const MONOLITH_SIZE := 1.66 # existing 1.65 snapped to the actual .02 physics grid
const ALPHABET_SIZE := 2.0
const MONOLITH_MASS := 1000.0
const MONOLITH_LABEL := "Антимеметический монолит"
const IRIDESCENCE = preload("res://alpha2d/assets/meadows_slice/world/antimemetic/emot_iridescence.gdshader")
var view: Node
var age := 0.0
var sight_awakened := false
signal sight_awakened_by_toffi
signal dinosaur_caught(identity:String, hero_identity:String, outcome:String)

# Canon-approved inscriptions only. This is display data, never a command
# execution path; the existing terminal alone owns command interpretation.
static func valid_inscription(value:Variant)->bool:
	return value is String and value in [COMMAND,ALPHABET_KEY]

static func monolith_size(inscription:String)->float:
	return ALPHABET_SIZE if inscription==ALPHABET_KEY else MONOLITH_SIZE

func is_monolith_id(identity:String)->bool:
	return identity==MONOLITH or view.spatial.population.get(identity,{}).get("form")==MONOLITH_FORM

class Inscription extends Node2D:
	var text := COMMAND
	func _draw() -> void:
		if text==ALPHABET_KEY:
			# One A–Z comparison, laid out on the existing taller stone.
			# The Latin letters are the key, never a list of cheat commands.
			for i in Runes.ALPHABET.length():
				var p:=Vector2(-25+27*(i%2),10.0*floori(i/2.0))
				draw_string(ThemeDB.fallback_font,p+Vector2(0,9),Runes.ALPHABET[i],HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("#4c426d"))
				Runes.glyph(self,i,p+Vector2(12,0),Color("#4c426d"),.62)
			return
		var s := .72
		var words := text.split(" ")
		for i in words.size():
			var line := Runes.encode(words[i])
			Runes.draw_encoded(self,line,Vector2(-Runes.encoded_width(line,s)*.5,23*i),Color("#4c426d"),s)

func setup(owner: Node) -> void:
	view = owner

# The original meadow resident and authored Emots use one real form.
# Restore/copy retain their existing record and never invoke this constructor.
func spawn_emot(identity:String,point:Vector2,height:float)->Body:
	var body:=view.spawn_entity({"id":identity,"category":"emot","label":"Эмот","material":"FABRIC"},point,height) as Body
	if not is_instance_valid(body):return null
	body.reparent(view.layer,true)
	if not body.set_parameter("behavior_mode","WANDER") or not body.set_parameter("speed",EMOT_SPEED) or not body.set_parameter("size",EMOT_SIZE) or body.is_squeezed():
		view.entities.unregister_entity(identity)
		body.free()
		return null
	return body

# Same fixed physical stone for every location; the only distinction is
# the approved inscription and the larger footprint of the alphabet key.
func spawn_monolith(identity:String,point:Vector2,height:float,inscription:String)->Body:
	if not valid_inscription(inscription):return null
	var body:=view.spawn_entity({"id":identity,"category":"prop","label":MONOLITH_LABEL,"material":"STONE"},point,height) as Body
	if not is_instance_valid(body):return null
	body.reparent(view.layer,true)
	if not body.set_parameter("size",monolith_size(inscription)) or body.is_squeezed() or not body.set_parameter("mass",MONOLITH_MASS) or not body.set_parameter("ai_enabled",false):
		view.entities.unregister_entity(identity)
		body.free()
		return null
	return body

func ensure_residents() -> void:
	for spec: Dictionary in [
		{"id":EMOT,"category":"emot","label":"Эмот","material":"FABRIC","point":Vector2(973,350)},
		{"id":MONOLITH,"category":"prop","label":"Антимеметический монолит","material":"STONE","point":Vector2(1088,303)},
	]:
		var body := view.entities.get_entity(spec.id) as Body
		if body == null:
			for offset: Vector2 in [Vector2.ZERO,Vector2(0,40),Vector2(-40,0),Vector2(0,-40)]:
				body = spawn_emot(spec.id,spec.point+offset,0.0) if spec.id==EMOT else spawn_monolith(spec.id,spec.point+offset,0.0,COMMAND)
				if body != null: break
			if body == null: continue # Older crowded saves stay loadable; no eviction.
			if spec.id != EMOT:
				body.reparent(view.layer,true)
				body.set_parameter("size",MONOLITH_SIZE)
				body.set_parameter("mass",MONOLITH_MASS)
				body.set_parameter("ai_enabled",false)
		mount(body)
	# Explicit authored positions only. Old saves migrate the same stable IDs;
	# a crowded/invalid support never evicts another entity.
	for spec:Dictionary in view.authored_dinosaurs:
		var id:Variant=spec.get("id")
		var point:Variant=spec.get("point")
		var location:Variant=spec.get("location")
		if not id is String or not id.is_valid_identifier() or not point is Vector2 or not point.is_finite() or not location is String or view._entity_location(point)!=location:continue
		var body:=view.entities.get_entity(id) as Dinosaur
		if body==null:
			body=view.spawn_entity({"id":id,"category":"emot_giant","label":"Межпространственный динозавр","material":"FABRIC"},point,0.0) as Dinosaur
			if body==null:continue
			body.reparent(view.layer,true)
			body.set_parameter("size",2.0)
			body.set_parameter("mass",20.0)
			body.set_parameter("speed",1.25)
			body.set_parameter("behavior_mode","WANDER")
		mount(body)

func mount(body: Body) -> void:
	if not is_instance_valid(body) or body.has_meta(&"antimemetic_art"): return
	if body is Dinosaur:
		body.set_meta(&"antimemetic_physical",true)
		body.hide()
		return
	var is_emot:=body.record.category=="emot"
	if not is_emot and not is_monolith_id(body.entity_id):return
	# Authored routes reuse the existing common scheduler. A migrated,
	# captured or released resident keeps its own ID and never gets a
	# second route or a new spawn merely because Luna can perceive it.
	var authored:Dictionary=view.spatial.population.get(body.entity_id,{})
	if is_emot and authored.get("form")=="emot" and (not authored.get("walk_route",[]).is_empty() or not authored.get("daily_schedule",[]).is_empty() or not authored.get("tidy_targets",[]).is_empty()):
		view._ambient_patrols[body.entity_id]={"body":body,"kind":"emot","path":authored.path,"leg":1,"rest":.8,"rest_between_legs":1.3}

	body.set_meta(&"antimemetic_physical",true)
	body._marker.hide()
	body.self_modulate.a = 0.0
	var inscription:String=authored.get("inscription",COMMAND)
	var factor:=monolith_size(inscription)/MONOLITH_SIZE
	var shadow: Sprite2D = view._soft_contact(body,Vector2(43,11) if is_emot else Vector2(63,17)*factor)
	body.set_meta(&"meadow_ground_contact",shadow)
	shadow.position.y = -1.0
	shadow.modulate.a = .45 if is_emot else .88
	var art := Sprite2D.new()
	art.texture = EMOT_ART if is_emot else STONE_ART
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.scale = Vector2.ONE * ((66.0 if is_emot else 150.0*factor)/art.texture.get_height())
	body.add_child(art)
	body.set_meta(&"antimemetic_art",art)
	var material := ShaderMaterial.new()
	material.shader = IRIDESCENCE if is_emot else preload("res://alpha2d/assets/meadows_slice/fx/native_world_sampling.gdshader")
	art.material = material
	if not is_emot:
		body.set_meta(&"antimemetic_fixed",true)
		body.set_physics_process(false)
		var writing := Inscription.new()
		writing.text=inscription
		writing.position = Vector2(0,-148.0-body.motion.elevation) if inscription==ALPHABET_KEY else Vector2(-4,-105.0-body.motion.elevation)
		body.add_child(writing)
		body.set_meta(&"antimemetic_inscription",writing)
	body.hide()

func art_for(body: Body) -> Sprite2D:
	return body.get_meta(&"antimemetic_art",null) as Sprite2D if is_instance_valid(body) and body.has_meta(&"antimemetic_art") else null

# Narrative event; Toffi’s scene can call this once, independently of any tool.
func awaken_sight_from_toffi() -> bool:
	if sight_awakened or not is_instance_valid(view.actor): return false
	if not view.actor.set_parameter("see_invisible",true): return false
	sight_awakened = true
	present(0.0)
	sight_awakened_by_toffi.emit()
	return true

func can_perceive(body: Body) -> bool:
	if not is_instance_valid(body) or body.stowed:return false
	return can_perceive_point(body.get_world_location_id(),body.position,body.motion.elevation+18.0)

# The sensor is identical for a free physical Emot and an explicitly
# authored supporter of a real moving platform.
func can_perceive_point(location:String,point:Vector2,elevation:float)->bool:
	if not is_instance_valid(view.actor) or not point.is_finite() or not is_finite(elevation):return false
	var actor:Body=view.actor
	# Test the cheap common predicate first; only candidates in the
	# actual perceptual channel need a line-of-sight query.
	if not Perception.perceived(view.observer.luna_eyes_open,actor.get_parameter("see_invisible")==true,
		actor.get_world_location_id()==location,actor.position.distance_to(point),true,not actor.stowed and not view._underside_figure_active):return false
	var source:=Vector3(actor.position.x,actor.position.y,actor.motion.elevation+30.0)
	var target:=Vector3(point.x,point.y,elevation)
	return Body.segment_clears_walls(source,target,view._walls)

func present(dt: float, view_enabled := true) -> void:
	age += maxf(dt,0.0)
	view.observation_surfaces.present_carriers(self,view_enabled,age)
	for identity:String in view.ambient_carrier_views:
		for assembly:Node2D in view.ambient_carrier_views[identity]:
			assembly.present(self,view.world_clock.precise_minute_of_day(),view_enabled)
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if body is Dinosaur and body.has_meta(&"antimemetic_physical"):
			body.visible=view_enabled and can_perceive(body)
			continue
		var art := art_for(body)
		if art == null: continue
		var seen := view_enabled and can_perceive(body)
		body.visible = seen
		if body.record.category=="emot":
			var size := body.body_size/EMOT_SIZE
			var phase := sin(age*2.7)
			art.position = Vector2(0,-(39.0+phase*4.5)*size-body.motion.elevation)
			var art_scale := 66.0*size/art.texture.get_height()
			art.scale = Vector2(1.0+.025*phase,1.0-.025*phase)*art_scale
			var temporal_facing:Vector2=body.get_meta(&"temporal_facing",Vector2.ZERO)
			art.flip_h = temporal_facing.x<0.0 if not temporal_facing.is_zero_approx() else body.velocity.x < -2.0
			var authored:Dictionary=view.spatial.population.get(body.entity_id,{})
			if authored.has("lamp_ids"):
				var target:=LampRound.brightness(view,authored)
				var brightness:=lerpf(art.modulate.r,target,1.-exp(-dt*7.)) if dt>0. else target
				art.modulate=Color(brightness,brightness,brightness,.92)
			else:art.modulate.a=.92
			if art.material is ShaderMaterial and art.material.shader == IRIDESCENCE:
				art.material.set_shader_parameter(&"phase",age*.7)
		else:
			art.position = Vector2(0,-art.texture.get_height()*art.scale.y*.5-body.motion.elevation)

# Physics, not the presentation tick, supplies attention and contact. The
# enemy stays registered, solid and alive even with the channel disabled.
func tick_dinosaurs(dt:float)->void:
	if dt<=0.0:return
	var hero:=view.actor as Body
	for candidate:Node in view.entities.live_entities_in_order():
		var dinosaur:=candidate as Dinosaur
		if not is_instance_valid(dinosaur) or not dinosaur.has_meta(&"antimemetic_physical"):continue
		var id:String=dinosaur.entity_id
		var seen:bool=is_instance_valid(hero) and hero.record.category=="player" and hero.get_parameter("alive") and not hero.ghost_phased and can_perceive(dinosaur)
		var point:=hero.position if seen else Vector2.INF
		var gap:=dinosaur.foot_radius()+hero.foot_radius() if is_instance_valid(hero) else 0.0
		dinosaur.sample_attention(seen,point,maxf(0.,gap-1.),dt)
		if not dinosaur.attention.pursuing or dinosaur.catch_cooldown>0.0:continue
		if not hero.motion.grounded or not dinosaur.motion.grounded or hero.is_attached() or hero.has_passenger() or hero.vortex_captured:continue
		if absf(hero.motion.elevation-dinosaur.motion.elevation)>4.0 or hero.position.distance_to(dinosaur.position)>gap+2.0:continue
		var from:=Vector3(dinosaur.position.x,dinosaur.position.y,dinosaur.motion.elevation+4.)
		var to:=Vector3(hero.position.x,hero.position.y,hero.motion.elevation+4.)
		if not Body.segment_clears_walls(from,to,view._walls):continue
		# A busy tool cannot grant immunity. The physical contact resolves now;
		# safe recovery, if allowed by mode, belongs to the common lifecycle.
		var outcome:String=view.player_life.fatal_contact(hero)
		if outcome=="IGNORED":continue
		dinosaur.catch_cooldown=Dinosaur.CONTACT_RECOVERY
		dinosaur.lose_attention()
		dinosaur_caught.emit(id,hero.entity_id,outcome)

# Reused by the common recovery policy, even when another hazard was fatal.
func safe_recovery_point(point:Vector2,location:String)->bool:
	for id:String in view.entities.list_ids():
		var d:=view.entities.get_entity(id) as Dinosaur
		if is_instance_valid(d) and not d.stowed and d.get_parameter("alive") and d.get_world_location_id()==location and point.distance_to(d.position)<=Perception.REVEAL_RANGE+12.0:
			return false
	return true

func snapshot_cooldowns()->Dictionary:
	var result:Dictionary={}
	for id in view.entities.list_ids():
		var d:=view.entities.get_entity(id) as Dinosaur
		if is_instance_valid(d) and d.catch_cooldown>0.0:result[id]=d.catch_cooldown
	return result

func restore_cooldowns(raw:Variant)->bool:
	if not raw is Dictionary or raw.size()>view._entity_limit():return false
	for id in raw:
		var seconds:Variant=raw[id]
		if not id is String or not (seconds is int or seconds is float) or not is_finite(float(seconds)) or float(seconds)<=0.0 or float(seconds)>Dinosaur.CONTACT_RECOVERY:return false
		if not view.entities.get_entity(id) is Dinosaur:return false
	for id in view.entities.list_ids():
		var d:=view.entities.get_entity(id) as Dinosaur
		if is_instance_valid(d):
			d.lose_attention()
			d.catch_cooldown=float(raw.get(id,0.0))
	return true
