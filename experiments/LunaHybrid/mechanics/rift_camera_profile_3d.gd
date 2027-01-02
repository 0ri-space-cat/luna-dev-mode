extends RefCounted
## F6 authored MEADOW_PLAYTEST_RIFT, camera-only complete lease.
## No claim of Forgotten Edge geography or the other 18 tool scenarios.
const ID:="MEADOW_PLAYTEST_RIFT"
const CAMERA:="camera"
const DURATION:=60.
const CameraProfile=preload("res://shell/profile_camera_3d.gd")
static func number(v:Variant,lo:float,hi:float)->bool:return (v is int or v is float) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi
static func canonical(v:Variant)->String:return JSON.stringify(JSON.parse_string(JSON.stringify(v,"",true,true)),"",true,true)
static func valid(row:Variant,raw:Dictionary)->bool:
 if not row is Dictionary:return false
 if row.is_empty():return true
 if not row.keys().all(func(k):return k in ["rift","tool","remaining","delay","seed","pulse","sequence","camera"]) or not row.has_all(["rift","tool","remaining","delay","seed","pulse","camera"]):return false
 if row.rift!=ID or row.tool!=CAMERA or not number(row.remaining,.000001,DURATION) or not number(row.delay,0.,5.) or not number(row.seed,1.,2147483646.) or int(row.seed)!=float(row.seed) or not number(row.pulse,0.,1000.) or int(row.pulse)!=float(row.pulse):return false
 var artifacts:Variant=raw.get("artifacts",{})
 if not artifacts is Dictionary or not artifacts.get(CAMERA) is Dictionary or not artifacts[CAMERA].get("carried") is bool:return false
 if not CameraProfile.valid(row.camera,raw.get("region")):return false
 if row.has("sequence"):
  var seq:Variant=row.sequence
  if not seq is Dictionary or seq.size()!=4 or not seq.has_all(["step","base","owned","region"]) or not number(seq.step,1.,4.) or int(seq.step)!=float(seq.step) or seq.base not in ["FOLLOW","LOCKED"] or seq.owned not in ["FOLLOW","LOCKED"] or seq.region!=raw.get("region"):return false
 return true
static func witness(game:Node,row:Dictionary)->Dictionary:
 if row.is_empty():return {"state":canonical({}),"identity":[]}
 var r:Dictionary=game.inventory.records.get(CAMERA,{})
 if r.is_empty() or not is_instance_valid(r.body) or not is_instance_valid(r.model):return {}
 return {"state":canonical(row),"identity":[str(r.body.get_instance_id()),str(r.model.get_instance_id()),str(r.body.get_rid().get_id())]}
static func verifies(game:Node,row:Dictionary,proof:Dictionary)->bool:
 return not proof.is_empty() and proof==witness(game,row)
static func apply_camera(game:Node,row:Dictionary,region:String)->bool:
 # History can restore the player-only lock owned by this genuine rift.
 # This is not a new public camera edit path. Staging uses the same law.
 if not CameraProfile.valid(row,region):return false
 var w:Node=game.world;var c:Node=game.camera_runtime
 if c.region()!=region or c.released_luna or not c.target_id.is_empty() or not c.configure(row.mode,""):return false
 w.view_ratio=float(row.view_ratio)
 if row.mode=="LOCKED":
  var basis:=CameraProfile._basis()
  var at:=CameraProfile._center(region)+basis.x*float(row.offset[0])+basis.y*float(row.offset[1])
  c.lock_transform=Transform3D(basis,at);c.lock_size=float(row.size)
  w.camera.global_transform=c.lock_transform;w.camera.size=c.lock_size
  w.camera_ratio=c.lock_size/preload("res://world/hybrid_stage.gd").HEIGHT
  w.camera_pan=Vector2(float(row.offset[0]),-float(row.offset[1]))/preload("res://world/hybrid_stage.gd").UNIT
 c.mode_flash=0.;c.present(0.)
 return same_camera(CameraProfile.capture(game),row)
static func same_camera(a:Dictionary,b:Dictionary)->bool:
 if a.is_empty() or b.is_empty() or a.mode!=b.mode or not is_equal_approx(float(a.view_ratio),float(b.view_ratio)):return false
 if a.mode=="LOCKED":return absf(float(a.size)-float(b.size))<.001 and Vector2(float(a.offset[0]),float(a.offset[1])).distance_to(Vector2(float(b.offset[0]),float(b.offset[1])))<.001
 return true
static func same(a:Dictionary,b:Dictionary)->bool:
 if a.is_empty() or b.is_empty():return a.is_empty() and b.is_empty()
 var x:=a.duplicate(true);var y:=b.duplicate(true);var ca:Dictionary=x.camera;var cb:Dictionary=y.camera;x.erase("camera");y.erase("camera")
 return canonical(x)==canonical(y) and same_camera(ca,cb)
