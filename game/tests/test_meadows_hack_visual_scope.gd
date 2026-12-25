extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
func _initialize() -> void:
	call_deferred("_test")
func _test() -> void:
	root.size=Vector2i(1280,800)
	var world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var notebook = world.notebook
	assert(notebook!=null and world.hud.activate_tool("laptop"))
	# Use the real notebook selection state, including its independent pause.
	notebook._begin_pick("fox_pick")
	assert(world.pause_world.mode=="editor" and notebook.mode=="fox_pick")
	notebook._hover=world._fox.entity_id
	notebook._present_selection_outline(0.0)
	assert(notebook._selection_outline.visible)
	for i in 8:await process_frame
	assert(not world._fx.visible and world._wand_glitch.art==null)
	# Defensive check: even an accidental backdrop request from a native
	# tool cannot enable the wand-only TV channel.
	world.set_hack_backdrop(true)
	assert(not world._hack_tv and not world._fx.material.get_shader_parameter("hacking"))
	world.set_hack_backdrop(false)
	notebook._close()
	assert(world.pause_world.mode.is_empty())
	print("MEADOWS HACK VISUAL SCOPE OK: notebook target outline is independent of wand corruption")
	world.queue_free()
	await process_frame
	quit(0)
