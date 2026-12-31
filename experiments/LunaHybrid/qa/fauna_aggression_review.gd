extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func _test():
	Engine.physics_ticks_per_second=30;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_BEHAVIOR_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(10);g=w.gameplay
	for b in g.foxes.values():b.capture()
	for b in g.foxes.values():
		assert(b.release_at(w.player.global_position+Vector3(-.72,0.,-.75)))
		b.record.set_parameter("behavior_mode","IDLE");b.model.rotation.y=.35;await frames(8)
		assert(not b.model.angry_brows.visible)
		await shot(b.species+"-neutral")
		assert(b.apply_changes({"behavior_mode":"ATTACK"}));await frames(10)
		assert(b.pursuit.angry and b.model.angry_brows.visible)
		await shot(b.species+"-angry")
		b.record.set_parameter("behavior_mode","IDLE");await frames(2);assert(not b.model.angry_brows.visible);b.capture()
	print("PASS native expressions for fox, turtle, axolotl, genuine behavior and normal face restoration");quit()
