extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
func _initialize():call_deferred("_test")
func tick(n:int):
	for i in n:await physics_frame
	await process_frame
func snap(name:String):
	await RenderingServer.frame_post_draw
	var dir:String=OS.get_environment("SCULPT_PROOF")
	DirAccess.make_dir_recursive_absolute(dir)
	assert(root.get_texture().get_image().save_png(dir.path_join(name+".png"))==OK)
func _test():
	root.size=Vector2i(1280,720)
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await tick(10)
	await snap("wide")
	w.player.visible=false;w.shadow.visible=false
	w.set_physics_process(false)
	await snap("landscape")
	w.player.visible=true;w.shadow.visible=true;w.set_physics_process(true)
	w.view_ratio=.72
	await tick(35)
	await snap("close")
	print("PASS PREVIEW ",w.player.position," bodies ",w.stage.collision_bodies.size())
	quit()
