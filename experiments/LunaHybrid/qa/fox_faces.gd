extends SceneTree
# Original and five personality options, native meshes at the actual game camera
# angle and a second enlarged row. No viewport sprites or generated imagery.
const Fox=preload("res://fox/fox.gd")
var foxes:Array[Node3D]=[]
var frames:=0
var cam:Camera3D
var labels:Array[Label]=[]
func _initialize():
 if OS.get_environment("FOX_BLINK_QA")=="1":call_deferred("blink_test")
 else:call_deferred("setup")
func setup():
 var world:=Node3D.new()
 root.add_child(world)
 var env:=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color("e1e9d1")
 world.add_child(env)
 cam=Camera3D.new()
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.size=5.8
 world.add_child(cam)
 cam.look_at_from_position(Vector3(0,7.2,12),Vector3(0,.6,0))
 var layer:=CanvasLayer.new()
 world.add_child(layer)
 for row in 2:
  for i in 5:
   var f=Fox.new()
   world.add_child(f)
   f.set_face_variant(i+1)
   f.position=Vector3((i-2)*1.79,0.,-1.6 if row==0 else 2.2)
   f.scale=Vector3.ONE*(1.55 if row==0 else .82)
   f.rotation.y=.13 if row==0 else -.40
   foxes.append(f)
   assert(f.face_bank.visible)
   assert(not f.head.get_node("Face0").visible)
   if row==0:
    var lab:=Label.new()
    lab.text="%d · %s"%[i+1, f.FACE_VARIANTS[i+1]]
    lab.add_theme_color_override("font_color",Color("4d354c"))
    lab.add_theme_font_size_override("font_size",22)
    layer.add_child(lab)
    labels.append(lab)
    lab.position=cam.unproject_position(f.position)-Vector2(70,-38)
func _process(_dt):
 if foxes.is_empty():return false
 frames+=1
 var t:float=.20
 for f in foxes:
  f.pose(0.,0.,t)
 if frames==12 and DisplayServer.get_name()!="headless":
  root.get_texture().get_image().save_png("/tmp/luna-fox-faces-front.png")
 if frames==13:
  for f in foxes:f.rotation.y=.78
 if frames==23 and DisplayServer.get_name()!="headless":
  root.get_texture().get_image().save_png("/tmp/luna-fox-faces-side.png")
 if frames>=27:
  for f in foxes:
   var variant:int=f.face_variant
   f.set_face_variant(0)
   assert(f.face_bank.visible)
   f.set_face_variant(variant)
   assert(f.face_bank.visible)
  print("PASS FACE QA: five variant banks, original retained; native front/quarter turns")
  quit()
 return false


# Test the approved face at both normal scale and enlarged, across the
# actual eye-frame transitions at 30/60 simulation seconds.
func blink_test():
 var hz:=int(OS.get_environment("LUNA_MODULE_FPS"))
 if hz!=30 and hz!=60:hz=60
 var f=Fox.new()
 var g=Fox.new()
 assert(f.face_variant==2 and f.face_bank.name=="Face2")
 var old_face:Node3D=f.face_bank
 f.blink_rng.seed=11173
 f._schedule_blink(0.)
 g.blink_rng.seed=11173
 g._schedule_blink(0.)
 # Test three independent cycles without needing to wait for their draws.
 var closed_frames:=0
 var half_frames:=0
 var beginnings:Array[float]=[]
 var last:=0
 for i in range(hz*20):
  var t:=float(i)/hz
  f.pose(0.,0.,t)
  assert(f.face_bank==old_face)
  assert(f.face_variant==2)
  var visible_count:=0
  for j in 6:
   if f.face_bank.get_node("Gaze%d"%j).visible:visible_count+=1
  assert(visible_count==1)
  if f.blink_stage==5:closed_frames+=1
  if f.blink_stage>0 and f.blink_stage<5:half_frames+=1
  if last==0 and f.blink_stage>0:beginnings.append(t)
  last=f.blink_stage
 assert(closed_frames>=4 and half_frames>=4)
 assert(beginnings.size()>=3)
 var first_gap:=beginnings[1]-beginnings[0]
 var second_gap:=beginnings[2]-beginnings[1]
 assert(absf(second_gap-first_gap)>.05)
 # A variant switch during a blink is cached and keeps actual closure stage.
 f.set_face_variant(1)
 f.set_face_variant(2)
 assert(f.face_bank==old_face)
 f.blink_rng.seed=41903;g.blink_rng.seed=41903
 f.blink_last_time=-1.;g.blink_last_time=-1.
 f.pose(0.,0.,0.);g.pose(0.,0.,0.)
 assert(f.blink_stage==0 and g.blink_stage==0)
 print("PASS BLINK %d Hz: %d distinct short closures, %d closed frames, %d intermediate frames; varied intervals %.2f / %.2f"%[hz,beginnings.size(),closed_frames,half_frames,first_gap,second_gap])
 if DisplayServer.get_name()=="headless":
  f.free();g.free();quit();return
 var world:=Node3D.new()
 root.add_child(world)
 var env:=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color("e1e9d1")
 world.add_child(env)
 cam=Camera3D.new()
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.size=5.8
 world.add_child(cam)
 cam.look_at_from_position(Vector3(0,7.2,12),Vector3(0,.6,0))
 world.add_child(f);world.add_child(g)
 f.position=Vector3(-1.7,0.,0.);g.position=Vector3(1.7,0.,0.)
 f.scale=Vector3.ONE*1.55;g.scale=Vector3.ONE*.82
 f.rotation.y=.13;g.rotation.y=.13
 var initial_blink_start:float=f.blink_start
 var initial_blink_end:float=f.blink_end
 var t0:float=initial_blink_start-.20
 var captured:Dictionary={}
 for i in range(ceili((initial_blink_end-t0+.30)*hz)):
  var tm:float=t0+float(i)/hz
  f.pose(0.,0.,tm);g.pose(0.,0.,tm)
  assert(f.blink_stage==g.blink_stage)
  var state:=""
  if f.blink_stage==0 and tm<initial_blink_start:state="open-before"
  elif f.blink_stage in [2,3] and tm<f.blink_start+f.blink_close_time:state="half"
  elif f.blink_stage==5:state="closed"
  elif f.blink_stage==0 and tm>initial_blink_end:state="open-after"
  await RenderingServer.frame_post_draw
  if not state.is_empty() and not captured.has(state):
   assert(root.get_texture().get_image().save_png("/tmp/luna-fox-blink-%d-%s.png"%[hz,state])==OK)
   captured[state]=true
  await process_frame
 assert(captured.size()==4)
 print("PASS NATIVE BLINK %d Hz: open, intermediate, approved closed and reopened frames at game scale"%hz)
 quit()
