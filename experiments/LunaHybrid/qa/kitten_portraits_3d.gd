extends SceneTree
## Native proofs and the matched, transparent UI portrait and pigment mask.
const Cat=preload("res://cat/sdf_cat.gd")
func _initialize():call_deferred("_test")
func _test():
 var out:=OS.get_environment("LUNA_KITTEN_PROOF")
 var vp:=SubViewport.new()
 vp.size=Vector2i(320,320)
 vp.transparent_bg=true
 vp.own_world_3d=true
 vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 root.add_child(vp)
 var subject:=Cat.new()
 vp.add_child(subject)
 subject.scale=Vector3.ONE*.64
 subject.rotation.y=.58
 subject.driven_by_body=true
 subject._pose(0.,0.,0.,0.)
 var cam:=Camera3D.new()
 vp.add_child(cam)
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.size=1.04
 cam.look_at_from_position(Vector3(.0,1.35,2.4),Vector3(0,.35,0.))
 cam.current=true
 var drawings:=0
 for size in [Cat.BIRTH_SIZE,1.]:
  for pattern in Cat.COATS.size():
   subject.proportions(size,pattern)
   assert(subject.material.get_shader_parameter("pattern")==pattern)
   assert(subject.material.get_shader_parameter("kitten")==subject.outline.get_shader_parameter("kitten"))
   if DisplayServer.get_name()=="headless":continue
   for mask in [false,true]:
    subject.material.set_shader_parameter("portrait_mask",mask)
    subject.outline.set_shader_parameter("portrait_mask",mask)
    for i in 2:
     await process_frame
     await RenderingServer.frame_post_draw
    var im:=vp.get_texture().get_image()
    var box:=im.get_used_rect()
    assert(box.has_area() and box.position.x>0 and box.position.y>0 and box.end.x<320 and box.end.y<320)
    var path:=Cat.portrait_id(size,pattern)+("-mask.png" if mask else "-portrait.png")
    assert(im.save_png(out.path_join(path))==OK)
    drawings+=1
 vp.queue_free()
 await process_frame
 if DisplayServer.get_name()!="headless":
  assert(drawings==16)
  root.size=Vector2i(1280,720)
  RenderingServer.set_default_clear_color(Color("#ffeede"))
  var studio:=Node3D.new()
  root.add_child(studio)
  var camera:=Camera3D.new()
  studio.add_child(camera)
  camera.projection=Camera3D.PROJECTION_ORTHOGONAL
  camera.size=3.12
  camera.current=true
  camera.look_at_from_position(Vector3(0,2.0,8.),Vector3.ZERO)
  for i in 8:
   var cat:=Cat.new()
   studio.add_child(cat)
   cat.driven_by_body=true
   cat.proportions(Cat.BIRTH_SIZE if i<4 else 1.,i%4)
   cat.position=Vector3((i%4-1.5)*1.32,.19 if i<4 else -1.17,0.)
   cat.rotation.y=.31
   cat._pose(0.,0.,0.,0.)
  for angle in [.31,1.35]:
   for actor in studio.get_children():
    if actor is Cat:actor.rotation.y=angle
   await process_frame
   await RenderingServer.frame_post_draw
   var name:="front" if angle<1. else "side"
   assert(root.get_texture().get_image().save_png(out.path_join("cats-"+name+".png"))==OK)
 print("PASS kitten and adult coat uniforms, native drawings ",drawings)
 quit()
