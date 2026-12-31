extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var self_hack:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func mouse(point:Vector2,down:bool,shift:=false):
	var e:=InputEventMouseButton.new();e.position=point;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.shift_pressed=shift;root.push_input(e,true)
func motion(point:Vector2,mask:int):
	var e:=InputEventMouseMotion.new();e.position=point;e.button_mask=mask;root.push_input(e,true)
func tap(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_SELF_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;self_hack=g.self_hack
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
	var bounds:Rect2=self_hack.bounds();var p:=bounds.get_center()
	print("BOUNDS ",bounds," envelopes ",self_hack.envelopes.size())
	assert(bounds.has_area() and self_hack.zone(p) and self_hack.can_hold(p))
	# A visible nearby fox keeps its own click, rather than self-hack.
	var b:Node=g.foxes["MEADOWS_FOX"]
	# Author changed ordinary reach: the subject of the precedence check
	# must actually be adjacent, rather than relying on old 4m broad reach.
	var original_at:Vector3=b.global_position
	var delta:Vector3=b.global_position-w.player.global_position;delta.y=0.
	b.relocate_local(w.player.global_position+delta*.70);await frames(5)
	assert(g.ordinary_hack_reachable(b))
	var bp:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.3)
	var actual:=Vector2.INF
	for x in range(-24,25,4):
		for y in range(-32,33,4):
			var v:=bp+Vector2(x,y)
			if g.target_fox(v)==b and self_hack.other_target(v) and self_hack.zone(v):actual=v;break
		if actual.is_finite():break
	print("FOX ",b.global_position," near ",g._near(b)," projected ",bp," target ",actual)
	assert(actual.is_finite());bp=actual
	assert(self_hack.zone(bp) and not self_hack.can_hold(bp))
	mouse(bp,true);mouse(bp,false);await frames(2);assert(g.hud.editor.visible and g.hud.editor.id==b.entity_id);g.hud.close_hack()
	b.relocate_local(original_at);await frames(5)
	await shot("01-luna")
	# Ordinary click beside the body, even inside the invisible hold radius.
	var beside:=Vector2(bounds.end.x+12.,bounds.get_center().y+25.)
	assert(self_hack.zone(beside) and not bounds.has_point(beside) and self_hack.can_hold(beside))
	mouse(beside,true);await frames(1);mouse(beside,false);await frames(1);assert(g.click_goal.is_finite());g.click_goal=Vector3.INF;w.player.velocity=Vector3.ZERO;await frames(4)
	p=self_hack.bounds().get_center()
	mouse(p,true);await frames(2);assert(self_hack.elapsed>=0.)
	mouse(p,false);await frames(2);assert(not g.hud.editor.visible and not g.click_goal.is_finite())
	mouse(p,true);await frames(hz);motion(p,0);await frames(3);assert(self_hack.elapsed<0.);mouse(p,false)
	mouse(p,true);await frames(2);paused=true;await process_frame;await process_frame;assert(self_hack.elapsed<0.);paused=false;mouse(p,false)
	mouse(p,true);await frames(hz);tap(KEY_SHIFT);await frames(2);assert(self_hack.elapsed<0.);mouse(p,false)
	mouse(p,true);await frames(hz);tap(KEY_D);await frames(2);assert(self_hack.elapsed<0.);mouse(p,false)
	p=self_hack.bounds().get_center()
	mouse(p,true);await frames(int(3.0*hz));assert(not g.hud.editor.visible and self_hack.elapsed>=0.)
	await frames(int(.24*hz));assert(not g.hud.editor.visible and self_hack.windup>=0.)
	await shot("02-self-cast")
	await frames(int(.34*hz));assert(g.hud.editor.visible and g.hud.editor.id=="LUNA")
	mouse(p,false);await frames(2);await shot("03-real-physical-editor")
	g.apply_hack("LUNA",{"size":1.2});await frames(hz);assert(absf(w.physical_size-1.2)<.01)
	assert(self_hack.bounds().size.y>bounds.size.y*1.1)
	await shot("04-resized-luna")
	var wand: String=g.wands.hack_wand_token()
	g.wands.modes[wand]="PLAYFUL";assert(not self_hack.authority());g.handle_hud_action("PORTRAIT");assert(not g.hud.editor.visible)
	p=self_hack.bounds().get_center();assert(not self_hack.can_hold(p));g.wands.modes[wand]="DEVELOPER"
	g.handle_hud_action("PORTRAIT");assert(g.hud.editor.visible);g.hud.close_hack()

	print("PASS F5 real self-hack short tap, lost mask, Shift, movement, 3.2s hold + .22 windup, real size, developer and portrait guard ",hz);quit()
