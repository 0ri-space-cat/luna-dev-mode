extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func ticks(n:int):
	for i in n:await physics_frame
	await process_frame
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func speed_count(fields:Array)->int:return fields.filter(func(f):return f.id=="speed").size()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://speed_editor_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await ticks(12)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w.hud.activate_tool("wand"))
	place(w.actor,Vector2(590,440))
	var turtle:Node=w._spawn_demo_fauna(w.TURTLE_ID,"turtle","Черепашка",[Vector2(435,395),Vector2(435,395)],1.0,1.35)
	assert(is_instance_valid(turtle))
	w._turtle=turtle
	w._turtle_cel=w._add_fauna_visual(turtle,"turtle")
	w.fire.track_body(turtle,w._turtle_cel)
	assert(turtle.set_parameter("speed",.4))
	var creatures:Array=[w._fox,turtle]
	for body in creatures:
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
	for i in creatures.size():
		var b:Node=creatures[i]
		var other:Node=creatures[1-i]
		place(other,Vector2(850,440))
		place(b,Vector2(680,440))
		await ticks(5)
		var spec:Dictionary=w.target_schema(b.entity_id)
		assert(speed_count(spec.tabs["Физика"])==1 and speed_count(spec.tabs.get("Поведение",[]))==0)
		assert(spec.tabs["Физика"][1].id=="speed","physical field second, visible without scrolling among size/mass")
		var p:Vector2=w._hack_pick_rect(b).get_center()
		click(p)
		assert(w.editor.visible and w._target==b.entity_id)
		w.editor.show_tab("Физика")
		assert(w.editor.controls.has("speed"))
		var before:float=b.movement_multiplier()
		var old:float=b.get_parameter("speed")
		var speed:=old*2.
		assert(w.commit_target(b.entity_id,{"speed":speed}))
		assert(is_equal_approx(float(b.get_parameter("speed")),speed) and b.movement_multiplier()>before*1.9)
		w.close_target()
	await ticks(3)
	var snapshot:Dictionary=Profile.make(w)
	assert(w.restore_meadow_profile(snapshot))
	assert(is_equal_approx(float(w.entities.get_entity(w.FOX_ID).get_parameter("speed")),1.8))
	assert(is_equal_approx(float(w.entities.get_entity(w.TURTLE_ID).get_parameter("speed")),.8))
	print("PASS speed is visible once in physical tab and retains real movement multiplier and save restore ",hz," ",root.size)
	quit()
