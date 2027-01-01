extends Node3D
## The approved rounded comic cloud from Love, without its hearts/stars.
## Purely visual; the pre-existing committed rigid body drops under gravity.
const Love=preload("res://mechanics/element_love_3d.gd")
const LIFE:=.25
var age:=0.
var strength:=1.
var cloud:Node3D
var identity:RID
func emit_for(world:Node3D,body:RigidBody3D,span:float):
 if not is_instance_valid(world) or not is_instance_valid(body):free();return
 name="PhysicalDropPuff";world.add_child(self)
 identity=body.get_rid();set_meta("drop_puff",true)
 _setup(body.global_position,world.camera,span)
func _setup(at:Vector3,camera:Camera3D,span:float):
 if Love.cloud_scene==null:
  var source=Love.new();source._build_cloud();source.free()
 cloud=Love.cloud_scene.instantiate();add_child(cloud)
 for child:Node in cloud.get_children():
  if child.name.begins_with("ComicStar_"):child.hide()
 strength=clampf(span/.42,.75,2.4)
 global_transform=Transform3D(camera.global_basis,at+camera.global_basis.z*.065)
 cloud.scale=Vector3.ONE*.40*strength
func _physics_process(dt:float):
 if not is_instance_valid(cloud):queue_free();return
 age+=dt
 var u:=clampf(age/LIFE,0.,1.)
 var swell:=lerpf(.40,1.40,smoothstep(0.,.20,u))*(1.-smoothstep(.42,1.,u))
 cloud.scale=Vector3.ONE*maxf(.001,strength*swell)
 if u>=1.:hide();queue_free()
