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
func setup(g:Node):game=g;w=g.world;name="AlchemyFlorarium"
func active()->bool:return remaining>0.
func stage_at(p:Vector3)->Node3D:return w.lake.cave if p.x>20. else w.lake.meadow
func _floor(p:Vector3)->Vector3:
 var stage:Node3D=stage_at(p)
 if not p.is_finite() or not stage.is_walkable(p) or stage.in_water(p):return Vector3.INF
 var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.15,p-Vector3.UP*.20,1)
 var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
 if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<.65 or hit.collider.has_meta("temporary_ice") or absf(hit.position.y-p.y)>.16:return Vector3.INF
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
  var r:=RADIUS*.96*sqrt((float(i)+.5)/46.);var a:=float(i)*2.39996;var off:=Vector3(cos(a)*r,0.,sin(a)*r)
  var ground:=_floor(center+off)
  if not ground.is_finite() or (ground.x>20.)!=(center.x>20.):continue
  var base_local:=ground-center;var height:=.060+.025*sin(float(i)*2.31)
  var tip:=base_local+Vector3.UP*height+Vector3(cos(a)*.017,0.,sin(a)*.017)
  flora._tube(mesh,PackedVector3Array([base_local,base_local.lerp(tip,.5),tip]),.009,Color("#4c9a53"))
  flora._leaf(mesh,base_local+Vector3.UP*.025,Vector3(cos(a),.4,sin(a)),Vector3(-sin(a),0,cos(a)),.044,Color("#79b84d"))
  flora._flower(mesh,tip,Vector3.UP,.035+.009*float(i%3))
 mesh.surface_end()
 return true
func clear():
 remaining=0.;center=Vector3.INF
 if is_instance_valid(art):art.hide();art.queue_free()
 art=null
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
