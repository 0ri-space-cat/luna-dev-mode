extends Node3D
## F6 physically spilled HEAL/REGEN, dry authored surface and one dose per logical receiver.
const Stage=preload("res://world/hybrid_stage.gd")
const Art=preload("res://mechanics/alchemy_puddle_art_3d.gd")
const LIMIT:=12
const LIFETIME:=8.5
const FALL_LIFETIME:=6.
const GRAVITY:=19.
const RADIUS:=62.*Stage.UNIT
const ELONGATION:=.61/Stage.S
const FLOOR_EPS:=.015
var g:Node
var a:Node
var w:Node
var rows:Array[Dictionary]=[]
var serial:=0
var staging_hero_hits:Array=[]
func set_stage_heroes(keys:Array):
 if g.get_meta(&"profile_import_staging",false):staging_hero_hits=keys.duplicate()
func _hero_keys()->Array:
 var keys:Array=[]
 for b:Node in w.hero_bodies():
  var id:String=w.hero_identity(b)
  if not id.is_empty():keys.append("@"+id)
 if g.get_meta(&"profile_import_staging",false):
  for id in staging_hero_hits:
   if id not in keys:keys.append(id)
 return keys
func setup(game:Node,alchemy:Node):
 g=game;a=alchemy;w=g.world;name="PhysicalPotionPuddles"
func supported_effects(effects:Array)->bool:
 return not effects.is_empty() and a.supports_dose(effects) and effects.all(func(e):return e.id in ["HEAL","REGEN"])
func can_reserve(flights:Array)->bool:
 return rows.size()+flights.filter(func(f):return f.get("puddle",false)).size()<LIMIT
func stage_at(p:Vector3)->Node3D:return w.lake.cave if p.x>20. else w.lake.meadow
func _xz(p:Vector3)->Vector2:return Vector2(p.x,p.z)
func _ray(from:Vector3,to:Vector3)->Dictionary:
 if from.is_equal_approx(to):return {}
 return w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1|8))
func _floor_hit(hit:Dictionary,stage:Node3D)->bool:
 return not hit.is_empty() and hit.collider in stage.collision_bodies and hit.collider.get_meta("structure_role","") in ["floor","terrace"] and hit.normal.y>=.65
func _dry(p:Vector3)->bool:return p.is_finite() and stage_at(p).is_walkable(p) and not stage_at(p).in_water(p) 
func _support(p:Vector3)->bool:
 if not _dry(p):return false
 var h:=_ray(p+Vector3.UP*.075,p-Vector3.UP*.075)
 return _floor_hit(h,stage_at(p)) and absf(h.position.y-p.y)<=FLOOR_EPS
func _triangles(p:Vector3)->Array[PackedVector2Array]:
 var tris:Array[PackedVector2Array]=[]
 for body:StaticBody3D in stage_at(p).collision_bodies:
  if body.get_meta("structure_role","") not in ["floor","terrace"]:continue
  for child:Node in body.get_children():
   if not child is CollisionShape3D or not child.shape is ConcavePolygonShape3D:continue
   var faces:PackedVector3Array=child.shape.get_faces()
   for i in range(0,faces.size(),3):
    var v0:Vector3=child.global_transform*faces[i];var v1:Vector3=child.global_transform*faces[i+1];var v2:Vector3=child.global_transform*faces[i+2]
    if maxf(absf(v0.y-p.y),maxf(absf(v1.y-p.y),absf(v2.y-p.y)))>FLOOR_EPS:continue
    tris.append(PackedVector2Array([_xz(v0),_xz(v1),_xz(v2)]))
 return tris
func _interval(start:Vector2,finish:Vector2,t:PackedVector2Array)->Vector2:
 var sign_value:=signf((t[1]-t[0]).cross(t[2]-t[0]))
 if sign_value==0.:return Vector2(1.,0.)
 var low:=0.;var high:=1.
 for j in 3:
  var edge:=t[(j+1)%3]-t[j]
  var f0:=sign_value*edge.cross(start-t[j]);var f1:=sign_value*edge.cross(finish-t[j])
  if f0<-.00001 and f1<-.00001:return Vector2(1.,0.)
  if f0<-.00001:low=maxf(low,-f0/(f1-f0))
  elif f1<-.00001:high=minf(high,-f0/(f1-f0))
 return Vector2(low,high)
func _segment(start:Vector3,finish:Vector3,tris:Array[PackedVector2Array])->bool:
 if not _dry(finish) or stage_at(start)!=stage_at(finish):return false
 var intervals:Array[Vector2]=[]
 for t in tris:
  var pair:=_interval(_xz(start),_xz(finish),t)
  if pair.x<=pair.y:intervals.append(pair)
 intervals.sort_custom(func(x:Vector2,y:Vector2):return x.x<y.x)
 var covered:=0.
 for pair in intervals:
  if pair.x>covered+.0001:return false
  covered=maxf(covered,pair.y)
  if covered>=.9999:break
 if covered<.9999:return false
 if not _ray(start+Vector3.UP*.028,finish+Vector3.UP*.028).is_empty():return false
 # Exact meadow painted wet polygons; on Lake dry geometry already excludes submerged faces.
 var s:Node3D=stage_at(start)
 if "river_polys" in s:
  var p0:=Stage.source_point(start);var p1:=Stage.source_point(finish)
  if start.y<=.1:
   for poly:PackedVector2Array in s.river_polys:
    for j in poly.size():
     if Geometry2D.segment_intersects_segment(p0,p1,poly[j],poly[(j+1)%poly.size()])!=null:return false
 else:
  var n:=maxi(1,ceili(start.distance_to(finish)/(Stage.UNIT*.75)))
  for k in range(1,n):
   if not _dry(start.lerp(finish,float(k)/n)):return false
 return true
func _outline(id:String,radius:float)->PackedVector2Array:
 var poly:=PackedVector2Array();var seed:=float(abs(id.hash())%101)
 for i in 60:
  var theta:=TAU*float(i)/60.
  var wave:=1.+sin(theta*3.+seed)*.075+cos(theta*5.+seed*.51)*.055+sin(theta*8.+seed*.3)*.032
  poly.append(Vector2(cos(theta),sin(theta)*ELONGATION)*radius*wave)
 return poly
func _fit(id:String,p:Vector3,radius:float)->PackedVector2Array:
 if not _support(p):return PackedVector2Array()
 var tris:=_triangles(p);var poly:=_outline(id,radius);var radii:=PackedFloat32Array()
 # F6 allows a zero-length spoke right at the collision side of a wall.
 # Never reject the whole spill merely because one direction has no room.
 for i in poly.size():
  var v:=poly[i];var chosen:=0.
  for ratio:float in [1.,.94,.88,.82,.76,.70,.64,.58,.52,.46,.40,.34,.28,.22,.16,.10]:
   if _segment(p,p+Vector3(v.x*ratio,0.,v.y*ratio),tris):
    chosen=ratio;break
  radii.append(chosen)
 # Exact original inward-only angular smoothing; preserve wall constraints.
 var nonzero:=false
 for i in poly.size():
  var factor:=float(radii[i])
  for j in range(-12,13):factor=minf(factor,float(radii[posmod(i+j,60)])+absf(float(j))*.035)
  poly[i]*=factor;nonzero=nonzero or factor>0.
 if not nonzero:return PackedVector2Array()
 for i in poly.size():
  var x:=poly[i];var y:=poly[(i+1)%poly.size()]
  var start:=p+Vector3(x.x,0.,x.y);var end:=p+Vector3(y.x,0.,y.y)
  if not _segment(start,end,tris):return PackedVector2Array()
 return poly
func _key(body:Node3D)->String:
 var hero:String=w.hero_identity(body)
 if not hero.is_empty():return "@"+hero
 var id:=str(body.get("entity_id"))
 return id if g.foxes.get(id)==body else ""
func _grounded(body:Node3D)->bool:
 if not a._alive(body) or body.has_meta("alchemy_ghost_active"):return false
 if w.hero_state_for(body)!=null:return body.is_on_floor() and not w.hero_in_transit(body)
 return body.grounded and not body.held and not body.hand_carried and not body.mounted
func spill_throw(source:String,effects:Array,point:Vector3,receiver:Node3D=null):
 if not supported_effects(effects) or rows.size()>=LIMIT or not point.is_finite():return
 serial+=1
 var id:="PUDDLE_THROW_%08x_%d"%[source.hash(),serial]
 while rows.any(func(r):return r.id==id):
  serial+=1;id="PUDDLE_THROW_%08x_%d"%[source.hash(),serial]
 var hit:Array=[]
 if is_instance_valid(receiver):
  var key:=_key(receiver)
  if not key.is_empty():hit.append(key)
 var p:=point
 if is_instance_valid(receiver) and _grounded(receiver):
  p=receiver.global_position
 var stage:Node3D=stage_at(p)
 if stage.in_water(p):return
 var floor_hit:=_ray(p+Vector3.UP*.075,p-Vector3.UP*.12)
 var r:Dictionary={"id":id,"effects":effects.duplicate(true),"at":p,"radius":RADIUS+float(abs(id.hash())%9)*Stage.UNIT,"hit":hit,"remaining":FALL_LIFETIME,"fall_speed":0.}
 if _floor_hit(floor_hit,stage):r.at=floor_hit.position
 if not _floor_hit(floor_hit,stage) or not _settle(r):
  if not stage.is_walkable(p) or p.y<=-.3:return
  r.at=p;r.art=Art.new();add_child(r.art);r.art.show_falling(p,0.)
 rows.append(r)
func _settle(r:Dictionary)->bool:
 var poly:=_fit(r.id,r.at,r.radius)
 if poly.is_empty():return false
 r.erase("fall_speed");r.remaining=LIFETIME;r.poly=poly;r.tris=_triangles(r.at)
 if is_instance_valid(r.get("art")):r.art.hide();r.art.queue_free()
 r.art=Art.new();add_child(r.art);r.art.show_pool(r.at,poly,LIFETIME)
 return true
func _drop(i:int):
 var art:Node3D=rows[i].art
 if is_instance_valid(art):art.hide();art.queue_free()
 rows.remove_at(i)
func _contact(r:Dictionary,body:Node3D):
 if not _grounded(body):return
 var id:=_key(body)
 if id.is_empty() or id in r.hit:return
 var foot:Vector3=body.global_position
 if absf(foot.y-r.at.y)>.065 or stage_at(foot)!=stage_at(r.at):return
 var rel:=_xz(foot-r.at)
 var radius:float=a._shape(body).radius
 if Vector2(rel.x,rel.y/ELONGATION).length()>float(r.radius)+radius:return
 var gain:=maxf(.10,smoothstep(0.,.25,LIFETIME-float(r.remaining)));var local:=rel/gain
 var touch:=Geometry2D.is_point_in_polygon(local,r.poly)
 if not touch:
  for i in r.poly.size():
   if local.distance_to(Geometry2D.get_closest_point_to_segment(local,r.poly[i],r.poly[(i+1)%r.poly.size()]))*gain<=radius*.7:touch=true;break
 if not touch or not _segment(r.at,Vector3(foot.x,r.at.y,foot.z),r.tris):return
 r.hit.append(id);a._apply(body,r.effects,r.at,Vector3.ZERO,true)
func tick(dt:float):
 if dt<=0.:return
 for i in range(rows.size()-1,-1,-1):
  var r:Dictionary=rows[i]
  if r.has("fall_speed"):
   var step:=minf(dt,float(r.remaining))
   var p:Vector3=r.at;var distance:=float(r.fall_speed)*step+.5*GRAVITY*step*step;var next:=p-Vector3.UP*distance
   var stage:Node3D=stage_at(p)
   var h:=_ray(p,next)
   if stage.in_water(Vector3(p.x,0.,p.z)) and next.y<=0. and (h.is_empty() or h.position.y<=0.):_drop(i);continue
   if h.is_empty():
    r.remaining-=step
    if next.y< -4. or r.remaining<=.00001:_drop(i);continue
    r.at=next;r.fall_speed+=GRAVITY*step;r.art.show_falling(next,FALL_LIFETIME-r.remaining);continue
   if not _floor_hit(h,stage):_drop(i);continue
   r.at=h.position
   var speed:float=r.fall_speed
   if not _settle(r):_drop(i);continue
   var elapsed:float=(sqrt(speed**2+2.*GRAVITY*maxf(0.,p.y-h.position.y))-speed)/GRAVITY
   r.remaining-=maxf(0.,dt-elapsed)
  else:r.remaining-=dt
  if r.remaining<=.00001 or not _support(r.at):_drop(i);continue
  for hero:Node3D in w.hero_bodies():_contact(r,hero)
  for body in g.foxes.values():_contact(r,body)
  r.art.show_pool(r.at,r.poly,r.remaining)
func snapshot()->Array:
 var out:Array=[]
 for r in rows:
  var known_heroes:=_hero_keys()
  var hits:Array=r.hit.filter(func(id):return id in known_heroes or g.foxes.has(id))
  var row:Dictionary={"id":r.id,"effects":r.effects.duplicate(true),"at":[r.at.x,r.at.y,r.at.z],"radius":r.radius,"hit":hits,"remaining":r.remaining}
  if r.has("fall_speed"):row.fall_speed=r.fall_speed
  out.append(row)
 return out
func _number(value:Variant)->bool:return (value is float or value is int) and is_finite(float(value))
func valid_snapshot(raw:Variant,fauna:Dictionary,hero_keys:Array=["@LUNA"])->bool:
 if not raw is Array or raw.size()>LIMIT:return false
 var ids:Dictionary={}
 for row in raw:
  if not row is Dictionary or not row.has_all(["id","effects","at","radius","hit","remaining"]) or row.size()!=(7 if row.has("fall_speed") else 6):return false
  if not row.id is String or not row.id.begins_with("PUDDLE_THROW_") or row.id.length()>64 or ids.has(row.id):return false
  ids[row.id]=true
  if not row.effects is Array or not supported_effects(row.effects) or not row.at is Array or row.at.size()!=3 or not row.at.all(_number):return false
  if not _number(row.radius) or row.radius<RADIUS-.00001 or row.radius>RADIUS+8.*Stage.UNIT+.00001 or not _number(row.remaining) or row.remaining<=0.:return false
  if not row.hit is Array or row.hit.size()>fauna.size()+hero_keys.size():return false
  var hits:Dictionary={}
  for id in row.hit:
   if not id is String or hits.has(id) or (id not in hero_keys and not fauna.has(id)):return false
   hits[id]=true
  var p:=Vector3(float(row.at[0]),float(row.at[1]),float(row.at[2]))
  if row.has("fall_speed"):
   if not _number(row.fall_speed) or row.fall_speed<0. or row.fall_speed>GRAVITY*FALL_LIFETIME or row.remaining>FALL_LIFETIME or not stage_at(p).is_walkable(p) or p.y< -4. or p.y>100.:return false
  elif row.remaining>LIFETIME or _fit(row.id,p,float(row.radius)).is_empty():return false
 return true
func restore(raw:Array):
 while not rows.is_empty():_drop(rows.size()-1)
 for saved in raw:
  var r:Dictionary=saved.duplicate(true);r.at=Vector3(float(saved.at[0]),float(saved.at[1]),float(saved.at[2]))
  if not r.has("fall_speed"):
   var left:float=r.remaining
   if not _settle(r):continue
   r.remaining=left;r.art.show_pool(r.at,r.poly,left)
  else:r.art=Art.new();add_child(r.art);r.art.show_falling(r.at,FALL_LIFETIME-r.remaining)
  rows.append(r)
