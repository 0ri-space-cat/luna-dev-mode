extends SceneTree
# Test through F5 scene and real input. Native viewport captures show actual
# pair, size control, paired view, flight and opposite region.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
var w:Node
var g:Node
var p:Node
var ui:Node
var proof:=""
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func snap(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func move(to:Vector2):
	var e:=InputEventMouseMotion.new();e.position=to;root.push_input(e,true)
func click(to:Vector2,button:=MOUSE_BUTTON_LEFT):
	move(to)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=to;e.button_index=button;e.pressed=down;root.push_input(e,true)
func key(code:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e)
func tap(code:Key):
	key(code,true);key(code,false)
func world_screen(at:Vector3)->Vector2:return w.camera.unproject_position(at)
func opening(slot:int)->float:
	return float(p.mouths[slot].get("opening",-1.)) if not p.mouths[slot].is_empty() else -1.
func capture_opening(at:Vector3,slot:int):
	var target:=world_screen(at)
	assert(p.candidate(target).get("valid",false))
	click(target,MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT)
	await frames(1)
	assert(p.pair_mask()&(1<<slot)!=0)
	assert(not p.portal_ready(slot))
	assert(not p.surfaces[slot].visible)
	var stage:=0
	var elapsed:=0
	for i in hz*2:
		await physics_frame
		elapsed+=1
		var amount:=opening(slot)
		if stage==0 and amount<0. and not p.effects.is_empty() and p.effects.back().model.age>p.effects.back().model.duration*.3:
			await snap("%d-01-flight"%slot);stage=1
		if stage<=1 and amount>=.12:
			assert(p.surfaces[slot].visible and not p.portal_ready(slot))
			await snap("%d-02-opening"%slot);stage=2
		if stage==2 and amount>=.5:
			await snap("%d-03-expanded"%slot);stage=3
		if amount>=1.:break
	assert(p.portal_ready(slot))
	assert(elapsed>=hz*.48 and elapsed<hz*1.1)
	await snap("%d-04-open"%slot)
	print("opening elapsed frames ",elapsed," at ",hz)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_PORTAL_OPEN_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2);g=w.gameplay;p=g.portals;ui=g.hud
	for b in g.foxes.values():
		b.record.set_parameter("ai_enabled",false);b.record.set_parameter("behavior_mode","IDLE")
	g.select_tool("portal-gun");await frames(2)
	var a:=Stage.ground_point(Vector2(420,354))
	var b:=Stage.ground_point(Vector2(860,410))
	await capture_opening(a,0)
	assert(not p.pair_ready())
	await capture_opening(b,1)
	assert(p.pair_ready())
	assert(p.materials[0].get_shader_parameter("connected") and p.materials[1].get_shader_parameter("connected"))
	# Clear before a replacement lands: delayed opening must not resurrect.
	click(world_screen(a));await frames(2);tap(KEY_X);await frames(hz)
	assert(p.pair_mask()==0 and p.effects.is_empty() and not p.surfaces[0].visible and not p.surfaces[1].visible)
	print("PASS: fitted surface, flight, gradual aperture, readiness, clear.")
	quit()
