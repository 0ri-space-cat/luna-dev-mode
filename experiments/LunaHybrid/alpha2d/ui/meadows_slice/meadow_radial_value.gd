extends RefCounted
## Shared compact dial for an artifact with a continuous value.
## All geometry uses the current tool-center and HUD scale; only the owner
## of a value decides how a normalized position maps to its real parameter.
const ARC_RADIUS := 75.0
const START_DEG := -188.0
const END_DEG := -64.0
const TRACK_HIT := 14.0
const OVERPULL_DEG := 25.0
const MIN_VISIBLE_RATE := .10
const DARK := Color("#422858")
const LAV := Color("#ead7f4")
const MINT := Color("#80dce9")
const GOLD := Color("#ffe4aa")
const PEACH := Color("#f3a5bd")
const TICKS := 12

static func point(fraction:float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(lerpf(START_DEG,END_DEG,clampf(fraction,0.0,1.0))))*ARC_RADIUS

# The off-track positions are intentionally not painted until discovered.
static func secret_point(side:int) -> Vector2:
	return Vector2.from_angle(deg_to_rad(START_DEG-OVERPULL_DEG if side<0 else END_DEG+OVERPULL_DEG))*ARC_RADIUS

static func overpull(local:Vector2) -> int:
	if not local.is_finite() or local.length()<ARC_RADIUS-23.0 or local.length()>ARC_RADIUS+45.0:return 0
	var a:=_degrees(local)
	if a<=START_DEG-OVERPULL_DEG+1.5 and a>=START_DEG-65.0:return -1
	if a>=END_DEG+OVERPULL_DEG-1.5 and a<=END_DEG+65.0:return 1
	return 0

static func _degrees(local:Vector2) -> float:
	var a:=rad_to_deg(local.angle())
	# Normalize the left end crossing -180 without wrapping the right end.
	return a-360.0 if a>100.0 else a

static func hits(local:Vector2) -> bool:
	var a:=_degrees(local)
	return absf(local.length()-ARC_RADIUS)<=TRACK_HIT and a>=START_DEG-11.0 and a<=END_DEG+11.0

static func fraction_at(local:Vector2,previous:float) -> float:
	if not local.is_finite() or local.length()<20.0:return previous
	var a:=_degrees(local)
	if a>=START_DEG and a<=END_DEG:return inverse_lerp(START_DEG,END_DEG,a)
	var left:=absf(wrapf(a-START_DEG,-180.0,180.0))
	var right:=absf(wrapf(a-END_DEG,-180.0,180.0))
	return 0.0 if left<right else 1.0

# The hourglass uses smooth wide-range motion, with the exact normal rate at
# the central detent and a stable STOP detent at the very low end.
static func speed_from_fraction(t:float,maximum:float) -> float:
	t=clampf(t,0.0,1.0)
	if t<=.025:return MIN_VISIBLE_RATE
	if absf(t-.5)<=.012:return 1.0
	if t>=.992:return maximum
	if t<.5:return lerpf(MIN_VISIBLE_RATE,1.0,pow(2.0*t,2.5))
	return pow(maximum,2.0*t-1.0)

static func fraction_from_speed(rate:float,maximum:float) -> float:
	if rate<=0.0:return 0.0
	if rate<=1.0:return .5*pow(clampf(inverse_lerp(MIN_VISIBLE_RATE,1.0,rate),0.0,1.0),.4)
	return clampf(.5+.5*log(rate)/log(maxf(1.001,maximum)),.0,1.0)

static func _color_at(t:float) -> Color:
	return MINT.lerp(GOLD,t*2.0) if t<.5 else GOLD.lerp(PEACH,(t-.5)*2.0)

static func paint(ui:CanvasItem,fraction:float,dragging:bool,secret:=0) -> void:
	fraction=clampf(fraction,0.0,1.0)
	ui.draw_arc(Vector2.ZERO,ARC_RADIUS,deg_to_rad(START_DEG),deg_to_rad(END_DEG),64,Color("#37214448"),15,true)
	ui.draw_arc(Vector2.ZERO,ARC_RADIUS,deg_to_rad(START_DEG),deg_to_rad(END_DEG),64,DARK,12,true)
	ui.draw_arc(Vector2.ZERO,ARC_RADIUS,deg_to_rad(START_DEG),deg_to_rad(END_DEG),64,LAV,9,true)
	# Actual continuous gradient, no numerals or redundant labels.
	var steps:=56
	for i in steps:
		var t:=float(i)/steps
		ui.draw_arc(Vector2.ZERO,ARC_RADIUS,deg_to_rad(lerpf(START_DEG,END_DEG,t)),deg_to_rad(lerpf(START_DEG,END_DEG,float(i+1)/steps)),4,_color_at(t),5.5,true)
	for j in TICKS+1:
		var t:=float(j)/TICKS
		var axis:=point(t).normalized()
		var extent:=4.3 if j==0 or j==TICKS or j==TICKS/2 else 2.5
		ui.draw_line(axis*(ARC_RADIUS+6.6),axis*(ARC_RADIUS+6.6+extent),DARK,3.0,true)
		ui.draw_line(axis*(ARC_RADIUS+7.0),axis*(ARC_RADIUS+6.6+extent),_color_at(t),1.5,true)
	var p:=secret_point(secret) if secret!=0 else point(fraction)
	if secret!=0:
		# Author 30.12: the discovered extension follows the same circle,
		# never a chord. Preserve the hidden range and pointer geometry.
		var a:=deg_to_rad(START_DEG-OVERPULL_DEG if secret<0 else END_DEG)
		var b:=deg_to_rad(START_DEG if secret<0 else END_DEG+OVERPULL_DEG)
		ui.draw_arc(Vector2.ZERO,ARC_RADIUS,a,b,24,Color("#37214448"),15,true)
		ui.draw_arc(Vector2.ZERO,ARC_RADIUS,a,b,24,DARK,12,true)
		ui.draw_arc(Vector2.ZERO,ARC_RADIUS,a,b,24,LAV,9,true)
		ui.draw_arc(Vector2.ZERO,ARC_RADIUS,a,b,24,_color_at(0.0 if secret<0 else 1.0),5.5,true)
	var r:=10.0 if dragging else 8.6
	ui.draw_circle(p+Vector2(0,2.0),r+3,Color("#37214455"),true,-1,true)
	ui.draw_circle(p,r+2,DARK,true,-1,true)
	ui.draw_circle(p,r,GOLD if absf(fraction-.5)<=.018 else _color_at(fraction),true,-1,true)
	ui.draw_circle(p+Vector2(-2.0,-2.5),2.3,Color("#fffdf4"),true,-1,true)
