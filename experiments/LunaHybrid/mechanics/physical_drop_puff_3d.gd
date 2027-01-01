extends Node3D
## Short round white comic flash, with detached airy lobes. Purely visual:
## the real committed body falls under the game's existing physical gravity.
const Forms=preload("res://fox/forms.gd")
const LIFE:=.26
var age:=0.
var strength:=1.
var cloud:Node3D
var lobes:Array[Node3D]=[]
var rays:Array[Vector3]=[]
var identity:RID
func emit_for(world:Node3D,body:RigidBody3D,span:float):
 if not is_instance_valid(world) or not is_instance_valid(body):free();return
 name="PhysicalDropPuff";world.add_child(self)
 identity=body.get_rid();set_meta("drop_puff",true)
 _setup(body.global_position,world.camera,span)
func _setup(at:Vector3,camera:Camera3D,span:float):
 cloud=Node3D.new();add_child(cloud)
 var sc:=Forms.new()
 sc.ball(Vector3.ZERO,Vector3(.108,.113,.09),"fff8fb",24)
 for i:int in 7:
  var direction:=Vector3(cos(TAU*i/7.),sin(TAU*i/7.),0.)
  var r:=.078+.011*sin(i*2.7)
  sc.ball(direction*.105,Vector3(r,r*.97,r*.80),"fff8fb",24)
 var m:MeshInstance3D=sc.finish(cloud,"RoundPuff",Vector3.ZERO,false,true);m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 for i:int in 5:
  var dir:=Vector3(cos(TAU*(i+.33)/5.),sin(TAU*(i+.33)/5.),.02)
  var dot:=Node3D.new();add_child(dot)
  sc.ball(Vector3.ZERO,Vector3.ONE*(.033+.008*cos(i*2.4)),"fff8fb",20)
  var part:MeshInstance3D=sc.finish(dot,"AirPuff",Vector3.ZERO,false,true);part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  lobes.append(dot);rays.append(dir)
 strength=clampf(span/.42,.75,2.4)
 global_transform=Transform3D(camera.global_basis,at+camera.global_basis.z*.065)
 cloud.scale=Vector3.ONE*.2*strength
 for dot:Node3D in lobes:dot.hide()
func _physics_process(dt:float):
 if not is_instance_valid(cloud):queue_free();return
 age+=dt
 var u:=clampf(age/LIFE,0.,1.)
 var swell:=lerpf(.20,1.30,smoothstep(0.,.20,u))*(1.-smoothstep(.31,.91,u))
 cloud.scale=Vector3.ONE*maxf(.001,strength*swell)
 for i:int in lobes.size():
  var v:=clampf((u-.10)/.90,0.,1.)
  lobes[i].visible=v>0. and v<1.
  lobes[i].position=rays[i]*strength*lerpf(.13,.33,smoothstep(0.,1.,v))
  lobes[i].scale=Vector3.ONE*maxf(.001,strength*(1.-smoothstep(.38,1.,v)))
 if u>=1.:hide();queue_free()
