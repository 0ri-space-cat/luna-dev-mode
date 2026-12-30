extends RefCounted
## Drawing, aimable front, real solid footprint and aperture use one
## authored world contract. The original background and safe arrival
## coordinates remain unchanged. The tall stone is part of the meadow,
## not a floating ring or an invisible physics-only fixture.
const LOCATION:="ET_MEADOWS_ART_TEST"
const ART_PATH:="res://assets/meadows_slice/world/portal-cliff.webp"
const ART_RECT:=Rect2(520.,-154.,322.,300.)
const FOOT:=Vector3(678.,146.,0.)
const ARRIVAL:=Vector3(678.,180.,0.)
const FACE:=Rect2(596.,-119.,164.,265.)
const MAIN_BOUNDS:=Rect2(590.,112.,176.,34.)
const HEIGHT:=270.
const APERTURE_WIDTH:=126.
const APERTURE_HEIGHT:=216.
const MAX_SCALE:=1.22

static func walls()->Array[Dictionary]:
	# The natural low shoulders have their own physical heights; they
	# cannot be counted as the high front of the portal-bearing wall.
	return [
		{"bounds":MAIN_BOUNDS,"height":HEIGHT,"layer":1,"portal_wall_surface":true,"portal_wall_high":true},
		{"bounds":Rect2(520.,118.,70.,28.),"height":130.,"layer":1,"portal_wall_surface":true},
		{"bounds":Rect2(766.,118.,76.,28.),"height":94.,"layer":1,"portal_wall_surface":true}
	]

static func visible_face_contains(at:Vector2)->bool:
	return FACE.has_point(at)

static func aperture_fits(size:float)->bool:
	if not is_finite(size) or size<=0. or size>MAX_SCALE:return false
	var aperture:=Rect2(Vector2(FOOT.x-APERTURE_WIDTH*.5*size,FOOT.y-APERTURE_HEIGHT*size),Vector2(APERTURE_WIDTH,APERTURE_HEIGHT)*size)
	return FACE.grow(.01).encloses(aperture) and APERTURE_HEIGHT*size<=HEIGHT

static func setup_art(s:Sprite2D)->void:
	s.texture=load(ART_PATH)
	s.centered=false
	s.position=ART_RECT.position
	s.scale=ART_RECT.size/s.texture.get_size()
	s.z_index=-19
	s.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
