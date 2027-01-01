extends SceneTree
const Scene=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Clock=preload("res://mechanics/world_clock_3d.gd")
const Daylight=preload("res://world/daylight_3d.gd")
var w:Node
var g:Node
var hz:=60
func _initialize():call_deferred("test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func click(p:Vector2):
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func open_clock():
	var p:Vector2=g.hud.hud.clock_rect().get_center()
	assert(g.hud.hud.hit(p)=="CLOCK")
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m,true)
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;root.push_input(e,true)
	await frames(ceili(hz*3.1))
	e=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=false;root.push_input(e,true)
	await frames(2)
func unlock_pointer():
	for b:RigidBody3D in g.foxes.values():b.capture()
	w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
	w.girl.rotation.y=PI*.5
	var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
	var p:Vector2=o+Vector2(g.direct_hack._screen_reach()*.7,0.)
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m,true);await frames(3)
	key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false)
	assert(g.hud.editor.visible and g.hud.editor.id=="PLAYER_CURSOR")
	var sw:CheckButton=g.hud.editor.controls["HACK_VIA_CURSOR"]
	click(sw.get_global_rect().get_center());await save()
	assert(g.direct_hack.flags.HACK_VIA_CURSOR)
func enter_time(value:String):
	var field:LineEdit=g.hud.editor.controls["TIME"]
	click(field.get_global_rect().get_center());field.text=value;field.text_changed.emit(value)
func save():
	var e:Control=g.hud.editor
	click(e.global_position+Vector2(226,e.size.y-41));await frames(2)
func test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2);g=w.gameplay
	# Repeat-route fixture: knowledge only, never grants cursor authority.
	g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
	for bad in ["1:00","24:00","12:60","ab:cd","12:3"," 0:00",12, null]:assert(Clock.exact_time(bad)==-1,str(bad))
	assert(Clock.exact_time("00:00")==0 and Clock.exact_time("23:59")==1439)
	assert(g.world_clock.set_pace_scale(.5));await frames(2)
	var pace:float=g.world_clock.scale();var original:float=g.world_clock.precise_minute_of_day()
	g.apply_hack("CLOCK",{"TIME":"01:00"});assert(g.world_clock.precise_minute_of_day()==original)
	g.select_tool("remote");await frames(2);await open_clock();assert(not paused and not g.hud.editor.visible and not g.click_goal.is_finite())
	g.select_tool("wand");await frames(2)
	var token:String=g.wands.hack_wand_token();g.wands.modes[token]="PLAYFUL"
	await open_clock();assert(not paused and not g.hud.editor.visible and not g.click_goal.is_finite())
	g.wands.modes[token]="DEVELOPER"
	await open_clock();assert(not paused and not g.hud.editor.visible)
	await unlock_pointer()
	await open_clock();assert(paused and g.hud.clock_hack_open())
	assert(g.hud.editor.controls.size()==1 and g.hud.editor.controls["TIME"].text==g.hud.hud.clock_string())
	var frozen:float=g.world_clock.world_seconds;var phase:float=g.world_clock.precise_minute_of_day();var pos:Vector3=w.player.global_position
	await frames(hz/2);assert(g.world_clock.world_seconds==frozen and g.world_clock.precise_minute_of_day()==phase and w.player.global_position==pos)
	enter_time("24:00");await save();assert(paused and g.hud.clock_hack_open() and not g.hud.editor.validation_error.is_empty() and g.world_clock.precise_minute_of_day()==phase)
	enter_time("01:15");await save();assert(not paused and not g.hud.editor.visible and g.hud.hud.clock_string()=="01:15")
	assert(absf(g.world_clock.precise_minute_of_day()-75.)<.2 and g.world_clock.world_seconds-frozen<.2 and g.world_clock.scale()==pace)
	var s:=Daylight.at_minute(g.world_clock.precise_minute_of_day());assert(w.daylight.outside_ambient.is_equal_approx(s.ambient) and w.daylight.night_mix>.8)
	await open_clock();assert(paused);var before_cancel:float=g.world_clock.precise_minute_of_day()
	enter_time("12:00");tap(KEY_ESCAPE);await frames(2);assert(not paused and not g.hud.editor.visible and absf(g.world_clock.precise_minute_of_day()-before_cancel)<.2)
	await open_clock();assert(paused);g.wands.modes[token]="PLAYFUL";await process_frame;await process_frame;assert(not paused and not g.hud.editor.visible)
	g.wands.modes[token]="DEVELOPER";await open_clock();enter_time("12:00");await save()
	assert(not paused and g.hud.hud.clock_string()=="12:00" and w.daylight.ambient==Color.WHITE and g.world_clock.scale()==pace)
	print("PASS real clock HUD edit, developer custody, exact HH:MM, modal pause, cancel, invalid/expired lease, calendar phase only and daylight ",hz);quit()
