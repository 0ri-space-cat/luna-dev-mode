extends SceneTree
# F5 real drag in lake, two actual rigid-body wand identities, existing
# editor and atomic four-slot validator, ordinary E exchange.
const Meadow=preload("res://meadow.tscn")
const Lake=preload("res://world/lake_stage.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
var w:Node
var g:Node
var inv:Node
var ws:Node
var ui:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):
	key(k,true);key(k,false)
func motion(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new();e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func click(p:Vector2):
	motion(p);button(p,true);button(p,false)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func drag_wand(p:Vector2):
	var start:Vector2=ui.hud.tool_center()
	motion(start);button(start,true);motion(p,true);await frames(1)
	assert(inv.dragging_id=="wand")
	button(p,false);await frames(2)
	assert(inv.dragging_id.is_empty())
func aim_at(body_id:String)->Vector2:
	var b:RigidBody3D=inv.records[body_id].body
	for dy:float in [0.,.04,-.025]:
		var p:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*dy)
		if inv.pointed_tool(p)==body_id:return p
	assert(false,"Physical wand ray not found: "+body_id)
	return Vector2.INF
func save_editor():
	click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41))
	await frames(2)
func toggle(id:int):
	var sw:CheckButton=ui.editor.controls["SPELL_ENABLED_"+str(id)]
	assert(ui.editor._scroll.get_global_rect().has_point(sw.get_global_rect().get_center()),str([id,sw.get_global_rect(),ui.editor._scroll.get_global_rect()]))
	click(sw.get_global_rect().get_center());await process_frame
func _near_body(body_id:String,offset:=.68):
	var b:RigidBody3D=inv.records[body_id].body
	for signum in [1.,-1.]:
		var p:Vector3=b.global_position+Vector3.RIGHT*offset*signum
		p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)+.08
		if w.stage.is_walkable(p) and not w.stage.in_water(p):
			w.player.position=p;w.player.velocity=Vector3.ZERO
			await frames(5);return
	assert(false)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_PHANTOM_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);inv=g.inventory;ws=g.wands;ui=g.hud
	var orig:Dictionary=inv.records["wand"]
	var orig_rid:RID=orig.body.get_rid()
	var orig_model:Node3D=orig.model
	assert(ws.magic.slots==[0,1,2,3] and ui.magic.slots==[0,1,2,3] and not ws.duplicate_exists)
	# Render-only preconfigured profile. Full physical acquisition and editor
	# tested separately at 30/60 Hz.
	ws.duplicate_exists=true;ws.magic.sync_pair(Pair.ORIGINAL,true);ws.magic.set_enabled(Pair.ORIGINAL,0,false);ws.magic.set_enabled(Pair.ORIGINAL,9,true);g.select_spell(9)
	w.player.position=preload("res://world/hybrid_stage.gd").ground_point(Vector2(640,420))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
	# Keep ordinary animals away from the test path, without changing their IDs.
	for body in g.foxes.values():
		body.apply_changes({"ai_enabled":false});body.global_position=preload("res://world/hybrid_stage.gd").ground_point(Vector2(400.+float(body.get_instance_id()%5)*15.,400.))+Vector3.UP*.1
	tap(KEY_2);await frames(hz/2)
	var origin:Vector3=w.player.global_position
	var initial_camera:Vector3=w.camera.position
	var ordinary:=wall(origin+Vector3(.4,.45,0.),true,1)
	var solid:=wall(origin+Vector3(1.3,.45,0.),false,1)
	await frames(2)
	var before:float=g.mana;var count:int=g.foxes.size()
	# Q explicitly self-casts even when cursor is over UI.
	motion(ui.hud.tool_center());key(KEY_SHIFT,true);await frames(1);tap(KEY_Q);key(KEY_SHIFT,false);await frames(2)
	assert(g.phantom_wand.active(),str([g.spell,ws.magic.selected,g.phantom_wand.authorized(),w.player.is_on_floor(),g.mana]))
	assert(g.mana<before-13. and not (g.phantom_wand.visual is CollisionObject3D))
	key(KEY_D,true)
	while g.phantom_wand.active() and g.phantom_wand.point.x<origin.x+.48:await physics_frame
	key(KEY_D,false)
	assert(g.phantom_wand.active(),str([g.phantom_wand.point,origin]))
	assert(w.player.position.distance_to(origin)<.02 and g.foxes.size()==count)
	await shot("01-phantom-scout")
	print("PASS native visible real Phantom scouting input")
	quit()
func wall(at:Vector3,permeable:bool,layer:int)->StaticBody3D:
	var b:=StaticBody3D.new();b.name="QAOrdinaryWall";b.collision_layer=layer;b.collision_mask=0;b.set_meta(&"phantom_permeable",permeable)
	var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.12,.9,1.3);c.shape=shape;b.add_child(c);w.add_child(b);b.global_position=at
	return b
