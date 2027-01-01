extends SceneTree
## Native icon + recolor registration mask, from exact posed cat material.
const Cat=preload("res://cat/sdf_cat.gd")
func _initialize():call_deferred("_test")
func _test():
 if DisplayServer.get_name()=="headless":quit(1);return
 var out:=OS.get_environment("LUNA_CAT_PORTRAIT_DIR")
 if out.is_empty():out=ProjectSettings.globalize_path("res://fauna")
 DirAccess.make_dir_recursive_absolute(out)
 var vp:=SubViewport.new();vp.size=Vector2i(320,320);vp.transparent_bg=true;vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 root.add_child(vp)
 var subject:=Cat.new();vp.add_child(subject);subject.scale=Vector3.ONE*.64;subject.rotation.y=.58;subject.driven_by_body=true
 subject._pose(0.,0.,0.,0.)
 var cam:=Camera3D.new();vp.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=1.04
 cam.look_at_from_position(Vector3(.0,1.35,2.4),Vector3(0,.35,0.));cam.current=true
 await process_frame;await RenderingServer.frame_post_draw;await process_frame;await RenderingServer.frame_post_draw
 assert(vp.get_texture().get_image().save_png(out.path_join("cat-portrait.png"))==OK)
 subject.material.set_shader_parameter("portrait_mask",true);subject.outline.set_shader_parameter("portrait_mask",true)
 await process_frame;await RenderingServer.frame_post_draw;await process_frame;await RenderingServer.frame_post_draw
 assert(vp.get_texture().get_image().save_png(out.path_join("cat-mask.png"))==OK)
 print("PASS native exact cat portrait and matching pigment mask");quit()
