extends RefCounted
var scene
var meshes={}
var pack
var frames
var enabled=false
var failed=false

func check(ok,label):
 if not ok:
  failed=true
  push_error(label)
 else: print("OK ",label)

func vec(file,v):
 for n in [v.x,v.y,v.z]:file.store_float(n)

func capture():
 if not enabled:return
 var s=scene
 var u=s.update_ink()
 for f in [s.zoom,s.TILT,s.elapsed,float(s.below),float(s.focus),u.casting,u.center.x,u.center.y,u.orb.x,u.orb.y,u.mark.x,u.mark.y,u.extent.x,u.extent.y,u.frame_size.x,u.frame_size.y]:frames.store_float(f)
 vec(frames,s.view_center)
 for obj in s.find_children("*","MeshInstance3D",true,false):
  if not obj.visible:continue
  if not meshes.has(obj.mesh):
   meshes[obj.mesh]=meshes.size()+1
   var arr=obj.mesh.surface_get_arrays(0)
   var points=arr[Mesh.ARRAY_VERTEX]
   var indices=arr[Mesh.ARRAY_INDEX]
   pack.store_32(points.size())
   pack.store_32(indices.size())
   pack.store_buffer(points.to_byte_array())
   pack.store_buffer(arr[Mesh.ARRAY_COLOR].to_byte_array())
   pack.store_buffer(indices.to_byte_array())
  frames.store_32(meshes[obj.mesh])
  var tf=obj.global_transform
  for v in [tf.basis.x,tf.basis.y,tf.basis.z,tf.origin]:vec(frames,v)
 frames.store_32(0)

func step(count,dir=Vector3.ZERO,run_fast=false):
 for j in count:
  scene.simulate(1./24,dir,run_fast)
  capture()
func run(s,record):
 scene=s
 enabled=record
 if record:
  var dir=OS.get_environment("LUNA_CAPTURE")
  if dir.is_empty():
   s.get_tree().quit(2)
   return
  pack=FileAccess.open(dir+"/geo",FileAccess.WRITE)
  frames=FileAccess.open(dir+"/frames",FileAccess.WRITE)
 check(s.parts.size()==19 and s.parts.face.mesh.get_faces().size()>300,"Luna geometry")
 check(not s.below and not s.secret.visible,"start")
 step(15)
 step(28,Vector3.RIGHT)
 step(6)
 s.focus=true
 for i in 20:
  s.zoom=8.-2.84*smoothstep(0.,19.,i)
  step(1)
 step(12)
 check(s.parts.Blink5.visible and not s.parts.Blink0.visible,"Luna blinks")
 var head=s.animal.get_node("Head")
 var yaw=head.rotation.y
 step(18)
 check(head.get_child(5).visible and not head.get_child(0).visible,"fox blinks")
 step(20)
 check(head.rotation.y-yaw>.31 and s.parts.Blink0.visible and head.get_child(0).visible,"head turn and reopen")
 step(44)
 s.edit(KEY_C)
 s.edit(1)
 s.edit(1)
 step(6)
 check(s.animal.scale.x>2. and s.animal.scale.x<2.10,"controlled overshoot")
 step(22)
 check(s.animal.scale.x>1.98 and s.tint==1,"pink giant")
 s.edit(KEY_C)
 for i in 4:s.edit(-1)
 step(21)
 check(s.animal.scale.x<.42,"shrink")
 s.edit(1)
 s.edit(1)
 for i in 20:
  s.zoom=5.16+2.84*smoothstep(0.,19.,i)
  step(1)
 s.focus=false
 var old=s.girl.position
 step(12,Vector3.LEFT)
 check(s.girl.position.x<old.x-.64,"walk")
 s.cast()
 step(13)
 check(s.thrown and not s.below and s.flight==0.,"landed")
 step(20,Vector3.FORWARD,true)
 check(s.below and not s.tip.visible and s.secret.visible,"run beyond wand")
 step(34,Vector3.RIGHT,true)
 step(8)
 print("Approach ",s.girl.position)
 step(38,Vector3.FORWARD,true)
 step(7)
 print("On bridge ",s.girl.position)
 check(s.girl.position.z< -5.4 and s.below,"walked onto secret bridge")
 s.cast()
 step(22)
 check(not s.thrown and not s.below and not s.secret.visible and s.art.on_bank(s.girl.position),"safe return")
 if record:
  pack.close()
  frames.close()
 enabled=false
 s.reset()
 check(not s.clear_at(Vector3(2.58,0,-5.8)),"water blocked")
 check(not s.art.fridge_mesh.visible and s.art.on_bank(s.girl.position) and s.art.on_bank(s.animal.position),"original layout")
 s.focus=true
 s.edit(1)
 step(3)
 var mid=s.animal.scale.x
 s.edit(-1)
 check(is_equal_approx(mid,s.animal.scale.x),"seamless reversal")
 step(30)
 check(is_equal_approx(s.animal.scale.x,1.) and is_zero_approx(s.animal.position.y),"paws grounded at rest")
 s.stats_on=true
 s.simulate(.01,Vector3.ZERO,false)
 check(s.stats.visible,"FPS overlay")
 s.stats_on=false
 var start=Time.get_ticks_usec()
 for i in 1200:s.simulate(1./60,Vector3.ZERO,false)
 print("1200 logic updates, microseconds ",Time.get_ticks_usec()-start)
 s.get_tree().quit(1 if failed else 0)
