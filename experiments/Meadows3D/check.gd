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
 check(s.parts.size()==13 and s.parts.face.mesh.get_faces().size()>300,"Luna geometry")
 check(not s.below and not s.secret.visible,"start")
 step(17)
 for i in 20:
  s.zoom=8.85-2.85*smoothstep(0.,19.,i)
  step(1)
 s.focus=true
 step(8)
 s.edit(KEY_C)
 s.edit(1)
 s.edit(1)
 step(30)
 check(s.animal.scale.x>1.98 and s.tint==1,"pink giant")
 s.edit(KEY_C)
 for i in 4:s.edit(-1)
 step(24)
 check(s.animal.scale.x<.42,"shrink")
 s.edit(1)
 s.edit(1)
 s.focus=false
 for i in 22:
  s.zoom=6.+2.85*smoothstep(0.,21.,i)
  step(1)
 var old=s.girl.position
 step(22,Vector3.LEFT)
 check(s.girl.position.x<old.x-1.5,"walk")
 s.cast()
 step(13)
 check(s.thrown and not s.below and s.flight==0.,"landed")
 step(23,Vector3.RIGHT,true)
 check(s.below and not s.tip.visible and s.secret.visible,"run beyond wand")
 step(15)
 step(7,Vector3.BACK)
 step(31,Vector3.RIGHT,true)
 step(7)
 step(9,Vector3.FORWARD)
 step(6)
 print("Approach ",s.girl.position)
 step(25,Vector3.RIGHT,true)
 step(6)
 print("Crossed ",s.girl.position)
 check(s.girl.position.x>6.52 and s.below,"crossed through bridge on foot")
 s.cast()
 step(22)
 check(not s.thrown and not s.below and not s.secret.visible,"recall")
 if record:
  pack.close()
  frames.close()
 s.reset()
 check(not s.clear_at(Vector3(5.65,0,1.53)),"water blocked")
 s.girl.position=Vector3(4.5,0,1.53)
 s.girl.rotation.y=-PI/2
 s.cast()
 enabled=false
 step(10)
 s.girl.position=Vector3(4.5,0,3.98)
 step(2)
 check(s.below and s.clear_at(Vector3(5.65,0,1.53)) and not s.clear_at(Vector3(5.65,0,2.4)),"bridge rules")
 s.reset()
 s.stats_on=true
 s.simulate(.01,Vector3.ZERO,false)
 check(s.stats.visible,"FPS overlay")
 s.stats_on=false
 var start=Time.get_ticks_usec()
 for i in 1200:s.simulate(1./60,Vector3.ZERO,false)
 print("1200 logic updates, microseconds ",Time.get_ticks_usec()-start)
 s.get_tree().quit(1 if failed else 0)
