extends Node3D
## F6 temporary raised surfaces with real native geometry. The top and
## the visible beveled outline share vertices with the collidable mesh.
## They cannot become permanent portal, door or rewind landing anchors.
const Stage=preload("res://world/hybrid_stage.gd")
const Profile=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const Facets=preload("res://mechanics/element_ice_3d.gd")
const Paint=preload("res://tools3d/tool_paint.gdshader")
const Ink=preload("res://tools3d/tool_line.gdshader")
const Molten=preload("res://mechanics/alchemy_magma_pool_3d.gdshader")
const SEGMENTS:=16
const MAX_ACTIVE:=6
const COOL:=3.
const RISE:=.24
# Preserve the original footprint-to-foot ratio using native base radius.
const FOOT_UNIT:=.21/11.
const HALF:=Vector2(21.*FOOT_UNIT,19.*FOOT_UNIT)
const HOT_RADIUS:=22.*FOOT_UNIT
const HEIGHTS:={"MAGMA":5.*Stage.UNIT,"TREE_SUPPORT":22.*Stage.UNIT}
var game:Node
var w:Node
var entries:Array[Dictionary]=[]
func setup(g:Node):game=g;w=g.world;name="AlchemyTemporarySupports"
func active()->bool:return not entries.is_empty()
func rids()->Array[RID]:
 var result:Array[RID]=[]
 for row:Dictionary in entries:
  if is_instance_valid(row.body):result.append(row.body.get_rid())
 return result
func quiet()->bool:
 for row:Dictionary in entries:
  if row.remaining<=0. or not is_instance_valid(row.art):return false
  if row.cool>0.:
   if is_instance_valid(row.body):return false
  elif not is_instance_valid(row.body) or row.age<RISE-.00001 or row.body.collision_layer!=1 or row.body.global_position.distance_to(row.at)>.003:return false
 return true
func stage_at(p:Vector3)->Node3D:return w.lake.cave if p.x>20. else w.lake.meadow
func _floor(p:Vector3)->Vector3:
 if not p.is_finite():return Vector3.INF
 var stage:Node3D=stage_at(p)
 if not stage.is_walkable(p) or stage.in_water(p):return Vector3.INF
 var y:float=stage.height_at(Vector2(p.x,p.z),-99.)
 if y< -4. or absf(y-p.y)>.13:return Vector3.INF
 var q:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+.18,p.z),Vector3(p.x,y-.18,p.z),1)
 q.exclude=rids()
 var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
 if hit.is_empty() or not hit.collider in stage.collision_bodies or hit.normal.y<.85:return Vector3.INF
 return hit.position
func _wall_clear(p:Vector3)->bool:
 var q:=PhysicsShapeQueryParameters3D.new();var sh:=BoxShape3D.new()
 sh.size=Vector3(HALF.x*2.+.10,.54,HALF.y*2.+.10);q.shape=sh;q.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.28);q.collision_mask=8
 return w.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func _base(p:Vector3)->Vector3:
 var base:=_floor(p)
 if not base.is_finite() or not _wall_clear(base):return Vector3.INF
 for dx in [-HALF.x,HALF.x]:
  for dz in [-HALF.y,HALF.y]:
   var corner:=base+Vector3(dx,0.,dz)
   if (corner.x>20.)!=(base.x>20.) or not _floor(corner).is_finite():return Vector3.INF
 return base
func plan(kind:String,p:Vector3,seconds:float)->Dictionary:
 if not HEIGHTS.has(kind) or not is_finite(seconds) or seconds<=0. or seconds>Profile.SUPPORT_LIMIT or entries.size()>=MAX_ACTIVE:return {}
 var base:=_base(p)
 if not base.is_finite():return {}
 for row:Dictionary in entries:
  var offset:Vector3=row.at-base
  if absf(offset.x)<HALF.x*2.+.04 and absf(offset.z)<HALF.y*2.+.04 and absf(offset.y)<.6:return {}
 # Do not place new geometry through an existing real portal aperture.
 for mouth:Dictionary in game.portals.mouths:
  if mouth.is_empty():continue
  var offset:Vector3=mouth.center-base
  if absf(offset.y)<.75 and Vector2(offset.x,offset.z).length()<(mouth.radii as Vector2).length()+HALF.length():return {}
 # Any deployed door or existing grounded obstacle must not be engulfed.
 var q:=PhysicsShapeQueryParameters3D.new();var box:=BoxShape3D.new()
 box.size=Vector3(HALF.x*2.,.28,HALF.y*2.);q.shape=box;q.transform=Transform3D(Basis.IDENTITY,base+Vector3.UP*.16);q.collision_mask=4
 for hit:Dictionary in w.get_world_3d().direct_space_state.intersect_shape(q,24):
  var body:Node=hit.collider
  if body is StaticBody3D or body is CharacterBody3D and body!=w.player:return {}
  if not body is RigidBody3D or not "record" in body:return {}
 return {"kind":kind,"at":base,"remaining":seconds,"cool":minf(COOL,seconds*.5) if kind=="MAGMA" else 0.}
func place(row:Dictionary)->bool:
 if row.is_empty():return false
 var entry:Dictionary=row.duplicate();entry.age=0.;entry.body=null;entry.art=null
 entries.append(entry)
 if entry.cool>0.:_hot(entry)
 else:_solid(entry)
 return true
# Rounded irregular eight-cornered square. The same geometry is rendered
# and used by PhysicsServer; no separate invisible oversized rectangle.
func _ring(s:float,y:float)->PackedVector3Array:
 var result:=PackedVector3Array()
 for i in SEGMENTS:
  var a:=TAU*float(i)/SEGMENTS+.11
  var x:=cos(a);var z:=sin(a);var lobe:=.943+.044*sin(float(i)*2.65+.6)
  result.append(Vector3(signf(x)*pow(absf(x),.66)*HALF.x*s*lobe,y,signf(z)*pow(absf(z),.66)*HALF.y*s*lobe))
 return result
func _mesh(n:Node3D,name_value:String)->MeshInstance3D:
 var art:=MeshInstance3D.new();art.name=name_value;art.mesh=ImmediateMesh.new()
 var mat:=ShaderMaterial.new();mat.shader=Paint;mat.set_shader_parameter("use_vertex_ink",true)
 var ink:=ShaderMaterial.new();ink.shader=Ink;ink.set_shader_parameter("stroke",.0035);mat.next_pass=ink
 art.material_override=mat;art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;n.add_child(art)
 return art
func _face(mesh:ImmediateMesh,faces:PackedVector3Array,a:Vector3,b:Vector3,c:Vector3,n:Vector3,tint:Color,collision:bool):
 var tri:Array=[a,b,c]
 if (c-a).cross(b-a).dot(n)<0.:tri.reverse()
 Facets._tri(mesh,tri,n,tint)
 if collision:faces.append_array(PackedVector3Array(tri))
func _hot(row:Dictionary):
 var node:=Node3D.new();node.name="CoolingMagma";add_child(node);node.global_position=row.at
 row.art=node
 var mesh_art:=_mesh(node,"MagmaPool");var mesh:ImmediateMesh=mesh_art.mesh;mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var mat:=ShaderMaterial.new();mat.shader=Molten;mesh_art.material_override=mat
 var outer:=_ring(1.,.010);var inner:=_ring(.83,.017);var center:=Vector3.UP*.019
 for i in SEGMENTS:
  var j:=(i+1)%SEGMENTS
  Facets._tri(mesh,[outer[i],outer[j],inner[j]],Vector3.UP,Color("#ba543e"))
  Facets._tri(mesh,[outer[i],inner[j],inner[i]],Vector3.UP,Color("#f18a48"))
  Facets._tri(mesh,[center,inner[i],inner[j]],Vector3.UP,Color("#ffd084"))
 mesh.surface_end()
func _solid(row:Dictionary):
 if is_instance_valid(row.art):row.art.hide();row.art.queue_free();row.art=null
 var body:=AnimatableBody3D.new();body.name="TemporaryAlchemy"+row.kind;body.collision_layer=1;body.collision_mask=0;body.sync_to_physics=false;body.set_meta("temporary_alchemy_support",true);add_child(body)
 var h:float=HEIGHTS[row.kind];row.body=body;row.age=0.
 body.global_position=row.at-Vector3.UP*h
 var tree:bool=row.kind=="TREE_SUPPORT"
 var art:=_mesh(body,"LeafPlatform" if tree else "CooledBasalt");row.art=art
 var mesh:ImmediateMesh=art.mesh;mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var surface:=PackedVector3Array()
 var low:=_ring(1. if not tree else .67,0. if not tree else h*.52)
 var shoulder:=_ring(.96 if not tree else 1.,h*.43 if not tree else h*.74)
 var top:=_ring(.84 if not tree else .90,h)
 var center:=Vector3.UP*h
 var top_colors:Array=[Color("#b1d85b"),Color("#add15c"),Color("#b4d664")] if tree else [Color("#93a1ac"),Color("#8d9ba8"),Color("#97a6b0")]
 var side_colors:Array=[Color("#67a64c"),Color("#418762"),Color("#78b34e")] if tree else [Color("#657589"),Color("#58677c"),Color("#78899a")]
 # All top and sloped/beveled support faces are native collision.
 for i in SEGMENTS:
  var j:=(i+1)%SEGMENTS;var outward:Vector3=Vector3(low[i].x+low[j].x,.1,low[i].z+low[j].z).normalized()
  _face(mesh,surface,center,top[i],top[j],Vector3.UP,top_colors[i%3],true)
  _face(mesh,surface,top[i],shoulder[i],shoulder[j],outward,side_colors[i%3],true)
  _face(mesh,surface,top[i],shoulder[j],top[j],outward,side_colors[(i+1)%3],true)
  _face(mesh,surface,shoulder[i],low[i],low[j],outward,side_colors[(i+2)%3],true)
  _face(mesh,surface,shoulder[i],low[j],shoulder[j],outward,side_colors[i%3],true)
  if tree:
   # The leafy canopy sits on an actual short sculpted stem; F6
   # support has no separate body obstacle under the deck.
   var flare:=.55 if i%2==0 else .43
   var a:=Vector3(low[i].x*flare,0.,low[i].z*flare);var b:=Vector3(low[j].x*flare,0.,low[j].z*flare)
   var c:=Vector3(low[j].x*.25,h*.66,low[j].z*.25);var d:=Vector3(low[i].x*.25,h*.66,low[i].z*.25)
   Facets._face(mesh,[a,b,c,d],outward,[Color("#bb7469"),Color("#ad6264"),Color("#92596b")][i%3])
   # Foliage plates curve down over the actual edge; no extra invisible
   # support and no foliage sticking through the walkable top.
   if i%2==0:
    var axis:=Vector3(low[i].x,-.15,low[i].z).normalized()
    var width:=Vector3(-axis.z,0.,axis.x)
    var leaf_at:=shoulder[i]*Vector3(.88,1.,.88)
    game.flora_spell._leaf(mesh,leaf_at,axis,width,.065,Color("#86c454"))
 mesh.surface_end()
 var shape:=ConcavePolygonShape3D.new();shape.backface_collision=false;shape.set_faces(surface)
 var collider:=CollisionShape3D.new();collider.shape=shape;body.add_child(collider)
func _heat(row:Dictionary):
 var at:Vector3=row.at;var candidates:Array=[w.player];candidates.append_array(game.foxes.values())
 for b:Node3D in candidates:
  if not game.alchemy._alive(b) or (b.global_position.x>20.)!=(at.x>20.):continue
  if b!=w.player and (b.held or b.hand_carried or b.mounted):continue
  if not (b.is_on_floor() if b==w.player else b.grounded) or absf(b.global_position.y-at.y)>.12 or Vector2(b.global_position.x-at.x,b.global_position.z-at.z).length()>HOT_RADIUS:continue
  if not b.has_meta("alchemy_burn_active") and not b.has_meta("alchemy_wet_active") and (b==w.player or b.burned<=0.):game.alchemy._pyro(b,2.)
func tick(dt:float):
 if dt<=0.:return
 for i in range(entries.size()-1,-1,-1):
  var row:Dictionary=entries[i];row.remaining=maxf(0.,row.remaining-dt)
  if row.remaining<=0.:_drop(i);continue
  if row.cool>0.:
   if is_instance_valid(row.art):
    var mat:ShaderMaterial=row.art.get_child(0).material_override;mat.set_shader_parameter("time_value",game.world_clock.world_seconds)
    var shade:Color=w.daylight.local_shade(row.at);mat.set_shader_parameter("daylight_ambient",Vector3(shade.r,shade.g,shade.b))
   _heat(row);row.cool=maxf(0.,row.cool-dt)
   if row.cool<=0.:_solid(row)
  elif is_instance_valid(row.body):
   row.age=minf(RISE,row.age+dt)
   row.body.global_position=row.at-Vector3.UP*float(HEIGHTS[row.kind])*(1.-smoothstep(0.,RISE,row.age))
func _drop(i:int):
 var row:Dictionary=entries[i]
 if is_instance_valid(row.body):row.body.collision_layer=0;row.body.hide();row.body.queue_free()
 elif is_instance_valid(row.art):row.art.hide();row.art.queue_free()
 entries.remove_at(i)

# Optional version-1 passport. A raising platform is not an immutable
# checkpoint; once settled its geometry and timers can be reconstructed
# without replaying the growth, heat dose or creature motion.
func snapshot()->Array:
 var rows:Array=[]
 for row:Dictionary in entries:rows.append({"kind":row.kind,"at":[row.at.x,row.at.y,row.at.z],"remaining":row.remaining,"cool":row.cool})
 return rows
func _number(x:Variant)->bool:return (x is int or x is float) and is_finite(float(x))
func _point(v:Variant)->Vector3:
 if not v is Array or v.size()!=3 or not v.all(_number):return Vector3.INF
 return Vector3(float(v[0]),float(v[1]),float(v[2]))
func valid_snapshot(rows:Variant,portal_rows:Array=[])->bool:
 if not rows is Array or rows.size()>MAX_ACTIVE:return false
 var centers:Array[Vector3]=[]
 for row in rows:
  if not row is Dictionary or row.size()!=4 or not row.has_all(["kind","at","remaining","cool"]) or not HEIGHTS.has(row.kind) or not _number(row.remaining) or row.remaining<=0. or row.remaining>Profile.SUPPORT_LIMIT or not _number(row.cool) or row.cool<0. or row.cool>minf(COOL,row.remaining) or (row.kind!="MAGMA" and row.cool!=0.):return false
  var p:=_point(row.at);var base:=_base(p)
  if not base.is_finite() or base.distance_to(p)>.015:return false
  for other in centers:
   var offset:=other-base
   if absf(offset.x)<HALF.x*2.+.04 and absf(offset.z)<HALF.y*2.+.04 and absf(offset.y)<.6:return false
  centers.append(base)
  for mouth in portal_rows:
   if not mouth is Dictionary:return false
   if mouth.is_empty():continue
   var at:=_point(mouth.get("center"));var n:=_point(mouth.get("normal"))
   if not at.is_finite() or not n.is_finite() or not _number(mouth.get("size")):return false
   var offset:=at-base
   if absf(offset.y)<.75 and Vector2(offset.x,offset.z).length()<(game.portals._radii(n,float(mouth.size)) as Vector2).length()+HALF.length():return false
 return true
func append_geometry(rows:Array,plans:Array[Dictionary]):
 for row:Dictionary in rows:
  if row.cool>0.:continue
  # The exact chamfered hull lies within this conservative envelope.
  # Feet above the actual top remain admissible; overlapping side/under-
  # deck poses are refused instead of pushing restored bodies into it.
  var p:=_point(row.at);var h:float=HEIGHTS[row.kind]
  var shape:=BoxShape3D.new();shape.size=Vector3(HALF.x*2.,h,HALF.y*2.)
  plans.append({"shape":shape,"pose":Transform3D(Basis.IDENTITY,p+Vector3.UP*h*.5),"bounds":AABB(p-Vector3(HALF.x,0.,HALF.y),shape.size)})
func restore(rows:Array):
 for i in range(entries.size()-1,-1,-1):_drop(i)
 for row:Dictionary in rows:
  var entry:Dictionary={"kind":row.kind,"at":_point(row.at),"remaining":float(row.remaining),"cool":float(row.cool)}
  place(entry)
  var actual:Dictionary=entries[-1]
  if is_instance_valid(actual.body):
   actual.age=RISE;actual.body.global_position=actual.at
   PhysicsServer3D.body_set_state(actual.body.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,actual.body.global_transform)
