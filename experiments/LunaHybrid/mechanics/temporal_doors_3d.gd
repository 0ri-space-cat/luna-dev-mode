extends RefCounted
## Closed, same-topology real thresholds. Historical addresses may change;
## native threshold IDs and all geometry must remain exactly the same.
const Profile=preload("res://mechanics/profile_door_state_3d.gd")
const Door=preload("res://mechanics/door_runtime_3d.gd")
static func empty_state(region:String)->Dictionary:return {"state":Profile.empty_state(region),"instances":{}}
static func capture(door:Node)->Dictionary:
 var state:=Profile.capture(door)
 if state.is_empty():return {}
 var instances:Dictionary={}
 for row:Dictionary in [door.root_row]+door.ends:
  if row.is_empty():continue
  if row.id==Door.ROOT:
   var artifact:Dictionary=door.inventory.records.get(Door.ID,{})
   if artifact.is_empty() or artifact.carried or row.body!=artifact.body or not row.body.freeze or artifact.model.get_parent()!=row.hinge:return {}
  instances[row.id]=str(row.body.get_instance_id())
 return {"state":state,"instances":instances}
static func _topology_equal(a:Dictionary,b:Dictionary)->bool:
 if a.root.is_empty()!=b.root.is_empty() or a.ends.size()!=b.ends.size():return false
 var aa:Array=[a.root]+a.ends;var bb:Array=[b.root]+b.ends
 for i in aa.size():
  if aa[i].is_empty():continue
  if aa[i].id!=bb[i].id or aa[i].location!=bb[i].location or Profile._pt(aa[i].point).distance_to(Profile._pt(bb[i].point))>.001:return false
 return true
static func plan(door:Node,data:Variant,raw:Dictionary,historical:bool)->Dictionary:
 if not data is Dictionary or data.size()!=2 or not data.get("instances") is Dictionary or not Profile.validate(data.get("state"),raw):return {}
 var live:=capture(door)
 if live.is_empty() or data.instances!=live.instances or not _topology_equal(data.state,live.state):return {}
 # A freely edited dictionary is not a new route authority.
 if not historical and (data.state.target!=live.state.target or data.state.known!=live.state.known or data.state.root.get("target")!=live.state.root.get("target")):return {}
 if not historical:
  for i in data.state.ends.size():
   if data.state.ends[i].target!=live.state.ends[i].target:return {}
 return data.duplicate(true)
static func apply(door:Node,data:Dictionary):
 var state:Dictionary=data.state;door.known=state.known.duplicate(true);door.target=state.target
 if not state.root.is_empty():door.root_row.target=state.root.target
 for i in state.ends.size():door.ends[i].target=state.ends[i].target
static func matches(door:Node,data:Dictionary)->bool:
 var live:=capture(door)
 if live.is_empty() or live.instances!=data.instances or not _topology_equal(live.state,data.state) or live.state.known!=data.state.known or live.state.target!=data.state.target or live.state.root.get("target")!=data.state.root.get("target"):return false
 for i in live.state.ends.size():
  if live.state.ends[i].target!=data.state.ends[i].target:return false
 return true
