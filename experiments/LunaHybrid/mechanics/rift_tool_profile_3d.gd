extends RefCounted
## Canonical ordered independent native rift states. The published camera-only
## row is accepted once on read; simultaneous encodings are never ambiguous.
const Camera=preload("res://mechanics/rift_camera_profile_3d.gd")
const Spec=preload("res://mechanics/rift_tool_spec_3d.gd")
static func normalize(raw:Dictionary)->Dictionary:
 if raw.has("rift_camera") and raw.has("rift_tools"):return {"invalid":true}
 if raw.has("rift_tools"):
  return raw.rift_tools if raw.rift_tools is Dictionary else {"invalid":true}
 if raw.has("rift_camera"):
  if not raw.rift_camera is Dictionary:return {"invalid":true}
  if raw.rift_camera.is_empty():return {}
  return {"version":1,"order":[Spec.CAMERA],"states":{Spec.CAMERA:raw.rift_camera}}
 return {}
static func row_valid(id:String,row:Variant,raw:Dictionary)->bool:
 if not row is Dictionary or row.is_empty():return false
 if id==Spec.CAMERA:return Camera.valid(row,raw)
 if id not in [Spec.HOURGLASS,Spec.PRISM]:return false
 if not row.keys().all(func(k):return k in ["rift","tool","remaining","delay","seed","pulse","sequence"]) or not row.has_all(["rift","tool","remaining","delay","seed","pulse"]):return false
 if row.rift!=Camera.ID or row.tool!=id or not Camera.number(row.remaining,.000001,Spec.DURATION) or not Camera.number(row.delay,0.,5.) or not Camera.number(row.seed,1.,2147483646.) or int(row.seed)!=float(row.seed) or not Camera.number(row.pulse,0.,1000.) or int(row.pulse)!=float(row.pulse):return false
 var artifacts:Variant=raw.get("artifacts",{})
 if not artifacts is Dictionary or not artifacts.get(id) is Dictionary or not artifacts[id].get("carried") is bool:return false
 if row.has("sequence"):
  var seq:Variant=row.sequence
  if id==Spec.PRISM:
   if not seq is Dictionary or seq.size()!=4 or not seq.has_all(["step","base","owned","uv"]) or not Camera.number(seq.step,1.,5.) or int(seq.step)!=float(seq.step) or not Camera.number(seq.base,1.,6.6) or not Camera.number(seq.owned,1.,6.6) or not is_equal_approx(float(seq.base),float(seq.owned)):return false
   if float(row.delay)>(Spec.PRISM_PULSE if int(seq.step)%2==1 else .82)+.000001:return false
   if not seq.uv is Array or seq.uv.size()!=2 or not Camera.number(seq.uv[0],.49,.51) or not Camera.number(seq.uv[1],.50,.54):return false
   var delta:=Vector2(float(seq.uv[0]),float(seq.uv[1]))-Spec.PRISM_REST
   if int(seq.step)%2==0:return delta.length()<.00001
   var dir:Vector2=Spec.PRISM_DIRECTIONS[(int(seq.step)-1)/2]*Spec.PRISM_TWITCH
   var amount:=delta.dot(dir)/dir.length_squared()
   return amount>=.72-.0001 and amount<=1.+.0001 and (delta-dir*amount).length()<.00001
  if not seq is Dictionary or seq.size()!=4 or not seq.has_all(["step","base","owned","luna"]) or not Camera.number(seq.step,1.,6.) or int(seq.step)!=float(seq.step) or not Camera.number(seq.base,0.,8.) or (float(seq.base)>0. and float(seq.base)<.1) or not seq.luna is bool:return false
  if not Camera.number(seq.owned,.18,7.) or not is_equal_approx(float(seq.owned),float(Spec.HOURGLASS_PHASES[int(seq.step)-1].rate)):return false
 return true
static func valid(data:Dictionary,raw:Dictionary)->bool:
 if data.is_empty():return true
 if data.size()!=3 or not data.has_all(["version","order","states"]) or data.version!=1 or not data.order is Array or not data.states is Dictionary or data.order.is_empty() or data.order.size()!=data.states.size() or data.order.size()>Spec.CAPACITY:return false
 var seen:Dictionary={}
 for id:Variant in data.order:
  if not id is String or not Spec.supported(id) or seen.has(id) or not data.states.has(id) or not row_valid(id,data.states[id],raw):return false
  seen[id]=true
 return true
static func same(a:Dictionary,b:Dictionary)->bool:
 if a.is_empty() or b.is_empty():return a.is_empty() and b.is_empty()
 if a.get("order",[])!=b.get("order",[]) or a.get("version")!=b.get("version"):return false
 for id:String in a.order:
  if not b.states.has(id):return false
  if id==Spec.CAMERA:
   if not Camera.same(a.states[id],b.states[id]):return false
  elif Camera.canonical(a.states[id])!=Camera.canonical(b.states[id]):return false
 return true
static func witness(game:Node,data:Dictionary)->Dictionary:
 var identities:Dictionary={}
 for id:String in data.get("order",[]):
  var r:Dictionary=game.inventory.records.get(id,{})
  if r.is_empty() or not is_instance_valid(r.body) or not is_instance_valid(r.model):return {}
  identities[id]=[str(r.body.get_instance_id()),str(r.model.get_instance_id()),str(r.body.get_rid().get_id())]
 return {"state":Camera.canonical(data),"identity":identities}
static func verifies(game:Node,data:Dictionary,proof:Dictionary)->bool:return not proof.is_empty() and proof==witness(game,data)
