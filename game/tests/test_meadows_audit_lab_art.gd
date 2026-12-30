extends SceneTree
const Session = preload("res://scenes/meadows/meadow_session.tscn")
var host:Node
var world:Node
var proof:String

func _initialize()->void:
	call_deferred("_test")

func shot(name:String)->void:
	await create_timer(.65,true).timeout
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)

func _test()->void:
	proof=OS.get_environment("LUNA_LAB_ART_PROOF")
	var compact:=OS.get_environment("LUNA_LAB_ART_SIZE")=="1024"
	root.size=Vector2i(1024,640) if compact else Vector2i(1280,800)
	Engine.physics_ticks_per_second=30 if OS.get_environment("LUNA_LAB_ART_FPS")=="30" else 60
	host=Session.instantiate()
	host.profile_path="user://lab-art-%d.json"%OS.get_process_id()
	host.display_path="user://lab-art-%d.cfg"%OS.get_process_id()
	root.add_child(host)
	current_scene=host
	for i in 12:await physics_frame
	world=host.world
	var lab:Control=world.utility_artifacts.lab_panel
	assert(world.hud.activate_tool("mia-lab"))
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_ENTER
	event.pressed=true
	root.push_input(event,true)
	await process_frame
	assert(lab.visible and not world.hud.visible)
	assert(lab._elements.size()==15 and lab._runes.size()==15)
	assert(lab._runes[14].rune_id=="Odio" and is_equal_approx(lab._runes[14].position.x,54.25))
	assert(lab._runes[0].rune_id=="Geo" and lab._runes[1].rune_id=="Hydro")
	assert(lab._chamber.position==Vector2(620,77) and lab._chamber.size==Vector2(219,330))
	assert(lab._brew.position==Vector2(352,469) and lab._result.position==Vector2(620,357))
	var a:Vector2=lab._slots[0].position
	var b:Vector2=lab._slots[1].position
	var c:Vector2=lab._slots[2].position
	assert(absf(a.distance_to(b)-b.distance_to(c))<.1 and absf(a.distance_to(c)-b.distance_to(c))<.1)
	await shot("01-empty")
	assert(lab._chamber.count==0 and is_equal_approx(lab._chamber.surface_y,191.0))
	lab._change("Geo")
	await shot("01b-geo")
	assert(lab._chamber.count==1 and lab._brew.disabled)
	lab._remove(0)
	await create_timer(.62,true).timeout
	assert(absf(lab._chamber.surface_y-191.)<.2)
	lab._change("Eterna")
	await create_timer(.17,true).timeout
	assert(lab._chamber.surface_y>143. and lab._chamber.surface_y<191. and lab._chamber.wave_amp>1.45)
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join("02a-rise.png"))==OK)
	await shot("02-one")
	assert(lab._chamber.count==1 and absf(lab._chamber.surface_y-143.)<.2)
	lab._change("Lumo")
	await shot("03-two")
	assert(lab._chamber.count==2 and absf(lab._chamber.surface_y-95.)<.2)
	lab._change("Tempo")
	await shot("04-three")
	assert(lab._chamber.count==3 and absf(lab._chamber.surface_y-47.)<.2)
	assert(lab._result.text=="Зелье лечения" and not lab._brew.disabled)
	lab._remove(1)
	await shot("05-remove")
	assert(lab._chamber.count==2 and absf(lab._chamber.surface_y-95.)<.2)
	var esc:=InputEventKey.new()
	esc.physical_keycode=KEY_ESCAPE
	esc.pressed=true
	root.push_input(esc,true)
	await process_frame
	assert(not lab.visible and world.hud.visible and world.pause_world.mode.is_empty())
	print("PASS real lab art ",root.size," ",Engine.physics_ticks_per_second)
	quit()
