extends Node3D
## Canonical F6 single pulse: four distinct real local bodies at most.
## Shared actual liquid increases reach, damage and charge duration.
## No conductor/device is invented for the present demonstrator.
const Stage=preload("res://world/hybrid_stage.gd")
const Profile=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const Art=preload("res://mechanics/alchemy_electric_art_3d.gd")
const DRY_SECONDS:=7.
const WET_SECONDS:=10.
const DRY_REACH:=74.*Stage.UNIT
const WET_REACH:=128.*Stage.UNIT
const MAX_TARGETS:=4
const FLASH_SECONDS:=.34
var g:Node
var a:Node
var flashes:Array[Dictionary]=[]
var last_contacts:Array[String]=[]
var last_powers:Array[int]=[]
func setup(game:Node,alchemy:Node):g=game;a=alchemy;name="AlchemyElectricalPulse"
func _id(b:Node3D)->String:return "LUNA" if b==g.world.player else b.entity_id
func _valid(b:Node3D)->bool:
 return is_instance_valid(b) and a._alive(b) and b.is_visible_in_tree() and (b==g.world.player or ("entity_id" in b and g.foxes.get(b.entity_id)==b))
func _probe(b:Node3D)->Vector3:
 var shape:CapsuleShape3D=g.world.collider.shape if b==g.world.player else b.collider.shape
 return b.global_position+Vector3.UP*shape.height*.44
func water_at(at:Vector3)->String:
 if not at.is_finite():return ""
 if at.x>20.:return "lake" if g.world.lake.cave.liquid_contact(at) else ""
 var stage:Node3D=g.world.lake.meadow
 if not stage.liquid_contact(at):return ""
 var pixel:=Stage.source_point(Vector3(at.x,0.,at.z))
 for i in stage.river_polys.size():
  if Geometry2D.is_point_in_polygon(pixel,stage.river_polys[i]):return "meadow:%d"%i
 return ""
func _clear_path(from:Vector3,to:Vector3)->bool:
 if from.distance_squared_to(to)<.000001:return true
 var q:=PhysicsRayQueryParameters3D.create(from,to,1|8)
 return g.world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _nearest(source:Vector3,lake:bool,water:String,visited:Dictionary,only_water:bool)->Node3D:
 var bodies:Array=[g.world.player];bodies.append_array(g.foxes.values())
 var best:Node3D;var best_d:=INF
 for b:Node3D in bodies:
  if not _valid(b) or (b.global_position.x>20.)!=lake or visited.has(_id(b)):continue
  var shared:=not water.is_empty() and water_at(b.global_position)==water
  if only_water and not shared:continue
  var point:=_probe(b);var d:=source.distance_squared_to(point);var reach:=WET_REACH if shared else DRY_REACH
  if d>reach*reach or d>best_d or not _clear_path(source,point):continue
  if is_instance_valid(best) and is_equal_approx(d,best_d) and _id(b)>_id(best):continue
  best=b;best_d=d
 return best
func pulse(receiver:Node3D,at:Vector3,power:int)->bool:
 if power<1 or power>Profile.ELECTRO_LIMIT:return false
 if is_instance_valid(receiver) and not _valid(receiver):return false
 var water:=water_at(receiver.global_position if is_instance_valid(receiver) else at)
 if not is_instance_valid(receiver) and water.is_empty():return false
 var origin:Vector3=receiver.global_position if is_instance_valid(receiver) else at
 var source:=_probe(receiver) if is_instance_valid(receiver) else at+Vector3.UP*.075
 var first:=receiver;var visited:Dictionary={};var segments:Array=[];var splashes:Array=[]
 last_contacts.clear();last_powers.clear()
 if not is_instance_valid(first):
  splashes.append(source);first=_nearest(source,origin.x>20.,water,visited,true)
 for hop in MAX_TARGETS:
  if not is_instance_valid(first):break
  var destination:=_probe(first);visited[_id(first)]=true
  if hop>0 or not is_instance_valid(receiver):segments.append([source,destination])
  else:splashes.append(destination)
  var bath:=water_at(first.global_position)
  var step:=maxi(1,power-hop*2)
  _affect(first,not bath.is_empty(),step)
  last_contacts.append(_id(first));last_powers.append(step)
  source=destination;first=_nearest(source,origin.x>20.,bath,visited,false)
 _flash(segments,splashes)
 return true
func _damage(b:Node3D,amount:int):
 if amount<=0 or not _valid(b):return
 if b==g.world.player:g.health=maxf(1.,g.health-float(amount))
 else:
  b.hp=maxi(1,b.hp-amount);b.record.set_parameter("health",b.hp)
  b.music_sleep_remaining=0.;b.voluntary_nap_remaining=0.
  var s:Dictionary=a.state.get(b.get_instance_id(),{})
  if not s.is_empty():a._finish_sleep(b,s)
func _affect(b:Node3D,in_water:bool,power:int):
 var wet:=in_water or b.has_meta("alchemy_wet_active")
 _damage(b,power*(2 if wet else 1))
 var s:Dictionary=a._binding(b);var old:Dictionary=s.get("charge",{})
 var row:Dictionary={"remaining":maxf(float(old.get("remaining",0.)),WET_SECONDS if wet else DRY_SECONDS),"entry_damage":maxi(int(old.get("entry_damage",0)),power*3),"armed":not in_water}
 _restore(b,s,row)
func _restore(b:Node3D,s:Dictionary,row:Dictionary):
 s.charge=row.duplicate(true);b.set_meta("alchemy_charge_active",true)
 if not is_instance_valid(s.get("charge_art")):
  var cue:=Art.new();cue.name="AlchemyChargeCue";b.add_child(cue);s.charge_art=cue
 _present(b,s)
func _present(b:Node3D,s:Dictionary):
 if not is_instance_valid(s.get("charge_art")):return
 var shape:CapsuleShape3D=g.world.collider.shape if b==g.world.player else b.collider.shape
 var radius:=maxf(.17,shape.radius+.055)
 s.charge_art.charge(radius,shape.height,int(s.charge.entry_damage)==0,10.-float(s.charge.remaining))
func _clear(b:Node3D,s:Dictionary):
 if is_instance_valid(s.get("charge_art")):s.charge_art.hide();s.charge_art.queue_free()
 s.erase("charge_art");s.erase("charge")
 if is_instance_valid(b) and b.has_meta("alchemy_charge_active"):b.remove_meta("alchemy_charge_active")
func advance_body(b:Node3D,s:Dictionary,pace:float):
 if not s.has("charge"):return
 var c:Dictionary=s.charge;c.remaining=maxf(0.,float(c.remaining)-pace)
 if c.remaining<=.00001:_clear(b,s);return
 if int(c.entry_damage)>0:
  if water_at(b.global_position).is_empty():c.armed=true
  elif c.armed:
   _damage(b,int(c.entry_damage));c.entry_damage=0;c.armed=false;_flash([],[_probe(b)])
 _present(b,s)
func _flash(segments:Array,splashes:Array):
 if segments.is_empty() and splashes.is_empty():return
 # Keep the canonical short flash bound even under an overlap of doses.
 if flashes.size()>=4:
  var prior:Dictionary=flashes.pop_front()
  if is_instance_valid(prior.art):prior.art.queue_free()
 var art:=Art.new();art.name="AlchemyPulseArc";add_child(art)
 flashes.append({"art":art,"segments":segments,"splashes":splashes,"age":0.})
 art.flash(segments,splashes,0.,FLASH_SECONDS)
func tick(sim_dt:float):
 if sim_dt<=0.:return
 for i in range(flashes.size()-1,-1,-1):
  var row:Dictionary=flashes[i];row.age+=sim_dt
  if row.age>=FLASH_SECONDS or not is_instance_valid(row.art):
   if is_instance_valid(row.art):row.art.hide();row.art.queue_free()
   flashes.remove_at(i)
  else:row.art.flash(row.segments,row.splashes,row.age,FLASH_SECONDS)
static func valid_charge(row:Variant)->bool:
 if not row is Dictionary or row.size()!=3 or not row.has_all(["remaining","entry_damage","armed"]):return false
 var t:Variant=row.remaining;var d:Variant=row.entry_damage
 if not (t is float or t is int) or not is_finite(float(t)) or t<=0. or t>WET_SECONDS or not row.armed is bool:return false
 if not (d is int or d is float) or not is_finite(float(d)) or float(d)!=floorf(float(d)) or d<0 or d>Profile.ELECTRO_LIMIT*3:return false
 return d>0 or not row.armed
