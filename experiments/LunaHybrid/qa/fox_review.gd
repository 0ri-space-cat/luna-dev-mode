extends SceneTree
const Fox=preload("res://fox/fox.gd")
var foxes:Array[Node3D]=[]
var t:=0.
var frames:=0
func _initialize():
 var root:=Node3D.new()
 self.root.add_child(root)
 var env:=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color("acd7b2")
 root.add_child(env)
 var cam:=Camera3D.new()
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.size=7.6
 root.add_child(cam)
 cam.position=Vector3(0,6.5,12)
 cam.look_at_from_position(Vector3(0,6.5,12),Vector3(0,.35,0))
 var ground:=MeshInstance3D.new()
 var plane:=PlaneMesh.new()
 plane.size=Vector2(12,7)
 ground.mesh=plane
 var mat:=StandardMaterial3D.new()
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.albedo_color=Color("b1d5ad")
 ground.material_override=mat
 root.add_child(ground)
 for i in 8:
  var f=Fox.new()
  root.add_child(f)
  f.position=Vector3((i%4-1.5)*2.1,0.,(floori(i/4.)-0.5)*3.35)
  f.rotation.y=TAU*i/8.
  foxes.append(f)
 foxes[6].set_fur_color(Color("73ccff"))
 foxes[7].set_fur_color(Color("d16ddd"))
 for f in foxes:
  assert(f.model.get_child_count()==7)
  assert(f.paws.size()==4)
  for paw in f.paws:
   assert(paw.get_node("LegRig").get_bone_count()==3)
   assert(paw.skin!=null)
  assert(f.tail.get_node("TailRig").get_bone_count()==3)
  # Exact original fox colors: mask coat, leave muzzle/cream and gaze intact.
  var arrays=f.head.mesh.surface_get_arrays(0)
  var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
  var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
  var checked:=0
  for i in colors.size():
   if colors[i].is_equal_approx(Color("fff0dc")):
    assert(uv[i].y==0.);checked+=1
  assert(checked>100)
 var f=foxes[0]
 f.scale=Vector3.ONE*1.5
 f.set_fur_color(Color("73ccff"))
 f.set_color_wave(Color("73ccff"),Color("67cf8c"),1.)
 assert(f.last_fur.is_equal_approx(Color("67cf8c")))
 f.set_fur_color(f.ORIGINAL_COAT,0.)
 f.scale=Vector3.ONE
func _process(dt):
 t+=dt
 frames+=1
 for i in 8:
  foxes[i].motion_pose(fposmod(t*1.65,1.), 1. if i%2==1 and frames<31 else 0., t,.65 if i%2==1 else 0.,0.,0.,dt,Vector3.ZERO,true)
 foxes[7].set_color_wave(Color("d16ddd"),Color("67cf8c"),clampf((frames-5.)/30.,0.,1.))
 if frames in [12,22,39] and DisplayServer.get_name()!="headless":
  root.get_texture().get_image().save_png("/tmp/luna-fox-review-%d.png"%frames)
 if frames>=40:
  assert(foxes[7].last_fur.is_equal_approx(Color("67cf8c")))
  print("Fox native QA: eight turns and animated paw joints, recolor materials complete")
  quit()
 return false
