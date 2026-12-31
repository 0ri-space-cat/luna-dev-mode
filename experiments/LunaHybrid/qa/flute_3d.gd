extends SceneTree
const Scene=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Music=preload("res://scripts/runtime2d/flute_2d.gd")
var hz:=60
var w:Node
var g:Node
func _initialize():call_deferred("test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool,repeat:=false):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;e.echo=repeat;root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func phrase(value:String):
	for letter:String in value:
		tap({"U":KEY_UP,"D":KEY_DOWN,"L":KEY_LEFT,"R":KEY_RIGHT}[letter]);await frames(1)
func click(p:Vector2):
	var move:=InputEventMouseMotion.new();move.position=p;root.push_input(move,true)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;root.push_input(e,true)
func test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz)
	g=w.gameplay;var body:RigidBody3D=g.foxes["MEADOWS_FOX"]
	assert(is_instance_valid(g.flute) and g.flute.players.size()==4)
	assert(g.flute.players.U.stream!=g.flute.players.D.stream)
	# Select through the original visible tool wheel/catalog, as in the actual game.
	tap(KEY_TAB);await frames(2);var hud:Node=g.hud.hud
	assert(hud.wheel_open)
	click(hud.screen(hud.wheel_center()));await frames(2);assert(hud.catalog_open)
	var index:int=hud.catalog_tools().find("flute");assert(index>=0)
	var viewport:Vector2=root.get_visible_rect().size
	click(viewport*.5+(hud.catalog_tile(index).get_center()-hud.DESIGN*.5)*hud.vitals_scale(viewport));await frames(3);assert(g.active_tool=="flute" and g.tool_is_carried("flute") and not hud.catalog_open)
	# Only the E-owned context produces notes. Ordinary arrows don't append a phrase.
	tap(KEY_UP);await frames(2);assert(g.flute.music.phrase.is_empty())
	# Place a real fox at a safe nearby point, not at a mock UI target.
	var p:Vector3=w.player.global_position+Vector3.RIGHT*.95;p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)+.06
	body.global_position=p;body.linear_velocity=Vector3.ZERO;body.apply_changes({"behavior_mode":"IDLE","ai_enabled":true,"asleep":false});await frames(hz/2)
	assert(g.flute.hears(body),str([w.player.global_position,body.global_position,body.grounded]))
	var old:Vector3=w.player.global_position
	key(KEY_E,true);await frames(2);assert(g.flute.playing)
	key(KEY_W,true);await frames(hz/4);key(KEY_W,false);assert(w.player.global_position.distance_to(old)<.10)
	key(KEY_UP,true);key(KEY_UP,true,true);key(KEY_UP,false);await frames(1);assert(g.flute.music.phrase=="U")
	await phrase("RULDR");assert(g.flute.last_melody=="M02" and g.flute.last_effect and g.flute.music.phrase.is_empty() and g.flute.attraction_remaining>13.)
	var initial:float=body.global_position.distance_to(w.player.global_position);await frames(hz);assert(body.global_position.distance_to(w.player.global_position)<initial-.05,str([initial,body.global_position,body.music_goal]))
	# Same physical held crystal; wrist anchors and real mesh never replaced.
	assert(is_instance_valid(g.held_mesh) and g.held_name=="flute" and g.held_mesh.visible and g.grip.hands.size()==2)
	body.apply_changes({"ai_enabled":false});body.global_position=p;body.linear_velocity=Vector3.ZERO;await frames(hz/2)
	assert(body.grounded and g.flute.hears(body),str([body.global_position,body.grounded]))
	await phrase("ULDULD");assert(g.flute.last_melody=="M11" and g.flute.last_effect and body.music_sleep_remaining>29. and bool(body.get_parameter("asleep")),str([g.flute.last_melody,g.flute.last_effect,body.music_sleep_remaining,body.grounded]))
	key(KEY_E,false);await frames(2);assert(not g.flute.playing and g.flute.music.phrase.is_empty() and not g.flute.note_label.visible)
	# Sleep is local simulation time, leaves manual ASLEEP untouched and respects storage.
	var nap:float=body.music_sleep_remaining;body.begin_magic_stasis(2.);await frames(hz/2);assert(is_equal_approx(nap,body.music_sleep_remaining));body.end_magic_stasis();await frames(4)
	body.music_sleep_remaining=.10;await frames(hz/3);assert(not bool(body.get_parameter("asleep")))
	body.apply_changes({"asleep":true});body.music_sleep_remaining=.10;await frames(hz/3);assert(bool(body.get_parameter("asleep")));body.apply_changes({"asleep":false})
	key(KEY_E,true);await frames(2);assert(g.flute.playing);await phrase("UR");tap(KEY_ESCAPE);await frames(2);assert(not g.flute.playing and g.flute.music.phrase.is_empty());key(KEY_E,false)
	print("PASS real flute held E, arrow notes/echo rejection, actual attraction/sleep with local pace, cancel and original mesh ",hz);quit()
