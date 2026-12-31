extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Runes=preload("res://scripts/runtime2d/latin_runes_2d.gd")
var w:Node
var g:Node
var p:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func mouse(at:Vector2,down:bool,b:=MOUSE_BUTTON_LEFT):
	var e:=InputEventMouseButton.new();e.position=at;e.button_index=b;e.pressed=down;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down and b==MOUSE_BUTTON_LEFT else 0;e.factor=1.;root.push_input(e,true)
func motion(at:Vector2,down:bool):
	var e:=InputEventMouseMotion.new();e.position=at;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;root.push_input(e,true)
func click(at:Vector2):motion(at,false);mouse(at,true);mouse(at,false)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func select_prism():
	var h:Control=g.hud.hud
	tap(KEY_TAB);await frames(2);assert(h.wheel_open)
	click(h.screen(h.wheel_center()));await frames(2);assert(h.catalog_open)
	var slot:int=h.catalog_tools().find("prism");assert(slot>=0)
	var size:Vector2=root.get_visible_rect().size
	click(size*.5+(h.catalog_tile(slot).get_center()-h.DESIGN*.5)*h.vitals_scale(size));await frames(15)
	assert(g.active_tool=="prism" and p.glass.visible and p.held())
func _test():
	hz=30 if OS.get_environment("LUNA_PRISM_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PRISM_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;p=g.prism
	assert(p.records.size()==1 and p.records.has("EastLedge") and not p.records.has("WaterfallFace"))
	var record:Node2D=p.records.EastLedge
	assert(record.parameter_id=="IS_ALIVE" and record.encoded==Runes.encode("IS_ALIVE"))
	assert(record.surface==w.stage.get_node("NaturalEdgeBarriers") and w.stage.portal_wall_visible(record.point))
	# Walkable actual location with a clear view of the existing east face.
	w.player.global_position=Stage.ground_point(Vector2(1020,255))+Vector3.UP*.08;await frames(hz/2)
	assert(not p.glass.visible and not record.visible)
	await shot("01-before-prism")
	await select_prism();await frames(hz/2)
	assert(record.visible and p._line_clear(record),"World inscription visible only after a real view: "+str(record.point))
	assert(g.held_mesh.visible and g.held_name=="prism")
	await shot("02-held-prism")
	var cam_size:float=w.camera.size
	var center:Vector2=p.pane.center
	var from:=Vector2(620,425);var to:Vector2=w.camera.unproject_position(record.point)+Vector2(-30,60)
	mouse(from,true);await frames(2);assert(p.pane.dragging)
	for i in 12:
		motion(from.lerp(to,float(i+1)/12.),true);await frames(1)
	await frames(9);assert(p.pane.center.distance_to(center)>.02)
	assert(p.glass.material.get_shader_parameter("lens_center")==record.material.get_shader_parameter("lens_center"))
	await shot("03-aperture-drag")
	mouse(to,false);await frames(hz);assert(not p.pane.dragging and p.pane.center.distance_to(center)<.03)
	for i in 10:mouse(Vector2(640,350),true,MOUSE_BUTTON_WHEEL_UP)
	await frames(hz)
	assert(is_equal_approx(p.zoom,6.6) and is_equal_approx(w.camera.size,cam_size))
	assert(is_equal_approx(float(record.material.get_shader_parameter("lens_zoom")),p.zoom))
	await shot("04-zoom")
	# Place real physical obstacle across actual sight line; no record reveal.
	var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0
	var collider:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(1.,2.,.30);collider.shape=box;wall.add_child(collider);w.add_child(wall)
	var origin:Vector3=w.player.global_position+Vector3.UP*.43*w.physical_size
	wall.global_position=origin.lerp(record.sight,.50);wall.look_at(record.sight);await frames(5)
	assert(not record.visible and p.glass.visible)
	wall.queue_free();await frames(5);assert(record.visible)
	key(KEY_V,true);await frames(5);assert(not p.glass.visible and not record.visible);key(KEY_V,false);await frames(5);assert(p.glass.visible and record.visible)
	# Modal and switching tools cannot leak optical information.
	tap(KEY_TAB);await frames(3);assert(not p.glass.visible and not record.visible);tap(KEY_TAB);await frames(3);assert(p.glass.visible)
	g.select_tool("wand");await frames(5);assert(not p.glass.visible and not record.visible)
	# No Lake mark: only the authored, physically mapped meadow surface.
	g.select_tool("prism");w.player.global_position=w.lake.gate_point()+Vector3.UP*.1;await frames(10);assert(w.lake.travel());await frames(hz);assert(w.stage!=p.meadow and p.glass.visible and not record.visible)
	await shot("05-lake-no-mark")
	print("PASS F5 original prism optic, true EastLedge rune, physical mount and occlusion, drag/zoom, eyes/modal/region, unmapped waterfall rejected ",hz);quit()
