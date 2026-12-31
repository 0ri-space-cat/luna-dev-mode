extends SceneTree
# Uncut gameplay capture, using the ordinary live placement/size/keyboard
# inputs. No overlays or motion graphics replace the actual 3D scene.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func aim(at:Vector3):
	var e:=InputEventMouseMotion.new();e.position=w.camera.unproject_position(at);root.push_input(e,true)
func press_at(at:Vector3,button:MouseButton):
	aim(at)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=w.camera.unproject_position(at);e.button_index=button;e.pressed=down;root.push_input(e,true)
func key(code:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=down;Input.parse_input_event(e)
func _test():
	Engine.physics_ticks_per_second=30
	root.size=Vector2i(1280,720)
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(24)
	var g:Node=w.gameplay
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		if b.species=="fox":
			b.capture();await frames(2);assert(b.release_at(Stage.ground_point(Vector2(830,510))))
	g.select_tool("portal-gun")
	var a:=Stage.ground_point(Vector2(640,450))
	var b:=Stage.ground_point(Vector2(766,450))
	aim(a);await frames(16)
	press_at(a,MOUSE_BUTTON_LEFT);await frames(18)
	aim(b);await frames(15)
	press_at(b,MOUSE_BUTTON_RIGHT);await frames(26)
	assert(g.portals.pair_ready() and g.portals.player_transit.delay_for(g.portals.mouths[0],g.portals.mouths[1])<=.661)
	# Put cursor over the real HUD so the live aim outline is hidden;
	# the two colored spatial mouths remain fully legible.
	var m:=InputEventMouseMotion.new();m.position=g.hud.hud.tool_center();root.push_input(m,true)
	key(KEY_W,true)
	for j in 150:
		await physics_frame
		if g.portals.traversal_count>0:break
	key(KEY_W,false)
	assert(g.portals.traversal_count==1)
	await frames(35)
	key(KEY_D,true);await frames(20);key(KEY_D,false)
	await frames(35)
	print("PASS actual uncut F5 floor-pair reel")
	quit()
