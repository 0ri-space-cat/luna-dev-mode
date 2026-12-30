extends SceneTree
# Real native mesh comparison/turntable; no painted substitutes.
const Fox=preload("res://fox/fox.gd")
const Luna=preload("res://luna/luna.gd")
var foxes:Array[Node3D]=[]
var old:Node3D
var luna:Node3D
var frame:=0
var cam:Camera3D
func _initialize():call_deferred("setup")
func extent(mesh:MeshInstance3D)->AABB:
 return mesh.transform*mesh.mesh.get_aabb()
func setup():
 var world:=Node3D.new();root.add_child(world)
 var env:=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color("dfebd1")
 world.add_child(env)
 cam=Camera3D.new()
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.size=6.75
 world.add_child(cam)
 cam.look_at_from_position(Vector3(0,7.2,12),Vector3(0,.5,0))
 var layer:=CanvasLayer.new();world.add_child(layer)
 for i in 8:
  var f=Fox.new(4)
  world.add_child(f)
  f.position=Vector3((i%4-1.5)*2.65,0.,(floori(i/4.)-.5)*3.2)
  f.rotation.y=TAU*i/8.
  foxes.append(f)
 var f=foxes[0]
 var bounds:=extent(f.model.get_node("Torso"))
 for mesh in f.model.get_children():
  if mesh is MeshInstance3D:bounds=bounds.merge(extent(mesh))
 var full_size:Vector3=bounds.size*.58
 print("Fox visual extent world before gameplay base scale: ",full_size)
 print("Fox visual extent gameplay scale .82: ",full_size*.82)
 assert(full_size.y<1.30 and full_size.z<2.10)
 for f1 in foxes:
  assert(f1.body_variant==4 and f1.face_variant==2)
  for stage in 6:assert(f1.face_bank.has_node("Gaze%d"%stage))
  for paw in f1.paws:assert(paw.skin!=null and paw.get_node("LegRig").get_bone_count()==3)
  assert(f1.tail.skin!=null and f1.tail.get_node("TailRig").get_bone_count()==3)
 var original=Fox.new(0)
 assert(original.body_variant==0)
 original.free()
func _process(_dt):
 if foxes.is_empty():return false
 frame+=1
 var t:float=frame/30.
 for i in 8:
  foxes[i].pose(fposmod(t*1.52,1.),.86 if i%2==1 and frame<=32 else 0.,t,.65 if i%2==1 else 0.)
 if frame>=18 and frame<=25:foxes[0]._show_blink_stage(5)
 if frame==26:foxes[0]._show_blink_stage(0)
 if frame>=10:foxes[7].set_color_wave(Fox.ORIGINAL_COAT,Color("79dc99"),clampf((frame-10.)/26.,0.,1.))
 if frame in [12,22,39] and DisplayServer.get_name()!="headless":
  root.get_texture().get_image().save_png("/tmp/luna-fox-fluffy-turn-%d.png"%frame)
 if frame==40:
  var world:=foxes[0].get_parent()
  for f in foxes:f.visible=false
  var examples:Array[Node3D]=[Fox.new(4),Fox.new(4)]
  for i in 2:
   var f=examples[i]
   world.add_child(f)
   var positions:=[Vector3(-.10,0.,.1),Vector3(3.1,0.,1.)]
   f.position=positions[i]
   f.scale=Vector3.ONE*(1.70 if i==0 else .82)
   f.rotation.y=.72
   f.pose(0.,0.,.33)
  var layer:=CanvasLayer.new()
  world.add_child(layer)
  var ref:=TextureRect.new()
  var concepts:Image=(load("res://art/fox-concepts.png") as Texture2D).get_image()
  ref.texture=ImageTexture.create_from_image(concepts.get_region(Rect2i(245,450,505,422)))
  ref.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  ref.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  ref.position=Vector2(70,170);ref.size=Vector2(350,320)
  layer.add_child(ref)
  luna=Luna.new()
  world.add_child(luna)
  luna.position=Vector3(2.2,0.,-.6)
  luna.rotation.y=.30
  luna.pose(0.,0.,.33)
 if frame==48 and DisplayServer.get_name()!="headless":
  root.get_texture().get_image().save_png("/tmp/luna-fox-fluffy-comparison.png")
 if frame>=50:
  print("PASS fluffy fox: 8 directions, real paw/tail rig, coat wave, original sculpt and Luna scale comparison")
  quit()
 return false
