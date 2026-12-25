extends RefCounted
## Provisional, separately framed cave in the F6 world plane. One traced
## organic bank supplies physical support, the water-entry strip and dry births.
const ID := "ET_DUPLICATION_LAKE_TEST"
const ART := Rect2(2048,0,1280,800)
const BANK := Rect2(2215,405,946,342)
const ENTRY := Vector2(2310,665)
const MEADOW_GATE := Vector2(1180,335)
const MEADOW_RETURN := Vector2(1110,345)
const CAVE_GATE := Vector2(2265,680)
const STRIP := 24.0
const PROFILE := [Vector2(.06,.45),Vector2(.09,.51),Vector2(.14,.55),Vector2(.25,.565),Vector2(.33,.60),Vector2(.40,.625),Vector2(.50,.627),Vector2(.60,.61),Vector2(.65,.583),Vector2(.72,.58),Vector2(.80,.57),Vector2(.84,.53),Vector2(.90,.51),Vector2(.96,.48)]

static func shore_y(x: float) -> float:
	var uv := clampf((x-ART.position.x)/ART.size.x,PROFILE[0].x,PROFILE[-1].x)
	for i in range(1,PROFILE.size()):
		var a:Vector2=PROFILE[i-1]
		var b:Vector2=PROFILE[i]
		if uv<=b.x:return ART.position.y+ART.size.y*lerpf(a.y,b.y,inverse_lerp(a.x,b.x,uv))
	return ART.size.y*PROFILE[-1].y

static func contour() -> PackedVector2Array:
	var points := PackedVector2Array()
	var pieces := ceili(BANK.size.x/STRIP)
	for i in range(pieces+1):
		var x:=minf(BANK.end.x,BANK.position.x+i*STRIP)
		points.append(Vector2(x,shore_y(x)-27.0))
	points.append(BANK.end)
	points.append(Vector2(BANK.position.x,BANK.end.y))
	return points

static func supports(point: Vector2) -> bool:
	return BANK.has_point(point) and Geometry2D.is_point_in_polygon(point,contour())

static func water_bounds() -> Array[Rect2]:
	var rows: Array[Rect2]=[]
	for i in ceili(BANK.size.x/STRIP):
		var x:=BANK.position.x+i*STRIP
		var width:=minf(STRIP,BANK.end.x-x)
		rows.append(Rect2(x,shore_y(x+width*.5)-14.0,width,28.0))
	return rows

static func wet(point: Vector2) -> bool:
	if not BANK.has_point(point):return false
	var i:=floori((point.x-BANK.position.x)/STRIP)
	var x:=BANK.position.x+i*STRIP
	var center:=shore_y(x+minf(STRIP,BANK.end.x-x)*.5)
	return point.y>=center-14.0 and point.y<center+14.0

static func shore(point: Vector2) -> Vector2:
	var x:=clampf(point.x,BANK.position.x+35,BANK.end.x-35)
	return Vector2(x,shore_y(x)+48.0)

static func deck() -> Dictionary:
	return {"bounds":BANK,"height":0.0,"outline":contour()}

static func walls() -> Array[Dictionary]:
	var r := BANK
	var out: Array[Dictionary] = []
	for bounds: Rect2 in [Rect2(r.position-Vector2(40,0),Vector2(40,r.size.y)),Rect2(Vector2(r.end.x,r.position.y),Vector2(40,r.size.y)),Rect2(Vector2(r.position.x-40,r.end.y),Vector2(r.size.x+80,40))]:
		out.append({"bounds":bounds,"height":250.0,"layer":1,"reflects_projectiles":bounds.size.x==40.0})
	# Sample the same curved top edge into strips for the existing swept-body
	# wall/support APIs. A shallow strip remains physically wet, not blocked.
	for row in water_bounds():
		out.append({"bounds":Rect2(row.position.x,row.position.y-49.0,row.size.x,34.0),"height":250.0,"layer":1})
	return out
