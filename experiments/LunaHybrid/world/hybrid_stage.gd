extends Node3D
## One continuous author-approved illustration, with an independent, bounded
## 3D playable meadow. No duplicate art polygons placed in front of actors.
const CEL_ADAPTATION_3:=preload("res://art/meadow-cel-adaptation-3.png")
const CEL_ADAPTATION_2:=preload("res://art/meadow-cel-adaptation-2.png")
const CEL_ADAPTATION:=preload("res://art/meadow-cel-adaptation.png")
const SOURCE:=preload("res://art/meadow.webp")
const MARGIN:=preload("res://art/meadow-camera.webp")
const FAR:=preload("res://art/falls_far.webp")
const NEAR:=preload("res://art/falls_near.webp")
const PAINT_SHADER:=preload("res://world/painted_projection.gdshader")
const FALL_SHADER:=preload("res://world/falls.gdshader")
const WET_SHADER:=preload("res://world/wet_contact.gdshader")
const VIEW:=Vector2(1280,720)
const HEIGHT:=7.65
const PITCH:=deg_to_rad(25.)
const FOCUS:=Vector3(0,.70,0)
const DISTANCE:=30.
const S:=sin(PITCH)
const C:=cos(PITCH)
const UNIT:=HEIGHT/720.
const ART_BOUNDS:=Rect2(-112,-152,1504,912)
const WATER_Y:=0.
# Explicit contact silhouette measured against the supplied illustration,
# inset from trunks, bushes, precipices and inaccessible far terraces. The
# shallow water at the foot of the left waterfall and the upper stream is
# included so wet traversal is physically continuous with the meadow.
const WALKABLE = [
	[247,196],[297,176],[364,176],[405,188],[468,189],
	[485,169],[526,153],[559,159],[592,167],[622,163],
	[667,157],[701,146],[761,151],[811,148],
	[844,146],[879,132],[928,129],[964,141],[998,158],
	[1019,181],[1088,200],[1115,214],[1154,230],
	[1195,239],[1215,253],[1218,280],[1231,339],
	[1228,378],[1191,402],[1162,414],[1131,432],
	[1104,457],[1078,483],[1040,510],[1004,524],
	[974,539],[928,539],[890,529],[869,505],[841,494],
	[807,503],[774,507],[747,520],[711,537],[697,555],
	[668,567],[635,580],[598,591],[560,616],[532,638],
	[497,654],[455,660],[421,650],[386,666],[352,674],
	[313,667],[275,651],[240,643],[200,622],[175,594],
	[139,583],[124,549],[107,526],[80,507],[83,488],
	[115,474],[144,447],[157,411],[164,376],[153,344],
	[161,319],[181,299],[207,291],[232,288],[253,283],
	[267,268],[270,248],[251,223]
]
# These are the *wet* source-footprint areas, not waterfall rectangles.
# The continuous shallow floor is traversable; the artwork above it is the
# waterfall. No transparent water plane can intersect a capsule or its shadow.
const WET_LEFT = [[148,317],[165,299],[190,288],[211,280],[233,282],[246,295],[218,307],[191,319],[165,332]]
const WET_FAR = [[471,169],[489,151],[521,149],[552,149],[582,143],[587,154],[558,169],[517,180],[481,180]]
const WET_STREAM = [[830,136],[866,123],[918,122],[962,128],[989,143],[978,153],[943,151],[910,145],[876,143],[843,148]]

var adapted_art:=false
var art_variant:=0
var alternative_material:StandardMaterial3D
var alternative_grade:ShaderMaterial
var _full_day:=true
var _local_glow_active:=false
var _local_glow_values:=PackedVector4Array()
var reserve_material:StandardMaterial3D
var reserve_grade:ShaderMaterial
var alternative_plate:MeshInstance3D
const StructureSample=preload("res://world/meadow_structure_slice_3d.gd")
const Blueprint=preload("res://world/level_blueprint_3d.gd")
var layout:Dictionary={}
const SurfaceQuery=preload("res://world/lake_bathymetry_3d.gd")
var terrace_faces:=PackedVector3Array()
const Scenery=preload("res://world/level_scenery_3d.gd")
var schematic:Node3D
var physical_slice:=false
var curtain:MeshInstance3D
var curtain_material:StandardMaterial3D
var curtain_grade:ShaderMaterial
const UnderlayerArt=preload("res://art/meadow-underlayer-painted-v3-extended.webp")
const Presentation=preload("res://world/underlayer_presentation_3d.gd")
var underlayer_plate:MeshInstance3D
var code_surfaces:Array[MeshInstance3D]=[]
var projection_debug:=false
var code_filter:=false
var camera:Camera3D
var collision_bodies:Array[StaticBody3D]=[]
var falls:Array[ShaderMaterial]=[]
var walk_poly:=PackedVector2Array()
var river_polys:Array[PackedVector2Array]=[]
var floor:StaticBody3D
var wet_contact:MeshInstance3D
var wet_material:ShaderMaterial
var alchemy_ice:Node3D

static func as_points(values:Array)->PackedVector2Array:
	var pts:=PackedVector2Array()
	for p:Array in values:pts.append(Vector2(float(p[0]),float(p[1])))
	return pts

static func ground_point(p:Vector2,y:=0.)->Vector3:
	var d:Vector2=(p-VIEW*.5)*UNIT
	return Vector3(d.x,y,(d.y+(y-FOCUS.y)*C)/S)

static func source_point(v:Vector3)->Vector2:
	return Vector2(v.x,v.z*S-(v.y-FOCUS.y)*C)/UNIT+VIEW*.5

static func billboard_point(p:Vector2,depth:float)->Vector3:
	var d:Vector2=(p-VIEW*.5)*UNIT
	return FOCUS+Vector3.RIGHT*d.x-Vector3(0,C,-S)*d.y+Vector3(0,S,C)*depth

func setup(cam:Camera3D):
	camera=cam
	physical_slice=OS.get_environment("LUNA_STRUCTURE_SLICE")=="1"
	if physical_slice:
		layout=Blueprint.load_layout("res://world/levels/meadow_structure.json")
		walk_poly=Blueprint.polygon(layout,"walkable")
	else:walk_poly=as_points(WALKABLE)
	river_polys.assign([as_points(WET_LEFT),as_points(WET_FAR),as_points(WET_STREAM)])
	# Full, seamless reserve behind the original artwork, used only during
	# camera tracking. No generated geometry or placeholder paint is visible.
	var margin:=StandardMaterial3D.new();reserve_material=margin
	margin.albedo_texture=MARGIN
	margin.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	margin.cull_mode=BaseMaterial3D.CULL_DISABLED
	margin.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_plate("CameraReserve",ART_BOUNDS,-20.,margin)
	reserve_grade=ShaderMaterial.new();reserve_grade.shader=preload("res://world/daylight_plate_3d.gdshader");reserve_grade.set_shader_parameter("plate",MARGIN);reserve_grade.set_shader_parameter("local_glow_rect",Vector4(-112.,-152.,1504.,912.))
	var paint:=ShaderMaterial.new()
	paint.shader=PAINT_SHADER
	paint.set_shader_parameter("plate",SOURCE)
	paint.set_shader_parameter("reserve",MARGIN)
	_plate("OriginalMeadow",Rect2(Vector2.ZERO,VIEW),-19.,paint)
	# Original artist's animation atlases lie on the plate in the exact
	# authored pixel rectangles, behind all interactive elements.
	_waterfall("PaintedFarWaterfall",Rect2(477,29,133,139),FAR)
	_waterfall("PaintedNearWaterfall",Rect2(106,195,145,142),NEAR)
	var flat:=StandardMaterial3D.new()
	alternative_material=flat
	alternative_grade=ShaderMaterial.new();alternative_grade.shader=preload("res://world/daylight_plate_3d.gdshader");alternative_grade.set_shader_parameter("plate",CEL_ADAPTATION)
	flat.albedo_texture=CEL_ADAPTATION
	flat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.cull_mode=BaseMaterial3D.CULL_DISABLED
	flat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_plate("CelAdaptation",Rect2(Vector2.ZERO,VIEW),-18.9,flat)
	alternative_plate=get_node("CelAdaptation")
	alternative_plate.hide()
	if physical_slice:
		collision_bodies=Blueprint.compile(self,layout)
		floor=get_node("MeadowWalkableFloor") as StaticBody3D
		for body in collision_bodies:
			if body.get_meta("structure_role","")=="terrace":terrace_faces.append_array(body.get_child(0).shape.get_faces())
		curtain=StructureSample.curtain_view(self,CEL_ADAPTATION_3,layout.occluders[0])
		curtain_material=curtain.material_override
		curtain_grade=ShaderMaterial.new();curtain_grade.shader=preload("res://world/daylight_plate_3d.gdshader");curtain_grade.set_shader_parameter("plate",CEL_ADAPTATION_3)
		schematic=Scenery.new();add_child(schematic);schematic.setup(self,layout,river_polys)
	else:_make_collision()
	_make_wet_contact()
	underlayer_plate=Presentation.make_plate(self,UnderlayerArt,ART_BOUNDS,-18.95)
	underlayer_plate.material_override.set_shader_parameter("meadow_water",true)
	underlayer_plate.material_override.set_shader_parameter("extended_registration",preload("res://art/meadow-underlayer-extended-registration.png"))
	underlayer_plate.material_override.set_shader_parameter("region_mask",preload("res://art/meadow-underlayer-regions.png"))

func _plate(label:String,rect:Rect2,depth:float,material:Material):
	var pts:=PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for p:Vector2 in pts:
		vertices.append(billboard_point(p,depth))
		uv.append((p-rect.position)/rect.size)
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mi:=MeshInstance3D.new()
	mi.name=label
	mi.mesh=mesh
	mi.material_override=material
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _waterfall(label:String,rect:Rect2,atlas:Texture2D):
	var material:=ShaderMaterial.new()
	material.shader=FALL_SHADER
	material.set_shader_parameter("frames",atlas)
	material.set_shader_parameter("cell_size",rect.size)
	falls.append(material)
	_plate(label,rect,-18.96,material)

const LevelStructure=preload("res://world/level_structure_3d.gd")
func _body(label:String,faces:PackedVector3Array)->StaticBody3D:
	var role:="floor" if label=="MeadowWalkableFloor" else "wall"
	var body:=LevelStructure.make_body(self,label,faces,1,role)
	collision_bodies.append(body)
	return body

func _make_collision():
	var inds:=Geometry2D.triangulate_polygon(walk_poly)
	assert(inds.size()>=3,"Walkable meadow is not a simple polygon")
	var faces:=PackedVector3Array()
	for i:int in inds:faces.append(ground_point(walk_poly[i]))
	floor=_body("MeadowWalkableFloor",faces)
	# Tall vertical perimeter (not solid whole-screen cutout). This prevents
	# ordinary or scaled bodies entering decorative plants and off-world art.
	var walls:=PackedVector3Array()
	for i:int in walk_poly.size():
		var a:=ground_point(walk_poly[i])
		var b:=ground_point(walk_poly[(i+1)%walk_poly.size()])
		var down:=Vector3.DOWN*.20
		var up:=Vector3.UP*2.35
		walls.append_array(PackedVector3Array([a+down,b+down,b+up,a+down,b+up,a+up]))
	var border:=_body("NaturalEdgeBarriers",walls)
	# Invisible out-of-bounds walls belong to a physical-only layer: the
	# camera may look through them to pick visible actors, while bodies
	# and wand rays in world space still collide.
	border.collision_layer=8

func is_walkable(v:Vector3)->bool:
	if Geometry2D.is_point_in_polygon(source_point(Vector3(v.x,0.,v.z)),walk_poly):return true
	return physical_slice and is_finite(SurfaceQuery.height(terrace_faces,Vector2(v.x,v.z),INF))

func height_at(p:Vector2,fallback:=-4.)->float:
	if Geometry2D.is_point_in_polygon(source_point(Vector3(p.x,0.,p.y)),walk_poly):return 0.
	return SurfaceQuery.height(terrace_faces,p,fallback) if physical_slice else fallback

# Two measured dry rock faces on the authored image. The actual aperture
# is still fitted against the underlying collision plane sample by sample;
# the art mask only rejects painted foliage/water/sky on that plane.
const PORTAL_CLIFFS:=[Rect2(400.,72.,76.,105.),Rect2(1045.,109.,151.,83.)]
func portal_wall_visible(p:Vector3)->bool:
	var pixel:=source_point(p)
	for rect:Rect2 in PORTAL_CLIFFS:
		if rect.has_point(pixel):return true
	return false

func in_water(v:Vector3)->bool:
	if v.y>WATER_Y+.10 or not is_walkable(v):return false
	var p:=source_point(Vector3(v.x,0.,v.z))
	for poly:PackedVector2Array in river_polys:
		if Geometry2D.is_point_in_polygon(p,poly):return true
	return false

# Keep in_water as the authored wet footprint used by permanent dry
# placement guards. A temporary ice surface can be walked across, but
# is not a permanent portal/door/base support.
func liquid_contact(v:Vector3)->bool:
	return in_water(v) and (not is_instance_valid(alchemy_ice) or not alchemy_ice.frozen_at(v))

func _make_wet_contact():
	wet_contact=MeshInstance3D.new()
	wet_contact.name="ShallowWaterContactRipple"
	var plane:=PlaneMesh.new()
	plane.size=Vector2(.86,.86)
	wet_contact.mesh=plane
	wet_material=ShaderMaterial.new()
	wet_material.shader=WET_SHADER
	wet_contact.material_override=wet_material
	wet_contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wet_contact.visible=false
	add_child(wet_contact)

# Optional local-character contact, a surface-locked ripple rather than an
# oversized animated water mesh that can cut the actor silhouette in half.
func set_water_contact(v:Vector3,body_scale:=1.):
	wet_contact.visible=liquid_contact(v)
	if wet_contact.visible:
		wet_contact.position=Vector3(v.x,WATER_Y+.016,v.z)
		wet_contact.scale=Vector3.ONE*clampf(body_scale,.45,1.5)

func animate(time:float):
	for material:ShaderMaterial in falls:
		material.set_shader_parameter("phase",fmod(time*12.,12.))
	if wet_material:wet_material.set_shader_parameter("time_value",time)

# One underlying-world view of the same physics, not a second painted
# background or a hidden substitute collision map. This is only a playtest
# visualization; F8 is not a new secret canon/control.
var underlayer_visible:=false
var underlayer_meshes:Array[MeshInstance3D]=[]
func set_underlayer(enabled:bool):
	underlayer_visible=enabled
	if not enabled:projection_debug=false
	_refresh_underlayer_presentation()
	_update_art_visibility()

func set_projection_debug(enabled:bool):
	projection_debug=enabled
	_refresh_underlayer_presentation()

func set_code_filter(enabled:bool):
	code_filter=enabled
	_refresh_underlayer_presentation()

func _refresh_underlayer_presentation():
	var guide:=underlayer_visible and projection_debug
	LevelStructure.show_geometry(self,collision_bodies,underlayer_meshes,guide)
	if is_instance_valid(schematic):schematic.visible=guide
	if is_instance_valid(underlayer_plate):underlayer_plate.visible=underlayer_visible and not guide
	if is_instance_valid(underlayer_plate):underlayer_plate.material_override.set_shader_parameter("code_enabled",code_filter and not guide)
	Presentation.set_visible(code_surfaces,false)
	RenderingServer.set_default_clear_color(LevelStructure.BACKGROUND if underlayer_visible else LevelStructure.NORMAL_BACKGROUND)

func set_adapted_art(enabled:bool):
	set_art_variant(1 if enabled else 0)

func set_art_variant(index:int):
	art_variant=posmod(index,4)
	adapted_art=art_variant!=0
	alternative_material.albedo_texture=[CEL_ADAPTATION,CEL_ADAPTATION,CEL_ADAPTATION_2,CEL_ADAPTATION_3][art_variant]
	alternative_grade.set_shader_parameter("plate",alternative_material.albedo_texture)
	_update_art_visibility()

func cycle_art():
	set_art_variant(art_variant+1)

func _update_art_visibility():
	for n:String in ["OriginalMeadow","CameraReserve","PaintedFarWaterfall","PaintedNearWaterfall"]:
		var art:=get_node_or_null(n)
		if is_instance_valid(art):art.visible=not underlayer_visible and not adapted_art
	if is_instance_valid(alternative_plate):alternative_plate.visible=adapted_art and not underlayer_visible
	if is_instance_valid(curtain):
		curtain.visible=not underlayer_visible
		var texture:Texture2D=alternative_material.albedo_texture if adapted_art else SOURCE
		curtain_material.albedo_texture=texture
		curtain_grade.set_shader_parameter("plate",texture)

func set_daylight(night:float,warmth:float,ambient:Color):
	var v:=Vector3(ambient.r,ambient.g,ambient.b)
	var daylight:=night==0. and warmth==0. and ambient==Color.WHITE
	_full_day=daylight
	# At full day use the exact original unshaded StandardMaterial3D,
	# preserving the approved variant even if shader rounding differs.
	alternative_plate.material_override=alternative_material if daylight and not _local_glow_active else alternative_grade
	get_node("CameraReserve").material_override=reserve_material if daylight and not _local_glow_active else reserve_grade
	var materials:Array[ShaderMaterial]=[alternative_grade,reserve_grade,get_node("OriginalMeadow").material_override]
	if is_instance_valid(curtain):
		curtain.material_override=curtain_material if daylight and not _local_glow_active else curtain_grade
		materials.append(curtain_grade)
	materials.append_array(falls)
	for mat in materials:
		mat.set_shader_parameter("daylight_night",night);mat.set_shader_parameter("daylight_warmth",warmth);mat.set_shader_parameter("daylight_ambient",v)
	wet_material.set_shader_parameter("daylight_ambient",v)

func set_local_glow(values:PackedVector4Array,count:int):
	if _local_glow_values==values and _local_glow_active==(count>0):return
	_local_glow_values=values.duplicate();_local_glow_active=count>0
	alternative_plate.material_override=alternative_material if _full_day and not _local_glow_active else alternative_grade
	get_node("CameraReserve").material_override=reserve_material if _full_day and not _local_glow_active else reserve_grade
	var materials:Array[ShaderMaterial]=[alternative_grade,reserve_grade,get_node("OriginalMeadow").material_override]
	if is_instance_valid(curtain):
		curtain.material_override=curtain_material if _full_day and not _local_glow_active else curtain_grade
		materials.append(curtain_grade)
	for mat:ShaderMaterial in materials:
		mat.set_shader_parameter("local_glow_count",count);mat.set_shader_parameter("local_glow_sources",values)
