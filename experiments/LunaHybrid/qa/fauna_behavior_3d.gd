extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var fox:RigidBody3D
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func click(at:Vector2):
	var m:=InputEventMouseMotion.new();m.position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func gap()->float:
	var offset:Vector3=fox.global_position-w.player.global_position;offset.y=0.;return offset.length()
func set_mode(mode:String):
	g.select_tool("wand")
	var at:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.43*fox.size_current)
	assert(g.target_fox(at)==fox)
	w.girl.rotation.y=atan2(fox.global_position.x-w.player.global_position.x,fox.global_position.z-w.player.global_position.z)
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=down;root.push_input(e,true)
	await frames(ceili(hz*2.7));var editor:Control=g.hud.editor;assert(editor.visible)
	editor.show_tab("Поведение");await frames(2)
	var drop:OptionButton=editor.controls["behavior_mode"];var index:=-1
	for i in drop.item_count:
		if drop.get_item_metadata(i)==mode:index=i
	assert(index>=0)
	drop.select(index);drop.item_selected.emit(index)
	if mode=="ATTACK":await shot("02-attack-editor")
	click(editor.global_position+Vector2(226,editor.size.y-41));await frames(2)
	assert(not editor.visible and fox.get_parameter("behavior_mode")==mode)
func prepare(distance:float):
	fox.record.set_parameter("behavior_mode","IDLE");fox.pursuit.clear()
	w.player.global_position=w.start_pos;w.player.velocity=Vector3.ZERO
	fox.global_position=w.player.global_position+Vector3(0.,-.07,-distance);fox.linear_velocity=Vector3.ZERO
	fox.model.rotation.y=0.
	await frames(ceili(.25*hz));assert(w.player.is_on_floor() and fox.grounded)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_BEHAVIOR_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2);g=w.gameplay
	for b in g.foxes.values():
		if b.species=="fox":fox=b
		else:b.capture()
	assert(is_instance_valid(fox))
	await prepare(1.30);await shot("01-neutral")
	await set_mode("CHASE")
	var start:=gap();var hp:float=g.health
	await frames(hz*3)
	var arrival:=gap();print("CHASE ",start," → ",arrival," radii ",fox.pursuit._radius())
	assert(arrival<start-.2 and arrival>=fox.pursuit._radius()+.10 and g.health==hp and not fox.pursuit.angry)
	var at:Vector3=w.player.global_position;w.player.global_position=at+Vector3(0,0,-.18);await frames(hz)
	assert(gap()>fox.pursuit._radius()+.08 and g.health==hp)
	await prepare(1.05);await set_mode("ATTACK")
	var phases:Dictionary={};var first_hit:=false;var previous:=hp;var first_gap:=0.;var retreat_gap:=0.
	for i in hz*7:
		await physics_frame
		var cycle:String=fox.pursuit.phase
		if not cycle.is_empty():phases[cycle]=true
		if cycle=="WINDUP" and not first_hit and not phases.has("shot"):
			phases.shot=true;await shot("03-windup-angry")
		if g.health<previous:
			assert(g.health==previous-1. and cycle=="RETREAT")
			if not first_hit:first_hit=true;first_gap=gap()
			previous=g.health
		if first_hit:retreat_gap=maxf(retreat_gap,gap())
		if first_hit and cycle=="RECOVER":break
	print("ATTACK ",phases," health ",g.health," gap ",first_gap," retreat ",retreat_gap)
	assert(first_hit and phases.has("WINDUP") and phases.has("LUNGE") and phases.has("RETREAT") and phases.has("RECOVER") and retreat_gap>first_gap+.08)
	assert(fox.model.angry_brows.visible)
	# Every known phase owns exactly the state used by history. Invalid
	# arbitrary phase is denied; no extra strike occurs during retreat.
	var state:Dictionary=fox.pursuit.snapshot();assert(fox.pursuit.valid_state(state) and not fox.pursuit.valid_state({"phase":"LUNGE","remaining":99.}))
	hp=g.health;await frames(ceili(.12*hz));assert(g.health==hp)
	# Relation + other physical conditions cancel and cannot damage.
	fox.record.set_parameter("luna_relation","FRIEND");await frames(hz);assert(g.health==hp and fox.pursuit.phase=="" and not fox.model.angry_brows.visible)
	fox.record.set_parameter("luna_relation","NEUTRAL");await prepare(.66);fox.record.set_parameter("behavior_mode","ATTACK");fox.frozen=2.;await frames(hz);assert(g.health==hp and not fox.pursuit.angry)
	fox.frozen=0.;fox.record.set_parameter("behavior_mode","ATTACK");fox.music_sleep_remaining=2.;await frames(hz);assert(g.health==hp and not fox.pursuit.angry)
	fox.music_sleep_remaining=0.;fox.record.set_parameter("behavior_mode","ATTACK")
	var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0;var collider:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(1.,2.,.08);collider.shape=box;wall.add_child(collider);w.add_child(wall);wall.global_position=fox.global_position.lerp(w.player.global_position,.5)+Vector3.UP*.5
	await frames(hz);assert(g.health==hp);wall.queue_free()
	fox.capture();await frames(3);assert(fox.pursuit.phase=="" and not fox.model.angry_brows.visible)
	print("PASS real editor ATTACK / ordinary CHASE separation, contact HP 1, windup-lunge-retreat-recover, relation/stasis/obstacle/held guards, state ",hz);quit()
