extends Node3D
## F6 Hydro's wet cue (not the wand's floating/damaging capture).
## The same approved round water material, with a subtler fill, surrounds
## actual articulated geometry. No shape/physics or palette ownership.
const Bubble=preload("res://mechanics/water_bubble_cel_3d.gdshader")
const Drop=preload("res://mechanics/water_surface_3d.gdshader")
var g:Node
var b:Node3D
var visual:MeshInstance3D
var drops:Array[MeshInstance3D]=[]
var geometry:Array[Dictionary]=[]
var fox_center:=Vector3.ZERO
var fox_radius:=0.
var age:=0.
var left:=0.
func setup(game:Node,body:Node3D):
 g=game;b=body;name="AlchemyWetCue"
 visual=MeshInstance3D.new();visual.mesh=g.water_spell.bubble_sphere;visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var mat:=ShaderMaterial.new();mat.shader=Bubble;mat.set_shader_parameter("fill_alpha",.035);mat.set_shader_parameter("fill_tint",Vector3(.58,.90,1.));visual.material_override=mat;add_child(visual)
 for i in 3:
  var n:=MeshInstance3D.new();n.mesh=g.water_spell.sphere;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var dm:=ShaderMaterial.new();dm.shader=Drop;dm.set_shader_parameter("density",.77);n.material_override=dm;add_child(n);drops.append(n)
 if g.world.hero_state_for(b)==null:
  geometry=g.water_spell._geometry(b)
  var fit:Dictionary=g.water_spell._fit(b,geometry);fox_center=fit.center;fox_radius=fit.radius
 set_process(true)
func _luna_bounds()->Dictionary:
 var state:RefCounted=g.world.hero_state_for(b)
 var model:Node3D=state.model_for(b);var rig:Skeleton3D=model.rig
 # Sample the same real weighted mesh vertices used by the existing
 # contact solver; these follow the hat, legs and hair as Luna moves.
 rig.force_update_all_bone_transforms()
 var poses:Array[Transform3D]=[]
 for i in rig.get_bone_count():poses.append(rig.get_bone_global_pose(i))
 var world_points:=PackedVector3Array()
 var lo:=Vector3.INF;var hi:=-Vector3.INF
 for sample:Dictionary in model.down_contact_samples:
  if not is_instance_valid(sample.mesh) or not sample.mesh.is_visible_in_tree():continue
  var point:=Vector3.ZERO
  for weight:Dictionary in sample.points:point+=(poses[weight.bone]*Vector3(weight.point))*float(weight.weight)
  point=rig.to_global(point);world_points.append(point);lo=lo.min(point);hi=hi.max(point)
 if world_points.is_empty():return {"center":b.global_position+Vector3.UP*.58*state.physical_size,"radius":.68*state.physical_size}
 var center:Vector3=(lo+hi)*.5
 var radius:=0.
 for point:Vector3 in world_points:radius=maxf(radius,point.distance_to(center))
 return {"center":center,"radius":radius+.035*state.physical_size}
func _bounds()->Dictionary:
 if g.world.hero_state_for(b)!=null:return _luna_bounds()
 var radius:float=g.water_spell._required_radius(b,geometry,fox_center,fox_radius)*g.water_spell._bubble_scale(b)+.025*b.size_current
 return {"center":b.model.to_global(fox_center),"radius":radius}
func _hidden()->bool:
 if g.world.hero_state_for(b)!=null:return g.world.hero_in_transit(b) or not g.world.hero_state_for(b).model_for(b).visible or not b.visible
 return b.stored or b.portal_in_transit or not b.visible
func present(remaining:float,dt:float):
 left=remaining;age+=maxf(0.,dt)
func _process(_dt:float):
 if not is_instance_valid(b) or _hidden() or left<=0.:hide();return
 show()
 var fit:=_bounds();var center:Vector3=fit.center;var r:float=fit.radius
 global_transform=Transform3D(Basis.IDENTITY,center)
 visual.scale=Vector3.ONE*r
 var presence:=smoothstep(0.,.22,age)*smoothstep(0.,.24,left)
 visual.material_override.set_shader_parameter("presence",presence*.78);visual.material_override.set_shader_parameter("water_time",age)
 var camera:Camera3D=g.world.camera;var axes:Basis=camera.global_basis.orthonormalized()
 # A few much smaller droplets slip down the real outline in staggered cycles.
 for i in drops.size():
  var t:=fposmod(age*.86+float(i)*.34,1.)
  var x:=(-1. if i%2==0 else 1.)*(.53+.12*cos(t*PI+float(i)))
  var y:=lerpf(.72,-.72,t)
  var z:=sqrt(maxf(.02,1.0-x*x-y*y))
  var n:MeshInstance3D=drops[i];var scale_value:=r*(.035+float(i%2)*.018)
  n.position=axes*Vector3(x,y,z)*r*1.012;n.scale=Vector3(scale_value,scale_value*1.30,scale_value)
  n.material_override.set_shader_parameter("water_time",age+t);n.material_override.set_shader_parameter("presence",presence*smoothstep(0.,.14,t)*(1.-smoothstep(.80,1.,t)))
