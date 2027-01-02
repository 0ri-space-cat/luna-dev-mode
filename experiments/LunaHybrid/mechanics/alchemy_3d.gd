extends Node3D
## Original F6 Quiet Shelf, finite actual backpack portions, world-bound
## dose flight and effects. The catalogue is author data, not a promise that
## all 64 effects are present. Only effects with real 3D laws are enabled.
const Recipe=preload("res://mechanics/alchemy_recipes_3d.gd")
const Profile=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const LabPanel=preload("res://ui/meadows_slice/meadow_mia_lab_panel.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const FX=preload("res://mechanics/spatial_fx.gd")
const VIAL=preload("res://assets/meadows_slice/ui/inventory/items/potion.webp")
const LIVE_EFFECTS:=["SINK","GHOST","MAGMA","TREE_SUPPORT","GARDEN","PHASE_SHIFT","DORMANT","MAGNET","ANGEL_AURA","MIST","JET","GLIDE","TITAN","STONE","MORI","ELECTRO","ICE","CHILL","HYDRO","ROOTS","GLOW","HEAL","REGEN","CLEAR","WIND","COSMO","SHRINK","GROW","PYRO","TEMPO","WORLD_HASTE","NIGHT","SLEEP","CHARM","RAGE","ENERGY","SHIFT"]
const LOCAL_SLOW:=.55
const LOCAL_FAST:=1.7
const WORLD_HASTE_FACTOR:=2.0
const NIGHT_MINUTE:=22.*60. # exact F6 world_clock_2d.NIGHT_MINUTE
const MAX_FLIGHTS:=12
const SHIFT_MIN:=26.*Stage.UNIT
const SHIFT_ATTEMPTS:=56
const SHIFT_FLASH:=.36
const ShiftArt=preload("res://mechanics/hidden_signal_art_3d.gd")
const FLIGHT_LIFETIME:=3.0
const FLIGHT_SPEED:=310.*Stage.UNIT
const FLIGHT_RISE:=105.*Stage.UNIT
const FLIGHT_GRAVITY:=9.8
const FLIGHT_RADIUS:=.055
const WIND_REACH:=150.*Stage.UNIT
const WIND_HEIGHT:=44.*Stage.UNIT
var gameplay:Node
var roots:Node3D
var item_glow:Node
var cold_surfaces:Node3D
var electro:Node3D
var mist:Node3D
var magnet:Node3D
var garden:Node3D
var puddles:Node3D
var supports:Node3D
var ghost:Node
var sink:Node
var world:Node3D
var panel:Control
var layer:CanvasLayer
var mix:Tween
var learned:Dictionary={}
var serial:=0
var initial_bound:=false
var world_haste_remaining:=0.
var luna_burn_visual:Node3D
var luna_ice_visual:Node3D
var state:Dictionary={}
var flights:Array[Dictionary]=[]
var last_contacts:Array[String]=[]
var last_launch_hit:Dictionary={}
var last_shift:Dictionary={}
var shift_visuals:Array[Node3D]=[]
var rng:=RandomNumberGenerator.new()
var previous_hud_visible:=true
func setup(g:Node):
	gameplay=g;world=g.world;name="Laboratory3D"
	process_mode=Node.PROCESS_MODE_ALWAYS
	layer=CanvasLayer.new();layer.layer=64;add_child(layer);panel=LabPanel.new();layer.add_child(panel)
	panel.recipe_changed.connect(_refresh);panel.brew_requested.connect(_request);panel.dismissed.connect(dismiss)
	roots=preload("res://mechanics/alchemy_roots_3d.gd").new();add_child(roots);roots.setup(g)
	item_glow=preload("res://mechanics/alchemy_item_glow_3d.gd").new();add_child(item_glow);item_glow.setup(g)
	cold_surfaces=preload("res://mechanics/alchemy_cold_surface_3d.gd").new();add_child(cold_surfaces);cold_surfaces.setup(g)
	electro=preload("res://mechanics/alchemy_electric_3d.gd").new();add_child(electro);electro.setup(g,self)
	mist=preload("res://mechanics/alchemy_mist_3d.gd").new();add_child(mist);mist.setup(world)
	magnet=preload("res://mechanics/alchemy_magnet_3d.gd").new();add_child(magnet);magnet.setup(g)
	garden=preload("res://mechanics/alchemy_garden_3d.gd").new();add_child(garden);garden.setup(g)
	supports=preload("res://mechanics/alchemy_supports_3d.gd").new();add_child(supports);supports.setup(g)
	puddles=preload("res://mechanics/alchemy_puddles_3d.gd").new();add_child(puddles);puddles.setup(g,self)
	ghost=preload("res://mechanics/alchemy_ghost_3d.gd").new();add_child(ghost);ghost.setup(g)
	sink=preload("res://mechanics/alchemy_sink_3d.gd").new();add_child(sink);sink.setup(g)
	rng.seed=18021
	luna_burn_visual=burn_visual_for(world.canonical_luna)
	call_deferred("bind_pockets")
func pockets()->Node:return gameplay.get("pockets") if "pockets" in gameplay else null
func bind_pockets():
	var p:=pockets()
	if not is_instance_valid(p) or initial_bound:return
	initial_bound=true
	# The original physical starting potion, not a HUD placeholder. If the
	# slot is occupied do not conjure another item or overwrite it.
	p.create_consumable("HEALTH_POTION","drink",Recipe.effects("ALC-R12"),0)
func active()->bool:return is_instance_valid(panel) and panel.visible
func held()->bool:return gameplay.active_tool=="mia-lab" and gameplay.tool_is_carried("mia-lab")
func available()->bool:
	return held() and (not is_instance_valid(pockets()) or not pockets().busy()) and not gameplay.modal() and not get_tree().paused and gameplay.eyes_open() and not gameplay.portals.player_transit.active() and not gameplay.door_runtime.busy() and not gameplay.phantom_wand.active() and not gameplay.camera_runtime.released_luna and not gameplay.script_recovery.busy()
func open()->bool:
	if not available():return false
	gameplay.cancel_pointer();gameplay.click_goal=Vector3.INF;gameplay.click_run=false
	gameplay.inventory.cancel_drag();gameplay.magic_held=false;world.window_slide.clear(world.player,true);world.player.velocity=Vector3.ZERO
	previous_hud_visible=gameplay.hud.hud.visible;gameplay.hud.hud.hide()
	var entries:Array[Dictionary]=[]
	# The development sandbox exposes the original fifteen rune stones;
	# production rune discovery will supply this list from actual studies.
	for id in Recipe.ELEMENTS:entries.append({"id":id,"label":id})
	panel.present(entries);get_tree().paused=true
	return true
func dismiss():
	if not active():return
	if mix!=null:mix.kill();mix=null
	panel.set_mixing(false);panel.hide();gameplay.hud.hud.visible=previous_hud_visible;get_tree().paused=false
func _input(e:InputEvent):
	if not active():return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_ESCAPE:
		dismiss();get_viewport().set_input_as_handled()
func _refresh(elements:Array[String]):
	var id:=Recipe.resolve(elements);var effects:=Recipe.effects(id);var enabled:=supports_dose(effects) and is_instance_valid(pockets())
	panel.set_result(Recipe.NAMES[id] if enabled else "",VIAL if enabled else null,enabled)
	if enabled:panel._chamber.set_fill(elements.size(),dose_color(effects))
	if not elements.is_empty() and id.is_empty():panel.set_note("Не сочетаются")
func _request(elements:Array[String]):
	var p:=pockets();var id:=Recipe.resolve(elements);var effects:=Recipe.effects(id)
	if not active() or not held() or mix!=null or elements!=panel._picks or not supports_dose(effects) or not is_instance_valid(p):return
	if p.first_free_slot()<0:panel.set_note("Рюкзак полон");return
	panel.set_mixing(true);mix=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	mix.tween_method(panel.set_brew_progress,0.,1.,.62);mix.tween_callback(_finish_brew.bind(id,effects))
func _finish_brew(recipe:String,effects:Array):
	mix=null;panel.set_mixing(false)
	var p:=pockets()
	if not active() or not held() or not is_instance_valid(p):return
	var slot:int=p.first_free_slot()
	if slot<0:panel.set_note("Рюкзак полон");return
	var id:="BREWED_VIAL_%d"%(serial+1)
	if not p.create_consumable(id,"drink",effects,slot):panel.set_note("Не получилось");return
	p.records[id]["brew_recipe"]=recipe
	serial+=1;learned[recipe]=true;dismiss()
	gameplay.hud.hud.bag_open=true
	if p.has_method("select_slot"):p.select_slot(slot)
	else:gameplay.hud.hud.slot_selected=slot
	gameplay.hud.hud.queue_redraw()
func recipe_brewed(id:String)->bool:return learned.has(id)
func dose_color(effects:Array)->Color:
	if effects.any(func(e):return e.id=="MAGNET"):return Color("#c2aaf0")
	if effects.any(func(e):return e.id=="ANGEL_AURA"):return Color("#fff0ac")
	if effects.any(func(e):return e.id=="GHOST"):return Color("#b9d1ef")
	if effects.any(func(e):return e.id=="MAGMA"):return Color("#efaa75")
	if effects.any(func(e):return e.id=="TREE_SUPPORT"):return Color("#8eb65b")
	if effects.any(func(e):return e.id=="GARDEN"):return Color("#c1dd8e")
	if effects.any(func(e):return e.id=="MIST"):return Color("#bda6fa")
	if effects.any(func(e):return e.id=="JET"):return Color("#ffc2a3")
	if effects.any(func(e):return e.id=="GLIDE"):return Color("#bde4f5")
	if effects.any(func(e):return e.id=="TITAN"):return Color("#f9b9a2")
	if effects.any(func(e):return e.id=="STONE"):return Color("#e8cdb5")
	if effects.any(func(e):return e.id in ["MORI","DORMANT"]):return Color("#a49ab8")
	if effects.any(func(e):return e.id=="ELECTRO"):return Color("#ffe783")
	if effects.any(func(e):return e.id=="ICE"):return Color("#83c8f3")
	if effects.any(func(e):return e.id=="CHILL"):return Color("#c1e9ff")
	if effects.any(func(e):return e.id=="HYDRO"):return Color("#94d8ff")
	if effects.any(func(e):return e.id=="ROOTS"):return Color("#b4df80")
	if effects.any(func(e):return e.id=="GLOW"):return Color("#fff0ac")
	if effects.any(func(e):return e.id=="HEAL" or e.id=="REGEN"):return Color("#e9add1")
	if effects.any(func(e):return e.id=="PYRO"):return Color("#e69483")
	if effects.any(func(e):return e.id=="NIGHT"):return Color("#7778b7")
	if effects.any(func(e):return e.id=="SLEEP"):return Color("#ada0d1")
	if effects.any(func(e):return e.id=="CHARM"):return Color("#e6aedb")
	if effects.any(func(e):return e.id=="RAGE"):return Color("#e7a174")
	if effects.any(func(e):return e.id=="ENERGY"):return Color("#b5e5e3")
	if effects.any(func(e):return e.id in ["SHIFT","PHASE_SHIFT"]):return Color("#dc8df5")
	if effects.any(func(e):return e.id=="WORLD_HASTE"):return Color("#b4a0ed").lerp(Color("#aba1e5"),.5)
	if effects.any(func(e):return e.id=="TEMPO"):return Color("#aba1e5")
	if effects.any(func(e):return e.id=="WIND"):return Color("#98d2d3")
	if effects.any(func(e):return e.id=="CLEAR"):return Color("#a88bc9")
	if effects.any(func(e):return e.id=="SHRINK"):return Color("#a88bc9").lerp(Color("#8cabed"),.5)
	if effects.any(func(e):return e.id=="GROW"):return Color("#ef9fca").lerp(Color("#8cabed"),.5)
	return Color("#8cabed")
func supports_dose(effects:Array)->bool:
	if effects.is_empty() or not Profile.valid_effects(effects,false):return false
	for e in effects:
		if e.id not in LIVE_EFFECTS:return false
	# A single clear cannot implicitly erase a simultaneous contradictory
	# effect. Accept the schema's applicable combinations atomically.
	if effects.any(func(e):return e.id in ["CLEAR","SHIFT","PHASE_SHIFT","ROOTS","HYDRO","CHILL","ICE","ELECTRO","MORI","DORMANT","MIST","GARDEN","MAGMA","TREE_SUPPORT","GHOST","SINK"]) and effects.size()!=1:return false
	if effects.any(func(e):return e.id=="CHARM") and effects.any(func(e):return e.id=="RAGE"):return false
	return true
# Body-local quiet leases are independent of the current camera/observer.
# Additional active-only flight, stasis, ghost and sink ownership retains
# its existing input law until their own native multi-body adapter exists.
const PRIVATE_HERO_EFFECTS:=["HEAL","REGEN","CLEAR","ENERGY","GLOW","PYRO","TEMPO","SHRINK","GROW","COSMO","TITAN","HYDRO","CHILL","STONE","ANGEL_AURA"]
const PRIVATE_HERO_KEYS:=["body","regen","burn_remaining","baseline","remaining","mode","expected","energy_remaining","tempo","tempo_factor","tempo_art","glow_remaining","glow_light","wet_remaining","wet_art","chill_remaining","stone_remaining","stone_art","angel_remaining","angel_art"]
func _hero(body:Node)->bool:return world.hero_state_for(body)!=null
func _hero_state(body:Node)->RefCounted:return world.hero_state_for(body)
func hero_switch_safe()->bool:
	for b:Node in world.hero_bodies():
		if not is_instance_valid(b):return false
		for meta in ["alchemy_ice_active","alchemy_sink_active","alchemy_ghost_active","alchemy_rooted","alchemy_jet_active","alchemy_glide_active","alchemy_magnet_active","alchemy_charge_active"]:
			if b.has_meta(meta):return false
		var lease:Dictionary=state.get(b.get_instance_id(),{})
		if not lease.keys().all(func(k):return k in PRIVATE_HERO_KEYS):return false
	return true
func _alive(body:Node3D)->bool:
	if not is_instance_valid(body):return false
	var hero:RefCounted=_hero_state(body)
	if hero!=null:return hero.health>0. and (not world.player_outside if body==world.player else not world.hero_in_transit(body) and body.visible)
	return body is RigidBody3D and "record" in body and bool(body.get_parameter("alive")) and not body.stored and not body.portal_pending() and not body.in_stasis()
func _body_dead(body:Node3D)->bool:
	var hero:RefCounted=_hero_state(body)
	return hero.health<=0. if hero!=null else not bool(body.get_parameter("alive"))
func _size(body:Node3D)->float:
	var hero:RefCounted=_hero_state(body)
	return hero.physical_size if hero!=null else body.size_current
func _goal(body:Node3D)->float:
	var hero:RefCounted=_hero_state(body)
	return hero.size_goal if hero!=null else body.size_goal
func _shape(body:Node3D)->CapsuleShape3D:
	var hero:RefCounted=_hero_state(body)
	return hero.collider_for(body).shape if hero!=null else body.collider.shape
func _grounded(body:Node3D)->bool:return body.is_on_floor() if _hero(body) else body.grounded
func _base(body:Node3D)->float:return float(state[body.get_instance_id()].baseline) if state.has(body.get_instance_id()) and state[body.get_instance_id()].has("baseline") else _goal(body)
func _desired(body:Node3D,mode:String)->float:
	var baseline:=_base(body)
	var limit:Dictionary={"min":.55,"max":1.55} if _hero(body) else body.parameters.get_spec(body.species,"size")
	return clampf(minf(baseline*.5,.5) if mode=="SHRINK" else maxf(baseline,baseline*(1.8 if mode=="TITAN" else 1.6)),float(limit.min),minf(float(limit.max),3.))
func _can_resize(body:Node3D,value:float)->bool:
	if body==world.player and is_instance_valid(gameplay.luna_nap) and gameplay.luna_nap.active():return false
	return value<=_size(body)+.001 or (world._can_fit_hero_size(body,value) if _hero(body) else body.can_place(body.global_position,value))
func _set_goal(body:Node3D,value:float):
	if body==world.player:world.set_body_size(value)
	elif _hero(body):_hero_state(body).size_goal=value
	else:body.size_goal=value
func burn_visual_for(body:Node3D,create:=true)->Node3D:
	if not _hero(body):return null
	var visual:Node3D=body.get_node_or_null("LunaAlchemyBurn")
	if not is_instance_valid(visual) and create:
		visual=preload("res://mechanics/fauna_burn_smoke.gd").new();visual.name="LunaAlchemyBurn";visual.player_source=gameplay;body.add_child(visual)
	return visual
func _clear_hero_smoke(body:Node3D):
	var visual:=burn_visual_for(body,false)
	if is_instance_valid(visual):visual.clear_smoke()
func _binding(body:Node3D)->Dictionary:
	var key:=body.get_instance_id()
	if not state.has(key):state[key]={"body":body,"regen":0.}
	return state[key]
func _heal(body:Node3D,amount:int):
	var hero:RefCounted=_hero_state(body)
	var prior:float=hero.health if hero!=null else float(body.hp)
	if hero!=null:hero.health=minf(hero.max_health,hero.health+float(amount))
	elif body.has_method("heal_body"):body.heal_body(amount)
	else:
		body.hp=mini(int(body.get_parameter("max_health")),body.hp+amount);body.record.set_parameter("health",body.hp)
	var after:float=hero.health if hero!=null else float(body.hp)
	if amount>1 and after>prior:_heal_glimmer(body)
func _heal_glimmer(body:Node3D):
	var group:=Node3D.new();group.process_mode=Node.PROCESS_MODE_PAUSABLE;body.add_child(group)
	var scale_value:=_size(body);var facing:Basis=world.camera.global_basis.orthonormalized()
	for j in 7:
		var a:=TAU*float(j)/7.;var star:=Node3D.new();group.add_child(star)
		star.position=Vector3(cos(a)*.32,.22+float(j%3)*.10,sin(a)*.32)*scale_value
		Tools._star(star,Vector3.ZERO,.045*scale_value,"f6c6d9" if j%2 else "fff0c7",.002,facing)
		var tw:=star.create_tween();tw.parallel().tween_property(star,"position",star.position+Vector3.UP*.43*scale_value,.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT);tw.parallel().tween_property(star,"scale",Vector3.ONE*.05,.48).set_ease(Tween.EASE_IN)
	get_tree().create_timer(.50,false).timeout.connect(func():if is_instance_valid(group):group.queue_free())
func _clear(body:Node3D):
	ghost.clear_body(body)
	sink.clear_body(body)
	if is_instance_valid(gameplay.flora_spell):gameplay.flora_spell.release_body(body)
	roots.release_body(body)
	if body==world.player:world_haste_remaining=0.
	var key:=body.get_instance_id()
	if not state.has(key):return
	var s:Dictionary=state[key];s.regen=0.
	_finish_burn(body,s);_finish_tempo(s);_finish_sleep(body,s);_finish_social(body,s);_finish_energy(body,s);_finish_glow(body,s);_finish_wet(body,s);_finish_chill(body,s);_finish_ice(body,s);electro._clear(body,s);_finish_stone(body,s);_finish_glide(body,s);_finish_jet(body,s);_finish_angel(body,s);_finish_magnet(body,s)
	if s.has("baseline"):s.remaining=0.;_set_titan(body,false)
func _start_magnet(body:Node3D,seconds:float):
	var s:=_binding(body);s.magnet_remaining=maxf(float(s.get("magnet_remaining",0.)),seconds);body.set_meta("alchemy_magnet_active",true)
	if not is_instance_valid(s.get("magnet_art")):
		var art:=preload("res://mechanics/alchemy_magnet_art_3d.gd").new();body.add_child(art);s.magnet_art=art
	_present_magnet(body,s)
func _present_magnet(body:Node3D,s:Dictionary):
	if not is_instance_valid(s.get("magnet_art")):return
	var shape:CapsuleShape3D=_shape(body)
	s.magnet_art.present(shape.radius,shape.height,gameplay.world_clock.world_seconds)
func _finish_magnet(body:Node3D,s:Dictionary):
	if is_instance_valid(s.get("magnet_art")):s.magnet_art.hide();s.magnet_art.queue_free()
	s.erase("magnet_art");s.erase("magnet_remaining")
	if is_instance_valid(body) and body.has_meta("alchemy_magnet_active"):body.remove_meta("alchemy_magnet_active")
func _start_angel(body:Node3D,seconds:float):
	var s:=_binding(body);s.angel_remaining=maxf(float(s.get("angel_remaining",0.)),seconds);body.set_meta("alchemy_angel_active",true)
	if not is_instance_valid(s.get("angel_art")):
		var art:=preload("res://mechanics/alchemy_angel_art_3d.gd").new();body.add_child(art);s.angel_art=art
	_present_angel(body,s)
func _present_angel(body:Node3D,s:Dictionary):
	if not is_instance_valid(s.get("angel_art")):return
	var shape:CapsuleShape3D=_shape(body)
	var top:float=body.global_position.y+shape.height+.10
	if _hero(body):
		# The animated hat extends beyond the physical walking capsule.
		var rig:Skeleton3D=_hero_state(body).model_for(body).rig
		for bone_name in ["HatRoot","HatCurl","HatTip"]:
			var joint:=rig.find_bone(bone_name)
			if joint>=0:top=maxf(top,rig.to_global(rig.get_bone_global_pose(joint).origin).y)
		top+=.43*_size(body)
	else:
		# Inspect the actual authored head geometry, including visible ears;
		# leave room for the existing injury-health label above its pin.
		var head:Node3D=body.model.head
		var meshes:Array=head.find_children("*","MeshInstance3D",true,false)
		if head is MeshInstance3D:meshes.append(head)
		for mesh:MeshInstance3D in meshes:
			if not mesh.is_visible_in_tree() or mesh.mesh==null:continue
			var bounds:=mesh.get_aabb()
			for corner in 8:top=maxf(top,(mesh.global_transform*bounds.get_endpoint(corner)).y)
		top=maxf(top+.10,body.collider.global_position.y+shape.height*.5+.59)
	s.angel_art.present(shape.radius,top-body.global_position.y,gameplay.world_clock.world_seconds)
func _finish_angel(body:Node3D,s:Dictionary):
	if is_instance_valid(s.get("angel_art")):s.angel_art.hide();s.angel_art.queue_free()
	s.erase("angel_art");s.erase("angel_remaining")
	if is_instance_valid(body) and body.has_meta("alchemy_angel_active"):body.remove_meta("alchemy_angel_active")
func angel_target(observer:Node3D)->Node3D:
	if not _alive(observer) or _hero(observer) or not bool(observer.get_parameter("ai_enabled")) or observer.get_parameter("control_source")!="NONE" or observer.held or observer.hand_carried or observer.mounted:return null
	var best:Node3D;var best_d:=pow(200.*Stage.UNIT,2.)
	for binding:Dictionary in state.values():
		if not binding.has("angel_remaining"):continue
		var source:Node3D=binding.body
		if source==observer or not _alive(source) or not source.is_visible_in_tree() or (source.global_position.x>20.)!=(observer.global_position.x>20.):continue
		if (gameplay.ride.busy() if source==world.player else false if _hero(source) else source.stored or source.held or source.hand_carried or source.mounted):continue
		var offset:Vector3=source.global_position-observer.global_position
		if absf(offset.y)>16.*Stage.UNIT:continue
		var d:=Vector2(offset.x,offset.z).length_squared()
		if d>=best_d:continue
		if not _ray_clear(observer.global_position+Vector3.UP*.13,source.global_position+Vector3.UP*.13,[observer.get_rid(),source.get_rid()]):continue
		best=source;best_d=d
	return best
func _start_jet(body:Node3D,seconds:float):
	var s:=_binding(body);s.jet_remaining=maxf(float(s.get("jet_remaining",0.)),seconds);body.set_meta("alchemy_jet_active",true)
	if not is_instance_valid(s.get("jet_art")):
		var art:=preload("res://mechanics/fire_gas_volume.gd").new();art.name="AlchemyJetFlame";body.add_child(art);art.top_level=true;art.setup(0);s.jet_art=art
	s.jet_art.hide()
func _present_jet(body:Node3D,s:Dictionary,dt:float):
	if not is_instance_valid(s.get("jet_art")):return
	var controlled:bool=(not gameplay.ride.busy() and not gameplay.hand_carry.busy()) if body==world.player else gameplay.ride.busy() and gameplay.ride.mount==body
	if not controlled or not _glide_dry(body) or not body.has_meta("alchemy_jet_thrust"):
		s.jet_art.hide();return
	# Use the approved actual fire volume, shortened to an exhaust.
	# A real floor or wall truncates the volume; it is never damage.
	var scale_value:=_size(body);var start:Vector3=body.global_position+Vector3.UP*.055
	var end:=start-Vector3.UP*(.46*scale_value)
	var ray:=PhysicsRayQueryParameters3D.create(start,end,1|8);ray.exclude=[body.get_rid(),world.player.get_rid()]
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():end=hit.position+Vector3.UP*.025
	s.jet_art.present(start,end,gameplay.world_clock.world_seconds,1.,false,.76)
func _finish_jet(body:Node3D,s:Dictionary):
	if is_instance_valid(s.get("jet_art")):s.jet_art.hide();s.jet_art.queue_free()
	s.erase("jet_art");s.erase("jet_remaining")
	if is_instance_valid(body):
		for meta in ["alchemy_jet_active","alchemy_jet_thrust"]:
			if body.has_meta(meta):body.remove_meta(meta)
func _glide_dry(body:Node3D)->bool:
	var stage:Node3D=world.lake.cave if body.global_position.x>20. else world.lake.meadow
	return not stage.liquid_contact(body.global_position)
func _glide_attached(body:Node3D)->bool:
	return gameplay.ride.busy() or gameplay.hand_carry.busy() if body==world.player else body.held or body.mounted or body.hand_carried
func _start_glide(body:Node3D,seconds:float,restore:=false):
	var s:=_binding(body);var fresh:=not s.has("glide_remaining")
	s.glide_remaining=maxf(float(s.get("glide_remaining",0.)),seconds);body.set_meta("alchemy_glide_active",true)
	if not _hero(body):body._sync_physics()
	if not is_instance_valid(s.get("glide_art")):
		var art:=preload("res://mechanics/alchemy_glide_art_3d.gd").new();body.add_child(art);s.glide_art=art
	if fresh and not restore and not _glide_attached(body) and _glide_dry(body):
		# Preserve F6's lift/jump speed ratio in this native movement scale.
		if body==world.player and body.is_on_floor():body.set_meta("alchemy_glide_lift",true)
		elif body!=world.player and body.grounded:body.sim_impulse(Vector3.UP*body.mass*world.JUMP*(90./295.))
	_present_glide(body,s)
func _present_glide(body:Node3D,s:Dictionary):
	if not is_instance_valid(s.get("glide_art")):return
	var is_luna:bool=body==world.player;var shape:CapsuleShape3D=world.collider.shape if is_luna else body.collider.shape
	var airborne:bool=(not body.is_on_floor() if is_luna else not body.grounded) and not _glide_attached(body) and _glide_dry(body) and not body.has_meta("alchemy_jet_thrust")
	s.glide_art.present(shape.radius,shape.height,airborne,world.girl.rotation.y if is_luna else body.model.rotation.y)
func _finish_glide(body:Node3D,s:Dictionary):
	if is_instance_valid(s.get("glide_art")):s.glide_art.hide();s.glide_art.queue_free()
	s.erase("glide_art");s.erase("glide_remaining")
	if is_instance_valid(body):
		var had_glide:=body.has_meta("alchemy_glide_active")
		for meta in ["alchemy_glide_active","alchemy_glide_lift"]:
			if body.has_meta(meta):body.remove_meta(meta)
		if had_glide and not _hero(body):body._sync_physics()
func _set_titan(body:Node3D,active:bool):
	if not is_instance_valid(body):return
	if active:body.set_meta("alchemy_titan_active",true)
	elif body.has_meta("alchemy_titan_active"):body.remove_meta("alchemy_titan_active")
	else:return
	if not _hero(body):body.sync_effective_mass()
func _start_stone(body:Node3D,seconds:float):
	var s:=_binding(body);s.stone_remaining=maxf(float(s.get("stone_remaining",0.)),seconds)
	body.set_meta("alchemy_stone_active",true)
	if not _hero(body):body.sync_effective_mass()
	if not is_instance_valid(s.get("stone_art")):
		var art:=preload("res://mechanics/alchemy_stone_art_3d.gd").new();body.add_child(art);s.stone_art=art
	_present_stone(body,s)
func _present_stone(body:Node3D,s:Dictionary):
	if not is_instance_valid(s.get("stone_art")):return
	var shape:CapsuleShape3D=_shape(body)
	s.stone_art.present(shape.radius,shape.height)
func _finish_stone(body:Node3D,s:Dictionary):
	if is_instance_valid(s.get("stone_art")):s.stone_art.hide();s.stone_art.queue_free()
	s.erase("stone_art");s.erase("stone_remaining")
	if is_instance_valid(body) and body.has_meta("alchemy_stone_active"):
		body.remove_meta("alchemy_stone_active")
		if not _hero(body):body.sync_effective_mass()
static func stone_mass_factor(body:Node3D)->float:return 4. if is_instance_valid(body) and body.has_meta("alchemy_stone_active") else 1.
static func impact_damage(body:Node3D,amount:int)->int:
	return maxi(1,roundi(float(amount)*.45)) if amount>0 and stone_mass_factor(body)>1. else amount
func _mori_eligible(body:Node3D)->bool:
	# F6 targets living non-player forms; this slice has no temporary-life
	# objects, NPCs or resurrection fake. Preserve the existing editor law.
	if body==world.player or not _alive(body) or not "entity_id" in body or gameplay.foxes.get(body.entity_id)!=body or body.held or body.hand_carried or body.mounted or body.earth_encased:return false
	var s:Dictionary=state.get(body.get_instance_id(),{})
	return not s.has("baseline") or _can_resize(body,float(s.baseline))
func _mori(body:Node3D)->bool:
	if not _mori_eligible(body) or not body.apply_changes({"alive":false}):return false
	# End temporary *living* effects without a second death, deletion or
	# artificial zero-health hit. The ordinary authored identity remains.
	_clear(body)
	var key:=body.get_instance_id();var s:Dictionary=state.get(key,{})
	if s.has("baseline"):
		_set_goal(body,float(s.baseline));body.remove_meta("alchemy_size_active");_forget_size(s)
	state.erase(key)
	body.music_sleep_remaining=0.;body.voluntary_nap_remaining=0.;body.music_goal=Vector3.INF;body.illusion_goal=Vector3.INF
	body.pursuit.clear();body.pursuit.social_shove_cooldown=0.;body._end_joy()
	return true
func _plan(body:Node3D,effects:Array)->Dictionary:
	if not _alive(body) or not supports_dose(effects):return {}
	if _hero(body) and body!=world.player and effects.any(func(e):return e.id not in PRIVATE_HERO_EFFECTS):return {}
	if body.has_meta("alchemy_sink_active") and effects.any(func(e):return e.id not in ["CLEAR","SINK","HEAL","REGEN"]):return {}
	var result:Dictionary={"ok":true}
	for effect in effects:
		if effect.id=="WORLD_HASTE" and body!=world.player:return {}
		if effect.id in ["MORI","DORMANT"] and not _mori_eligible(body):return {}
		if effect.id=="GHOST" and not ghost.eligible(body):return {}
		if effect.id=="SINK" and not sink.eligible(body):return {}
		if effect.id=="DORMANT" and (body.freeze or body.frozen>0. or body.has_meta("water_bubble") or body.has_meta("flora_rooted") or body.has_meta("alchemy_rooted")):return {}
		if effect.id=="MIST" and not mist.valid_at(body.global_position):return {}
		if effect.id in ["MAGMA","TREE_SUPPORT"]:
			if not _grounded(body):return {}
			var support_plan:Dictionary=supports.plan(effect.id,body.global_position,float(effect.value))
			if support_plan.is_empty():return {}
			result.support_plan=support_plan
		if effect.id=="GARDEN" and (not _grounded(body) or not garden.valid_at(body.global_position)):return {}
		if effect.id=="STONE" and (gameplay.ride.busy() if body==world.player else false if _hero(body) else body.held or body.hand_carried or body.mounted):return {}
		if effect.id in ["SHIFT","PHASE_SHIFT"]:
			var dest:=_phase_destination(body) if effect.id=="PHASE_SHIFT" else _shift_destination(body)
			if not dest.is_finite():return {}
			result.shift_destination=dest
		# The current supported ASLEEP schema belongs to real fauna only.
		# Reject a self-dose without spending it rather than fake player sleep.
		if effect.id in ["SLEEP","CHARM","RAGE"] and (body==world.player or body.held or body.hand_carried or body.mounted):return {}
		if effect.id not in ["SHRINK","GROW","COSMO","TITAN"]:continue
		if effect.id=="TITAN" and (gameplay.ride.busy() or gameplay.hand_carry.busy() if body==world.player else false if _hero(body) else body.held or body.hand_carried or body.mounted):return {}
		var modes:Array=["SHRINK","GROW"] if effect.id=="COSMO" else [str(effect.id)]
		if effect.id=="COSMO" and rng.randf()<.5:modes.reverse()
		var mode:String=modes[0];var value:=_desired(body,mode)
		if not _can_resize(body,value):return {}
		result.mode=mode;result.size=value
	return result
func apply_dose(effects:Array)->bool:
	if not gameplay.eyes_open() or gameplay.door_runtime.busy() or gameplay.phantom_wand.active() or gameplay.portals.player_transit.active() or gameplay.camera_runtime.released_luna:return false
	if effects.size()==1 and effects[0].id=="ROOTS" and not world.player.is_on_floor():return false
	var aim:Vector3=world.girl.global_basis.z
	return _apply(world.player,effects,world.player.global_position,aim)
func _apply(body:Node3D,effects:Array,at:Vector3,heading:Vector3,thrown:=false)->bool:
	var plan:=_plan(body,effects)
	if plan.is_empty():return false
	for e in effects:
		match String(e.id):
			"HEAL":_heal(body,int(e.value))
			"REGEN":
				var s:=_binding(body);s.regen=maxf(float(s.regen),float(e.value))
			"CLEAR":_clear(body)
			"ENERGY":_start_energy(body,float(e.value))
			"GLOW":_start_glow(body,float(e.value))
			"ANGEL_AURA":_start_angel(body,float(e.value))
			"MAGNET":_start_magnet(body,float(e.value))
			"GHOST":return ghost.start(body,float(e.value))
			"SINK":return sink.start(body,float(e.value))
			"ROOTS":roots.apply_at(body.global_position,float(e.value))
			"HYDRO":_hydro(body,float(e.value))
			"CHILL":_chill(body,float(e.value))
			"ICE":_ice(body,float(e.value),thrown)
			"ELECTRO":electro.pulse(body,at,int(e.value))
			"MORI":return _mori(body)
			"DORMANT":
				if not _mori(body):return false
				body.life_suspended_remaining=float(e.value)
				return true
			"STONE":_start_stone(body,float(e.value))
			"GLIDE":_start_glide(body,float(e.value))
			"JET":_start_jet(body,float(e.value))
			"MIST":return mist.release_at(body.global_position,float(e.value))
			"GARDEN":return garden.grow_at(body.global_position,float(e.value))
			"MAGMA","TREE_SUPPORT":return supports.place(plan.support_plan)
			"SHIFT","PHASE_SHIFT":_shift(body,plan.shift_destination)
			"PYRO":_pyro(body,float(e.value))
			"TEMPO":_start_tempo(body,float(e.value))
			"WORLD_HASTE":world_haste_remaining=maxf(world_haste_remaining,float(e.value))
			"NIGHT":_night()
			"SLEEP":_start_sleep(body,float(e.value))
			"CHARM","RAGE":_start_social(body,String(e.id),float(e.value))
			"WIND":_gust(body.global_position+Vector3.UP*(10.*Stage.UNIT),heading,null if thrown else body,int(e.value))
			"SHRINK","GROW","COSMO","TITAN":
				var s:=_binding(body)
				if not s.has("baseline"):s.baseline=_goal(body)
				s.remaining=maxf(float(s.get("remaining",0.)),float(e.value)) if s.get("mode","")==plan.mode else float(e.value)
				s.mode=plan.mode;s.expected=plan.size
				body.set_meta("alchemy_size_active",true);_set_titan(body,plan.mode=="TITAN");_set_goal(body,float(plan.size))
	return true
# R41: F6 chooses a random valid landing in the actual current camera,
# never an address change. Use the shared real shape/support law, without
# the Blink wand's mana, profile, range or cursor authority.
func _shift_visible(shape:CapsuleShape3D,feet:Vector3)->bool:
	var rect:=get_viewport().get_visible_rect().grow(-2.)
	var camera:Camera3D=world.camera
	for dx in [-shape.radius,shape.radius]:
		for dz in [-shape.radius,shape.radius]:
			for dy in [0.,shape.height]:
				var point:=feet+Vector3(dx,dy,dz)
				if camera.is_position_behind(point) or not rect.has_point(camera.unproject_position(point)):return false
	return true
func _shift_eligible(body:Node3D)->bool:
	if not _alive(body) or body.has_meta("alchemy_ghost_active") or body.has_meta("alchemy_sink_active") or not body.is_visible_in_tree() or body.is_queued_for_deletion():return false
	if body==world.player:
		if gameplay.portals.player_transit.active() or gameplay.door_runtime.busy() or gameplay.camera_runtime.released_luna or gameplay.ride.busy() or gameplay.hand_carry.busy():return false
	else:
		if gameplay.foxes.get(body.entity_id)!=body or body.held or body.hand_carried or body.mounted or body.freeze or body.earth_encased:return false
	var at:Vector3=body.global_position
	return (at.x>20.)==world.lake.inside and world.stage.is_walkable(at) and get_viewport().get_visible_rect().has_point(world.camera.unproject_position(at))
func _shift_destination(body:Node3D)->Vector3:
	if not _shift_eligible(body):return Vector3.INF
	var shape:CapsuleShape3D=_shape(body)
	var excluded:Array[RID]=[body.get_rid()]
	var rect:=get_viewport().get_visible_rect().grow(-8.)
	var camera:Camera3D=world.camera
	var origin:Vector3=body.global_position
	for i in SHIFT_ATTEMPTS+25:
		var screen:Vector2
		if i<SHIFT_ATTEMPTS:screen=rect.position+Vector2(rng.randf(),rng.randf())*rect.size
		else:
			var grid:=i-SHIFT_ATTEMPTS;screen=rect.position+Vector2((float(grid%5)+.5)/5.,(float(floori(float(grid)/5.))+.5)/5.)*rect.size
		var ray_start:=camera.project_ray_origin(screen)
		var q:=PhysicsRayQueryParameters3D.create(ray_start,ray_start+camera.project_ray_normal(screen)*70.,1|2|4);q.exclude=excluded
		var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or not hit.collider is StaticBody3D or (hit.normal as Vector3).y<cos(world.player.floor_max_angle):continue
		var point:Vector3=hit.position
		if (point.x>20.)!=(origin.x>20.) or Vector2(point.x-origin.x,point.z-origin.z).length()<SHIFT_MIN:continue
		var dest:Vector3=point+Vector3.UP*gameplay.spatial_wand.CLEARANCE
		if not _shift_visible(shape,dest) or not gameplay.spatial_wand._dry_support(shape,dest,excluded) or not gameplay.spatial_wand._space(shape,dest,excluded):continue
		return dest
	return Vector3.INF
# R36: the very same immutable physical history as Echo/HOUR, not a
# random SHIFT or temporal reconstruction of health and inventory.
func _phase_destination(body:Node3D)->Vector3:
	if not _shift_eligible(body) or (body==world.player and (world.window_slide.active() or world.magnetic_slide.active())):return Vector3.INF
	var past:Vector3=gameplay.world_history.echo_position(body,60.)
	if not past.is_finite() or (past.x>20.)!=(body.global_position.x>20.):return Vector3.INF
	var shape:CapsuleShape3D=_shape(body)
	var excluded:Array[RID]=[body.get_rid()]
	var dest:Vector3=past+Vector3.UP*gameplay.spatial_wand.CLEARANCE
	if not gameplay.spatial_wand._dry_support(shape,dest,excluded) or not gameplay.spatial_wand._space(shape,dest,excluded):return Vector3.INF
	return dest
func _shift(body:Node3D,dest:Vector3):
	var shape:CapsuleShape3D=_shape(body)
	var origin:Vector3=body.global_position
	if body==world.player:gameplay.spatial_wand._move_player(dest)
	else:
		body.relocate_local(dest);gameplay.portals.locks[body.get_instance_id()]=body
	last_shift={"origin":origin,"destination":dest,"target":"LUNA" if body==world.player else body.entity_id}
	# Re-use the existing approved chromatic glitch pulse, independent of
	# the Hack spell's casting state, visual asset and behavior.
	for point:Vector3 in [origin,dest]:
		var pulse:=ShiftArt.new();add_child(pulse)
		pulse.global_position=point+Vector3.UP*shape.height*.5
		pulse.scale=Vector3.ONE*clampf(shape.height/.92,.50,2.)
		pulse.start(world.camera.global_basis.z,world.camera,SHIFT_FLASH)
		shift_visuals.append(pulse)
func _step_shift_visuals(dt:float):
	for i in range(shift_visuals.size()-1,-1,-1):
		var fx:Node3D=shift_visuals[i]
		if not is_instance_valid(fx) or fx.is_queued_for_deletion():shift_visuals.remove_at(i);continue
		fx.advance(dt)
		if fx.is_queued_for_deletion():shift_visuals.remove_at(i)
func _ray_clear(start:Vector3,finish:Vector3,except:Array[RID])->bool:
	var q:=PhysicsRayQueryParameters3D.create(start,finish,1|8);q.exclude=except
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _gust(at:Vector3,heading:Vector3,emitter:Node3D,power:int):
	var axis:=Vector3(heading.x,0.,heading.z).normalized()
	if axis.is_zero_approx():axis=Vector3(world.girl.global_basis.z.x,0.,world.girl.global_basis.z.z).normalized()
	if axis.is_zero_approx():return
	last_contacts.clear()
	for id in gameplay.foxes:
		var b:RigidBody3D=gameplay.foxes[id]
		if not _alive(b) or b==emitter or b.held or b.mass>4. or (b.global_position.x>20.)!=(at.x>20.):continue
		var center:Vector3=b.global_position+Vector3.UP*(b.collider.shape.height*.55)
		var offset:=Vector3(center.x-at.x,0.,center.z-at.z);var ahead:=offset.dot(axis)
		if ahead< -b.collider.shape.radius or ahead>WIND_REACH or (offset-axis*ahead).length()>18.*Stage.UNIT+maxf(ahead,0.)*.48 or absf(center.y-at.y)>WIND_HEIGHT:continue
		if not _ray_clear(at,center,[b.get_rid(),world.player.get_rid()]):continue
		var force:=11.*float(power)*Stage.UNIT*lerpf(1.,.35,maxf(ahead,0.)/WIND_REACH)
		b.sim_impulse(axis*minf(force,b.mass*210.*Stage.UNIT));last_contacts.append(id)
	for id in gameplay.inventory.records:
		var r:Dictionary=gameplay.inventory.records[id];var b:RigidBody3D=r.body
		if r.carried or not is_instance_valid(b) or b.freeze or b.mass>4. or (b.global_position.x>20.)!=(at.x>20.):continue
		var offset:=Vector3(b.global_position.x-at.x,0.,b.global_position.z-at.z);var ahead:=offset.dot(axis)
		if ahead<0. or ahead>WIND_REACH or (offset-axis*ahead).length()>18.*Stage.UNIT+ahead*.48 or absf(b.global_position.y-at.y)>WIND_HEIGHT:continue
		if not _ray_clear(at,b.global_position,[b.get_rid(),world.player.get_rid()]):continue
		var force:=11.*float(power)*Stage.UNIT*lerpf(1.,.35,ahead/WIND_REACH)
		b.apply_central_impulse(axis*minf(force,b.mass*210.*Stage.UNIT)*float(r.pace));last_contacts.append(id)
	var p:=pockets()
	if is_instance_valid(p):
		for id in p.records:
			var r:Dictionary=p.records[id];var b:RigidBody3D=r.body
			if r.slot>=0 or not is_instance_valid(b) or not b.visible or b.freeze or b.mass>4. or (b.global_position.x>20.)!=(at.x>20.):continue
			var offset:=Vector3(b.global_position.x-at.x,0.,b.global_position.z-at.z);var ahead:=offset.dot(axis)
			if ahead<0. or ahead>WIND_REACH or (offset-axis*ahead).length()>18.*Stage.UNIT+ahead*.48 or absf(b.global_position.y-at.y)>WIND_HEIGHT:continue
			if not _ray_clear(at,b.global_position,[b.get_rid(),world.player.get_rid()]):continue
			var force:=11.*float(power)*Stage.UNIT*lerpf(1.,.35,ahead/WIND_REACH)
			b.apply_central_impulse(axis*minf(force,b.mass*210.*Stage.UNIT)*float(r.pace));last_contacts.append(id)
	var fx:=FX.new();fx.process_mode=Node.PROCESS_MODE_PAUSABLE;add_child(fx);fx.setup_art(world.camera);fx.beam(3,at,at+axis*WIND_REACH)
	# The real gust is an impulse, never a repeated beam contact.
	get_tree().create_timer(.38,false).timeout.connect(func():if is_instance_valid(fx):fx.queue_free())
func _dose_model(effects:Array)->Node3D:
	var p:=pockets()
	if is_instance_valid(p) and p.has_method("make_dose_model"):return p.make_dose_model(effects)
	return null # no invisible/fabricated projectile on absent custody
func launch_dose(effects:Array,aim:Vector3,source: String="")->bool:
	if world.player.has_meta("alchemy_sink_active") or not supports_dose(effects) or flights.size()>=MAX_FLIGHTS or not aim.is_finite() or not gameplay.eyes_open() or gameplay.modal() or gameplay.portals.player_transit.active() or gameplay.door_runtime.busy() or gameplay.phantom_wand.active() or gameplay.camera_runtime.released_luna or gameplay.health<=0.:return false
	var spill:bool=puddles.supported_effects(effects)
	if spill and not puddles.can_reserve(flights):return false
	var rig:Skeleton3D=world.girl.rig
	var wrist:Vector3=rig.to_global(rig.get_bone_global_pose(world.girl.joints.WristR).origin)
	var start:Vector3=wrist+Vector3.UP*.04
	var flat:=Vector3(aim.x-start.x,0.,aim.z-start.z).normalized()
	if flat.is_zero_approx():return false
	var model:=_dose_model(effects)
	if model==null:return false
	add_child(model);model.global_position=start+flat*.12
	# Ballistic launch, not target homing. Aim at the actual clicked world
	# height from the wrist while retaining finite F6-scale speed/rise.
	var distance:=Vector2(aim.x-model.global_position.x,aim.z-model.global_position.z).length()
	var t:=clampf(distance/FLIGHT_SPEED,.14,.80)
	var rise:=clampf((aim.y-model.global_position.y)/t+.5*FLIGHT_GRAVITY*t,-FLIGHT_SPEED,FLIGHT_RISE)
	flights.append({"node":model,"pos":model.global_position,"velocity":flat*FLIGHT_SPEED+Vector3.UP*rise,"age":0.,"effects":effects.duplicate(true),"heading":flat,"bounced":false,"region":start.x>20.,"source":source,"puddle":spill})
	return true
func _step_flights(dt:float):
	for i in range(flights.size()-1,-1,-1):
		var f:Dictionary=flights[i];f.age+=dt
		if not is_instance_valid(f.node) or f.age>=FLIGHT_LIFETIME:_end_flight(i);continue
		var start:Vector3=f.pos;f.velocity+=Vector3.DOWN*FLIGHT_GRAVITY*dt;var finish:=start+Vector3(f.velocity)*dt
		var q:=PhysicsRayQueryParameters3D.create(start,finish,world.hero_pick_mask(1|4|8|32));q.exclude=[world.player.get_rid()]
		var space:=world.get_world_3d().direct_space_state
		var hit:=space.intersect_ray(q)
		# Real sphere sweep prevents the narrow center ray from letting the
		# rendered flask pass grazing edges or a thin collider between ticks.
		var sphere:=SphereShape3D.new();sphere.radius=FLIGHT_RADIUS
		var shape:=PhysicsShapeQueryParameters3D.new();shape.shape=sphere;shape.transform=Transform3D(Basis.IDENTITY,start);shape.motion=finish-start;shape.collision_mask=world.hero_pick_mask(1|4|8|32);shape.exclude=[world.player.get_rid()]
		var fractions:=space.cast_motion(shape)
		if fractions.size()==2 and fractions[0]<1.:
			shape.motion=Vector3.ZERO;shape.transform.origin=start.lerp(finish,minf(1.,fractions[1]+.015))
			var rest:=space.get_rest_info(shape)
			if not rest.is_empty() and (hit.is_empty() or start.distance_to(rest.point)<start.distance_to(hit.position)):
				var collider:=instance_from_id(rest.collider_id) as Node3D
				if is_instance_valid(collider):hit={"position":rest.point,"normal":rest.normal,"collider":collider}
		if hit.is_empty():
			f.pos=finish;f.node.global_position=finish;f.node.rotate_y(dt*7.);continue
		var at:Vector3=hit.position;var body:Node3D=hit.collider
		if not f.bounced and body.get_meta("reflects_projectiles",false)==true and absf(hit.normal.y)<.6:
			f.bounced=true;f.velocity=Vector3(f.velocity).bounce(hit.normal)*.66;f.pos=at+Vector3(hit.normal)*.025;f.node.global_position=f.pos;continue
		var hero_id:String=world.hero_identity(body)
		last_launch_hit={"point":at,"target":hero_id if not hero_id.is_empty() else body.get("entity_id") if "entity_id" in body else str(body.get_meta("artifact_id",body.get_meta("pocket_id","terrain")))}
		if f.effects.size()==1 and f.effects[0].id=="ROOTS":
			if _alive(body) or gameplay.registered_hack_clone(body) or not roots._record(body).is_empty():
				roots.apply_at(roots.point_for(body,at),float(f.effects[0].value))
			elif body is StaticBody3D and hit.normal.y>=.65:roots.apply_ground(at,float(f.effects[0].value))
		elif _alive(body):_apply(body,f.effects,at,f.heading,true)
		elif f.effects==[{"id":"CLEAR"}]:
			if "life_suspended_remaining" in body and body.life_suspended_remaining>0. and body.resume_suspended_life():_clear(body)
			roots.release_body(body);item_glow.clear_body(body)
		elif f.effects.size()==1 and f.effects[0].id=="GLOW":item_glow.start_ground(body,float(f.effects[0].value))
		elif f.effects.size()==1 and f.effects[0].id=="WIND":_gust(at+Vector3.UP*.12,f.heading,null,int(f.effects[0].value))
		elif f.effects.size()==1 and f.effects[0].id=="PYRO":gameplay.ice_ground.melt_at(at,.45);cold_surfaces.melt_at(at)
		elif f.effects.size()==1 and f.effects[0].id in ["CHILL","ICE"] and body is StaticBody3D and hit.normal.y>=.65:cold_surfaces.freeze_at(at,float(f.effects[0].value))
		elif f.effects.size()==1 and f.effects[0].id=="ELECTRO" and body is StaticBody3D and hit.normal.y>=.65:electro.pulse(null,at,int(f.effects[0].value))
		elif f.effects.size()==1 and f.effects[0].id=="MIST" and body is StaticBody3D and hit.normal.y>=.65:mist.release_at(at,float(f.effects[0].value))
		elif f.effects.size()==1 and f.effects[0].id=="GARDEN" and body is StaticBody3D and hit.normal.y>=.65:garden.grow_at(at,float(f.effects[0].value))
		elif f.effects.size()==1 and f.effects[0].id in ["MAGMA","TREE_SUPPORT"] and body is StaticBody3D and hit.normal.y>=.65:supports.place(supports.plan(f.effects[0].id,at,float(f.effects[0].value)))
		elif f.effects.size()==1 and f.effects[0].id=="NIGHT":_night()
		if f.get("puddle",false):puddles.spill_throw(f.source,f.effects,at+Vector3(hit.normal)*.025 if hit.normal.y<.65 else at,body if _alive(body) else null)
		_end_flight(i)
func _end_flight(i:int):
	if is_instance_valid(flights[i].node):flights[i].node.queue_free()
	flights.remove_at(i)
func local_scale(body:Node3D)->float:
	var s:Dictionary=state.get(body.get_instance_id(),{}) if is_instance_valid(body) else {}
	return float(s.get("tempo_factor",1.)) if float(s.get("tempo",0.))>0. else 1.
func configure_clock():
	var maximum:=1.
	for s in state.values():
		if is_instance_valid(s.body) and s.body!=world.player and _alive(s.body):maximum=maxf(maximum,local_scale(s.body))
	gameplay.world_clock.set_alchemy_rates(WORLD_HASTE_FACTOR if world_haste_remaining>0. else 1.,local_scale(world.player),maximum)
func _night():
	# Calendar phase only. Never fast-forward physical history or modify
	# Hourglass rules; existing daylight and HUD consume the same clock.
	if gameplay.world_clock.set_time_of_day(NIGHT_MINUTE):
		gameplay.hud.set_time(int(NIGHT_MINUTE));world.daylight.present(0.)
# R22 doubles actual drive speed, not the clock or permanent SPEED field.
func _start_energy(body:Node3D,seconds:float):
	var s:=_binding(body)
	s.energy_remaining=maxf(float(s.get("energy_remaining",0.)),seconds)
	body.set_meta("alchemy_energy_active",true)
func _finish_energy(body:Node3D,s:Dictionary):
	if is_instance_valid(body) and body.has_meta("alchemy_energy_active"):body.remove_meta("alchemy_energy_active")
	s.erase("energy_remaining")
func _start_sleep(body:Node3D,seconds:float):
	var s:=_binding(body)
	s.sleep_remaining=maxf(float(s.get("sleep_remaining",0.)),seconds)
	body.set_meta("alchemy_sleep_active",true)
func _finish_sleep(body:Node3D,s:Dictionary):
	if is_instance_valid(body) and body.has_meta("alchemy_sleep_active"):body.remove_meta("alchemy_sleep_active")
	s.erase("sleep_remaining")
func _start_social(body:Node3D,mode:String,seconds:float):
	var s:=_binding(body)
	# F6 social disposition is a separate, temporary lease. This source
	# is Luna, the actual thrower, not a rewrite of the relation record.
	s.social_remaining=seconds
	var keep_cooldown:bool=mode=="RAGE" and body.get_meta("alchemy_social","")=="RAGE"
	body.set_meta("alchemy_social",mode)
	body.pursuit.clear()
	if not keep_cooldown:body.pursuit.social_shove_cooldown=0.
func _finish_social(body:Node3D,s:Dictionary):
	if is_instance_valid(body) and body.has_meta("alchemy_social"):
		body.remove_meta("alchemy_social");body.pursuit.clear();body.pursuit.social_shove_cooldown=0.
	s.erase("social_remaining")
func _start_tempo(body:Node3D,seconds:float):
	var s:=_binding(body);_finish_tempo(s)
	_restore_tempo(body,s,seconds,LOCAL_SLOW if rng.randf()<.5 else LOCAL_FAST)
func _restore_tempo(body:Node3D,s:Dictionary,seconds:float,factor:float):
	s.tempo=seconds;s.tempo_factor=factor
	var art:=preload("res://mechanics/alchemy_tempo_art.gd").new();art.rate=s.tempo_factor;body.add_child(art);s.tempo_art=art
func _finish_tempo(s:Dictionary):
	if is_instance_valid(s.get("tempo_art")):
		s.tempo_art.hide();s.tempo_art.queue_free()
	for key in ["tempo","tempo_factor","tempo_art"]:s.erase(key)
func _in_water(body:Node3D)->bool:
	var at:Vector3=body.global_position
	var scene:Node3D=world.lake.cave if at.x>20. else world.lake.meadow
	return is_instance_valid(scene) and (scene.liquid_contact(at) if scene.has_method("liquid_contact") else scene.in_water(at))
func _pyro(body:Node3D,seconds:float):
	gameplay.ice_ground.melt_at(body.global_position,.45)
	if _grounded(body):cold_surfaces.melt_at(body.global_position)
	# The canonical first heat dose thaws a frozen receiver, not an
	# invented free damage burst and fire at the same instant.
	if body.has_meta("alchemy_ice_active"):
		_finish_ice(body,_binding(body));return
	if not _hero(body) and body.frozen>0.:
		body.frozen=0.;return
	if body.has_meta("alchemy_wet_active"):return
	if _in_water(body):
		var prior_state:Dictionary=state.get(body.get_instance_id(),{})
		if not prior_state.is_empty():_finish_chill(body,prior_state)
		return
	var s:=_binding(body)
	_finish_chill(body,s)
	var prior:float=body.burned if not _hero(body) else 0.
	if not _hero(body):body.burned=0.
	s.burn_remaining=maxf(maxf(float(s.get("burn_remaining",0.)),seconds),prior)
	body.set_meta("alchemy_burn_active",true)
	if _hero(body):burn_visual_for(body)
# F6 Thermal: a first Hydro dose extinguishes; a later clean dose
# applies wetness. Frozen receivers are unaffected, never thawed with water.
func _chill(body:Node3D,seconds:float):
	# F6 first accepts the real support independently of body temperature.
	# The prototype only has authored meadow shallow-pool areas.
	if _grounded(body) or _in_water(body):cold_surfaces.freeze_at(body.global_position,seconds)
	if body.has_meta("alchemy_ice_active") or (not _hero(body) and body.frozen>0.):return
	var s:=_binding(body);_finish_wet(body,s);_finish_burn(body,s)
	if not _hero(body):
		body.burned=0.;body.burn_smoke.clear_smoke()
	else:_clear_hero_smoke(body)
	_start_chill(body,seconds)
func _start_chill(body:Node3D,seconds:float):
	var s:=_binding(body);s.chill_remaining=maxf(float(s.get("chill_remaining",0.)),seconds);body.set_meta("alchemy_chill_active",true)
func _finish_chill(body:Node3D,s:Dictionary):
	s.erase("chill_remaining")
	if is_instance_valid(body) and body.has_meta("alchemy_chill_active"):body.remove_meta("alchemy_chill_active")
# F6 ICE and extended ICE share the true frozen mode, with the
# documented player cap of 5 or 8 seconds, not the chilled half drive.
func _ice(body:Node3D,seconds:float,thrown:bool):
	var grounded:bool=body.is_on_floor() if body==world.player else body.grounded
	if body==world.player and not thrown and grounded:
		if cold_surfaces.freeze_near(body.global_position,seconds):return
	elif grounded or _in_water(body):cold_surfaces.freeze_at(body.global_position,seconds)
	var duration:=minf(seconds,5. if seconds<=Profile.FREEZE_LIMIT else 8.) if body==world.player else seconds
	var s:=_binding(body);_finish_wet(body,s);_finish_burn(body,s);_finish_chill(body,s)
	if body!=world.player:
		body.burned=0.;body.burn_smoke.clear_smoke()
		body._end_joy();body.pursuit.clear()
	else:
		if is_instance_valid(luna_burn_visual):luna_burn_visual.clear_smoke()
		gameplay.cancel_pointer();gameplay.magic_held=false;gameplay.click_goal=Vector3.INF;gameplay.click_run=false;world.jump_queued=false
		body.velocity.x=0.;body.velocity.z=0.
	_start_ice(body,duration)
func _start_ice(body:Node3D,seconds:float):
	var s:=_binding(body)
	s.ice_remaining=maxf(float(s.get("ice_remaining",0.)),seconds)
	if body!=world.player:s.ice_remaining=maxf(float(s.ice_remaining),body.frozen);body.frozen=s.ice_remaining
	body.set_meta("alchemy_ice_active",true)
	if body==world.player:
		body.set_meta("alchemy_ice_remaining",s.ice_remaining)
		if not is_instance_valid(luna_ice_visual):
			luna_ice_visual=preload("res://mechanics/ice_prison_3d.gd").new();add_child(luna_ice_visual);luna_ice_visual.build(body,world.girl,gameplay)
func _finish_ice(body:Node3D,s:Dictionary):
	var had:bool=s.has("ice_remaining") or (is_instance_valid(body) and body.has_meta("alchemy_ice_active"))
	s.erase("ice_remaining")
	if not had or not is_instance_valid(body):return
	for meta:String in ["alchemy_ice_active","alchemy_ice_remaining","alchemy_ice_extend","alchemy_ice_thaw"]:
		if body.has_meta(meta):body.remove_meta(meta)
	if body==world.player:
		if is_instance_valid(luna_ice_visual):luna_ice_visual.hide();luna_ice_visual.queue_free();luna_ice_visual=null
		world.girl.reset_motion()
	else:body.frozen=0.;body.previous=body.global_position;body.model.reset_motion()
func _hydro(body:Node3D,seconds:float):
	if body.has_meta("alchemy_ice_active") or (not _hero(body) and body.frozen>0.):return
	var s:Dictionary=state.get(body.get_instance_id(),{})
	if s.has("burn_remaining") or (not _hero(body) and body.burned>0.):
		if not s.is_empty():_finish_burn(body,s);_finish_chill(body,s)
		if not _hero(body):body.burned=0.;body.burn_smoke.clear_smoke()
		else:_clear_hero_smoke(body)
		gameplay.water_spell._new_splash(body.global_position+Vector3.UP*.27*_size(body),Vector3.UP)
		return
	_start_wet(body,seconds)
func _start_wet(body:Node3D,seconds:float):
	var s:=_binding(body);_finish_chill(body,s)
	s.wet_remaining=maxf(float(s.get("wet_remaining",0.)),seconds)
	if not is_instance_valid(s.get("wet_art")):
		var art:=preload("res://mechanics/alchemy_wet_art_3d.gd").new();body.add_child(art);art.setup(gameplay,body);s.wet_art=art
	body.set_meta("alchemy_wet_active",true)
	s.wet_art.present(float(s.wet_remaining),0.)
	if not _hero(body):body.pursuit.clear()
func _finish_wet(body:Node3D,s:Dictionary):
	if is_instance_valid(s.get("wet_art")):s.wet_art.hide();s.wet_art.queue_free()
	s.erase("wet_art");s.erase("wet_remaining")
	if is_instance_valid(body) and body.has_meta("alchemy_wet_active"):body.remove_meta("alchemy_wet_active")
func _finish_burn(body:Node3D,s:Dictionary):
	if is_instance_valid(body):
		if body.has_meta("alchemy_burn_active"):body.remove_meta("alchemy_burn_active")
		if body.has_meta("alchemy_burn_extend"):body.remove_meta("alchemy_burn_extend")
	s.erase("burn_remaining")
func tick(dt:float):
	if dt<=0.:return
	world_haste_remaining=maxf(0.,world_haste_remaining-dt)
	bind_pockets();_step_shift_visuals(dt);puddles.tick(gameplay.world_clock.sim_delta(dt));_step_flights(gameplay.world_clock.sim_delta(dt));roots.tick(dt);item_glow.tick(dt);cold_surfaces.tick(gameplay.world_clock.sim_delta(dt));electro.tick(gameplay.world_clock.sim_delta(dt));mist.tick(gameplay.world_clock.sim_delta(dt));magnet.begin_tick();garden.tick(gameplay.world_clock.sim_delta(dt));supports.tick(gameplay.world_clock.sim_delta(dt));ghost.tick(dt);sink.tick(dt)
	for key in state.keys():
		var s:Dictionary=state[key];var body:Node3D=s.body
		if not is_instance_valid(body):state.erase(key);continue
		if not _alive(body):
			if _body_dead(body):
				if body==world.player:world_haste_remaining=0.
				_finish_burn(body,s);_finish_tempo(s);_finish_sleep(body,s);_finish_social(body,s);_finish_energy(body,s);_finish_glow(body,s);_finish_wet(body,s);_finish_chill(body,s);_finish_ice(body,s);electro._clear(body,s);_finish_stone(body,s);_finish_glide(body,s);_finish_jet(body,s);_finish_angel(body,s);_finish_magnet(body,s);_set_titan(body,false)
				if s.regen<=0. and not s.has("baseline"):state.erase(key)
			continue
		var pace:float=dt*world.hero_pace(body) if _hero(body) else dt*body.time_pace
		electro.advance_body(body,s,pace)
		if s.has("magnet_remaining"):
			s.magnet_remaining=maxf(0.,float(s.magnet_remaining)-pace)
			if s.magnet_remaining<=.00001:_finish_magnet(body,s)
			else:_present_magnet(body,s);magnet.pull(body,gameplay.world_clock.sim_delta(dt))
		if s.has("angel_remaining"):
			s.angel_remaining=maxf(0.,float(s.angel_remaining)-pace)
			if s.angel_remaining<=.00001:_finish_angel(body,s)
			else:_present_angel(body,s)
		if s.has("jet_remaining"):
			s.jet_remaining=maxf(0.,float(s.jet_remaining)-pace)
			if s.jet_remaining<=.00001:_finish_jet(body,s)
			else:_present_jet(body,s,pace)
		if s.has("glide_remaining"):
			s.glide_remaining=maxf(0.,float(s.glide_remaining)-pace)
			if s.glide_remaining<=.00001:_finish_glide(body,s)
			else:_present_glide(body,s)
		if s.has("stone_remaining"):
			s.stone_remaining=maxf(0.,float(s.stone_remaining)-pace)
			if s.stone_remaining<=.00001:_finish_stone(body,s)
			else:_present_stone(body,s)
		if s.has("ice_remaining") and body.has_meta("alchemy_ice_thaw"):_finish_ice(body,s)
		if s.has("ice_remaining"):
			if body.has_meta("alchemy_ice_extend"):
				s.ice_remaining=maxf(float(s.ice_remaining),float(body.get_meta("alchemy_ice_extend")));body.remove_meta("alchemy_ice_extend")
			s.ice_remaining=maxf(0.,float(s.ice_remaining)-pace)
			if s.ice_remaining<=.00001:_finish_ice(body,s)
			elif body==world.player:
				body.set_meta("alchemy_ice_remaining",s.ice_remaining)
				if is_instance_valid(luna_ice_visual):luna_ice_visual.sync(pace)
			else:body.frozen=s.ice_remaining
		if s.has("chill_remaining"):
			s.chill_remaining=maxf(0.,float(s.chill_remaining)-pace)
			if s.chill_remaining<=.00001 or (not _hero(body) and (body.frozen>0. or body.burned>0.)):_finish_chill(body,s)
		if s.has("wet_remaining"):
			s.wet_remaining=maxf(0.,float(s.wet_remaining)-pace)
			if s.wet_remaining<=.00001 or (not _hero(body) and body.frozen>0.):_finish_wet(body,s)
			elif is_instance_valid(s.wet_art):s.wet_art.present(float(s.wet_remaining),pace)
		if s.has("glow_remaining"):
			s.glow_remaining=maxf(0.,float(s.glow_remaining)-pace)
			if s.glow_remaining<=.00001:_finish_glow(body,s)
			elif is_instance_valid(s.glow_light):s.glow_light.omni_range=_glow_radius(body)
		if s.has("energy_remaining"):
			s.energy_remaining=maxf(0.,float(s.energy_remaining)-pace)
			if s.energy_remaining<=.00001:_finish_energy(body,s)
		if s.has("sleep_remaining"):
			s.sleep_remaining=maxf(0.,float(s.sleep_remaining)-pace)
			if s.sleep_remaining<=.00001:_finish_sleep(body,s)
		if s.has("social_remaining"):
			s.social_remaining=maxf(0.,float(s.social_remaining)-pace)
			if s.social_remaining<=.00001:_finish_social(body,s)
		var regen:float=s.regen;s.regen=maxf(0.,regen-pace);var restored:=ceili(regen)-ceili(s.regen)
		if restored>0:_heal(body,restored)
		if s.has("tempo"):
			var clock:float=gameplay.world_clock.luna_base_delta(dt) if body==world.player else gameplay.world_clock.sim_delta(dt)
			s.tempo=maxf(0.,float(s.tempo)-clock)
			if s.tempo<=.00001:_finish_tempo(s)
			elif is_instance_valid(s.tempo_art):s.tempo_art.present(_size(body),dt)
		if s.has("burn_remaining"):
			if _in_water(body):_finish_burn(body,s)
			else:
				if body.has_meta("alchemy_burn_extend"):
					s.burn_remaining=maxf(float(s.burn_remaining),float(body.get_meta("alchemy_burn_extend")));body.remove_meta("alchemy_burn_extend")
				var previous:float=s.burn_remaining;s.burn_remaining=maxf(0.,previous-pace)
				var ticks:=ceili(previous-.00001)-ceili(float(s.burn_remaining)-.00001)
				if ticks>0:
					if _hero(body):
						var hero:RefCounted=_hero_state(body);hero.health=maxf(0.,hero.health-float(ticks*2))
					else:body.damage(ticks*2)
				if s.burn_remaining<=.00001 or not _alive(body):_finish_burn(body,s)
		if s.has("baseline"):
			# An explicit external edit or portal change takes precedence over
			# the temporary dose and is not later overwritten by its expiry.
			if absf(_goal(body)-float(s.expected))>.01 and s.remaining>0.:
				body.remove_meta("alchemy_size_active");_set_titan(body,false);_forget_size(s)
			else:
				s.remaining=maxf(0.,float(s.remaining)-pace)
				if s.remaining<=0.:_set_titan(body,false)
				if s.remaining<=0. and _can_resize(body,float(s.baseline)):
					_set_goal(body,float(s.baseline));s.expected=s.baseline
					if absf(_size(body)-float(s.baseline))<.003:body.remove_meta("alchemy_size_active");_forget_size(s)
		if s.regen<=0. and not s.has("baseline") and not s.has("tempo") and not s.has("burn_remaining") and not s.has("sleep_remaining") and not s.has("social_remaining") and not s.has("energy_remaining") and not s.has("glow_remaining") and not s.has("wet_remaining") and not s.has("chill_remaining") and not s.has("ice_remaining") and not s.has("charge") and not s.has("stone_remaining") and not s.has("glide_remaining") and not s.has("jet_remaining") and not s.has("angel_remaining") and not s.has("magnet_remaining"):state.erase(key)
func _forget_size(s:Dictionary):
	for k in ["baseline","remaining","mode","expected"]:s.erase(k)

# Lumo is a real local source attached to the physical carrier. The
# authored plate and cel bodies use the same world-local source field.
func _glow_radius(body:Node3D)->float:return 100.*Stage.UNIT*_size(body)
func _start_glow(body:Node3D,seconds:float):
	var s:=_binding(body);s.glow_remaining=maxf(float(s.get("glow_remaining",0.)),seconds)
	if not is_instance_valid(s.get("glow_light")):
		var light:=OmniLight3D.new();light.name="LumoLocalLight";light.light_color=Color("#ffe7aa");light.light_energy=.9;light.omni_attenuation=1.6;light.shadow_enabled=false;body.add_child(light);s.glow_light=light
	s.glow_light.position=Vector3.UP*.40*_size(body);s.glow_light.omni_range=_glow_radius(body);body.set_meta("alchemy_glow_active",true)
func _finish_glow(body:Node3D,s:Dictionary):
	if is_instance_valid(s.get("glow_light")):
		s.glow_light.hide();s.glow_light.queue_free()
	s.erase("glow_light");s.erase("glow_remaining")
	if is_instance_valid(body) and body.has_meta("alchemy_glow_active"):body.remove_meta("alchemy_glow_active")
func glow_sources()->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for s:Dictionary in state.values():
		var body:Node3D=s.get("body")
		if not s.has("glow_remaining") or not is_instance_valid(body) or not body.is_visible_in_tree() or not is_instance_valid(s.get("glow_light")):continue
		if (_body_dead(body) or (world.player_outside if body==world.player else world.hero_in_transit(body))) if _hero(body) else (body.stored or not bool(body.get_parameter("alive"))):continue
		var power:=smoothstep(0.,.30,float(s.glow_remaining))*.9
		s.glow_light.light_energy=power;s.glow_light.position=Vector3.UP*.40*_size(body)
		out.append({"point":body.global_position,"radius":_glow_radius(body),"power":power})
	out.append_array(item_glow.sources())
	return out
