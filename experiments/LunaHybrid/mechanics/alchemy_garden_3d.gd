extends Node3D
## One actual Florarium patch, shared existing Flora geometry, no fake
## creature state. Two HP per elapsed second inside same region and LOS.
const Stage=preload("res://world/hybrid_stage.gd")
const Profile=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const RADIUS:=160.*Stage.UNIT
const HEIGHT:=20.*2.65*Stage.UNIT
var game:Node
var w:Node
var center:=Vector3.INF
var remaining:=0.
var art:MeshInstance3D
var field:MeshInstance3D
func setup(g:Node):game=g;w=g.world;name="AlchemyFlorarium"
func active()->bool:return remaining>0.
func stage_at(p:Vector3)->Node3D:return w.lake.cave if p.x>20. else w.lake.meadow
func _floor(p:Vector3)->Vector3:
 var stage:Node3D=stage_at(p)
 if not p.is_finite() or not stage.is_walkable(p) or stage.in_water(p):return Vector3.INF
 var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.15,p-Vector3.UP*.20,1)
 var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
 if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<.65 or hit.collider.has_meta("temporary_ice") or hit.collider.has_meta("temporary_alchemy_support") or absf(hit.position.y-p.y)>.16:return Vector3.INF
 return hit.position
func valid_at(p:Vector3)->bool:return _floor(p).is_finite()
func calm(b:Node3D)->bool:
 if not active() or not is_instance_valid(b) or not b.visible or (b.global_position.x>20.)!=(center.x>20.):return false
 if b==w.player:
  if w.player_outside or game.health<=0. or game.portals.player_transit.active():return false
 elif not "record" in b or not bool(b.get_parameter("alive")) or b.stored or b.portal_pending():return false
 var at:Vector3=b.global_position
 if absf(at.y-center.y)>HEIGHT or Vector2(at.x-center.x,at.z-center.z).length_squared()>RADIUS*RADIUS:return false
 var q:=PhysicsRayQueryParameters3D.create(center+Vector3.UP*.20,at+Vector3.UP*.20,1|8);q.exclude=[b.get_rid()]
 return w.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func grow_at(p:Vector3,seconds:float)->bool:
 if not is_finite(seconds) or seconds<=0. or seconds>Profile.GARDEN_LIMIT:return false
 var base:=_floor(p)
 if not base.is_finite():return false
 clear();center=base;remaining=seconds
 var flora:Node=game.flora_spell;art=flora._mesh(self,"FlorariumFlowers");art.global_position=center
 var mesh:ImmediateMesh=art.mesh;mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in 46:
  var r:=RADIUS*.93*sqrt((float(i)+.5)/46.)
  var a:=float(i)*2.39996+.17*sin(float(i)*3.2);var off:=Vector3(cos(a)*r,0.,sin(a)*r)
  var ground:=_floor(center+off)
  if not ground.is_finite() or (ground.x>20.)!=(center.x>20.):continue
  var base_local:=ground-center;var height:=.100+.033*sin(float(i)*2.31)
  var tip:=base_local+Vector3.UP*height+Vector3(cos(a)*.017,0.,sin(a)*.017)
  flora._tube(mesh,PackedVector3Array([base_local,base_local.lerp(tip,.5),tip]),.013,Color("#4c9a53"))
  flora._leaf(mesh,base_local+Vector3.UP*.025,Vector3(cos(a),.4,sin(a)),Vector3(-sin(a),0,cos(a)),.072,Color("#79b84d"))
  var petal:Color=[Color("#f9e4f0"),Color("#e79ef4"),Color("#ffa2c9"),Color("#fff6d8")][i%4]
  flora._flower(mesh,tip,Vector3.UP,.060+.010*float(i%3),petal,Color("#ffda60"))
 mesh.surface_end()
 _build_field()
 return true
# Soft, terrain-conforming tint makes the actual radius legible without
# drawing an opaque ring or an artificial second lawn. No collision.
func _sample_field(radial:float,angle:float)->Vector3:
 var ground:=_floor(center+Vector3(cos(angle),0.,sin(angle))*radial*RADIUS)
 if not ground.is_finite() or (ground.x>20.)!=(center.x>20.):return Vector3.INF
 return ground-center+Vector3.UP*.009
func _field_vertex(mesh:ImmediateMesh,v:Vector3,radial:float):
 mesh.surface_set_color(Color(.23,.72,.28,.18*(1.-smoothstep(.64,1.,radial))))
 mesh.surface_set_normal(Vector3.UP);mesh.surface_add_vertex(v)
func _build_field():
 field=MeshInstance3D.new();field.name="FlorariumSoftGround";add_child(field);field.global_position=center
 var mesh:=ImmediateMesh.new();field.mesh=mesh
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.vertex_color_use_as_albedo=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 field.material_override=mat;field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var samples:Dictionary={}
 for row in 6:
  for i in 48:samples[Vector2i(row,i)]=_sample_field(float(row)/5.,TAU*float(i)/48.)
 for row in 5:
  for i in 48:
   var j:=(i+1)%48
   var points:Array=[samples[Vector2i(row,i)],samples[Vector2i(row,j)],samples[Vector2i(row+1,j)],samples[Vector2i(row+1,i)]]
   if points.any(func(v):return not v.is_finite()):continue
   for k in [0,1,2,0,2,3]:_field_vertex(mesh,points[k],float(row+(1 if k>=2 else 0))/5.)
 mesh.surface_end()
func clear():
 remaining=0.;center=Vector3.INF
 if is_instance_valid(art):art.hide();art.queue_free()
 art=null
 if is_instance_valid(field):field.hide();field.queue_free()
 field=null
func tick(dt:float):
 if not active() or dt<=0.:return
 var ticks:=ceili(remaining);remaining=maxf(0.,remaining-dt);ticks-=ceili(remaining)
 # Final complete second belongs to the field before it disappears.
 if ticks>0:
  var after:=remaining;remaining=maxf(remaining,.0001)
  if calm(w.player):game.health=minf(game.max_health,game.health+ticks*2.)
  for b:Node3D in game.foxes.values():
   if calm(b):b.heal_body(ticks*2)
  remaining=after
 if remaining<=0.:clear()
 elif is_instance_valid(field):
  field.material_override.albedo_color=Color(1.,1.,1.,clampf(remaining/2.,0.,1.))
func snapshot()->Dictionary:
 return {} if not active() else {"at":[center.x,center.y,center.z],"remaining":remaining}
func valid_snapshot(row:Variant)->bool:
 if not row is Dictionary:return false
 if row.is_empty():return true
 if row.size()!=2 or not row.has_all(["at","remaining"]) or not row.at is Array or row.at.size()!=3 or not row.at.all(func(v):return (v is int or v is float) and is_finite(float(v))):return false
 if not (row.remaining is int or row.remaining is float) or not is_finite(float(row.remaining)) or row.remaining<=0. or row.remaining>Profile.GARDEN_LIMIT:return false
 var p:=Vector3(float(row.at[0]),float(row.at[1]),float(row.at[2]))
 var floor:=_floor(p)
 return floor.is_finite() and floor.distance_to(p)<.015
func restore(row:Dictionary):
 clear()
 if not row.is_empty():grow_at(Vector3(float(row.at[0]),float(row.at[1]),float(row.at[2])),float(row.remaining))
