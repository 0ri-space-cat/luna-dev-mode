extends Node3D
## Explicit 3D adapters for the approved F6 UI. Presentation comes from
## HybridHUD (original source), fox state from the real shared EntityRecord,
## all gameplay targeting and contacts from 3D physics queries.
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
const FoxBody=preload("res://mechanics/fox_body.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const IceGround=preload("res://mechanics/ice_ground_3d.gd")
const IcePrison=preload("res://mechanics/ice_prison_3d.gd")
const WorldClock=preload("res://mechanics/world_clock_3d.gd")
const Rain=preload("res://mechanics/color_rain.gd")
const FX=preload("res://mechanics/spatial_fx.gd")
const Stance=preload("res://mechanics/element_stance_3d.gd")
const LoveFX=preload("res://mechanics/element_love_3d.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const PortalPair=preload("res://mechanics/portal_pair_3d.gd")
const Grip=preload("res://tools3d/tool_grip.gd")
const Params=preload("res://scripts/skeleton/entity_parameters_2d.gd")
const PAINT_COLORS:=["#e2647b","#e99b69","#eac866","#a3c963","#69c183","#61c5b7","#8dbfff","#718ee2","#ac83e4","#e18fc5","#e2647b"]
const GRAVITY_STRENGTHS:=[1.,.5,.25,1.5,0.,5.]
const SPELL_COST={0:10.,1:8.,2:12.,3:6.,6:18.,7:16.,8:10.,10:24.,12:8.,13:10.,14:10.,15:9.}
const SPELL_COOLDOWN={0:1.,1:1.,2:1.5,3:.8,6:5.,7:6.,8:8.,10:2.,12:.55,13:1.,14:1.,15:1.2}
const STREAM_COST={0:21.,1:18.,2:24.,3:16.,12:18.,13:20.,14:19.,15:18.}
const REACH:=3.1
const SPELL_REACH:=4.0
# Short free-flying elemental missiles are readable without changing
# the held beam, critter hops, wind vortex or hidden signal timing.
const SHORT_MISSILE_SPEED:Dictionary={0:7.,1:5.2,2:13.}
const BODY_MASK:=1|4|8
const PICK_MASK:=1|4
var world:Node3D
var tama_runtime:Node
var camera_runtime:Node
var rift_camera:Node3D
var ice_ground:Node3D
var ice_prisons:Dictionary={}
var ice_paint_previous:=Vector3.INF
var world_clock:=WorldClock.new()
var _clock_hack_lease:Dictionary={}
var hud:CanvasLayer
var dialogue:Node
var portals:Node3D
var foxes:Dictionary={}
# Fixed authored startup witness, not inferred from the current roster.
var profile_authored_fauna:Dictionary={}
var profile_authored_ordinary:Dictionary={}
var profile_deleted_authored:Dictionary={}
var serial:=0
var fox_face_variant:=2
var fox_body_variant:=3
var active_tool:="wand"
var spell:=Magic.EARTH
var mana:=100.
var _unbound_luna_state:=preload("res://mechanics/luna_body_runtime_3d.gd").new()
func _luna_body_state()->RefCounted:
	return world.active_luna_state() if is_instance_valid(world) else _unbound_luna_state
var health:float:
	get:return _luna_body_state().health
	set(value):_luna_body_state().health=value
var max_health:float:
	get:return _luna_body_state().max_health
	set(value):_luna_body_state().max_health=value
var stamina:=100.
var gravity_index:=0
var gravity_groups:Dictionary={"AFFECTS_LUNA":true,"AFFECTS_CREATURES":true,"AFFECTS_OBJECTS":true}
var luna_gravity:float:
	get:return _luna_body_state().gravity_scale
	set(value):_luna_body_state().gravity_scale=value
var luna_speed:float:
	get:return _luna_body_state().speed
	set(value):_luna_body_state().speed=value
var mouse_pos:=Vector2.ZERO
var click_goal:=Vector3.INF
var click_run:=false
var last_click:=Vector3.INF
var last_click_time:=-10.
var cast_button:=false
var cast_age:=0.
var cast_id:=-1
var magic_stance:MeshInstance3D
var love_stance:Node3D
var love_variant:=0
var magic_held:=false
var pending_spell:=-1
var pending_delay:=0.
var pending_aim:=Vector3.INF
var cast_channel:=false
var channel_pulse:=0.
var cooldowns:Dictionary={}
var lightning_contact_fx:Node3D
var projectiles:Array[Dictionary]=[]
var hidden_hack:Node3D
var temporal_wand:Node3D
var world_history:Node
var time_echo:Node3D
var time_forward:Node
var luna_nap:RefCounted
var phantom_wand:Node3D
var illusion_wand:Node3D
var script_recovery:Node
var supernova:Node3D
var spatial_wand:Node3D
var slap:Node
var channel_fx:Node3D
var pull_target:RigidBody3D
var pull_held:=false
var reverse_pull_threshold:=3.0
var pull_reverse:=false
var _pull_latched:=false
var _pull_age:=0.
var _upper_pull:Dictionary={}
var _pull_reset_id:=-1
var _gravity_gun_editor:WeakRef
var _gravity_gun_editor_wand:=""
var _gravity_gun_editor_reset:=-1
var pull_fx:Node3D
var grip=Grip.new()
var held_mesh:Node3D
var held_name:=""
var tool_show:=0.
var tool_blend:=0.
var tool_aim:=Vector3.FORWARD
var capsule:RigidBody3D
var capsule_flight:Dictionary={}
var physics_clock:=0.
var capsule_node:Node3D
var remote_target:=""
var remote_printer:Node
var last_spell_contact:=""
var releases:=0
var rejected_edits:=0
var inventory:Node3D
var pockets:Node3D
var alchemy:Node3D
var door_runtime:Node3D
var module_bank:RefCounted
var scanner:Node
var stamp_runtime:Node3D
var notebook:Node
var catalog:Node
var prism:Node
var flute:Node
var self_hack:Node
var direct_hack:Node
var wands:Node
var eye_hold:=false
var eyes:Node
var fx_nodes:Array[Node3D]=[]
var hand_carry:Node3D
var ride:Node3D
var earth_spell:Node3D
var water_spell:Node3D
var flora_spell:Node3D
func elemental_service(id:int)->Node3D:
	match id:
		Magic.EARTH:return earth_spell
		Magic.WATER:return water_spell
		Magic.FLORA:return flora_spell
	return null
func setup(owner:Node3D):
	world=owner
	world_clock.install(not world.profile_staging)
	earth_spell=preload("res://mechanics/earth_spell_3d.gd").new();add_child(earth_spell);earth_spell.setup(self)
	water_spell=preload("res://mechanics/water_spell_3d.gd").new();add_child(water_spell);water_spell.setup(self)
	flora_spell=preload("res://mechanics/flora_spell_3d.gd").new();add_child(flora_spell);flora_spell.setup(self)
	world_history=preload("res://mechanics/world_history_3d.gd").new();add_child(world_history);world_history.setup(self)
	time_echo=preload("res://mechanics/time_echo_3d.gd").new();add_child(time_echo);time_echo.setup(self)
	script_recovery=preload("res://mechanics/instability_budget_3d.gd").new();add_child(script_recovery);script_recovery.setup(self)
	supernova=preload("res://mechanics/supernova_3d.gd").new();add_child(supernova);supernova.setup(self)
	temporal_wand=preload("res://mechanics/temporal_wand_3d.gd").new();add_child(temporal_wand);temporal_wand.setup(world,self)
	illusion_wand=preload("res://mechanics/illusion_wand_3d.gd").new();add_child(illusion_wand);illusion_wand.setup(self)
	phantom_wand=preload("res://mechanics/phantom_wand_3d.gd").new();add_child(phantom_wand);phantom_wand.setup(self)
	hidden_hack=preload("res://mechanics/hidden_hack_3d.gd").new();add_child(hidden_hack);hidden_hack.setup(self)
	spatial_wand=preload("res://mechanics/spatial_wand_3d.gd").new();add_child(spatial_wand);spatial_wand.setup(self)
	slap=preload("res://mechanics/meadow_slap_3d.gd").new();add_child(slap);slap.setup(world,self)
	name="SpatialMechanics"
	portals=PortalPair.new();add_child(portals);portals.setup(world,self)
	magic_stance=Stance.new();add_child(magic_stance)
	love_stance=LoveFX.new();add_child(love_stance);love_stance.setup_art(world.camera)
	if world.has_signal("magic_landed"):world.magic_landed.connect(love_stance.on_magic_landed)
	ice_ground=IceGround.new();ice_ground.name="IceGroundEffects";add_child(ice_ground)
	var source:=load("res://ui/hybrid_hud.gd")
	if source!=null:
		hud=source.new()
		hud.world_clock=world_clock
		hud.script_recovery=script_recovery
		world.add_child(hud)
		hud.tool_selected.connect(select_tool)
		hud.spell_selected.connect(select_spell)
		hud.hack_commit.connect(apply_hack)
		hud.hack_copy.connect(copy_entity)
		hud.hack_delete.connect(delete_entity)
		hud.remote_action.connect(remote_action)
		hud.compass_changed.connect(set_gravity_index)
		hud.hud_action.connect(handle_hud_action)
		hud.utility_artifacts.portals=portals
		hud.set_spell_slots(Magic.STARTER_ELEMENTS.duplicate())
	else:push_error("HybridHUD not installed")
	inventory=preload("res://mechanics/artifact_custody_3d.gd").new();add_child(inventory);inventory.setup(world,self)
	wands=preload("res://mechanics/wand_pair_3d.gd").new();add_child(wands);wands.setup(world,self)
	self_hack=preload("res://mechanics/self_hack_3d.gd").new();add_child(self_hack);self_hack.setup(self)
	direct_hack=preload("res://mechanics/direct_hack_3d.gd").new();add_child(direct_hack);direct_hack.setup(self)
	pockets=preload("res://mechanics/pocket_consumables_3d.gd").new();add_child(pockets);pockets.setup(world,self)
	door_runtime=preload("res://mechanics/door_runtime_3d.gd").new();add_child(door_runtime);door_runtime.setup(self)
	eyes=preload("res://mechanics/closed_eyes_3d.gd").new();add_child(eyes);eyes.setup(world,self)
	camera_runtime=preload("res://mechanics/camera_runtime_3d.gd").new();add_child(camera_runtime);camera_runtime.setup(self)
	rift_camera=preload("res://mechanics/rift_camera_3d.gd").new();add_child(rift_camera);rift_camera.setup(self)
	module_bank=preload("res://mechanics/module_bank_3d.gd").new();module_bank.setup(self)
	scanner=preload("res://mechanics/scanner_runtime_3d.gd").new();add_child(scanner);scanner.setup(self,module_bank)
	stamp_runtime=preload("res://mechanics/stamp_runtime_3d.gd").new();add_child(stamp_runtime);stamp_runtime.setup(self,module_bank)
	catalog=preload("res://mechanics/catalog_runtime_3d.gd").new();add_child(catalog);catalog.setup(self,module_bank)
	prism=preload("res://mechanics/prism_runtime_3d.gd").new();add_child(prism);prism.setup(self)
	flute=preload("res://mechanics/flute_runtime_3d.gd").new();add_child(flute);flute.setup(self)
	tama_runtime=preload("res://mechanics/tamagotchi_runtime_3d.gd").new();add_child(tama_runtime);tama_runtime.setup(self)
	alchemy=preload("res://mechanics/alchemy_3d.gd").new();add_child(alchemy);alchemy.setup(self)
	remote_printer=preload("res://mechanics/remote_printer_3d.gd").new();add_child(remote_printer);remote_printer.setup(self)
	notebook=preload("res://mechanics/notebook_runtime_3d.gd").new();add_child(notebook);notebook.setup(self)
	hand_carry=preload("res://mechanics/hand_carry_3d.gd").new();add_child(hand_carry);hand_carry.setup(self)
	ride=preload("res://mechanics/ride_3d.gd").new();add_child(ride);ride.setup(self)
	time_forward=preload("res://mechanics/time_forward_3d.gd").new();add_child(time_forward);time_forward.setup(self)
	luna_nap=preload("res://mechanics/luna_nap_3d.gd").new();luna_nap.setup(self)
	dialogue=preload("res://mechanics/dialogue_runtime_3d.gd").new();add_child(dialogue);dialogue.setup(self)
	# Place the fox beside, not underneath, Luna, on real playable ground.
	spawn_fox(world.start_pos+Vector3(1.05,.0,-1.10),{"rideable":true})
	spawn_fox(world.start_pos+Vector3(-1.35,0.,-.50),{},FoxBody.COLOR_ORIGINAL,-1.,"turtle")
	for i in 12:
		var angle:=PI*.20+i*TAU/12.
		var p:Vector3=world.start_pos+Vector3(cos(angle),0.,sin(angle))*1.65
		var donor:=spawn_fox(p,{},FoxBody.COLOR_ORIGINAL,-1.,"axolotl")
		if is_instance_valid(donor):module_bank.seed_authored_axolotl(donor);break
	if world.meadow_cat_enabled:
		for i in 12:
			var angle:=PI*.12+TAU*float(i)/12.
			var point:Vector3=world.start_pos+Vector3(cos(angle),0.,sin(angle))*1.15
			if is_instance_valid(spawn_fox(point,{},FoxBody.COLOR_ORIGINAL,-1.,"cat")):break
	for id:String in foxes:
		var actual:RigidBody3D=foxes[id]
		profile_authored_fauna[id]=actual.species
		if actual.record.get_components().is_empty():profile_authored_ordinary[id]=true
func _exit_tree():
	world_clock.dispose()

func begin_world_tick(real_dt:float):
	if is_instance_valid(time_forward):time_forward.pre_tick()
	if is_instance_valid(alchemy):alchemy.configure_clock()
	world_clock.begin_tick(real_dt)
	if is_instance_valid(notebook):notebook.advance(world_clock.sim_delta(real_dt))
	if is_instance_valid(luna_nap):luna_nap.pre_tick(world_clock.luna_delta(real_dt))
	if is_instance_valid(inventory):inventory.sync_field()
	if is_instance_valid(pockets):pockets.sync_field(world_clock.sim_delta(real_dt))
	if is_instance_valid(hand_carry):hand_carry.advance(real_dt)
	if is_instance_valid(ride):ride.tick_pending(real_dt)
	for body:RigidBody3D in foxes.values():
		if is_instance_valid(body):body.set_time_pace(world_clock.simulation_scale()*(alchemy.local_scale(body) if is_instance_valid(alchemy) else 1.))

func _hourglass_spec()->Dictionary:
	var fields:Array[Dictionary]=[{"id":"AFFECTS_LUNA","label":"AFFECTS_LUNA","caption_ru":"Влияет на Луну","kind":"bool","value":world_clock.affects_luna}]
	var portrait:Texture2D=hud.tool_preview_texture("hourglass") if is_instance_valid(hud) else null
	if portrait==null:portrait=preload("res://assets/meadows_slice/ui/tools/showcase/hourglass.webp")
	return {"title":"Песочные часы","portrait":portrait,"tabs":{"Физика":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true}

func spawn_fox(at:Vector3,params:Dictionary={},paint:=FoxBody.COLOR_ORIGINAL,hue:float=-1.,species:="fox")->RigidBody3D:
	var base:=floor_point(at)
	if not base.is_finite():return null
	serial+=1
	var id:="MEADOWS_FOX" if serial==1 and species=="fox" else "MEADOWS_%s_%d"%[species.to_upper(),serial]
	var body:=FoxBody.new()
	body.name=id
	body.setup(id,world.player,params,species)
	add_child(body)
	body.set_time_pace(world_clock.simulation_scale())
	body.global_position=base+Vector3.UP*.08
	if not body.can_place(body.global_position,body.size_current):
		body.queue_free()
		return null
	if is_instance_valid(script_recovery) and not script_recovery.permit_population_spawn():
		body.queue_free();serial-=1
		return null
	body.paint_color=paint if hue>=0. else body.original_color;body.remote_hue=hue
	if hue>=0.:body.model.set_fur_color(paint)
	body.set_body_style(fox_body_variant)
	body.model.set_face_variant(fox_face_variant)
	foxes[id]=body
	return body
func cycle_fox_face():
	var order:=[0,1,2,4,5]
	fox_face_variant=order[posmod(order.find(fox_face_variant)+1,order.size())]
	for body in foxes.values():
		if is_instance_valid(body):body.model.set_face_variant(fox_face_variant)

func cycle_fox_body():
	fox_body_variant=posmod(fox_body_variant+1,5)
	for body in foxes.values():
		if is_instance_valid(body):body.set_body_style(fox_body_variant)

func floor_point(at:Vector3)->Vector3:
	# Bounded real stage only, never pick the original artwork plane.
	if not at.is_finite():return Vector3.INF
	var p:Vector3=at
	p.y=world.stage.height_at(Vector2(p.x,p.z),-4.)
	if p.y< -3. or not world.stage.is_walkable(p):return Vector3.INF
	return p
func tool_is_carried(id:String)->bool:return inventory.carried(id) if is_instance_valid(inventory) else id in Tools.IDS
func select_tool(id:String):
	if is_instance_valid(time_forward) and time_forward.active():return
	if is_instance_valid(luna_nap) and luna_nap.active():return
	if is_instance_valid(world.player) and world.player.has_meta("alchemy_ice_active"):return
	if id not in Tools.IDS or not tool_is_carried(id):return
	if id!="remote" and is_instance_valid(remote_printer) and remote_printer.busy():remote_printer.cancel()
	if is_instance_valid(pockets):pockets.deselect()
	active_tool=id
	cancel_pointer()
	if id not in ["wand","remote","gravity-gun","compass","tamagotchi"]:show_tool(world.player.global_position+world.girl.global_basis.z)
	if is_instance_valid(hud):hud.select_tool(id)
func select_spell(id:int):
	if not is_instance_valid(wands):return
	if id!=spell and cast_button:cancel_pointer()
	wands.choose_spell(id)
func set_gravity_index(idx:int):
	gravity_index=clampi(idx,0,GRAVITY_STRENGTHS.size()-1)
	if is_instance_valid(hud):hud.set_gravity_index(gravity_index)
	if active_tool=="compass":show_tool(world.player.global_position+world.girl.global_basis.z)
func gravity_for(group:String)->float:
	return float(GRAVITY_STRENGTHS[gravity_index]) if gravity_groups.get(group,false) and is_instance_valid(hud) and hud.tool_is_carried("compass") else 1.
func modal()->bool:return (is_instance_valid(dialogue) and dialogue.active()) or (is_instance_valid(hud) and hud.is_modal_open())
func cursor_ray(screen:Vector2,mask:int=PICK_MASK)->Dictionary:
	if not screen.is_finite():return {}
	var p:Vector3=world.camera.project_ray_origin(screen)
	var direction:Vector3=world.camera.project_ray_normal(screen)
	var req:=PhysicsRayQueryParameters3D.create(p,p+direction*70.,mask)
	req.exclude=[world.player.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(req)
func aim_point(screen:Vector2)->Vector3:
	if not screen.is_finite():return world.player.global_position
	var hit:=cursor_ray(screen)
	if not hit.is_empty():return hit.position
	var ray:Vector3=world.camera.project_ray_normal(screen)
	var origin:Vector3=world.camera.project_ray_origin(screen)
	if absf(ray.y)<.001:return origin+ray*10.
	var dist:=maxf(0.,-origin.y/ray.y)
	return origin+ray*dist
# Same visible solid/crown contact for the cursor and travelling HACK.
func hack_scene_ray(screen:Vector2)->Dictionary:
	if not screen.is_finite():return {}
	var origin:Vector3=world.camera.project_ray_origin(screen)
	var ray:=PhysicsRayQueryParameters3D.create(origin,origin+world.camera.project_ray_normal(screen)*70.,1|2|4|16)
	ray.exclude=[world.player.get_rid()];ray.collide_with_areas=true
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.collider is Area3D and registered_hack_tree(hit.collider.get_parent()):hit.collider=hit.collider.get_parent()
	return hit
func spell_aim(screen:Vector2)->Vector3:
	var hack_aim:bool=(cast_id if cast_button else spell)==11
	var hit:=hack_scene_ray(screen) if hack_aim else cursor_ray(screen)
	if not hit.is_empty() and (hit.collider is FoxBody or (hack_aim and (registered_hack_clone(hit.collider) or registered_hack_tree(hit.collider))) or (hit.normal as Vector3).y<.60 or not world.player.is_on_floor()):
		return hit.position
	# Ice may deliberately be aimed at visible ground, using the existing
	# cursor (no new modifier). Upward/horizontal targeting remains intact:
	# the lower part of Luna's projected silhouette is a natural floor zone.
	if (cast_id if cast_button else spell) in [1,Magic.EARTH] and ice_ground.terrain_contact(hit):
		var player_at:Vector3=world.player.global_position
		var point:Vector3=hit.position
		var low:Vector2=world.camera.unproject_position(player_at+Vector3.UP*.25*world.physical_size)
		var middle:Vector2=world.camera.unproject_position(player_at+Vector3.UP*.59*world.physical_size)
		var distance:=Vector2(point.x-player_at.x,point.z-player_at.z).length()
		if distance>.50*world.physical_size and distance<=SPELL_REACH+.15 and (screen.y>=low.y or (distance<1.35*world.physical_size and screen.y>=middle.y)):
			return point
	var ray:Vector3=world.camera.project_ray_normal(screen)
	var origin:Vector3=world.camera.project_ray_origin(screen)
	var height:float=world.player.global_position.y+.76*world.physical_size
	if absf(ray.y)<.001:return origin+ray*10.
	return origin+ray*maxf(0.,(height-origin.y)/ray.y)
func eyes_open()->bool:return not eye_hold and not (is_instance_valid(luna_nap) and luna_nap.active())
func target_fox(screen:Vector2)->RigidBody3D:
	if not eyes_open():return null
	var hit:=cursor_ray(screen)
	if not hit.is_empty() and hit.collider is FoxBody and not hit.collider.stored:
		var body:RigidBody3D=hit.collider
		if _near(body):return body
	return null
func _near(body:Node3D)->bool:
	if not is_instance_valid(body) or body.stored or body.earth_encased or body.portal_pending() or body.global_position.distance_to(world.player.global_position)>REACH*1.35:return false
	var q:=PhysicsRayQueryParameters3D.create(world.player.global_position+Vector3.UP*.43,body.global_position+Vector3.UP*.40,1|8)
	q.exclude=[world.player.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
# Ordinary wand interaction is genuinely adjacent. Other tools retain
# their original _near() reach; a physically travelling HACK can instead
# lease the actual contacted body at distance.
func ordinary_hack_target(screen:Vector2)->RigidBody3D:
	if not eyes_open():return null
	var hit:=cursor_ray(screen)
	if not hit.is_empty() and hit.collider is FoxBody and ordinary_hack_reachable(hit.collider):return hit.collider
	return null
func registered_hack_tree(body:Node)->bool:
	return is_instance_valid(body) and "entity_id" in body and world.maples.get(body.entity_id)==body
func registered_hack_clone(body:Node)->bool:
	return is_instance_valid(body) and "entity_id" in body and is_instance_valid(world.lake) and world.lake.clones.get(body.entity_id)==body
func ordinary_hack_reachable(body:Node3D)->bool:
	if body==world.player:return false
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_visible_in_tree():return false
	if body is FoxBody:
		if body.stored or body.portal_pending() or foxes.get(body.entity_id)!=body:return false
		if "earth_encased" in body and bool(body.earth_encased):return false
	elif registered_hack_clone(body):
		if body.portal_in_transit:return false
	elif body==world.canonical_luna and world.hero_state_for(body)!=null:
		if world.hero_in_transit(body) or world.canonical_luna_state.health<=0.:return false
	elif not registered_hack_tree(body):return false
	var p:Vector3=world.player.global_position
	var b:Vector3=body.global_position
	if (p.x>20.)!=(b.x>20.):return false
	var capsule:CapsuleShape3D=world.canonical_luna_state.collider_for(body).shape if body==world.canonical_luna else body.collider.shape
	var planar:=Vector3(b.x-p.x,0.,b.z-p.z)
	var hand:Vector3=p+Vector3.UP*.56*world.physical_size
	var source:Vector3=hand+planar.normalized()*minf(world.collider.shape.radius,planar.length())
	var nearest:=Vector3(b.x,clampf(source.y,b.y+capsule.radius,b.y+capsule.height-capsule.radius),b.z)
	# Measure air gap between real physical surfaces, not two entity pivots.
	# Preserve vertical reach: tall bodies beside Luna remain easy to hack.
	if maxf(0.,source.distance_to(nearest)-capsule.radius)>clampf(world.physical_size,.65,1.25):return false
	var query:=PhysicsRayQueryParameters3D.create(hand,nearest,1|8)
	query.exclude=[world.player.get_rid(),body.get_rid()]
	if not world.get_world_3d().direct_space_state.intersect_ray(query).is_empty():return false
	# Ordinary short-range gesture cannot bypass a ledge's vertical face
	# by seeing over it. The travelling HACK is allowed to fly above it.
	if absf(b.y-p.y)>.25*world.physical_size and planar.length()>.05:
		var low:float=minf(b.y,p.y)+.22*world.physical_size
		var step_ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,low,p.z),Vector3(b.x,low,b.z),1|8)
		step_ray.exclude=query.exclude
		if not world.get_world_3d().direct_space_state.intersect_ray(step_ray).is_empty():return false
	return true
func open_hack(body:RigidBody3D):
	if not direct_hack.authority() or not ordinary_hack_reachable(body) or not is_instance_valid(hud):return
	click_goal=Vector3.INF
	show_tool(body.global_position+Vector3.UP*.45)
	hud.show_hack(body.entity_id,body.target_schema(),world.camera.unproject_position(body.global_position+Vector3.UP*.65*body.size_current))
func _luna_spec()->Dictionary:return _hero_spec(world.player)
func _hero_spec(body:CharacterBody3D)->Dictionary:
	var state:RefCounted=world.hero_state_for(body)
	if state==null:return {}
	var params:=Params.new()
	var fields:Array[Dictionary]=[]
	for k:String in ["size","speed","gravity_scale"]:
		var f:Dictionary=params.get_spec("player",k)
		f["value"]={"size":state.physical_size,"speed":state.speed,"gravity_scale":state.gravity_scale}[k]
		if k=="size":f["min"]=.55;f["max"]=1.55
		# The actual 3D defaults include 1.25 speed and .55/1.55 size
		# bounds. A .02 rail would visually misreport them as 1.26/1.01.
		f["step"]=.01;f["decimal"]="%.2f"%float(f["value"])
		fields.append(f)
	var tabs:Dictionary={"Физика":fields}
	if body==world.canonical_luna and body!=world.player:
		var f:Dictionary=params.get_spec("player","control_source");f.value=world.lake.control_foundation.original_source;tabs["Разум"]=[f]
	return {"title":"Луна","tabs":tabs,"omit_empty_tabs":true,"can_copy":false,"can_delete":false}
func _compass_spec()->Dictionary:
	var fields:Array[Dictionary]=[]
	for k:String in gravity_groups:
		fields.append({"id":k,"label":k,"caption_ru":{"AFFECTS_LUNA":"Влияет на Луну","AFFECTS_CREATURES":"Влияет на существ","AFFECTS_OBJECTS":"Влияет на предметы"}[k],"kind":"bool","value":gravity_groups[k]})
	var portrait:Texture2D=hud.tool_preview_texture("compass") if is_instance_valid(hud) else null
	if portrait==null:portrait=preload("res://assets/meadows_slice/ui/tools/showcase/compass.webp")
	return {"title":"Гравитационный компас","portrait":portrait,"tabs":{"Физика":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true}
# Calendar edits use the same physical developer-wand permission as self-hack.
# While the editor owns the pause, recheck its exact physical wand and scene.
func clock_hack_valid()->bool:
	return not _clock_hack_lease.is_empty() and is_instance_valid(self_hack) and self_hack.authority() \
		and eyes_open() and not magic_held and not portals.player_transit.active() \
		and not camera_runtime.released_luna and not phantom_wand.active() and not door_runtime.busy() \
		and not world.stage.underlayer_visible and not ride.busy() and not hand_carry.busy() \
		and not pockets.selected() and not pockets.busy() and inventory.dragging_id.is_empty() and health>0. \
		and _clock_hack_lease.token==wands.hack_wand_token() \
		and _clock_hack_lease.stage==world.stage.get_instance_id() and _clock_hack_lease.reset==world.reset_count
func _open_clock_hack():
	if not is_instance_valid(self_hack) or not self_hack.controls() or ride.busy():return
	cancel_pointer();click_goal=Vector3.INF;click_run=false
	_clock_hack_lease={"token":wands.hack_wand_token(),"stage":world.stage.get_instance_id(),"reset":world.reset_count}
	var fields:Array[Dictionary]=[{"id":"TIME","kind":"time","value":hud.hud.clock_string()}]
	hud.show_clock_hack({"title":"Время суток","tabs":{"Время":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false})
func hud_hack_spec(id:String)->Dictionary:
	if id=="GAME_FRAME":
		var host:Node=world.shell_host
		if not is_instance_valid(host) or not host.frame_runtime.available():return {}
		return {"title":"Рамка игры","tabs":{"Общее":[{"id":"GAME_FRAME","label":"GAME_FRAME","kind":"bool","value":host.frame_runtime.solid}]},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true,"compact":true}
	if id.begins_with("ITEM_"):return pockets.hud_hack_spec(id)
	if id=="VITALS":
		var fields:Array[Dictionary]=[
			{"id":"max_health","label":"MAX_HEALTH","kind":"int","min":1,"max":200,"step":1,"value":int(max_health),"strict_integer":true},
			{"id":"MANA","kind":"int","min":0,"max":100,"step":1,"value":int(mana),"strict_integer":true},
			{"id":"STAMINA","kind":"int","min":0,"max":100,"step":1,"value":int(stamina),"strict_integer":true}]
		return {"title":"Характеристики","portrait":preload("res://assets/meadows_slice/ui/vitals/icons/health.webp"),"tabs":{"Общее":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true}
	var field:Dictionary={}
	var title:String=""
	var portrait:Texture2D
	if id=="PORTRAIT":
		# As in F6, the portrait is an interface projection of the same
		# player. PROFILE/hidden sensor fields belong to other mechanics.
		var spec:=_luna_spec()
		spec["portrait"]=hud.hud._portrait
		spec["hide_identity_actions"]=true
		return spec
	if id=="BACKPACK":
		var capacity:Dictionary={"id":"SLOT_CAPACITY","label":"SLOT_CAPACITY","kind":"int","min":0,"max":hud.hud.BAG_MAX,"step":1,"value":pockets.capacity,"decimal":str(pockets.capacity)}
		return {"title":"Рюкзак","portrait":hud.hud.art("inventory/backpack_closed"),"tabs":{"Ячейки":[capacity]},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true}
	match id:
		"HEALTH":title="Здоровье";portrait=preload("res://assets/meadows_slice/ui/vitals/icons/health.webp");field={"id":"max_health","label":"MAX_HEALTH","kind":"int","min":1,"max":200,"step":1,"value":int(max_health)}
		"MANA":title="Мана";portrait=preload("res://assets/meadows_slice/ui/vitals/icons/mana.webp");field={"id":"MANA","kind":"int","min":0,"max":100,"step":1,"value":int(mana)}
		"STAMINA":title="Выносливость";portrait=preload("res://assets/meadows_slice/ui/vitals/icons/stamina.webp");field={"id":"STAMINA","kind":"int","min":0,"max":100,"step":1,"value":int(stamina)}
		"MINIMAP":title="Мини-карта";portrait=hud.hud.map_art();field={"id":"ZOOM","kind":"int","min":0,"max":3,"step":1,"value":hud.hud.zoom_steps}
		_:return {}
	field["strict_integer"]=true
	var fields:Array[Dictionary]=[field]
	return {"title":title,"portrait":portrait,"tabs":{"Общее":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true}
func _commit_hud_hack(id:String,values:Dictionary)->bool:
	if not direct_hack.system_lease_valid(id):return false
	if values.is_empty():hud.close_hack();return true
	var spec:=hud_hack_spec(id)
	if spec.is_empty():return false
	var fields:Dictionary={}
	for f:Dictionary in spec.tabs["Общее"]:fields[f.id]=f
	var validated:Dictionary={}
	for key:String in values:
		if not fields.has(key):return false
		var f:Dictionary=fields[key];var v:Variant=values[key]
		if not (v is int or v is float) or not is_finite(float(v)) or float(v)!=floorf(float(v)) or float(v)<float(f.min) or float(v)>float(f.max):
			hud.editor.reject_value(key,"Введите целое число в допустимом диапазоне.");return false
		validated[key]=float(v)
	if validated.has("max_health"):max_health=validated.max_health;health=minf(health,max_health)
	if validated.has("MANA"):mana=validated.MANA
	if validated.has("STAMINA"):stamina=validated.STAMINA
	if validated.has("ZOOM"):hud.hud.zoom_steps=int(validated.ZOOM)
	hud.set_status([health,mana,stamina],[max_health,100.,100.])
	hud.close_hack();return true
# One physical player transaction for direct self-hack and the actual
# portrait projection. Validate the entire batch before a single mutation.
func _commit_luna_physics(values:Dictionary)->bool:
	var validated:Dictionary={}
	var p:=Params.new()
	for key:String in values:
		var k:=Params.storage_id(key)
		if k not in ["size","speed","gravity_scale"] or validated.has(k):return false
		var field:Dictionary=p.get_spec("player",k)
		var value:Variant=values[key]
		var lo:float=.55 if k=="size" else float(field.min)
		var hi:float=1.55 if k=="size" else float(field.max)
		if not (value is int or value is float) or not is_finite(float(value)) or float(value)<lo or float(value)>hi:
			hud.editor.reject_value(key,"Значение вне допустимого диапазона.");return false
		var c:Dictionary=p.normalize("player",k,value)
		if not c.get("ok",false):return false
		validated[k]=snappedf(float(value),.01)
	if validated.has("size"):
		if not world.set_body_size(float(validated.size)):
			hud.editor.reject_value("size","Недостаточно места для этого размера.");return false
	if validated.has("speed"):luna_speed=float(validated.speed)
	if validated.has("gravity_scale"):luna_gravity=float(validated.gravity_scale)
	hud.close_hack();return true
func _commit_passive_original(values:Dictionary)->bool:
	var b:CharacterBody3D=world.canonical_luna
	var st:RefCounted=world.hero_state_for(b)
	if b==world.player or st==null or world.hero_in_transit(b):return false
	var p:=Params.new();var v:Dictionary={}
	for key:String in values:
		var k:=Params.storage_id(key)
		if k not in ["size","speed","gravity_scale","control_source"] or v.has(k):return false
		var c:Dictionary=p.normalize("player",k,values[key])
		if not c.get("ok",false):return false
		if k=="size" and (float(c.value)<.55 or float(c.value)>1.55):return false
		v[k]=c.value
	if v.has("size") and float(v.size)>st.physical_size and not world._can_fit_hero_size(b,float(v.size)):return false
	if v.has("size"):st.size_goal=v.size
	if v.has("speed"):st.speed=v.speed
	if v.has("gravity_scale"):st.gravity_scale=v.gravity_scale
	if v.has("control_source"):world.lake.control_foundation.original_source=v.control_source
	hud.close_hack();return true
func apply_hack(id:String,values:Dictionary):
	if hidden_hack.owns_editor(id) and bool(hidden_hack.lease.get("self",false)):
		if hidden_hack.self_lease_valid():_commit_luna_physics(values)
		return
	if direct_hack.owns_editor(id) and bool(direct_hack.lease.get("self",false)):
		if direct_hack.self_lease_valid():_commit_luna_physics(values)
		return
	if id=="LUNA" and world.player!=world.canonical_luna:
		if direct_hack.owns_editor(id) and direct_hack.body_lease_valid(world.canonical_luna):_commit_passive_original(values)
		elif hidden_hack.owns_editor(id) and hidden_hack.lease_valid(world.canonical_luna) and not values.keys().any(func(k):return Params.storage_id(k)=="control_source"):_commit_passive_original(values)
		return
	if world.maples.has(id):
		var tree:Node3D=world.maples[id]
		var authorized:bool=hidden_hack.lease_valid(tree) if hidden_hack.owns_editor(id) else direct_hack.body_lease_valid(tree)
		if not authorized or not tree.apply_changes(values):hud.editor.reject_value("size","Недостаточно места или недопустимое значение.");return
		hud.close_hack();return
	if id.begins_with("ITEM_"):pockets.commit_hud_item(id,values);return
	if id=="BACKPACK":
		if not direct_hack.system_lease_valid(id):return
		if values.is_empty():hud.close_hack();return
		var n:Variant=values.get("SLOT_CAPACITY")
		if n is String:
			# The negative-capacity vortex is a different physical mechanic;
			# this port implements real nonnegative capacity only.
			var digits:String=n.trim_prefix("+")
			if not digits.is_valid_int() or digits.begins_with("-") or digits.length()>2:
				hud.editor.reject_value("SLOT_CAPACITY","Введите целое число от 0 до 60.");return
			n=digits.to_int()
		if values.size()!=1 or not (n is int or n is float) or not is_finite(float(n)) or float(n)!=floorf(float(n)) or float(n)<0. or float(n)>hud.hud.BAG_MAX or not pockets.set_capacity(int(n)):
			hud.editor.reject_value("SLOT_CAPACITY","Введите целое число от 0 до 60.");return
		hud.close_hack();return
	if id in ["VITALS","HEALTH","MANA","STAMINA","MINIMAP"]:_commit_hud_hack(id,values);return
	if id=="PLAYER_CURSOR":direct_hack.commit_cursor(values);return
	if id=="GAME_FRAME":
		if not direct_hack.system_lease_valid(id):return
		if values.is_empty():hud.close_hack();return
		if values.size()==1 and values.has("GAME_FRAME") and world.shell_host.frame_runtime.commit_solid(values.GAME_FRAME):hud.close_hack()
		return
	if id=="CLOCK":
		if not hud.clock_hack_open() or not clock_hack_valid():return
		if values.is_empty():hud.close_hack();return
		var minute:int=WorldClock.exact_time(values.get("TIME"))
		if values.size()!=1 or minute<0 or not world_clock.set_time_of_day(float(minute)):
			hud.editor.reject_value("TIME","Введите время в формате ЧЧ:ММ (00:00–23:59).")
			return
		hud.set_time(minute);world.daylight.present(0.);hud.close_hack();return
	if is_instance_valid(pockets) and pockets.owns(id):pockets.commit(id,values);return
	if id=="CAMERA":camera_runtime.commit(values);return
	if is_instance_valid(door_runtime) and door_runtime.owns(id):door_runtime.commit(id,values);return
	if is_instance_valid(wands) and wands.is_identity(id):
		wands.commit_other(id,values);return
	if id=="GRAVITY_GUN":
		if not hud.editor.visible or hud.editor.id!=id:return
		if not direct_hack.slot_lease_valid(id) and (not _gravity_gun_edit_allowed() or _gravity_gun_editor==null or _gravity_gun_editor.get_ref()!=inventory.records["gravity-gun"].body or _gravity_gun_editor_wand!=wands.hack_wand_token() or _gravity_gun_editor_reset!=world.reset_count):return
		if values.is_empty():hud.close_hack();return
		if values.size()!=1 or not set_reverse_pull_threshold(values.get("REVERSE_PULL_THRESHOLD")):
			hud.editor.reject_value("REVERSE_PULL_THRESHOLD","Допустимый порог: 0–10.");return
		_gravity_gun_editor=null;hud.close_hack();return
	if id=="HOURGLASS":
		if not direct_hack.utility_lease_valid(id):return
		if values.is_empty():hud.close_hack();return
		if values.size()!=1 or not values.has("AFFECTS_LUNA") or not values.AFFECTS_LUNA is bool:return
		world_clock.affects_luna=values.AFFECTS_LUNA
		hud.close_hack();return
	if is_instance_valid(world.lake) and world.lake.owns_clone(id):
		world.lake.apply_hack(id,values);return
	if id in ["LUNA","PORTRAIT"]:
		if not is_instance_valid(self_hack) or not self_hack.authority() or not hud.editor.visible or hud.editor.id!=id:return
		if id=="LUNA" and is_instance_valid(hidden_hack) and hidden_hack.owns_editor(id):
			if not hidden_hack.self_lease_valid():return
		elif not direct_hack.system_lease_valid(id):return
		_commit_luna_physics(values)
		return
	if id=="GRAVITY_COMPASS":
		if not direct_hack.utility_lease_valid(id):return
		for key:String in values:
			if not gravity_groups.has(key) or not values[key] is bool:return
		gravity_groups.merge(values,true);hud.close_hack();return
	var body:RigidBody3D=foxes.get(id)
	var leased:bool=is_instance_valid(hidden_hack) and hidden_hack.owns_editor(id)
	var direct_leased:bool=is_instance_valid(direct_hack) and direct_hack.owns_editor(id)
	var valid:bool=hidden_hack.lease_valid(body) if leased else direct_hack.body_lease_valid(body) if direct_leased else direct_hack.authority() and ordinary_hack_reachable(body)
	if not valid or not body.apply_changes(values):
		rejected_edits+=1
		if is_instance_valid(hud.editor):hud.editor.validation_error="Недостаточно места или недопустимое значение."
		return
	hud.close_hack()
	show_tool(body.global_position+Vector3.UP*.40)
func copy_entity(id:String):
	var b:RigidBody3D=foxes.get(id)
	if not direct_hack.authority() or not ordinary_hack_reachable(b) or b.in_stasis() or b.hand_carried or b.mounted:return
	for i in 10:
		var a:=float(i)*TAU/10.
		var target:Vector3=b.global_position+Vector3(cos(a),0.,sin(a))*(.65+b.size_current*.45)
		var new_body:=spawn_fox(target,b.record.parameters.duplicate(true),b.paint_color,b.remote_hue,b.species)
		if is_instance_valid(new_body):
			new_body.hp=b.hp
			# Ordinary successful editor Copy is a distinct physical provenance.
			new_body.set_meta(&"profile_spawn_origin","hack_copy")
			new_body.set_meta(&"profile_spawn_parent",b.entity_id)
			hud.close_hack();return
func delete_entity(id:String):
	var b:RigidBody3D=foxes.get(id)
	if not direct_hack.authority() or not ordinary_hack_reachable(b) or b.hand_carried or b.mounted:return
	if capsule==b:return
	if pull_target==b:release_pull()
	# A successful actual editor deletion of an authored identity creates
	# the only portable deletion witness for that fixed startup actor.
	if profile_authored_fauna.has(id):profile_deleted_authored[id]=b.species
	if not module_bank.retain_catalog_death(b):
		foxes.erase(id);b.queue_free()
	hud.close_hack()
func handle_hud_action(action:String):
	if is_instance_valid(time_forward) and time_forward.active():return
	if is_instance_valid(luna_nap) and luna_nap.active():return
	if action in ["PORTAL_SIZE_DEC","PORTAL_SIZE_INC"]:
		portals.adjust_aim(-1. if action=="PORTAL_SIZE_DEC" else 1.);return
	if action in ["CLOCK","PORTRAIT"]:return # ordinary HUD click never opens a hidden editor
func open_remote(body:RigidBody3D):
	if not tool_is_carried("remote") or not _near(body) or (is_instance_valid(remote_printer) and remote_printer.busy()):return
	remote_target=body.entity_id
	click_goal=Vector3.INF
	show_tool(body.global_position+Vector3.UP*.4)
	var portrait:String="res://fauna/"+body.species+"-portrait.png"
	var mask_path:String="res://fauna/"+body.species+"-mask.png"
	var art:Texture2D=load(portrait) if ResourceLoader.exists(portrait) else null
	var mask:Texture2D=load(mask_path) if ResourceLoader.exists(mask_path) else null
	hud.show_remote(body.entity_id,body.species_label,art,mask,body.remote_hue,body.species)
func remote_action(action:String,payload:Dictionary):
	if action=="appearance_applied":
		var body:RigidBody3D=foxes.get(str(payload.get("entity_id","")))
		if not _near(body):return
		var hue:=clampf(float(payload.get("hue",-1.)),-1.,1.)
		var target:Color=body.original_color
		if hue>=0.:
			var p:=hue*10.;var i:=mini(9,floori(p))
			target=Color(PAINT_COLORS[i]).lerp(Color(PAINT_COLORS[i+1]),p-i)
		var rain:=Rain.new(body,target,hue);add_child(rain)
	elif action=="spawn_selected" and is_instance_valid(remote_printer):
		remote_printer.begin_placement(str(payload.get("id","")))
# The F6 ground artifact owns this parameter, not Luna or the HUD.
func set_reverse_pull_threshold(value:Variant)->bool:
	if not (value is int or value is float) or not is_finite(float(value)) or float(value)<0. or float(value)>10.:return false
	reverse_pull_threshold=float(value);return true
func _utility_hack_allowed(id:String)->bool:
	return id in ["compass","hourglass","gravity-gun"] and self_hack.authority() and eyes_open() and not magic_held and not portals.player_transit.active() and not ride.busy() and not hand_carry.busy() and not camera_runtime.released_luna and not pockets.selected() and not pockets.busy() and inventory.dragging_id.is_empty() and wands._near_ground(id,inventory.REACH)
func _gravity_gun_edit_allowed()->bool:return _utility_hack_allowed("gravity-gun")
func _open_gravity_gun(screen:Vector2)->bool:
	if inventory.pointed_tool(screen)!="gravity-gun":return false
	if not _gravity_gun_edit_allowed():return true
	var b:RigidBody3D=inventory.records["gravity-gun"].body
	_gravity_gun_editor=weakref(b);_gravity_gun_editor_wand=wands.hack_wand_token();_gravity_gun_editor_reset=world.reset_count;cancel_pointer();click_goal=Vector3.INF;click_run=false;show_tool(b.global_position)
	hud.show_hack("GRAVITY_GUN",gravity_gun_spec(),screen)
	return true
func gravity_gun_spec()->Dictionary:
	var field:Dictionary={"id":"REVERSE_PULL_THRESHOLD","label":"REVERSE_PULL_THRESHOLD","caption_ru":"Порог обратной тяги","kind":"float","min":0.,"max":10.,"step":.1,"value":reverse_pull_threshold}
	return {"title":"Гравипушка","portrait":hud.tool_preview_texture("gravity-gun"),"tabs":{"Физика":[field]},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true}

func _pull_item_record(body:RigidBody3D)->Dictionary:
	# A physical bootstrap artifact or finite pocket item, never a clone
	# of its HUD icon. Active special custody (wand pair/address door)
	# is deliberately not part of this first common solver.
	if not is_instance_valid(body):return {}
	if body.has_meta("artifact_id"):
		var id:String=body.get_meta("artifact_id")
		var r:Dictionary=inventory.records.get(id,{})
		if id not in ["wand","wand-copy","luna-door","gravity-gun"] and not r.is_empty() and not r.carried and r.body==body:return r
	if body.has_meta("pocket_id"):
		var id:String=body.get_meta("pocket_id")
		var r:Dictionary=pockets.records.get(id,{})
		if not r.is_empty() and r.slot<0 and r.body==body and r.model.get_parent()==body:return r
	return {}
func _pull_point(body:RigidBody3D)->Vector3:
	return body.global_position+Vector3.UP*.33*body.size_current if body is FoxBody else body.global_position
func _pull_velocity(body:RigidBody3D)->Vector3:
	if body is FoxBody:return body.sim_velocity()
	var r:=_pull_item_record(body)
	return body.linear_velocity/maxf(.1,float(r.get("pace",1.)))
func _pull_force(body:RigidBody3D,force:Vector3):
	if body is FoxBody:body.sim_force(force);return
	var r:=_pull_item_record(body)
	if r.is_empty():return
	var pace:float=r.pace
	body.sleeping=false
	body.apply_central_force(force*pace*pace)
func _pull_impulse(body:RigidBody3D,impulse:Vector3):
	if body is FoxBody:body.sim_impulse(impulse);return
	var r:=_pull_item_record(body)
	if r.is_empty():return
	body.sleeping=false;body.apply_central_impulse(impulse*float(r.pace))
func _point_pull(screen:Vector2)->RigidBody3D:
	if not screen.is_finite() or not world.get_viewport().get_visible_rect().has_point(screen) or hud.is_pointer_over_ui(screen):return null
	var hit:=cursor_ray(screen)
	if not hit.is_empty() and hit.collider is RigidBody3D:
		var b:RigidBody3D=hit.collider
		if b is FoxBody or not _pull_item_record(b).is_empty():return b
	return null
func release_pull():
	if is_instance_valid(pull_target) and pull_target is FoxBody and not pull_reverse:pull_target.held=false
	pull_target=null;pull_held=false;pull_reverse=false;_pull_reset_id=-1;_pull_latched=false;_pull_age=0.;_upper_pull.clear()
	if is_instance_valid(pull_fx):pull_fx.queue_free()
	pull_fx=null
func _pull_body_allowed(body:RigidBody3D)->bool:
	if world.player.has_meta("alchemy_rooted") or not is_instance_valid(body) or body.has_meta("alchemy_rooted") or body.is_queued_for_deletion() or not body.is_visible_in_tree() or active_tool!="gravity-gun" or not tool_is_carried("gravity-gun") or not eyes_open() or modal() or get_tree().paused or portals.player_transit.active() or door_runtime.busy() or ride.busy() or hand_carry.busy() or camera_runtime.released_luna or pockets.selected() or pockets.busy() or not inventory.dragging_id.is_empty() or not pockets.drag.is_empty() or (body.global_position.x>20.)!=(world.player.global_position.x>20.):return false
	if body is FoxBody:
		return _near(body) and foxes.get(body.entity_id)==body and not body.in_stasis() and not body.hand_carried and not body.mounted and body.frozen<=0. and not body.has_meta("flora_rooted") and not body.has_meta("water_bubble")
	var r:=_pull_item_record(body)
	if r.is_empty() or body.freeze or body.collision_layer!=4 or body.global_position.distance_to(world.player.global_position)>190.*Stage.UNIT:return false
	var q:=PhysicsRayQueryParameters3D.create(world.player.global_position+Vector3.UP*.43,body.global_position,1|4|8)
	q.exclude=[world.player.get_rid(),body.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func luna_effective_mass()->float:return 5. if world.player.has_meta("alchemy_titan_active") else 4. if world.player.has_meta("alchemy_stone_active") else 1.
func _reverse_for(body:RigidBody3D)->bool:
	# F6 compares the total masses. Size is not a hidden mass multiplier.
	return body.mass/luna_effective_mass()>reverse_pull_threshold
func _anchor_support(body:RigidBody3D)->Dictionary:
	# A stable anchor must be resting on a real upward static surface.
	if world.stage.in_water(body.global_position) or _pull_velocity(body).length()>=.65:return {}
	var foot:Vector3=body.global_position
	if body is FoxBody:
		if not body.grounded:return {}
	else:
		var r:=_pull_item_record(body)
		if r.is_empty() or not inventory._grounded(r):return {}
		var half:Vector3=r.collider.shape.size*.5;var basis:Basis=body.global_basis
		foot.y-=absf(basis.x.y)*half.x+absf(basis.y.y)*half.y+absf(basis.z.y)*half.z
	return _hook_support(foot,body)
func _hook_support(foot:Vector3,body:RigidBody3D)->Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.15,foot-Vector3.UP*.18,1|8)
	q.exclude=[world.player.get_rid(),body.get_rid()]
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider is StaticBody3D or (hit.normal as Vector3).y<.65 or absf((hit.position as Vector3).y-foot.y)>.13:return {}
	return hit
func _reverse_anchor(body:RigidBody3D)->bool:
	if not world.player.is_on_floor() or world.stage.in_water(world.player.global_position):return false
	var hit:=_anchor_support(body)
	return not hit.is_empty() and absf((hit.position as Vector3).y-world.player.global_position.y)<.25
func _hook_footprint(goal:Vector3,body:RigidBody3D,support_id:int)->bool:
	var radius:float=world.collider.shape.radius
	for off in [Vector3.ZERO,Vector3.RIGHT*radius,Vector3.LEFT*radius,Vector3.FORWARD*radius,Vector3.BACK*radius]:
		var hit:=_hook_support(goal+off,body)
		if hit.is_empty() or int(hit.collider_id)!=support_id or absf((hit.position as Vector3).y-goal.y)>.07:return false
	return true
func _upper_plan(body:RigidBody3D)->Dictionary:
	if not world.player.is_on_floor() or world.stage.in_water(world.player.global_position):return {}
	var hit:=_anchor_support(body)
	if hit.is_empty():return {}
	var anchor:Vector3=hit.position;var pos:Vector3=world.player.global_position
	var rise:=anchor.y-pos.y
	if rise<.25 or rise>100.*Stage.UNIT or pos.distance_to(anchor)>190.*Stage.UNIT:return {}
	var outward:=Vector3(pos.x-anchor.x,0.,pos.z-anchor.z)
	if outward.length()<=_pull_gap(body)+.10:return {}
	# Use a genuinely supported stand-off point on the same elevated collider.
	# If there's no space for Luna's entire footprint, refuse the hook.
	var gap:=_pull_gap(body)
	for angle in [0.,.32,-.32,.64,-.64]:
		var goal:=anchor+outward.normalized().rotated(Vector3.UP,angle)*gap
		if not _hook_footprint(goal,body,int(hit.collider_id)):continue
		var climb:=Vector3.UP*(rise+.14)
		# Two swept paths with the actual CharacterBody shape: above origin,
		# then horizontally over the lip; neither changes the real transform.
		var at:Transform3D=world.player.global_transform
		if world.player.test_move(at,climb):continue
		var high:=at;high.origin+=climb
		var motion:=Vector3(goal.x-pos.x,0.,goal.z-pos.z)
		if world.player.test_move(high,motion):continue
		return {"anchor":anchor,"goal":goal,"support":int(hit.collider_id),"elapsed":0.}
	return {}
func _upper_valid(body:RigidBody3D)->bool:
	if _upper_pull.is_empty() or float(_upper_pull.elapsed)>3.4:return false
	var hit:=_anchor_support(body)
	if hit.is_empty() or int(hit.collider_id)!=int(_upper_pull.support) or (hit.position as Vector3).distance_to(_upper_pull.anchor)>.13:return false
	return _hook_footprint(_upper_pull.goal,body,int(_upper_pull.support))
func _pull_gap(body:RigidBody3D)->float:
	var radius:float=body.collider.shape.radius if body is FoxBody else Vector2(_pull_item_record(body).collider.shape.size.x,_pull_item_record(body).collider.shape.size.z).length()*.5
	return world.collider.shape.radius+radius+.15
func start_pull(body:RigidBody3D,latched:=false):
	if not _pull_body_allowed(body) or (body is FoxBody and body.held):return
	var reverse:=_reverse_for(body)
	if not body is FoxBody:
		var r:=_pull_item_record(body)
		var half:Vector3=r.collider.shape.size*.5
		var b:Basis=body.global_basis
		var extent:float=absf(b.x.y)*half.x+absf(b.y.y)*half.y+absf(b.z.y)*half.z
		if absf(body.global_position.y-extent-world.player.global_position.y)>(100. if reverse else 35.)*Stage.UNIT:return
	var delta:Vector3=body.global_position-world.player.global_position;delta.y=0.
	var upper:Dictionary={}
	if reverse:
		if delta.length()<=_pull_gap(body):return
		if not _reverse_anchor(body):
			upper=_upper_plan(body)
			if upper.is_empty():return
	release_pull();pull_target=body;pull_held=true;pull_reverse=reverse;_pull_reset_id=world.reset_count;_pull_latched=latched;_upper_pull=upper
	if reverse:
		# A quick tap gives Luna an actual planar impulse; native collision and
		# ordinary friction determine the resulting displacement after release.
		var impulse:Vector3=delta.normalized()*minf(2.4,maxf(0.,delta.length()-_pull_gap(body))*4.)
		world.player.velocity+=impulse/luna_effective_mass() if _upper_pull.is_empty() else Vector3.ZERO
	elif body is FoxBody:body.held=true
	else:
		# Original F6 tap plus the delayed bounded spring for real items.
		_pull_impulse(body,(-delta.normalized()*115.+Vector3.UP*20.)*Stage.UNIT*body.mass)
	click_goal=Vector3.INF;click_run=false;show_tool(_pull_point(body))
func _pull_still_valid()->bool:
	if not pull_held or _pull_reset_id!=world.reset_count or not _pull_body_allowed(pull_target) or _reverse_for(pull_target)!=pull_reverse:return false
	if not mouse_pos.is_finite() or not world.get_viewport().get_visible_rect().has_point(mouse_pos):return false
	if pull_reverse:return (_reverse_anchor(pull_target) if _upper_pull.is_empty() else _upper_valid(pull_target)) and (not pull_target is FoxBody or not pull_target.held)
	return pull_target.held if pull_target is FoxBody else not _pull_item_record(pull_target).is_empty()
func reverse_pull_motion(velocity:Vector3,dt:float)->Vector3:
	if not pull_held or not pull_reverse:return velocity
	if not _pull_still_valid():release_pull();return velocity
	if not _upper_pull.is_empty():
		_upper_pull.elapsed+=dt
		var pos:Vector3=world.player.global_position
		var goal:Vector3=_upper_pull.goal
		var horizontal:=Vector3(goal.x-pos.x,0.,goal.z-pos.z)
		var dy:=goal.y+.14-pos.y
		var planar:=Vector3(velocity.x,0.,velocity.z)
		# Climb before translating over the lip, then allow actual gravity
		# and the collision solver to settle the player on the supported top.
		if horizontal.length()>.065:
			var wish:=horizontal.normalized()*minf(2.8,horizontal.length()*5.) if dy<.04 else Vector3.ZERO
			planar=planar.move_toward(wish,dt*38./luna_effective_mass())
			var lift:=move_toward(velocity.y,clampf(dy*9.,-1.6,3.8),dt*48./luna_effective_mass())
			return Vector3(planar.x,lift,planar.z)
		planar=planar.move_toward(Vector3.ZERO,dt*42./luna_effective_mass())
		return Vector3(planar.x,minf(velocity.y,-.35),planar.z)
	var delta:Vector3=pull_target.global_position-world.player.global_position;delta.y=0.
	var gap:=maxf(0.,delta.length()-_pull_gap(pull_target))
	var goal:Vector3=delta.normalized()*minf(3.,gap*5.)
	var planar:=Vector3(velocity.x,0.,velocity.z).move_toward(goal,maxf(0.,dt)*42./luna_effective_mass())
	# Prevent a continuous pull from driving beyond the actual stand-off distance.
	if gap<.06:planar=Vector3.ZERO
	return Vector3(planar.x,velocity.y,planar.z)
func reverse_pull_after_move(teleported:=false):
	if _upper_pull.is_empty():return
	if teleported or world.player.is_on_ceiling():release_pull();return
	for i in world.player.get_slide_collision_count():
		var c:KinematicCollision3D=world.player.get_slide_collision(i)
		if c.get_normal().y<.5:release_pull();return
	if world.player.is_on_floor():
		var goal:Vector3=_upper_pull.goal;var pos:Vector3=world.player.global_position
		if absf(pos.y-goal.y)<.09 and Vector2(pos.x-goal.x,pos.z-goal.z).length()<.12:release_pull()
func repel(body:RigidBody3D):
	if not _near(body) or body.in_stasis():return
	var dir:Vector3=(body.global_position-world.player.global_position).normalized()
	body.sim_impulse(dir*2.6+Vector3.UP*.45)
	show_tool(body.global_position+Vector3.UP*.4)
func start_capsule(screen:Vector2):
	if not capsule_flight.is_empty():return
	var occupied:bool=is_instance_valid(capsule) and capsule.stored
	var body:RigidBody3D=capsule if occupied else target_fox(screen)
	if not is_instance_valid(body) or body.has_meta("alchemy_sink_active") or body.has_meta("alchemy_ghost_active") or body.in_stasis() or (not occupied and (body.has_meta("alchemy_rooted") or not _near(body) or not bool(body.get_parameter("alive")))):return
	var aim:=aim_point(screen)
	var landing:=floor_point(aim)
	if occupied and (not landing.is_finite() or not body.can_place(landing,body.size_current) or landing.distance_to(world.player.global_position)>REACH*1.45):return
	var start:Vector3=world.player.global_position+Vector3.UP*.65
	capsule_flight={"body":body,"release":occupied,"start":start,"end":landing if occupied else body.global_position+Vector3.UP*.40,"age":0.}
	capsule_node=Tools.make("pokeball")
	if not is_instance_valid(capsule_node):capsule_flight.clear();return
	add_child(capsule_node)
	if is_instance_valid(tama_runtime):tama_runtime.apply_model("tamagotchi",capsule_node)
	capsule_node.global_position=start
	click_goal=Vector3.INF
	show_tool(capsule_flight.end)
func _tick_capsule(dt:float):
	if dt<=0.:return
	if capsule_flight.is_empty():return
	var b:RigidBody3D=capsule_flight.body
	if not is_instance_valid(b):_cancel_ball();return
	capsule_flight.age+=dt
	var u:=clampf(float(capsule_flight.age)/.42,0.,1.)
	var dest:Vector3=capsule_flight.end if capsule_flight.release else b.global_position+Vector3.UP*.40*b.size_current
	if is_instance_valid(capsule_node):
		capsule_node.global_position=(capsule_flight.start as Vector3).lerp(dest,u)+Vector3.UP*(.40*sin(u*PI))
		capsule_node.rotate_y(dt*8.)
	if u<1.:return
	if capsule_flight.release:
		if b.release_at(dest):capsule=null
	else:
		if _near(b) and bool(b.get_parameter("alive")) and not b.has_meta("alchemy_sink_active") and not b.has_meta("alchemy_ghost_active") and not b.in_stasis() and not b.has_meta("alchemy_rooted"):release_pull();b.capture();capsule=b
	var e:=FX.new();add_child(e);e.burst(12,dest)
	_cancel_ball()
	hud.set_ball_occupied(is_instance_valid(capsule))
	if is_instance_valid(tama_runtime):tama_runtime.refresh_appearance()
func _cancel_ball():
	capsule_flight.clear()
	if is_instance_valid(capsule_node):capsule_node.queue_free()
	capsule_node=null
func show_tool(aim:Vector3):
	tool_aim=aim
	tool_show=.34
func begin_spell():
	# A stopped caster cannot start a windup; independent UI stays live.
	if world_clock.luna_scale()<=0.:return
	if is_instance_valid(pockets) and (pockets.selected() or pockets.busy()):return
	if is_instance_valid(slap) and slap.busy():return
	if not tool_is_carried("wand"):return
	if spell in [4,5]:
		if is_instance_valid(spatial_wand):spatial_wand.begin(mouse_pos)
		return
	if spell==6:
		time_echo.begin(mouse_pos);return
	if spell==7:
		temporal_wand.cast_stasis(mouse_pos);return
	if spell==9:
		phantom_wand.cast();return
	if spell==8:
		illusion_wand.cast(mouse_pos);return
	if spell==10:
		if not supernova.eligible() or mana<24. or float(cooldowns.get(10,0.))>0.:return
		if supernova.release(wands.magic.power(10)):
			mana-=24.;cooldowns[10]=2.;releases+=1;click_goal=Vector3.INF
		return
	if spell==11:
		if is_instance_valid(hidden_hack):hidden_hack.begin(spell_aim(mouse_pos))
		return
	if pending_spell>=0 or spell not in SPELL_COST or float(cooldowns.get(spell,0.))>0. or mana<float(SPELL_COST[spell]):return
	cast_button=true;cast_age=0.;cast_id=spell;cast_channel=false;channel_pulse=0.
	click_goal=Vector3.INF
	show_tool(spell_aim(mouse_pos))
func finish_spell():
	if not cast_button:return
	cast_button=false
	ice_paint_previous=Vector3.INF
	if cast_channel:
		var service:=elemental_service(cast_id)
		if is_instance_valid(service):service.stop_channel()
		cooldowns[cast_id]=SPELL_COOLDOWN[cast_id]
		cast_channel=false
		if is_instance_valid(channel_fx):
			if cast_id==12 and channel_fx is LoveFX:channel_fx.wind_down()
			else:channel_fx.queue_free()
		channel_fx=null
	elif cast_age<.24:
		pending_spell=cast_id
		pending_delay=.045
		pending_aim=spell_aim(mouse_pos)
		show_tool(pending_aim)
func _muzzle(aim:Vector3)->Vector3:
	if is_instance_valid(held_mesh) and held_mesh.visible:
		return held_mesh.to_global(Grip.WAND_EMITTER) if active_tool=="wand" else held_mesh.to_global(Vector3(0.,.14,.338) if active_tool=="portal-gun" else Vector3(0.,.146,.295) if active_tool=="gravity-gun" else Vector3(0.,0.,.20))
	var pos:Vector3=world.player.global_position+Vector3.UP*(.65*world.physical_size)
	var dir:=pos.direction_to(aim)
	return pos+dir*.20
func wand_axis(target:Vector3)->Vector3:
	# Direction belongs to the physical wand, not the distance to the
	# cursor. A point between the grip and star must never reverse the cast.
	if active_tool=="wand" and is_instance_valid(held_mesh) and held_mesh.visible:
		return (held_mesh.global_basis*Grip.WAND_EMITTER).normalized()
	var fallback:=_muzzle(target).direction_to(target)
	return world.girl.global_basis.z.normalized() if fallback.is_zero_approx() else fallback
func _release_spell(id:int,locked_aim:=Vector3.INF):
	if mana<float(SPELL_COST[id]) or float(cooldowns.get(id,0.))>0.:return
	mana-=float(SPELL_COST[id])
	cooldowns[id]=SPELL_COOLDOWN[id]
	releases+=1
	last_spell_contact=""
	var at:=locked_aim if locked_aim.is_finite() else spell_aim(mouse_pos)
	show_tool(at)
	var start:=_muzzle(at)
	var axis:=wand_axis(at)
	var service:=elemental_service(id)
	if is_instance_valid(service):service.short(start,axis,SPELL_REACH);return
	if id==12:
		var love:=LoveFX.new();add_child(love);love.setup_art(world.camera)
		love.global_position=start;love.basis=Basis(Quaternion(Vector3.BACK,axis));love.projectile(id,love_variant)
		love_variant=posmod(love_variant+1,3)
		projectiles.append({"node":love,"spell":id,"pos":start,"vel":axis*LoveFX.SHORT_SPEED,"left":SPELL_REACH})
	elif id==3:
		# The short wind spell is an upright, traveling miniature vortex.
		# It uses the same fixed ray reach and collision sweep as projectiles.
		var v:=preload("res://mechanics/element_wind_3d.gd").new()
		add_child(v);v.global_position=start;v.start_projectile()
		projectiles.append({"node":v,"spell":id,"pos":start,"vel":axis*7.5,"left":SPELL_REACH})
	else:
		var v:=FX.new();add_child(v);v.global_position=start;v.basis=Basis(Quaternion(Vector3.BACK,axis))
		if id in [0,1,2]:v.setup_art(world.camera)
		v.projectile(id)
		projectiles.append({"node":v,"spell":id,"pos":start,"vel":axis*float(SHORT_MISSILE_SPEED.get(id,6.)),"left":SPELL_REACH,"source_stage":world.stage})
func _spell_ray(start:Vector3,end:Vector3,id:int)->Vector3:
	var q:=PhysicsRayQueryParameters3D.create(start,end,BODY_MASK);q.exclude=[world.player.get_rid()]
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():return end
	if hit.collider is FoxBody:
		hit.collider.spell_contact(id,start.direction_to(end))
		last_spell_contact=hit.collider.entity_id
	return hit.position
# A missed ice shard or ball lightning can clear the physical perimeter
# above the walls. Retire only outside its original stage, not a cursor
# distance or beam reach. The player changing scenes cannot redefine it.
func _missile_outside_stage(stage:Node,at:Vector3)->bool:
	if not is_instance_valid(stage):return true
	var ground := Vector3(at.x,0.,at.z)
	return absf(at.y)>stage.VIEW.y*stage.UNIT or not Rect2(Vector2.ZERO,stage.VIEW).grow(96.).has_point(stage.source_point(ground))

func _tick_projectiles(dt:float):
	if dt<=0.:return
	for i in range(projectiles.size()-1,-1,-1):
		var r:Dictionary=projectiles[i]
		var start:Vector3=r.pos
		var free_flight:bool=int(r.spell) in [1,2]
		var delta:Vector3=r.vel*dt if free_flight else (r.vel as Vector3).limit_length(float(r.left)/maxf(dt,.00001))*dt
		if r.spell==12:delta=r.node.short_motion(dt,start,world.stage,float(r.left))-start
		var end:=start+delta
		if r.spell==12 and delta.length_squared()<.0000001:
			if float(r.left)<.001:
				r.node.finish_short(start,false);projectiles.remove_at(i)
			continue
		var q:=PhysicsRayQueryParameters3D.create(start,end,BODY_MASK);q.exclude=[world.player.get_rid()]
		var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
		r.pos=end
		if free_flight:
			if hit.is_empty() and _missile_outside_stage(r.get("source_stage"),end):
				r.node.queue_free()
				projectiles.remove_at(i)
				continue
		else:r.left-=delta.length()
		if not hit.is_empty() or (not free_flight and r.left<=0.):
			if not hit.is_empty():
				end=hit.position
				if hit.collider is FoxBody:
					if int(r.spell)==3:hit.collider.wind_short_contact(r.vel.normalized())
					else:hit.collider.spell_contact(r.spell,r.vel.normalized())
					last_spell_contact=hit.collider.entity_id
			var iced:=false
			if r.spell==1 and not hit.is_empty():
				iced=hit.collider is FoxBody or ice_ground.impact(end,hit.normal,(r.vel as Vector3).normalized(),hit.collider,world.get_world_3d().direct_space_state,[world.player.get_rid()])
			if r.spell==2:
				if not hit.is_empty():_electrify_hit(hit)
			elif int(r.spell)==3:
				var swirl:=preload("res://mechanics/element_wind_3d.gd").new()
				add_child(swirl)
				var target:Node3D=hit.collider if not hit.is_empty() and hit.collider is FoxBody else null
				swirl.start_impact(end,target)
			elif r.spell==12:
				r.node.finish_short(end,not hit.is_empty())
			elif not iced:
				var v:=FX.new();add_child(v);v.burst(r.spell,end,hit.get("normal",Vector3.ZERO))
			if r.spell!=12:r.node.queue_free()
			projectiles.remove_at(i)
		else:r.node.global_position=end
func _electrify_hit(hit:Dictionary):
	var target:Node3D=hit.collider as Node3D
	var at:Vector3=hit.position
	if not is_instance_valid(lightning_contact_fx) or not lightning_contact_fx.contact_matches(at,target):
		lightning_contact_fx=FX.new();add_child(lightning_contact_fx)
	lightning_contact_fx.electrify(at,hit.normal,target)

func love_arrived(body:Node,heading:Vector3):
	if body is FoxBody and not body.stored and not body.portal_in_transit:
		body.spell_contact(12,heading)
		last_spell_contact=body.entity_id

func _tick_magic(dt:float):
	if not cast_button:return
	cast_age+=dt
	show_tool(spell_aim(mouse_pos))
	if cast_age>=.24 and not cast_channel:
		if mana<float(SPELL_COST[cast_id])+1.:
			cast_button=false;pending_spell=cast_id;pending_delay=.0;pending_aim=spell_aim(mouse_pos);return
		mana-=float(SPELL_COST[cast_id]);releases+=1;cast_channel=true
		channel_pulse=0.
		if is_instance_valid(elemental_service(cast_id)):
			channel_fx=null
		elif cast_id==12:
			channel_fx=LoveFX.new();add_child(channel_fx);channel_fx.setup_art(world.camera)
		else:
			channel_fx=FX.new();add_child(channel_fx)
			if cast_id in [0,1,2,3]:channel_fx.setup_art(world.camera)
	if not cast_channel:return
	mana=maxf(0.,mana-float(STREAM_COST[cast_id])*dt)
	if mana<=0.:finish_spell();return
	channel_pulse-=dt
	var target:=tool_aim
	var start:=_muzzle(target)
	var axis:=wand_axis(target)
	var end:=start+axis*SPELL_REACH
	var q:=PhysicsRayQueryParameters3D.create(start,end,BODY_MASK);q.exclude=[world.player.get_rid()]
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():end=hit.position
	var service:=elemental_service(cast_id)
	if is_instance_valid(service):
		var pulse:=channel_pulse<=0.
		if pulse:channel_pulse=.24
		var sim_dt:float=world_clock.sim_delta(dt)
		service.channel(start,axis,end,hit,sim_dt,pulse and sim_dt>0.)
		return
	# Sample the physically intersected endpoint every tick to support a
	# smoothly drawn connected pattern. Ordinary free-space streams leave
	# nothing underneath their volume.
	if cast_id==1:
		if ice_ground.paint(hit,ice_paint_previous,axis,world.get_world_3d().direct_space_state,[world.player.get_rid()]):
			ice_paint_previous=hit.position
		else:ice_paint_previous=Vector3.INF
	if cast_id==12 and is_instance_valid(channel_fx):
		channel_fx.beam(cast_id,start,end,hit.get("collider"))
		return
	if channel_pulse<=0.:
		channel_pulse=.24
		if cast_id==2 and not hit.is_empty():_electrify_hit(hit)
		if not hit.is_empty() and hit.collider is FoxBody:
			hit.collider.spell_contact(cast_id,axis)
			last_spell_contact=hit.collider.entity_id
	# Keep the stream straight and physically clipped, independent of cursor distance.
	if is_instance_valid(channel_fx):channel_fx.beam(cast_id,start,end)
func cancel_pointer():
	if is_instance_valid(hud):hud.map_drag.cancel()
	if is_instance_valid(direct_hack):direct_hack.cancel()
	if is_instance_valid(ride):ride.cancel_pending()
	if is_instance_valid(self_hack):self_hack.cancel()
	if is_instance_valid(stamp_runtime):stamp_runtime.cancel_hold()
	if is_instance_valid(flute) and flute.playing:flute.cancel()
	if is_instance_valid(time_echo):time_echo.cancel()
	if is_instance_valid(slap) and slap.busy():slap.cancel()
	if is_instance_valid(spatial_wand):spatial_wand.cancel()
	if is_instance_valid(hidden_hack):hidden_hack.cancel_authority()
	pending_spell=-1
	release_pull()
	if cast_button:
		if cast_channel:finish_spell()
		else:cast_button=false
func _notification(what:int):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_instance_valid(remote_printer) and remote_printer.placing():remote_printer.cancel()
		magic_held=false;cancel_pointer()
		if is_instance_valid(direct_hack):direct_hack.e_down=false
func _input(e:InputEvent):
	# Tool E uses the live virtual pointer even when an overlay owns motion.
	if e is InputEventMouseMotion and active_tool=="portal-gun":mouse_pos=e.position
	if is_instance_valid(remote_printer) and remote_printer.route(e):get_viewport().set_input_as_handled();return
	if is_instance_valid(luna_nap) and luna_nap.route(e):get_viewport().set_input_as_handled();return
	if is_instance_valid(time_forward) and time_forward.active():get_viewport().set_input_as_handled();return
	if is_instance_valid(world) and world.profile_staging:return
	if is_instance_valid(world.player) and (world.player.has_meta("alchemy_ice_active") or world.player.has_meta("alchemy_sink_active")):magic_held=false;return
	if is_instance_valid(direct_hack) and direct_hack.route_world(e):get_viewport().set_input_as_handled();return
	if is_instance_valid(phantom_wand) and phantom_wand.route(e):get_viewport().set_input_as_handled();return
	# A release must never stick because the cursor moved over an editor.
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:
		if pull_held and not _pull_latched:release_pull()
		if cast_button:finish_spell()
	if e is InputEventMouseMotion:
		mouse_pos=e.position
		if pull_held and not _pull_latched and not pull_target is FoxBody and not (e.button_mask&MOUSE_BUTTON_MASK_LEFT):release_pull()
	if e is InputEventKey and e.physical_keycode==KEY_SHIFT:
		if world.window_slide.knockdown.active():magic_held=false;return
		if (is_instance_valid(hand_carry) and hand_carry.busy()) or (is_instance_valid(ride) and ride.busy()):magic_held=false;return
		if is_instance_valid(camera_runtime) and camera_runtime.released_luna:magic_held=false;return
		magic_held=e.pressed and eyes_open() and not (is_instance_valid(pockets) and pockets.selected())
		if not magic_held and cast_button:
			if cast_channel:finish_spell()
			else:cast_button=false
func handle_input(e:InputEvent)->bool:
	if is_instance_valid(remote_printer) and remote_printer.route(e):return true
	if is_instance_valid(time_forward) and time_forward.active():return true
	if is_instance_valid(luna_nap) and luna_nap.active():return true
	if world.player_outside:return true
	if world.player.has_meta("alchemy_sink_active"):
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_E and pockets.selected() and not pockets.busy():pockets.consume_active()
		return e is InputEventMouseButton or e is InputEventKey
	if world.player.has_meta("alchemy_ice_active"):return e is InputEventMouseButton or e is InputEventKey
	if world.window_slide.knockdown.active():return e is InputEventMouseButton or e is InputEventKey
	if is_instance_valid(ride) and ride.busy():
		if modal():return false
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_R,KEY_E]:ride.interact();return true
		if e is InputEventMouseButton and e.pressed:
			if e.button_index==MOUSE_BUTTON_LEFT and not hud.is_pointer_over_ui(e.position):
				var floor:=floor_point(aim_point(e.position))
				if floor.is_finite():click_goal=floor;click_run=e.double_click
			return true
		if e is InputEventKey and e.pressed and e.keycode in [KEY_F,KEY_Q,KEY_H,KEY_X,KEY_ENTER,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7]:return true
		return false
	if is_instance_valid(prism) and prism.route(e):return true
	if is_instance_valid(phantom_wand) and phantom_wand.route(e):return true
	if is_instance_valid(camera_runtime) and camera_runtime.route_released_input(e):return true
	if is_instance_valid(door_runtime) and door_runtime.busy():return true
	if is_instance_valid(flute) and flute.route(e):return true
	if modal():return false
	if is_instance_valid(hand_carry) and hand_carry.busy():
		if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_F,KEY_E]:hand_carry.interact();return true
		if e is InputEventMouseButton and e.pressed:
			if e.button_index==MOUSE_BUTTON_LEFT and not hud.is_pointer_over_ui(e.position):
				var floor:=floor_point(aim_point(e.position))
				if floor.is_finite():click_goal=floor;click_run=e.double_click
			return true
		if e is InputEventKey and e.pressed and e.keycode in [KEY_Q,KEY_H,KEY_X,KEY_ENTER,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7]:return true
	if not eyes_open():
		if e is InputEventMouseButton and e.pressed:return true
		if e is InputEventKey and e.pressed and active_tool=="portal-gun" and e.keycode==KEY_Q:return true
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_E and is_instance_valid(slap) and slap.busy():return true
		if e.keycode in [KEY_3,KEY_4,KEY_5,KEY_6,KEY_7]:
			var index:=int(e.keycode-KEY_3)
			select_tool(["wand","remote","gravity-gun","compass","tamagotchi"][index]);return true
		if is_instance_valid(pockets) and pockets.busy():return true
		if is_instance_valid(pockets) and pockets.selected() and e.keycode in [KEY_E,KEY_Q,KEY_H,KEY_F,KEY_R,KEY_ENTER,KEY_X,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7]:
			if e.keycode==KEY_E:pockets.consume_active()
			return true
		if is_instance_valid(stamp_runtime) and stamp_runtime.route_key(e):return true
		if e.keycode==KEY_E and _portal_e(mouse_pos):return true
		if e.keycode==KEY_E and is_instance_valid(direct_hack) and direct_hack.begin_e():return true
		if e.keycode in [KEY_E,KEY_F] and is_instance_valid(door_runtime) and door_runtime.interact(mouse_pos):return true
		if e.keycode in [KEY_E,KEY_F] and is_instance_valid(pockets) and pockets.pick_pointed(mouse_pos):return true
		if e.keycode==KEY_X and is_instance_valid(door_runtime) and door_runtime.pickup_or_collapse():return true
		if e.keycode in [KEY_E,KEY_F] and is_instance_valid(inventory) and inventory.pick_pointed(mouse_pos):return true
		if e.keycode==KEY_R and is_instance_valid(ride):return ride.interact(target_fox(mouse_pos))
		if e.keycode==KEY_F and active_tool!="gravity-gun" and is_instance_valid(hand_carry):return hand_carry.interact(target_fox(mouse_pos))
		if e.keycode==KEY_E and active_tool in ["wand","remote"] and is_instance_valid(hand_carry):
			var pointed:=target_fox(mouse_pos)
			if is_instance_valid(pointed) and is_instance_valid(ride) and ride.interact(pointed):return true
			if is_instance_valid(pointed) and hand_carry.interact(pointed):return true
		if not tool_is_carried(active_tool):return false
		if e.keycode==KEY_E and active_tool=="flute":return flute.begin()
		if e.keycode in [KEY_E,KEY_Q,KEY_ENTER] and active_tool=="camera":
			camera_runtime.toggle();return true
		if active_tool=="portal-gun":
			if e.keycode==KEY_X:portals.clear_pair();return true
			if e.keycode==KEY_Q:
				_portal_shot(mouse_pos,1);return true
		if e.keycode==KEY_Q and active_tool=="gravity-gun":
			if pull_held:release_pull()
			else:start_pull(_point_pull(mouse_pos),true)
			return true
		if e.keycode==KEY_Q and active_tool=="wand":
			if spell in [4,5,6,7,8,9,10,11] and (magic_held or Input.is_key_pressed(KEY_SHIFT)):begin_spell();return true
			var next:int=12 if spell!=12 else wands.shortcut_return()
			select_spell(next);return true
		if e.keycode in [KEY_E,KEY_ENTER] and active_tool=="laptop":return notebook.open()
		if e.keycode in [KEY_E,KEY_ENTER] and active_tool=="catalog":return catalog.open()
		if e.keycode in [KEY_E,KEY_ENTER,KEY_KP_ENTER] and active_tool=="tamagotchi-care":
			tama_runtime.open();return true
		if e.keycode in [KEY_E,KEY_ENTER] and active_tool=="mia-lab" and is_instance_valid(alchemy):return alchemy.open()
		if e.keycode in [KEY_E,KEY_ENTER] and active_tool not in ["wand","remote","gravity-gun","compass","tamagotchi"]:
			show_tool(aim_point(mouse_pos));tool_show=1.5;return true
		if e.keycode==KEY_E:
			if active_tool=="gravity-gun":
				var b:=target_fox(mouse_pos)
				if b:repel(b);return true
			if active_tool=="compass":set_gravity_index((gravity_index+1)%4 if gravity_index<4 else 0);return true
		if e.keycode==KEY_E and is_instance_valid(direct_hack) and direct_hack.begin_self():return true
		if e.keycode in [KEY_ENTER,KEY_KP_ENTER] and active_tool=="remote" and is_instance_valid(remote_printer):return remote_printer.open()
	if e is InputEventMouseButton and e.pressed:
		if not world.get_viewport().get_visible_rect().has_point(e.position):return false
		if is_instance_valid(hud) and hud.is_pointer_over_ui(e.position):return false
		mouse_pos=e.position
		if is_instance_valid(pockets) and (pockets.busy() or pockets.selected()):
			if not pockets.busy() and e.button_index==MOUSE_BUTTON_LEFT and pockets.active_record().get("kind","")=="food":
				var p:=floor_point(aim_point(mouse_pos))
				if p.is_finite():click_goal=p;click_run=e.double_click
			return true
		if e.button_index==MOUSE_BUTTON_LEFT and is_instance_valid(slap) and slap.busy():return true
		if e.button_index==MOUSE_BUTTON_RIGHT and not (active_tool=="portal-gun" and tool_is_carried(active_tool)):
			return slap.begin(e.position) if is_instance_valid(slap) else false
		# Empty active slot still allows ordinary movement, never magic or
		# another absent tool action.
		if not tool_is_carried(active_tool):
			if e.button_index==MOUSE_BUTTON_LEFT:
				var p:=floor_point(aim_point(mouse_pos))
				if p.is_finite():
					click_goal=p;click_run=e.double_click;last_click=p;last_click_time=physics_clock
			return true
		if active_tool=="portal-gun":
			if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				portals.adjust_aim(1. if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1.);return true
			if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
				_portal_shot(e.position,0 if e.button_index==MOUSE_BUTTON_LEFT else 1);return true
		var b:=target_fox(e.position)
		if e.button_index!=MOUSE_BUTTON_LEFT:return false
		match active_tool:
			"wand":
				if magic_held or Input.is_key_pressed(KEY_SHIFT):begin_spell();return true
				# Clicking a real creature/ground item does not walk through
				# or secretly hack it before the cursor flag is enabled.
				var pointed:Dictionary=cursor_ray(e.position)
				if pointed.get("collider") is RigidBody3D or registered_hack_clone(pointed.get("collider")):return true
				var p:=floor_point(aim_point(mouse_pos))
				if p.is_finite():
					click_run=e.double_click or (physics_clock-last_click_time<.29 and p.distance_to(last_click)<.18)
					click_goal=p;last_click=p;last_click_time=physics_clock
					return true
			"laptop":return notebook.open()
			"catalog":return catalog.open()
			"stamp":
				if is_instance_valid(stamp_runtime):return stamp_runtime.pointed_use(e.position,1)
			"scanner":
				if is_instance_valid(b) and is_instance_valid(scanner):return scanner.open_target(b)
			"remote":
				if is_instance_valid(b):open_remote(b);return true
			"gravity-gun":
				if pull_held:release_pull();return true
				var pointed:=_point_pull(e.position)
				if is_instance_valid(pointed):start_pull(pointed);return true
			"compass","hourglass":
				# Their ordinary rail/arc belongs to the HUD. A world click
				# is not developer access to the carried artifact.
				return true
			"tamagotchi":start_capsule(e.position);return true
	return false
# F6 contextual portal E: its equipped slot clears the pair, a deliberate
# world action shoots orange, and a reachable physical threshold wins
# only on close or projected intent. Source coordinates keep the 18px
# threshold and the 65px projected aim envelope independent of camera zoom.
func _portal_threshold_intent(point:Vector3,screen:Vector2)->bool:
	var source:Vector2=world.stage.source_point(world.player.global_position)
	var gate:Vector2=world.stage.source_point(point)
	if source.distance_to(gate)<=18.:return true
	if not screen.is_finite() or not world.get_viewport().get_visible_rect().has_point(screen) or hud.is_pointer_over_ui(screen):return false
	var projected:Vector2=world.camera.unproject_position(point+Vector3.UP*(24.*Stage.UNIT))
	var radius:float=world.camera.unproject_position(point+Vector3.RIGHT*(65.*Stage.UNIT)).distance_to(world.camera.unproject_position(point))
	return screen.distance_to(projected)<radius

func portal_e_context(screen:Vector2)->Dictionary:
	if active_tool!="portal-gun" or not tool_is_carried("portal-gun") or not is_instance_valid(hud) or hud.hud.active_tool()!="portal-gun":return {}
	# These existing actions own their input before tools. Lake's input
	# listener must not steal E when a pocket/carry gesture owns it.
	if (is_instance_valid(pockets) and (pockets.selected() or pockets.busy())) or (is_instance_valid(hand_carry) and hand_carry.busy()) or (is_instance_valid(ride) and ride.busy()):return {"kind":"DEFER"}
	if world.player_outside or world.window_slide.knockdown.active() or world.player.has_meta("alchemy_ice_active") or world.player.has_meta("alchemy_sink_active") or modal() or hud.hud.bag_open or hud.hud.wheel_open or hud.hud.map_large or not inventory.dragging_id.is_empty() or not pockets.drag.is_empty():return {"kind":"BLOCK"}
	var visible:bool=screen.is_finite() and world.get_viewport().get_visible_rect().has_point(screen)
	if visible and hud.hud.hit(screen)=="WAND_SLOT":return {"kind":"CLEAR"}
	if portals.player_transit.active():return {"kind":"BLOCK"}
	var pointed:bool=visible and not hud.is_pointer_over_ui(screen)
	if is_instance_valid(door_runtime) and door_runtime._valid():
		# Explicitly pointed, physically reachable door beats an incidental
		# nearest endpoint. No artificial proximity or new traversal route.
		var target:Dictionary=door_runtime.pointed(screen) if pointed else {}
		if not target.is_empty() and door_runtime._near(target):return {"kind":"DOOR","row":target}
		var nearest:Dictionary=door_runtime.nearest()
		if not nearest.is_empty() and _portal_threshold_intent(nearest.point,screen):return {"kind":"DOOR","row":nearest}
	if is_instance_valid(world.lake) and world.lake.near_gate() and _portal_threshold_intent(world.lake.gate_point(),screen):return {"kind":"LAKE"}
	if pointed:return {"kind":"ORANGE"}
	return {"kind":"BLOCK"}

func _portal_e(screen:Vector2)->bool:
	var context:=portal_e_context(screen)
	match str(context.get("kind","")):
		"CLEAR":portals.clear_pair();return true
		"DOOR":door_runtime.use(context.row);return true
		"LAKE":world.lake.travel();return true
		"ORANGE":
			# As with Q, darkness denies aiming, without denying the physical
			# threshold or the already-equipped slot's cancellation.
			if eyes_open():_portal_shot(screen,1)
			return true
		"BLOCK":return true
	return false

func _portal_shot(screen:Vector2,slot:int):
	if portals.fire(screen,slot):
		click_goal=Vector3.INF;click_run=false
		show_tool(portals.mouths[slot].center);tool_show=.55
	else:
		var candidate:Dictionary=portals.candidate(screen)
		if not candidate.is_empty():show_tool(candidate.center)

func input_direction(raw:Vector2,dt:=1./60.)->Vector2:
	if is_instance_valid(remote_printer) and remote_printer.placing():return Vector2.ZERO
	if is_instance_valid(luna_nap) and luna_nap.active():return Vector2.ZERO
	if is_instance_valid(time_forward) and time_forward.active():return time_forward.drive(dt)
	if is_instance_valid(direct_hack):
		var hack_motion:Variant=direct_hack.hack_drive(raw,dt)
		if hack_motion is Vector2:return hack_motion
	if is_instance_valid(hud) and hud.map_drag.busy():return Vector2.ZERO
	if is_instance_valid(flute) and flute.playing:return Vector2.ZERO
	if is_instance_valid(phantom_wand) and phantom_wand.active():return Vector2.ZERO
	if is_instance_valid(camera_runtime) and camera_runtime.released_luna:return camera_runtime.autonomous_direction(dt)
	if modal():click_goal=Vector3.INF;return Vector2.ZERO
	if raw.length_squared()>.01 or not eyes_open():click_goal=Vector3.INF;click_run=false;return raw
	if click_goal.is_finite():
		var d:=Vector2(click_goal.x-world.player.position.x,click_goal.z-world.player.position.z)
		if d.length()<.09:click_goal=Vector3.INF;click_run=false;return Vector2.ZERO
		return d.normalized()
	return raw
func detach_held_artifact(id:String):
	if held_name!=id:return
	cancel_pointer()
	magic_held=false;tool_show=0.;tool_blend=0.
	_retire_held()
func _retire_held():
	if is_instance_valid(direct_hack):direct_hack.wand_pulse.stop()
	grip.restore(world.girl,true);grip.clear()
	if is_instance_valid(held_mesh):inventory.park(held_name,held_mesh)
	held_mesh=null
func _ensure_held():
	if held_name==active_tool and (is_instance_valid(held_mesh) or not tool_is_carried(active_tool)):return
	if is_instance_valid(held_mesh):_retire_held()
	held_name=active_tool
	if not tool_is_carried(active_tool):return
	held_mesh=inventory.equip(active_tool,world.girl.rig)
	if is_instance_valid(held_mesh):grip.prepare(held_mesh,active_tool)
func pose_tool(dt:float):
	if is_instance_valid(luna_nap) and luna_nap.active():
		if is_instance_valid(held_mesh):held_mesh.hide()
		grip.restore(world.girl,true);tool_blend=0.;tool_show=0.
		magic_stance.present(false,Color.WHITE,dt,world.player.global_position,world.physical_size,world.camera)
		love_stance.present_aura(false,dt,world.player.global_position,world.physical_size,world.camera,false)
		magic_stance.star.hide()
		world.girl.present_nap(luna_nap.amount,world.clock)
		return
	if world.player.has_meta("alchemy_ice_active"):
		# The bottle's accepted bite finishes its existing custody animation;
		# no new tool action or skeletal idle is started inside the statue.
		if is_instance_valid(pockets) and pockets.busy():pockets.tick_pose(dt)
		magic_stance.present(false,Color.WHITE,dt,world.player.global_position,world.physical_size,world.camera)
		love_stance.present_aura(false,dt,world.player.global_position,world.physical_size,world.camera,false)
		magic_stance.star.hide()
		return
	_ensure_held()
	if is_instance_valid(rift_camera) and is_instance_valid(held_mesh) and rift_camera.dip_owns_model(held_mesh):
		grip.restore(world.girl,true);tool_blend=0.;tool_show=0.;return
	if world.window_slide.knockdown.active():
		if is_instance_valid(held_mesh):held_mesh.hide()
		grip.restore(world.girl,true);tool_blend=0.;tool_show=0.
		magic_stance.present(false,Color.WHITE,dt,world.player.global_position,world.physical_size,world.camera)
		love_stance.present_aura(false,dt,world.player.global_position,world.physical_size,world.camera,false)
		return
	if is_instance_valid(ride) and ride.busy():
		if is_instance_valid(held_mesh):held_mesh.hide()
		grip.restore(world.girl,true)
		magic_stance.present(false,Color.WHITE,dt,world.player.global_position,world.physical_size,world.camera)
		love_stance.present_aura(false,dt,world.player.global_position,world.physical_size,world.camera,false)
		return
	if is_instance_valid(hand_carry) and hand_carry.busy():
		if is_instance_valid(held_mesh):held_mesh.hide()
		grip.restore(world.girl,true);hand_carry.pose(world.girl,dt)
		magic_stance.present(false,Color.WHITE,dt,world.player.global_position,world.physical_size,world.camera)
		love_stance.present_aura(false,dt,world.player.global_position,world.physical_size,world.camera,world.player.is_on_floor())
		return
	if is_instance_valid(pockets) and (pockets.tick_pose(dt) or pockets.selected()):
		if is_instance_valid(held_mesh):held_mesh.hide()
		magic_stance.present(false,Color.WHITE,dt,world.player.global_position,world.physical_size,world.camera)
		love_stance.present_aura(false,dt,world.player.global_position,world.physical_size,world.camera,world.player.is_on_floor())
		return
	if is_instance_valid(slap) and slap.tick_pose(dt):
		magic_stance.present(false,Color.WHITE,dt,world.player.global_position,world.physical_size,world.camera)
		love_stance.present_aura(false,dt,world.player.global_position,world.physical_size,world.camera,world.player.is_on_floor())
		return
	if not is_instance_valid(held_mesh):
		magic_stance.present(false,Color.WHITE,dt,world.player.global_position,world.physical_size,world.camera)
		love_stance.present_aura(false,dt,world.player.global_position,world.physical_size,world.camera,world.player.is_on_floor())
		return
	if is_instance_valid(direct_hack) and direct_hack.pose_hack(dt):
		magic_stance.present(false,Color.WHITE,dt,world.player.global_position,world.physical_size,world.camera)
		love_stance.present_aura(false,dt,world.player.global_position,world.physical_size,world.camera,world.player.is_on_floor())
		return
	tool_show=maxf(0.,tool_show-dt)
	if pull_held and is_instance_valid(pull_target):show_tool(_pull_point(pull_target))
	var portal_aim:bool=active_tool=="portal-gun" and portals._aim_active() and not hud.is_pointer_over_ui(mouse_pos)
	if portal_aim and portals.fired.is_empty():
		tool_aim=portals.aimed.get("center",aim_point(mouse_pos))
	var preparing:bool=active_tool=="wand" and magic_held and not modal() and eyes_open()
	if active_tool=="wand" and is_instance_valid(hidden_hack) and hidden_hack.windup>=0.:tool_aim=hidden_hack.aim
	elif active_tool=="wand" and pending_spell>=0:tool_aim=pending_aim
	elif active_tool=="wand" and (cast_button or preparing):tool_aim=spell_aim(mouse_pos)
	var remote_hold:bool=active_tool=="remote" and is_instance_valid(hud) and (hud.remote.visible or (is_instance_valid(remote_printer) and remote_printer.placing()))
	var flute_play:bool=is_instance_valid(flute) and flute.playing
	var prism_hold:bool=is_instance_valid(prism) and prism.held()
	if prism_hold:tool_aim=world.player.global_position+world.girl.global_basis.z+Vector3.UP*.6
	var active:bool=prism_hold or flute_play or portal_aim or preparing or tool_show>0. or cast_button or pull_held or remote_hold or (is_instance_valid(hud) and active_tool=="bestiary" and hud.bestiary.visible)
	tool_blend=move_toward(tool_blend,1. if active else 0.,dt*10.)
	held_mesh.visible=tool_blend>.08
	grip.pose(world.girl,tool_aim,tool_blend,flute_play)
	var tint:Color=FX.COLORS.get(cast_id if cast_button else spell,Color.WHITE)
	var love_preparing:bool=preparing and (cast_id if cast_button else spell)==12
	magic_stance.present(preparing and not love_preparing,tint,dt,world.player.global_position,world.physical_size,world.camera)
	if preparing and not love_preparing and spell!=11:magic_stance.focus(_muzzle(tool_aim),world.camera.global_basis,tint,world.physical_size,cast_button)
	else:magic_stance.star.hide()
	love_stance.present_aura(love_preparing,dt,world.player.global_position,world.physical_size,world.camera,world.player.is_on_floor())
	if active_tool=="portal-gun" and held_mesh.visible:portals.emit_shot(_muzzle(tool_aim))
func _sync_ice_prisons(dt:float):
	for id in ice_prisons.keys():
		var prison:Node3D=ice_prisons[id]
		var body:Node3D=prison.target
		if not is_instance_valid(body) or body.frozen<=0. or body.stored or body.portal_in_transit:
			prison.hide();prison.queue_free();ice_prisons.erase(id)
	for id in foxes.keys():
		var body:Node3D=foxes[id]
		if not is_instance_valid(body) or body.frozen<=0. or body.stored or body.portal_in_transit:continue
		if not ice_prisons.has(id):
			var prison:=IcePrison.new()
			prison.name="FrozenCreature_"+str(id);add_child(prison);prison.build(body);ice_prisons[id]=prison
		ice_prisons[id].sync(dt*float(body.time_pace))

func tick(dt:float):
	if is_instance_valid(rift_camera):rift_camera.tick(dt)
	if is_instance_valid(self_hack):self_hack.tick(dt)
	if is_instance_valid(direct_hack):direct_hack.tick(dt)
	if is_instance_valid(flute):flute.tick(world_clock.sim_delta(dt),dt)
	if is_instance_valid(alchemy):alchemy.tick(dt)
	if is_instance_valid(phantom_wand):phantom_wand.tick(dt)
	if is_instance_valid(door_runtime):door_runtime.tick()
	physics_clock+=dt
	if is_instance_valid(stamp_runtime):stamp_runtime.tick(dt,world_clock.sim_delta(dt))
	if is_instance_valid(module_bank):module_bank.tick(world_clock.sim_delta(dt),0. if world.player_outside else world_clock.luna_delta(dt))
	if is_instance_valid(catalog):catalog.tick(world_clock.sim_delta(dt))
	if is_instance_valid(remote_printer):remote_printer.tick(dt)
	if is_instance_valid(prism):prism.tick()
	script_recovery.tick(dt);supernova.tick(world_clock.sim_delta(dt))
	for id in cooldowns.keys():cooldowns[id]=maxf(0.,float(cooldowns[id])-dt)
	var actor_dt:float=dt if world_clock.luna_scale()>0. else 0.
	if not cast_channel:mana=minf(100.,mana+actor_dt*4.)
	if pending_spell>=0 and actor_dt>0.:
		pending_delay-=actor_dt
		if pending_delay<=0.:
			var id:=pending_spell;pending_spell=-1
			_release_spell(id,pending_aim)
	# Input latch/windup, cooldown and mana recovery are unscaled real time.
	# Once launched, a projectile is an object in the advancing world.
	if is_instance_valid(hidden_hack):hidden_hack.tick(dt,world_clock.sim_delta(dt))
	temporal_wand.tick(dt)
	time_echo.tick()
	if is_instance_valid(illusion_wand):illusion_wand.tick(world_clock.sim_delta(dt))
	if is_instance_valid(spatial_wand):spatial_wand.tick()
	if actor_dt>0.:_tick_magic(actor_dt)
	_tick_projectiles(world_clock.sim_delta(dt));_tick_capsule(world_clock.sim_delta(dt))
	var elemental_dt:float=world_clock.sim_delta(dt)
	if elemental_dt>0.:
		earth_spell.tick(elemental_dt);water_spell.tick(elemental_dt);flora_spell.tick(elemental_dt)
		ice_ground.advance(elemental_dt)
	_sync_ice_prisons(dt)
	portals.tick(dt)
	if pull_held:
		if world_clock.scale()<=0. or world_clock.luna_scale()<=0. or not _pull_still_valid():release_pull()
		else:
			var approach:Vector3=pull_target.global_position-world.player.global_position
			approach.y=0.
			if approach.length_squared()<.01:approach=world.girl.global_basis.z
			_pull_age+=dt
			var to:Vector3=world.player.global_position+approach.normalized()*.83+Vector3.UP*.43
			if not pull_target is FoxBody:
				var cursor:Vector3=aim_point(mouse_pos)-world.player.global_position;cursor.y=0.
				if cursor.length_squared()<.01:cursor=approach
				var gap:=_pull_gap(pull_target)
				to=world.player.global_position+cursor.normalized()*clampf(cursor.length(),gap,maxf(gap,100.*Stage.UNIT))+Vector3.UP*.43
			var error:Vector3=to-pull_target.global_position
			var force:Vector3=error*32.-_pull_velocity(pull_target)*8.+Vector3.UP*minf(pull_target.mass*19.,42.)
			if not pull_target is FoxBody:
				force=(error*28.-_pull_velocity(pull_target)*9.)*pull_target.mass+Vector3.UP*float(ProjectSettings.get_setting("physics/3d/default_gravity",19.))*gravity_for("AFFECTS_OBJECTS")*pull_target.mass
			# Finite Newton force: real mass changes acceleration, a massive
			# boulder cannot be lifted like a tiny fox.
			if not pull_reverse and (pull_target is FoxBody or _pull_age>=.14):
				# A deliberately raised threshold authorizes a heavier load. Maintain
				# the original bounded force profile at <=3 units; scale the finite
				# budget for newly authorized heavy bodies so floor friction cannot
				# make an otherwise valid pull completely inert.
				var load_factor:=maxf(1.,pull_target.mass/3.)
				_pull_force(pull_target,force.limit_length(65.)*load_factor)
			if not is_instance_valid(pull_fx):pull_fx=FX.new();add_child(pull_fx)
			var endpoint:Vector3=_pull_point(pull_target)
			pull_fx.beam(-2,_muzzle(endpoint),endpoint)

	for k in foxes.keys():
		var b:RigidBody3D=foxes[k]
		if not is_instance_valid(b):foxes.erase(k);continue
		var next_gravity:float=gravity_for("AFFECTS_CREATURES" if bool(b.get_parameter("alive")) else "AFFECTS_OBJECTS")
		if not is_equal_approx(b.gravity_multiplier,next_gravity):
			b.gravity_multiplier=next_gravity
			# Wake a resting body only when the actual field changes; do
			# not modify its personal gravity, mass, velocity or capture.
			b.gravity_scale=float(b.get_parameter("gravity_scale"))*next_gravity*b.time_pace*b.time_pace
			if not b.stored and not b.portal_pending():b.sleeping=false
		if b.global_position.y< -3. and not b.stored and not b.portal_pending():
			# Restore in the same actual region, even while Luna explores the other.
			var region_start:Vector3=preload("res://world/lake_stage.gd").ground_point(Vector2(640,620)) if b.global_position.x>20. else preload("res://world/hybrid_stage.gd").ground_point(Vector2(745,490))
			b.local_history_epoch+=1;b.global_position=region_start+Vector3.UP*.1;b.linear_velocity=Vector3.ZERO
	if is_instance_valid(hud):
		hud.set_status([health,mana,stamina],[max_health,100.,100.])
		var uv:Vector2=world.stage.source_point(world.player.global_position)/world.stage.VIEW
		var markers:Dictionary={}
		for k in foxes:
			var f:RigidBody3D=foxes[k]
			if is_instance_valid(f) and not f.stored and not f.portal_pending() and (f.global_position.x>20.)==(world.player.global_position.x>20.):markers[k]={"kind":f.species,"position":world.stage.source_point(f.global_position)/world.stage.VIEW}
		if is_instance_valid(world.lake):
			for k in world.lake.clones:
				var c:Node3D=world.lake.clones[k]
				if is_instance_valid(c) and not c.portal_in_transit and (c.global_position.x>20.)==(world.player.global_position.x>20.):markers[k]={"kind":"luna","position":world.stage.source_point(c.global_position)/world.stage.VIEW}
		hud.set_position_marker(world.camera.unproject_position(world.player.global_position+Vector3.UP*.40),uv,markers)
		hud.set_time(world_clock.minute_of_day())
		for k in cooldowns:hud.set_spell_cooldown(k,cooldowns[k])
