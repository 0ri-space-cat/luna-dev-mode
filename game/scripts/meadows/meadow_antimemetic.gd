extends Node
## Permanent prototype residents, not temporary spawn-on-reveal effects.
const Perception = preload("res://scripts/runtime2d/antimemetic_perception_2d.gd")
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Dinosaur = preload("res://scripts/meadows/meadow_dinosaur_body.gd")
const Travel = preload("res://scripts/meadows/meadow_travel.gd")
const Runes = preload("res://scripts/runtime2d/latin_runes_2d.gd")
const EMOT := "MEADOWS_AM_EMOT"
const MONOLITH := "MEADOWS_AM_MONOLITH"
const EMOT_ART = preload("res://assets/meadows_slice/world/antimemetic/emot.webp")
const STONE_ART = preload("res://assets/meadows_slice/world/antimemetic/monolith.webp")
const COMMAND := "SET TIME NIGHT"
const IRIDESCENCE = preload("res://assets/meadows_slice/world/antimemetic/emot_iridescence.gdshader")
var view: Node
var age := 0.0
var sight_awakened := false
signal sight_awakened_by_toffi
signal dinosaur_caught(identity:String, hero_identity:String, returned:bool)

class Inscription extends Node2D:
	func _draw() -> void:
		var s := .72
		var words := COMMAND.split(" ")
		for i in words.size():
			var line := Runes.encode(words[i])
			Runes.draw_encoded(self,line,Vector2(-Runes.encoded_width(line,s)*.5,23*i),Color("#4c426d"),s)

func setup(owner: Node) -> void:
	view = owner

func ensure_residents() -> void:
	for spec: Dictionary in [
		{"id":EMOT,"category":"emot","label":"Эмот","material":"FABRIC","point":Vector2(973,350)},
		{"id":MONOLITH,"category":"prop","label":"Антимеметический монолит","material":"STONE","point":Vector2(1088,303)},
	]:
		var body := view.entities.get_entity(spec.id) as Body
		if body == null:
			for offset: Vector2 in [Vector2.ZERO,Vector2(0,40),Vector2(-40,0),Vector2(0,-40)]:
				body = view.spawn_entity(spec,spec.point+offset,0.0)
				if body != null: break
			if body == null: continue # Older crowded saves stay loadable; no eviction.
			body.reparent(view.layer,true)
			if spec.id == EMOT:
				body.set_parameter("behavior_mode","WANDER")
				body.set_parameter("speed",.6)
				body.set_parameter("size",1.3)
			else:
				body.set_parameter("size",1.65)
				body.set_parameter("mass",1000.0)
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
	if not is_emot and body.entity_id!=MONOLITH:return
	body.set_meta(&"antimemetic_physical",true)
	body._marker.hide()
	body.self_modulate.a = 0.0
	var shadow: Sprite2D = view._soft_contact(body,Vector2(43,11) if is_emot else Vector2(63,17))
	body.set_meta(&"meadow_ground_contact",shadow)
	shadow.position.y = -1.0
	shadow.modulate.a = .45 if is_emot else .88
	var art := Sprite2D.new()
	art.texture = EMOT_ART if is_emot else STONE_ART
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.scale = Vector2.ONE * ((66.0 if is_emot else 150.0)/art.texture.get_height())
	body.add_child(art)
	body.set_meta(&"antimemetic_art",art)
	var material := ShaderMaterial.new()
	material.shader = IRIDESCENCE if is_emot else preload("res://assets/meadows_slice/fx/native_world_sampling.gdshader")
	art.material = material
	if body.entity_id == MONOLITH:
		body.set_meta(&"antimemetic_fixed",true)
		body.set_physics_process(false)
		var writing := Inscription.new()
		writing.position = Vector2(-4,-105)
		body.add_child(writing)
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
	if not is_instance_valid(body) or body.stowed or not is_instance_valid(view.actor): return false
	var actor: Body = view.actor
	var source := Vector3(actor.position.x,actor.position.y,actor.motion.elevation+30.0)
	var target := Vector3(body.position.x,body.position.y,body.motion.elevation+18.0)
	return Perception.perceived(view.observer.luna_eyes_open,actor.get_parameter("see_invisible")==true,
		actor.get_world_location_id()==body.get_world_location_id(), actor.position.distance_to(body.position),
		Body.segment_clears_walls(source,target,view._walls),not actor.stowed and not view._underside_figure_active)

func present(dt: float, view_enabled := true) -> void:
	age += maxf(dt,0.0)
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
			var size := body.body_size/1.3
			var phase := sin(age*2.7)
			art.position = Vector2(0,-(39.0+phase*4.5)*size-body.motion.elevation)
			var art_scale := 66.0*size/art.texture.get_height()
			art.scale = Vector2(1.0+.025*phase,1.0-.025*phase)*art_scale
			var temporal_facing:Vector2=body.get_meta(&"temporal_facing",Vector2.ZERO)
			art.flip_h = temporal_facing.x<0.0 if not temporal_facing.is_zero_approx() else body.velocity.x < -2.0
			art.modulate.a = .92
			if art.material is ShaderMaterial and art.material.shader == IRIDESCENCE:
				art.material.set_shader_parameter(&"phase",age*.7)
		else:
			art.position = Vector2(0,-75.0-body.motion.elevation)

# Physics, not the presentation tick, supplies attention and contact. The
# enemy stays registered, solid and alive even with the channel disabled.
func tick_dinosaurs(dt:float)->void:
	if dt<=0.0:return
	var hero:=view.actor as Body
	for id:String in view.entities.list_ids():
		var dinosaur:=view.entities.get_entity(id) as Dinosaur
		if not is_instance_valid(dinosaur) or not dinosaur.has_meta(&"antimemetic_physical"):continue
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
		# A busy tool cannot grant immunity. Only the relocation itself
		# waits for a safe transaction; a contact still knocks Luna down.
		dinosaur.catch_cooldown=2.0
		var returned:bool=view._profile_quiet() and _return_after_catch(hero)
		if not returned:
			view.knock_body_down(hero,signf(hero.position.x-dinosaur.position.x))
		dinosaur.lose_attention()
		dinosaur_caught.emit(id,hero.entity_id,returned)

# Use the same actual support/occupancy check as every ordinary address.
# Until player death is defined this is a caught-and-returned encounter,
# not a death, reset, immortality or inventory rewrite.
func _return_after_catch(hero:Body)->bool:
	var location:=hero.get_world_location_id()
	var entry:Dictionary=view.route.resolve_address(location)
	if not entry.get("ok",false):return false
	var start:Vector2=entry.position
	for radius:float in [0.,36.,72.,120.,180.]:
		for index in (1 if radius==0. else 12):
			var point:=start+Vector2.from_angle(TAU*index/12.)*radius
			if not _safe_from_dinosaurs(point,location):continue
			if not view.utility_artifacts.portals._arrival_safe(hero,point,0.,1.,8.,location):continue
			view.fire.cancel_windup()
			view.click_walk.cancel()
			if Travel._place(view,hero,point,0.,location):
				return true
	return false

func _safe_from_dinosaurs(point:Vector2,location:String)->bool:
	for id:String in view.entities.list_ids():
		var d:=view.entities.get_entity(id) as Dinosaur
		if is_instance_valid(d) and not d.stowed and d.get_parameter("alive") and d.get_world_location_id()==location and point.distance_to(d.position)<=Perception.REVEAL_RANGE+12.0:
			return false
	return true
