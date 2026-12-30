extends RefCounted
## Portal-bearing planes are traced on the original art. They do not create
## walls, invent walkable ground, or change the height of the scenery.
## A plane's lower visible line anchors the opening; its physical edge
## is the actual authored terrain boundary, with a dry arrival in front.
const LOCATION:="ET_MEADOWS_ART_TEST"
const APERTURE_WIDTH:=126.
const APERTURE_HEIGHT:=216.
const MAX_SCALE:=1.55
const RIM_STEPS:=64
const LEGACY_FOOT:=Vector3(678.,146.,0.)
const LEGACY_ARRIVAL:=Vector3(678.,180.,0.)
const LEGACY_MAX:=1.22
# Coordinates measured against the unchanged 1280x720 meadow painting.
# The legal faces deliberately exclude flowers, shrubs, crystals,
# grass cap, waterfall and the lower ground. New environments can use
# the same geometry contract with their own traced face and foot line.
const SURFACES:=[
	{"id":"FALLS_WEST", "location":LOCATION, "aim":Rect2(356.,55.,148.,126.),
	 "face":[Vector2(360,69),Vector2(371,65),Vector2(397,66),Vector2(420,65),Vector2(441,67),Vector2(463,65),Vector2(483,63),Vector2(496,57),Vector2(500,127),Vector2(488,140),Vector2(472,160),Vector2(467,174),Vector2(415,178),Vector2(391,176),Vector2(376,164),Vector2(358,158)],
	 "foot":[Vector2(363,151),Vector2(387,166),Vector2(416,173),Vector2(463,169),Vector2(480,151),Vector2(493,132)],
	 "edge":[Vector2(355,167),Vector2(410,187),Vector2(470,186),Vector2(532,177)],"out":38.},
	{"id":"FALLS_CENTRAL", "location":LOCATION, "aim":Rect2(660.,50.,90.,77.),
	 "face":[Vector2(668,64),Vector2(679,68),Vector2(690,65),Vector2(704,63),Vector2(715,60),Vector2(736,56),Vector2(741,54),Vector2(741,86),Vector2(732,89),Vector2(727,97),Vector2(727,104),Vector2(720,107),Vector2(719,113),Vector2(709,119),Vector2(703,119),Vector2(701,114),Vector2(692,111),Vector2(687,106),Vector2(678,104),Vector2(672,98),Vector2(668,90)],
	 "foot":[Vector2(669,87),Vector2(675,97),Vector2(686,104),Vector2(696,110),Vector2(700,111),Vector2(704,113),Vector2(708,116),Vector2(710,114),Vector2(712,110),Vector2(716,107),Vector2(719,105),Vector2(727,99),Vector2(739,85)],
	 "edge":[Vector2(629,148),Vector2(695,132),Vector2(746,126)],"out":38.},
	{"id":"FALLS_LEFT", "location":LOCATION, "aim":Rect2(568.,54.,37.,79.),
	 "face":[Vector2(572,59),Vector2(584,58),Vector2(599,56),Vector2(602,62),Vector2(601,95),Vector2(597,116),Vector2(594,128),Vector2(580,126),Vector2(574,121)],
	 "foot":[Vector2(574,115),Vector2(582,109),Vector2(586,107),Vector2(588,109),Vector2(593,114),Vector2(600,110)],
	 "edge":[Vector2(568,159),Vector2(629,148)],"out":38.}
]

static func surfaces(location:String)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for row:Dictionary in SURFACES:
		if row.location==location:result.append(row)
	return result

static func by_id(id:String)->Dictionary:
	for row:Dictionary in SURFACES:
		if row.id==id:return row
	return {}

static func at(location:String,point:Vector2)->Dictionary:
	for row:Dictionary in surfaces(location):
		if row.aim.has_point(point):return row
	return {}

static func _height_on(line:Array,x:float)->float:
	for i in line.size()-1:
		var a:Vector2=line[i]
		var b:Vector2=line[i+1]
		if x>=a.x-.01 and x<=b.x+.01:return lerpf(a.y,b.y,clampf(inverse_lerp(a.x,b.x,x),0.,1.))
	return NAN

static func anchor(surface:Dictionary,x:float)->Vector3:
	if surface.is_empty() or not is_finite(x):return Vector3.INF
	x=snappedf(x,.01)
	var y:=_height_on(surface.foot,x)
	return Vector3(x,snappedf(y,.01),0.) if is_finite(y) else Vector3.INF

static func arrival(surface:Dictionary,x:float)->Vector3:
	if surface.is_empty() or not is_finite(x):return Vector3.INF
	x=snappedf(x,.01)
	var y:=_height_on(surface.edge,x)
	return Vector3(x,snappedf(y+float(surface.out),.01),0.) if is_finite(y) else Vector3.INF

static func physical_edge(surface:Dictionary,x:float)->Vector2:
	if surface.is_empty():return Vector2.INF
	var y:=_height_on(surface.edge,x)
	return Vector2(x,y) if is_finite(y) else Vector2.INF

static func face_contains(surface:Dictionary,point:Vector2)->bool:
	return not surface.is_empty() and Geometry2D.is_point_in_polygon(point,PackedVector2Array(surface.face))

static func ellipse(foot:Vector3,size:float)->PackedVector2Array:
	var ring:=PackedVector2Array()
	if not foot.is_finite() or not is_finite(size) or size<=0.:return ring
	var half:=Vector2(APERTURE_WIDTH,APERTURE_HEIGHT)*size*.5
	var center:=Vector2(foot.x,foot.y-foot.z)-Vector2(0.,half.y)
	for i in RIM_STEPS:ring.append(center+Vector2.from_angle(i*TAU/RIM_STEPS)*half)
	return ring

static func aperture_fits(surface:Dictionary,foot:Vector3,size:float)->bool:
	if surface.is_empty() or not foot.is_finite() or not is_finite(size) or size<=0. or size>MAX_SCALE:return false
	if not anchor(surface,foot.x).is_equal_approx(foot):return false
	var polygon:=PackedVector2Array(surface.face)
	# Exact polygon difference, rather than a center point / box or
	# auto-shrink. The traced face may be irregular/non-convex.
	for outside:PackedVector2Array in Geometry2D.clip_polygons(ellipse(foot,size),polygon):
		if _area(outside)>.025:return false
	return true

static func _area(poly:PackedVector2Array)->float:
	var sum:=0.
	for i in poly.size():sum+=poly[i].cross(poly[(i+1)%poly.size()])
	return absf(sum*.5)

static func id_for(location:String,foot:Vector3,exit:Vector3,size:float)->String:
	for surface:Dictionary in surfaces(location):
		if anchor(surface,foot.x).is_equal_approx(foot) and arrival(surface,foot.x).is_equal_approx(exit) and aperture_fits(surface,foot,size):return surface.id
	return ""

static func legacy_wall(foot:Vector3,exit:Vector3,size:float)->bool:
	return foot.is_equal_approx(LEGACY_FOOT) and exit.is_equal_approx(LEGACY_ARRIVAL) and size<=LEGACY_MAX
