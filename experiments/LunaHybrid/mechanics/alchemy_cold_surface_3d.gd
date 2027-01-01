extends Node3D
## F6 freezes a particular authored water support, not a global weather
## toggle. The 3D meadow has measured shallow wet footprints on one real
## floor. Each clipped footprint is one bounded physical ice surface.
## It is a temporary unsafe support, never a permanent dry anchor.
const Stage=preload("res://world/hybrid_stage.gd")
const Ice=preload("res://mechanics/element_ice_3d.gd")
const TOP:=.042
const ICE_TINT:=[Color("#b9e5f7"),Color("#c4effb"),Color("#a1d9f4"),Color("#cdeffa")]
var game:Node
var meadow:Node3D
var polygons:Dictionary={}
var patches:Dictionary={}
func setup(g:Node):
 game=g;meadow=g.world.stage;name="AlchemyColdSurfaces"
 meadow.alchemy_ice=self
 # Freeze only each authored wet piece that intersects actual traversable
 # floor. There is no invisible surface beyond its visible water contour.
 for i in meadow.river_polys.size():
  var pieces:Array=Geometry2D.intersect_polygons(meadow.river_polys[i],meadow.walk_poly)
  for j in pieces.size():
   var poly:PackedVector2Array=pieces[j]
   if poly.size()<3 or Geometry2D.triangulate_polygon(poly).is_empty():continue
   polygons["%d:%d"%[i,j]]=poly
func active()->bool:return not patches.is_empty()
func area_at(at:Vector3)->String:
 if not at.is_finite() or at.x>20. or at.y>TOP+.12 or at.y<-.12:return ""
 var pixel:=Stage.source_point(Vector3(at.x,0.,at.z))
 for id:String in polygons:
  if Geometry2D.is_point_in_polygon(pixel,polygons[id]):return id
 return ""
func frozen_at(at:Vector3)->bool:
 var id:=area_at(at)
 return not id.is_empty() and patches.has(id) and is_instance_valid(patches[id].body) and patches[id].body.collision_layer==1
func _floor_observed(at:Vector3)->bool:
 if not meadow.in_water(at):return false
 var q:=PhysicsRayQueryParameters3D.create(Vector3(at.x,.19,at.z),Vector3(at.x,-.16,at.z),1)
 var hit:=meadow.get_world_3d().direct_space_state.intersect_ray(q)
 if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<.65:return false
 if hit.collider==meadow.floor:return true
 for row:Dictionary in patches.values():
  if hit.collider==row.body:return true
 return false
func freeze_at(at:Vector3,seconds:float)->bool:
 var id:=area_at(at)
 if id.is_empty() or not is_finite(seconds) or seconds<=0. or not _floor_observed(at):return false
 if patches.has(id):
  patches[id].remaining=maxf(float(patches[id].remaining),seconds);return true
 _make_patch(id,seconds)
 return patches.has(id)
# F6 Ice (not Chill) drunk close to water makes the actual ice
# support instead of freezing Luna. In this fixed-camera prototype the
# 62 world-pixel reach is measured against the real horizontal geometry.
func freeze_near(at:Vector3,seconds:float)->bool:
 if not at.is_finite() or at.x>20. or at.y>TOP+.12:return false
 if freeze_at(at,seconds):return true
 var origin:=Vector2(at.x,at.z)
 var best:=Vector3.INF;var distance:=62.*Stage.UNIT
 for id:String in polygons:
  var poly:PackedVector2Array=polygons[id];var faces:=Geometry2D.triangulate_polygon(poly)
  for i in range(0,faces.size(),3):
   var points:Array[Vector2]=[]
   for j in 3:
    var wp:=Stage.ground_point(poly[faces[i+j]]);points.append(Vector2(wp.x,wp.z))
   var center:Vector2=(points[0]+points[1]+points[2])/3.
   for j in 3:
    var edge:=Geometry2D.get_closest_point_to_segment(origin,points[j],points[(j+1)%3])
    # Step a small fraction inward from the exact boundary, whose ray
    # could belong to the painted bank instead of the wet polygon.
    var inside:Vector2=edge.lerp(center,.04)
    var delta:=origin.distance_to(inside)
    if delta>distance:continue
    var dest:=Vector3(inside.x,0.,inside.y)
    if area_at(dest)!=id or not _floor_observed(dest):continue
    var q:=PhysicsRayQueryParameters3D.create(Vector3(at.x,TOP+.09,at.z),dest+Vector3.UP*(TOP+.09),8)
    if not meadow.get_world_3d().direct_space_state.intersect_ray(q).is_empty():continue
    distance=delta;best=dest
 return best.is_finite() and freeze_at(best,seconds)
func _point(p:Vector2,y:float)->Vector3:return Stage.ground_point(p)+Vector3.UP*y
func _top(mesh:ImmediateMesh,poly:PackedVector2Array,y:float,colors:Array):
 var faces:=Geometry2D.triangulate_polygon(poly)
 for i in range(0,faces.size(),3):
  var points:Array=[_point(poly[faces[i]],y),_point(poly[faces[i+1]],y),_point(poly[faces[i+2]],y)]
  Ice._tri(mesh,points,Vector3.UP,colors[(i/3)%colors.size()])
func _make_patch(id:String,seconds:float):
 var poly:PackedVector2Array=polygons[id]
 var indices:=Geometry2D.triangulate_polygon(poly)
 if indices.is_empty():return
 var faces:=PackedVector3Array()
 for i in indices:faces.append(_point(poly[i],TOP))
 var body:=StaticBody3D.new();body.name="TemporaryAlchemyIce_"+id.replace(":","_")
 body.collision_layer=1;body.collision_mask=0;body.set_meta("temporary_ice",true);add_child(body)
 var shape:=ConcavePolygonShape3D.new();shape.backface_collision=true;shape.set_faces(faces)
 var coll:=CollisionShape3D.new();coll.shape=shape;body.add_child(coll)
 # The visible width is exactly the same polygon as the collision
 # support. A restrained pale bevel and broad cel facets, no spikes.
 var mesh:=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 _top(mesh,poly,TOP,[Color("#dff7ff")])
 var inner:Array=Geometry2D.offset_polygon(poly,-1.7)
 for piece:PackedVector2Array in inner:
  if piece.size()>2:_top(mesh,piece,TOP+.0018,ICE_TINT)
 var center:=Vector3.ZERO
 for pixel:Vector2 in poly:center+=_point(pixel,TOP)
 center/=poly.size()
 for i in poly.size():
  var a:=_point(poly[i],TOP);var b:=_point(poly[(i+1)%poly.size()],TOP)
  var outward:Vector3=(a+b)*.5-center;outward.y=0.;outward=outward.normalized()
  Ice._face(mesh,[a-Vector3.UP*TOP,b-Vector3.UP*TOP,b,a],outward,Color("#82c7e8"))
 mesh.surface_end()
 var art:=MeshInstance3D.new();art.name="ActualIceSurface";art.mesh=mesh
 art.material_override=Ice.material(false);art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;body.add_child(art)
 Ice.opacity(art.material_override as ShaderMaterial,.92)
 patches[id]={"remaining":seconds,"body":body,"art":art,"center":center,"age":0.}
func melt_at(at:Vector3)->bool:
 var id:=area_at(at)
 if not patches.has(id):return false
 _remove(id);return true
func _remove(id:String):
 var row:Dictionary=patches[id]
 if is_instance_valid(row.body):row.body.collision_layer=0;row.body.hide();row.body.queue_free()
 patches.erase(id)
func tick(sim_dt:float):
 if sim_dt<=0.:return
 for id:String in patches.keys():
  var row:Dictionary=patches[id];row.remaining=maxf(0.,float(row.remaining)-sim_dt);row.age+=sim_dt
  if row.remaining<=.00001:_remove(id);continue
  var mat:ShaderMaterial=row.art.material_override
  Ice.opacity(mat,lerpf(.72,.96,smoothstep(0.,.20,float(row.age)))*lerpf(.66,1.,smoothstep(0.,.23,float(row.remaining))))
  if is_instance_valid(game.world.daylight):
   var shade:Color=game.world.daylight.local_shade(row.center)
   mat.set_shader_parameter("daylight_ambient",Vector3(shade.r,shade.g,shade.b))
