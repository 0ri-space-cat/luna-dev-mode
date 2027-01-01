extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Vortex=preload("res://mechanics/vortex_throw_core_3d.gd")
var w:Node;var g:Node;var host:Node;var hz:=60;var out:=""
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func shot(id:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(out.path_join(id+".png"))==OK)
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("LUNA_VORTEX_THROW_PROOF");if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://vortex_native_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.capture()
 var field:=Vortex.new();w.add_child(field);field.setup(w)
 var center:=Stage.ground_point(Vector2(710,405));center.y=w.stage.height_at(Vector2(center.x,center.z),-4.)
 w.player.position=Stage.ground_point(Vector2(560,485))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var b:RigidBody3D=g.spawn_fox(center+Vector3.RIGHT*.7,{"size":.5,"ai_enabled":false})
 assert(is_instance_valid(b));await frames(hz)
 assert(b.grounded and b.can_vortex_capture(),"native body not grounded")
 var rid:=b.get_rid();var before:=b.global_position
 assert(not field.open_at(center+Vector3.UP*2.,9.))
 assert(field.open_at(center,9.) and not field.open_at(center,9.))
 await shot("01-open")
 for i in range(hz*8):
  field.tick(1./hz,g.foxes)
  await frames(1)
  if i%hz==0:
   var delta:=Vector3(center.x-b.global_position.x,0.,center.z-b.global_position.z)
   print("TRACE ",i," p ",b.global_position," v ",b.linear_velocity," eligible ",b.can_vortex_capture()," floor ",field._floor(b.global_position)," ahead ",field._floor(b.global_position+delta.normalized()*18.*Stage.UNIT)," clear ",field._clear_path(b)," bodies ",b.get_colliding_bodies().map(func(o):return o.name))
   await shot("pull-%02d"%i)
  if b.vortex_captured:break
 assert(b.vortex_captured,str([before,b.global_position,b.grounded]))
 var capture:=b.global_position
 assert(not b.stored and not b.portal_pending() and not b.visible and b.freeze and b.collision_layer==0 and b.get_rid()==rid)
 assert(not b.apply_changes({"size":1.}))
 var hp:int=b.hp;b.damage(10);assert(b.hp==hp)
 await shot("02-held")
 var left:float=field.remaining
 field.tick(0.,g.foxes);assert(is_equal_approx(left,field.remaining))
 b.set_time_pace(0.);b.set_time_pace(1.);assert(b.freeze)
 for i in range(hz*10):
  field.tick(1./hz,g.foxes);await frames(1)
  if not field.busy():break
 assert(not field.busy() and not b.vortex_captured and not b.stored and b.visible and b.get_rid()==rid)
 assert(b.global_position.distance_to(capture)<.06,str([capture,b.global_position]))
 await shot("03-restored")
 # Capacity uses actual bodies, not mock identities. Four small fauna
 # fit on the capture ring, fifth stays physical when all slots are occupied.
 b.capture();await frames(3)
 var group:Array[RigidBody3D]=[]
 for i in range(5):
  var a:=TAU*float(i)/4.
  var p:=center+Vector3(cos(a),0.,sin(a))*(.21 if i<4 else .73)
  var c:RigidBody3D=g.spawn_fox(p,{"size":.5,"ai_enabled":false})
  assert(is_instance_valid(c),str(i));group.append(c)
 await frames(hz)
 for c in group:assert(c.grounded and c.can_vortex_capture())
 assert(field.open_at(center,1.))
 field.tick(1./hz,g.foxes);await frames(1)
 assert(field.captured.size()==4 and not group[4].vortex_captured,str(field.captured.keys()))
 await shot("04-capacity")
 for i in range(hz+2):
  field.tick(1./hz,g.foxes);await frames(1)
 assert(not field.busy())
 for c in group:assert(c.visible and not c.vortex_captured and not c.stored)
 await shot("05-capacity-restored")
 print("PASS disabled R42 thrown core ",hz," shell ",is_instance_valid(host)," displacement ",before.distance_to(capture)," exact restore ",b.global_position.distance_to(capture))
 quit()
