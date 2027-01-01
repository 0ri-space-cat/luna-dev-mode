extends RefCounted
## Exact authored F6 profile. Source:
## game/scripts/meadows/pink_rain.gd + meadow_target_preview.gd (ecd0804).
## Only the live 3D model's screen projection replaces the sprite used rect.
const INKS := [Color("#ed78c4"), Color("#82d3f0"), Color("#fae6a1"),
 Color("#b49bef"), Color("#91e6ce"), Color("#f7a8c2")]
const OUTLINE_INKS := [Color("#ed78c4"), Color("#82d3f0"), Color("#fae6a1"), Color("#b49bef")]
const INK_STEP:=.8
const STROKE_BASE_PX:=4.8
const STROKE_MAX_PX:=16.0
const START_PRINT:=.59
const PAINT_AT:=.94
const REVEAL_AT:=1.36
const LENGTH:=1.59
const RECOLOR_SETTLE:=.045
const RECOLOR_FIRST_IMPACT:=.549
const RECOLOR_FULL_INK:=.975
const RECOLOR_LENGTH:=RECOLOR_FULL_INK+LENGTH-PAINT_AT
const RAIN := [
 Vector4(.46,.069,.48,.12), Vector4(.23,.155,.44,.10),
 Vector4(.67,.233,.47,.13), Vector4(.05,.293,.43,.075),
 Vector4(.84,.362,.42,.11), Vector4(.34,.422,.41,.09),
 Vector4(.58,.483,.40,.075), Vector4(.98,.578,.35,.065),
]
const SLOPES := [.53,-.42,-.57,.46,-.53,.39,.45,-.58]
static func editor_ink(time:float)->Color:
 var cycle:=fposmod(time,INK_STEP*OUTLINE_INKS.size())/INK_STEP
 var i:=floori(cycle)
 return OUTLINE_INKS[i].lerp(OUTLINE_INKS[(i+1)%OUTLINE_INKS.size()],smoothstep(0.,1.,cycle-i))
static func stroke_width(body_scale:float)->float:
 return minf(STROKE_MAX_PX,STROKE_BASE_PX*pow(maxf(1.,body_scale),.56))
static func ink_time(elapsed:float)->float:
 if elapsed<RECOLOR_FIRST_IMPACT:return START_PRINT+elapsed-RECOLOR_FIRST_IMPACT
 if elapsed<RECOLOR_FULL_INK:
  return lerpf(START_PRINT,PAINT_AT,inverse_lerp(RECOLOR_FIRST_IMPACT,RECOLOR_FULL_INK,elapsed))
 return PAINT_AT+elapsed-RECOLOR_FULL_INK
static func print_color(time:float)->Color:
 return INKS[0 if time<1.06 else (1 if time<1.16 else (2 if time<1.26 else (3 if time<REVEAL_AT else 0)))]
static func projected_bounds(model:Node3D,camera:Camera3D,exclude:Node3D=null)->Rect2:
 var result:=Rect2()
 var first:=true
 for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if not mesh.is_visible_in_tree() or mesh.mesh==null or (is_instance_valid(exclude) and (mesh==exclude or exclude.is_ancestor_of(mesh))):continue
  var box:AABB=mesh.get_aabb()
  for i:int in 8:
   var world:Vector3=mesh.global_transform*box.get_endpoint(i)
   if camera.is_position_behind(world):continue
   var pt:Vector2=camera.unproject_position(world)
   if first:result=Rect2(pt,Vector2.ZERO);first=false
   else:result=result.expand(pt)
 return result
