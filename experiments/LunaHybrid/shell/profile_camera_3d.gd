extends RefCounted
## Portable orthographic observation state. Never change the live camera
## merely to make a snapshot. Rotation is the authored, fixed stage basis;
## preserve the full locked framing as its two actual in-plane offsets.
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
const FOLLOW:="FOLLOW"
const LOCKED:="LOCKED"

static func _num(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v))
static func _basis()->Basis:return Basis.from_euler(Vector3(-Stage.PITCH,0.,0.))
static func _center(region:String)->Vector3:return (Lake.FOCUS if region=="DUPLICATION_LAKE" else Stage.FOCUS)+_basis().z*Stage.DISTANCE
static func default_row()->Dictionary:return {"mode":FOLLOW,"view_ratio":.86}

static func valid(row:Variant,region:Variant)->bool:
 if region not in ["MEADOWS","DUPLICATION_LAKE"] or not row is Dictionary or not row.get("mode") is String or not _num(row.get("view_ratio")):return false
 var ratio:=float(row.view_ratio)
 if not is_equal_approx(ratio,.72) and not is_equal_approx(ratio,.86):return false
 if row.mode==FOLLOW:return row.size()==2
 if row.mode!=LOCKED or row.size()!=4 or not _num(row.get("size")) or not row.get("offset") is Array or row.offset.size()!=2 or not row.offset.all(_num):return false
 if float(row.size)<Stage.HEIGHT*.72-.001 or float(row.size)>Stage.HEIGHT+.001:return false
 # The camera center cannot lie outside the authored scene plate. More
 # restrictive cropping is the real camera's work, not a disk assumption.
 var art:=Stage.ART_BOUNDS if region=="MEADOWS" else Rect2(Vector2.ZERO,Lake.VIEW)
 var half:Vector2=(Stage.VIEW if region=="MEADOWS" else Lake.VIEW)*.5
 var projected:=Vector2(float(row.offset[0]),-float(row.offset[1]))/Stage.UNIT+half
 return art.grow(.5).has_point(projected)

static func capture(game:Node)->Dictionary:
 var w:Node=game.world;var c:Node=game.camera_runtime
 if not is_instance_valid(c) or c.released_luna or not c.target_id.is_empty() or c.previous_region!=c.region():return {}
 var region:String=c.region();var row:Dictionary={"mode":c.mode,"view_ratio":w.view_ratio}
 if c.mode==LOCKED:
  var basis:=_basis();var t:Transform3D=c.lock_transform
  if not t.is_finite() or not t.basis.is_equal_approx(basis):return {}
  var delta:Vector3=t.origin-_center(region)
  if absf(delta.dot(basis.z))>.001:return {}
  row.size=c.lock_size;row.offset=[delta.dot(basis.x),delta.dot(basis.y)]
 return row if valid(row,region) else {}

static func restore_staging(game:Node,row:Dictionary,region:String)->bool:
 if not game.get_meta(&"profile_import_staging",false) or not valid(row,region):return false
 var w:Node=game.world;var c:Node=game.camera_runtime
 if c.region()!=region or c.released_luna or not c.target_id.is_empty():return false
 c.update_region()
 if not c.configure(row.mode,""):return false
 w.view_ratio=float(row.view_ratio)
 if row.mode==LOCKED:
  var basis:=_basis();var at:=_center(region)+basis.x*float(row.offset[0])+basis.y*float(row.offset[1])
  c.lock_transform=Transform3D(basis,at);c.lock_size=float(row.size)
  w.camera.global_transform=c.lock_transform;w.camera.size=c.lock_size
  w.camera_ratio=c.lock_size/Stage.HEIGHT
  w.camera_pan=Vector2(float(row.offset[0]),-float(row.offset[1]))/Stage.UNIT
 else:
  # FOLLOW remains the actual player camera and recomputes framing from
  # the restored player's physical position on its ordinary next tick.
  w.camera_ratio=w.view_ratio
  w.camera_pan=Vector2.ZERO
 c.mode_flash=0.;c.present(0.)
 var actual:=capture(game)
 if actual.is_empty() or actual.mode!=row.mode or not is_equal_approx(float(actual.view_ratio),float(row.view_ratio)):return false
 if row.mode==LOCKED:return absf(float(actual.size)-float(row.size))<.001 and Vector2(float(actual.offset[0]),float(actual.offset[1])).distance_to(Vector2(float(row.offset[0]),float(row.offset[1])))<.001
 return true
