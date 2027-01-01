extends RefCounted
## Persist only fully seated, ordinary visible apertures. Rebuild the live
## plane and its optical view from the actual authored collision surface
## in the new World3D, not the old RID and not a cursor or player ray.
const Pair=preload("res://mechanics/portal_pair_3d.gd")
const MAX_SERIAL:=2147483647
static func empty_state()->Dictionary:return {"aim_scale":1.,"shot_serial":0,"clock":0.,"traversals":0,"rejected":0,"mouths":[{},{}]}
static func _num(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v))
static func _bound(v:Variant,lo:float,hi:float)->bool:return _num(v) and float(v)>=lo and float(v)<=hi
static func _whole(v:Variant,lo:int,hi:int)->bool:return _bound(v,lo,hi) and float(v)==floorf(float(v))
static func _v(p:Vector3)->Array:return [p.x,p.y,p.z]
static func _vec(v:Variant)->Vector3:
 if not v is Array or v.size()!=3 or not v.all(_num):return Vector3.INF
 return Vector3(float(v[0]),float(v[1]),float(v[2]))
static func _region(at:Vector3)->String:return "DUPLICATION_LAKE" if at.x>20. else "MEADOWS"
static func calm(pair:Node)->bool:
 if pair.player_transit.active() or pair.player_transit.flip_duration>0. or not pair.player_transit.return_mouth.is_empty() or pair.player_transit.reentry_armed or not pair.other_routes.is_empty() or not pair.reservations.is_empty() or not pair.fired.is_empty() or not pair.effects.is_empty() or not pair.locks.is_empty() or pair.reject_until>pair.clock:return false
 for i in 2:
  if pair.blocked_until[i]>pair.clock:return false
  var m:Dictionary=pair.mouths[i]
  if not m.is_empty() and (not pair.portal_ready(i) or m.get("was_underlayer",false) or not is_instance_valid(m.stage) or m.stage.underlayer_visible):return false
 return true
static func capture(pair:Node)->Dictionary:
 if not calm(pair):return {}
 var rows:Array=[]
 for m:Dictionary in pair.mouths:
  if m.is_empty():rows.append({});continue
  rows.append({"center":_v(m.center),"normal":_v(m.normal),"size":m.size,"region":_region(m.center),"shot":m.shot_serial})
 return {"aim_scale":pair.aim_scale,"shot_serial":pair.shot_serial,"clock":pair.clock,"traversals":pair.traversal_count,"rejected":pair.rejected_count,"mouths":rows}
static func plan(game:Node,data:Variant)->Dictionary:
 if not data is Dictionary or data.size()!=6 or not data.has_all(["aim_scale","shot_serial","clock","traversals","rejected","mouths"]) or not _bound(data.aim_scale,Pair.MIN_SCALE,Pair.MAX_SCALE) or not _whole(data.shot_serial,0,MAX_SERIAL) or not _bound(data.clock,0.,1.e9) or not _whole(data.traversals,0,MAX_SERIAL) or not _whole(data.rejected,0,MAX_SERIAL) or not data.mouths is Array or data.mouths.size()!=2:return {}
 var w:Node=game.world;var pair:Node=game.portals;var mouths:Array[Dictionary]=[];var serials:Dictionary={}
 for row in data.mouths:
  if not row is Dictionary:return {}
  if row.is_empty():mouths.append({});continue
  if row.size()!=5 or not row.has_all(["center","normal","size","region","shot"]) or not _bound(row.size,Pair.MIN_SCALE,Pair.MAX_SCALE) or not _whole(row.shot,1,int(data.shot_serial)) or serials.has(int(row.shot)) or row.region not in ["MEADOWS","DUPLICATION_LAKE"]:return {}
  var at:=_vec(row.center);var n:=_vec(row.normal)
  if not at.is_finite() or not n.is_finite() or _region(at)!=row.region or absf(n.length()-1.)>.0001:return {}
  var stage:Node=w.lake.cave if row.region=="DUPLICATION_LAKE" else w.lake.meadow
  if stage.underlayer_visible:return {}
  var floor:=n.distance_to(Vector3.UP)<.0001
  if not floor and absf(n.y)>.0001:return {}
  n=Vector3.UP if floor else Vector3(n.x,0.,n.z).normalized()
  # The exact saved plane must be backed by the same *kind of actual
  # authored surface* in this independent scene. No RID is serialized.
  var hit:Dictionary=pair._ray(at+n*.09,at-n*.09)
  if hit.is_empty() or not hit.collider is StaticBody3D or hit.collider not in stage.collision_bodies or absf((hit.normal as Vector3).dot(n))<.97 or (hit.position as Vector3).distance_to(at)>.003:return {}
  if floor:
   if not stage.is_walkable(at) or stage.in_water(at):return {}
  elif not stage.is_walkable(at+n*.13) or not pair._visible_wall(stage,at):return {}
  var x:=Vector3.RIGHT if floor else Vector3.UP.cross(n).normalized()
  var basis:=Basis(x,n.cross(x).normalized(),n)
  var m:Dictionary={"center":at,"normal":n,"basis":basis,"radii":pair._radii(n,float(row.size)),"size":float(row.size),"stage":stage,"surface":hit.rid,"valid":true,"was_underlayer":false,"shot_serial":int(row.shot),"opening":1.}
  if not pair._fits_surface(m):return {}
  mouths.append(m);serials[int(row.shot)]=true
 if not pair._separated_mouths(mouths[0],mouths[1]):return {}
 return {"aim_scale":float(data.aim_scale),"shot_serial":int(data.shot_serial),"clock":float(data.clock),"traversals":int(data.traversals),"rejected":int(data.rejected),"mouths":mouths}
static func restore_staging(game:Node,data:Dictionary)->bool:
 if not game.get_meta(&"profile_import_staging",false):return false
 var pair:Node=game.portals
 if not calm(pair) or pair.pair_mask()!=0:return false
 var checked:=plan(game,data)
 if checked.is_empty():return false
 pair.aim_scale=checked.aim_scale;pair.shot_serial=checked.shot_serial;pair.clock=checked.clock;pair.traversal_count=checked.traversals;pair.rejected_count=checked.rejected
 pair.mouths.assign(checked.mouths)
 for i in 2:
  if pair.mouths[i].is_empty():continue
  pair._install(i);pair.surfaces[i].show();pair.materials[i].set_shader_parameter("opening",1.)
  pair.materials[i].set_shader_parameter("time_value",pair.clock)
 pair._refresh_links()
 # Verify actual rendered surface transforms and the new physical RID.
 for i in 2:
  var m:Dictionary=pair.mouths[i]
  if m.is_empty():continue
  if not pair.portal_ready(i) or not pair.surfaces[i].visible or pair.surfaces[i].global_position.distance_to(m.center+m.normal*Pair.GAP)>.003 or not m.surface.is_valid():return false
 return pair.pair_mask()==int(not checked.mouths[0].is_empty())+2*int(not checked.mouths[1].is_empty())
