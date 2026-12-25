extends Node
## Permanent prototype residents, not temporary spawn-on-reveal effects.
const Perception = preload("res://scripts/runtime2d/antimemetic_perception_2d.gd")
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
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

func mount(body: Body) -> void:
	if not is_instance_valid(body) or body.has_meta(&"antimemetic_art"): return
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
