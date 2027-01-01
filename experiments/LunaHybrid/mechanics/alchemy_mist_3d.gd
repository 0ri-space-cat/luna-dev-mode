extends Node3D
## F6 bounded real sphere of obscuration. It affects perception of
## Luna, never collisions or the actual creature's persistent relations.
const Stage=preload("res://world/hybrid_stage.gd")
const Profile=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const MIST_SHADER=preload("res://mechanics/alchemy_mist_volume_3d.gdshader")
const MAX_CLOUDS:=3
const RADIUS:=106.*Stage.UNIT
const CENTER_Y:=15.*2.65*Stage.UNIT
var w:Node
var clouds:Array[Dictionary]=[]
func setup(world:Node):w=world;name="AlchemyMist"
func stage_at(p:Vector3)->Node3D:return w.lake.cave if p.x>20. else w.lake.meadow
func valid_at(p:Vector3)->bool:return p.is_finite() and p.y>=-.2 and p.y<=3.5 and stage_at(p).is_walkable(p)
func release_at(at:Vector3,seconds:float)->bool:
 if not valid_at(at) or not is_finite(seconds) or seconds<=0. or seconds>Profile.MIST_LIMIT:return false
 if clouds.size()>=MAX_CLOUDS:_drop(0)
 var art:=MeshInstance3D.new();art.name="MistCloudVolume";var mesh:=BoxMesh.new();mesh.size=Vector3.ONE;art.mesh=mesh
 art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;var mat:=ShaderMaterial.new();mat.shader=MIST_SHADER;art.material_override=mat
 add_child(art);art.global_position=at+Vector3.UP*CENTER_Y;art.scale=Vector3.ONE*(RADIUS*2.);clouds.append({"at":at,"remaining":seconds,"art":art})
 _present(clouds[-1]);return true
func _drop(i:int):
 var art:Node3D=clouds[i].art
 if is_instance_valid(art):art.hide();art.queue_free()
 clouds.remove_at(i)
func _present(c:Dictionary):
 var mat:ShaderMaterial=c.art.material_override;mat.set_shader_parameter("time_value",w.gameplay.world_clock.world_seconds);mat.set_shader_parameter("fade",clampf(float(c.remaining)/2.,0.,1.))
func tick(dt:float):
 if dt<=0.:return
 for i in range(clouds.size()-1,-1,-1):
  clouds[i].remaining-=dt
  if clouds[i].remaining<=0.:_drop(i)
  else:_present(clouds[i])
func obscures(observer:Node3D,luna:Node3D)->bool:
 if not is_instance_valid(observer) or not is_instance_valid(luna) or observer==luna or (observer.global_position.x>20.)!=(luna.global_position.x>20.):return false
 var from:Vector3=observer.global_position+Vector3.UP*observer.collider.shape.height*.70
 var to:Vector3=luna.global_position+Vector3.UP*w.collider.shape.height*.70
 for c:Dictionary in clouds:
  if (c.at.x>20.)!=(luna.global_position.x>20.):continue
  var center:Vector3=c.at+Vector3.UP*CENTER_Y
  var closest:Vector3=Geometry3D.get_closest_point_to_segment(center,from,to) if not from.is_equal_approx(to) else from
  if center.distance_squared_to(closest)<=RADIUS*RADIUS:return true
 return false
func snapshot()->Array:
 var rows:Array=[]
 for c:Dictionary in clouds:rows.append({"at":[c.at.x,c.at.y,c.at.z],"remaining":c.remaining})
 return rows
func valid_snapshot(rows:Variant)->bool:
 if not rows is Array or rows.size()>MAX_CLOUDS:return false
 for row in rows:
  if not row is Dictionary or row.size()!=2 or not row.has_all(["at","remaining"]) or not row.at is Array or row.at.size()!=3:return false
  if not row.at.all(func(v):return (v is int or v is float) and is_finite(float(v))):return false
  if not (row.remaining is int or row.remaining is float) or not is_finite(float(row.remaining)) or row.remaining<=0. or row.remaining>Profile.MIST_LIMIT:return false
  if not valid_at(Vector3(float(row.at[0]),float(row.at[1]),float(row.at[2]))):return false
 return true
func restore(rows:Array):
 for i in range(clouds.size()-1,-1,-1):_drop(i)
 for row:Dictionary in rows:release_at(Vector3(float(row.at[0]),float(row.at[1]),float(row.at[2])),float(row.remaining))
