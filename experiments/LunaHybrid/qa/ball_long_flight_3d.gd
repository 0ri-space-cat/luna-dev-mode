extends SceneTree
const Scene=preload("res://meadow.tscn")
var w:Node
var g:Node
var hz:=60
func _initialize():call_deferred("test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func motion(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func launch(p:Vector2,id:int)->Dictionary:
	g.select_tool("wand");g.select_spell(id);g.cooldowns.clear();g.mana=100.;await frames(3)
	var n:int=g.releases;motion(p);key(KEY_SHIFT,true);await frames(ceili(.19*hz));button(p,true);button(p,false);key(KEY_SHIFT,false)
	for i in hz:
		await physics_frame
		if g.releases==n+1 and not g.projectiles.is_empty():return g.projectiles.back()
	assert(false,"No actual short cast");return {}
func test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2);g=w.gameplay
	preload("res://qa/legacy_wand_profile_fixture.gd").install(g)
	for body in g.foxes.values():body.capture()
	var base:Vector3=w.player.global_position+Vector3.UP*.76
	var point:Vector2=w.camera.unproject_position(base+Vector3(-2.,0.,-.45))
	var row:=await launch(point,2);var start:Vector3=row.node.launch;var axis:Vector3=row.vel.normalized()
	assert(is_equal_approx(row.vel.length(),13.) and row.source_stage==w.stage)
	var previous:Vector3=row.pos;var furthest:=0.;var beyond:=false
	for i in hz*3:
		await physics_frame
		if g.projectiles.is_empty():break
		var step:float=previous.distance_to(row.pos)
		assert(absf(step-13./hz)<.025,str([step,previous,row.pos]))
		previous=row.pos;furthest=start.distance_to(previous)
		if furthest>g.SPELL_REACH+.05:
			beyond=true;assert(is_instance_valid(row.node) and not is_instance_valid(g.lightning_contact_fx))
	assert(beyond and g.projectiles.is_empty(),str([furthest,beyond]))
	# Next real cast encounters something only beyond the old reach. A
	# physical barrier is placed across the known actual wand trajectory.
	await frames(hz);var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0;w.add_child(wall)
	var box:=BoxShape3D.new();box.size=Vector3(1.0,1.4,.15);var col:=CollisionShape3D.new();col.shape=box;wall.add_child(col)
	wall.global_transform=Transform3D(Basis.looking_at(axis,Vector3.UP,true),start+axis*4.55)
	await frames(2);row=await launch(point,2);start=row.node.launch
	var touched:=false
	for i in hz:
		await physics_frame
		if not is_instance_valid(g.lightning_contact_fx):continue
		var fx:Node3D=g.lightning_contact_fx
		if fx.contact_target==wall:
			assert(start.distance_to(fx.contact_world)>g.SPELL_REACH);touched=true;break
	assert(touched and g.projectiles.is_empty(),"actual beyond-range wall gets a lightning contact")
	wall.queue_free();await frames(hz)
	for item in [[0,7.],[1,5.2]]:
		row=await launch(point,int(item[0]));assert(is_equal_approx(row.vel.length(),float(item[1])))
		for i in hz*4:
			await physics_frame
			if g.projectiles.is_empty():break
		assert(g.projectiles.is_empty())
	print("PASS real ball flight beyond fixed beam reach, steady 13 m/s, physical wall impact, ice/fire short pace and finite cleanup ",hz);quit()
