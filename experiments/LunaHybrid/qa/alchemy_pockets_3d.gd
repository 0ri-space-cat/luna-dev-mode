extends SceneTree
## Actual laboratory and physical pocket integration. No synthetic pocket API.
const Scene=preload("res://meadow.tscn")
const Recipes=preload("res://mechanics/alchemy_recipes_3d.gd")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node;var g:Node;var a:Node;var p:Node;var hz:=30;var proof:=""
func _initialize():call_deferred("run")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func motion(v:Vector2):
	var e:=InputEventMouseMotion.new();e.position=v;root.push_input(e,true)
func click(v:Vector2):
	motion(v)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=v;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func rune(id:String):
	for b in a.panel._runes:
		if b.rune_id==id:click(b.get_global_rect().get_center());await process_frame;return
	assert(false)
func open_lab():
	g.select_tool("mia-lab");await frames(2);tap(KEY_E);await process_frame;assert(a.active() and paused and a.panel._runes.size()==15)
func brew(ids:Array[String]):
	await open_lab()
	for id in ids:await rune(id)
	assert(a.panel._picks==ids and not a.panel._brew.disabled,str([a.panel._picks,a.panel._result.text]))
	var old:int=p.records.size();click(a.panel._brew.get_global_rect().get_center());await process_frame
	assert(a.panel._mixing)
	await create_timer(.76,true).timeout;await process_frame
	assert(not a.active() and not paused and p.records.size()==old+1 and p.selected())
	var r:Dictionary=p.active_record();assert(r.portions==1 and r.kind=="drink" and r.effects==Recipes.effects(Recipes.resolve(ids)))
	return r.id
func run():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ALCHEMY_PROOF")
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;a=g.alchemy;p=g.pockets
	assert(p.slots[0]=="HEALTH_POTION" and p.slots[1]=="DONUT" and p.records.size()==2)
	# Actual E panel path, disabled invalid/unsupported formulas, original visuals.
	await open_lab();await rune("Geo");await rune("Cryo")
	assert(Recipes.resolve(a.panel._picks)=="ALC-R46" and a.panel._brew.disabled)
	await shot("01-original-altar-2-runes")
	await rune("Geo");await rune("Cryo");await rune("Eterna")
	assert(not a.panel._brew.disabled and a.panel._picks==["Eterna"])
	await shot("02-healing-flask")
	click(a.panel._brew.get_global_rect().get_center());await process_frame;assert(a.panel._mixing)
	await create_timer(.76,true).timeout;await process_frame
	assert(not a.active() and not paused and p.records.size()==3 and p.active_record().id=="BREWED_VIAL_1" and a.recipe_brewed("ALC-R12"))
	var heal_id:String=p.active_id();var r:Dictionary=p.active_record();assert(r.portions==1 and r.effects==Recipes.effects("ALC-R12"))
	g.health=40.;tap(KEY_E);await frames(ceili(hz*.65));assert(not p.owns(heal_id) and g.health>=65. and p.last_consumed==heal_id)
	await shot("03-consumed-healing")
	# Next actual brewed dose becomes a one-portion physical item.
	var wind_id:String=await brew(["Anemo"]);assert(a.recipe_brewed("ALC-R04"));await shot("04-wind-pocket")
	# Actual cursor LMB throws the selected vial; spending happens only once.
	w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(ceili(hz*.4))
	var b:RigidBody3D=g.foxes.values()[0];b.apply_changes({"ai_enabled":false});b.global_position=w.player.global_position+Vector3.RIGHT*.90;b.linear_velocity=Vector3.ZERO;await frames(2)
	var screen:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.35)
	var used:int=p.consumed;click(screen);await frames(3)
	assert(p.consumed==used+1 and not p.owns(wind_id) and a.flights.size()==1,str([p.consumed,used,p.active_id(),a.flights.size(),screen]))
	await shot("05-real-flight")
	await frames(hz);assert(a.flights.is_empty() and a.last_launch_hit.get("target")==b.entity_id and b.entity_id in a.last_contacts,str([a.last_launch_hit,a.last_contacts,b.global_position,w.player.global_position]))
	# No duplicate from same click; only the real accepted portions left the pocket.
	assert(p.consumed==used+1)
	print("PASS real E/HUD lab brew, disabled unsupported recipes, physical starting and brewed portions, E drink and LMB throw ",hz)
	quit()
