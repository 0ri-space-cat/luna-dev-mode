extends Node3D
## Physically separate cave; projected original bank and traversable shallow shelf.
const Stage=preload("res://world/hybrid_stage.gd")
const ART=preload("res://art/duplication-lake.webp")
const SHADER=preload("res://world/lake_projection.gdshader")
const VIEW:=Vector2(1280,800)
const FOCUS:=Vector3(32.,.70,0)
const UNIT:=Stage.UNIT
const ENTRY:=Vector2(262,665)
const GATE:=Vector2(217,680)
const PROFILE:=[Vector2(.06,.45),Vector2(.09,.51),Vector2(.14,.55),Vector2(.25,.565),Vector2(.33,.60),Vector2(.40,.625),Vector2(.50,.627),Vector2(.60,.61),Vector2(.65,.583),Vector2(.72,.58),Vector2(.80,.57),Vector2(.84,.53),Vector2(.90,.51),Vector2(.96,.48)]
const BANK:=Rect2(167,275,946,472)
const DEPTH:=124.
const COPY_DEPTH:=24.
var walk_poly:=PackedVector2Array()
var collision_bodies:Array[StaticBody3D]=[]
var underlayer_visible:=false
var adapted_art:=true
var art_variant:=0
var plate:MeshInstance3D
var paint:ShaderMaterial
var _local_glow_values:=PackedVector4Array()
var _local_glow_count:=0
var ripple:MeshInstance3D
var wet_material:ShaderMaterial
var proof_meshes:Array[MeshInstance3D]=[]
const Bathymetry=preload("res://world/lake_bathymetry_3d.gd")
var physical_depth:=false
var actual_floor_faces:=PackedVector3Array()
var underlayer_water_mesh:MeshInstance3D
const Scenery=preload("res://world/level_scenery_3d.gd")
const Blueprint=preload("res://world/level_blueprint_3d.gd")
var cave_scenery:Node3D
const UnderlayerArt=preload("res://art/lake-underlayer-painted-v1.webp")
const Presentation=preload("res://world/underlayer_presentation_3d.gd")
const ART_SHORE:=[.4516,.4878,.5717,.5919,.6259,.6472,.6472,.6153,.5972,.5951,.5887,.5654,.5228,.4963]
var underlayer_plate:MeshInstance3D
var code_surfaces:Array[MeshInstance3D]=[]
var projection_debug:=false
var code_filter:=false
var body_ripples:Dictionary={}
static func ground_point(p:Vector2,y:=0.)->Vector3:
	var d:Vector2=(p-VIEW*.5)*UNIT
	return FOCUS+Vector3(d.x,y-FOCUS.y,(d.y+(y-FOCUS.y)*Stage.C)/Stage.S)
static func source_point(v:Vector3)->Vector2:
	return Vector2(v.x-FOCUS.x,v.z*Stage.S-(v.y-FOCUS.y)*Stage.C)/UNIT+VIEW*.5
static func billboard_point(p:Vector2,depth:float)->Vector3:
	var d:Vector2=(p-VIEW*.5)*UNIT
	return FOCUS+Vector3.RIGHT*d.x-Vector3(0,Stage.C,-Stage.S)*d.y+Vector3(0,Stage.S,Stage.C)*depth
static func shore_y(x:float)->float:
	var uv:=clampf(x/VIEW.x,PROFILE[0].x,PROFILE[-1].x)
	for i in range(1,PROFILE.size()):
		var a:Vector2=PROFILE[i-1]
		var b:Vector2=PROFILE[i]
		if uv<=b.x:return VIEW.y*lerpf(a.y,b.y,inverse_lerp(a.x,b.x,uv))
	return VIEW.y*PROFILE[-1].y
static func depth_at(p:Vector2)->float:
	if not BANK.has_point(p):return 0.
	return clampf(shore_y(p.x)-p.y,0.,DEPTH)
func setup(_camera:Camera3D):
	physical_depth=OS.get_environment("LUNA_STRUCTURE_SLICE")=="1"
	for i in range(41):
		var x:=lerpf(BANK.position.x,BANK.end.x,float(i)/40.)
		walk_poly.append(Vector2(x,shore_y(x)-DEPTH-12.))
	walk_poly.append(BANK.end)
	walk_poly.append(Vector2(BANK.position.x,BANK.end.y))
	var pts:=[Vector2.ZERO,Vector2(VIEW.x,0),VIEW,Vector2(0,VIEW.y)]
	var verts:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	for p:Vector2 in pts:
		var d:Vector2=(p-VIEW*.5)*UNIT
		verts.append(FOCUS+Vector3.RIGHT*d.x-Vector3(0,Stage.C,-Stage.S)*d.y-Vector3(0,Stage.S,Stage.C)*19.)
		uvs.append(p/VIEW)
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	paint=ShaderMaterial.new();paint.shader=SHADER;paint.set_shader_parameter("plate",ART)
	plate=MeshInstance3D.new();plate.name="OriginalDuplicationLake";plate.mesh=mesh;plate.material_override=paint
	plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(plate)
	var face:=PackedVector3Array()
	if physical_depth:
		var terrain:Dictionary=Bathymetry.make(self)
		face=terrain.floor
		actual_floor_faces=face
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v:Vector3 in terrain.water:
			var depth:=clampf(depth_at(source_point(v))/DEPTH,0.,1.);st.set_uv(Vector2(0.,depth));st.add_vertex(v+Vector3.UP*.004)
		underlayer_water_mesh=MeshInstance3D.new();underlayer_water_mesh.name="ActualWaterSurface";underlayer_water_mesh.mesh=st.commit()
		var material:=ShaderMaterial.new();material.shader=preload("res://world/underlayer_water_3d.gdshader");material.set_shader_parameter("physical_shore",true)
		underlayer_water_mesh.material_override=material;underlayer_water_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(underlayer_water_mesh);underlayer_water_mesh.hide()
	else:
		for i:int in Geometry2D.triangulate_polygon(walk_poly):face.append(ground_point(walk_poly[i]))
	_body("LakeShallowAndDryFloor",face,1)
	var walls:=PackedVector3Array()
	for i in walk_poly.size():
		var a:=ground_point(walk_poly[i]);var b:=ground_point(walk_poly[(i+1)%walk_poly.size()])
		var lower:=.1+DEPTH*Bathymetry.DEPTH_SCALE if physical_depth else .1
		var high_a:=2.35;var high_b:=2.35
		if physical_depth:
			high_a=1.13+.20*sin(float(i)*.27) if i<40 else .57
			high_b=1.13+.20*sin(float(i+1)*.27) if i<39 else .57
		walls.append_array(PackedVector3Array([a-Vector3.UP*lower,b-Vector3.UP*lower,b+Vector3.UP*high_b,a-Vector3.UP*lower,b+Vector3.UP*high_b,a+Vector3.UP*high_a]))
	_body("LakeBankBarrier",walls,8)
	if physical_depth:
		cave_scenery=Scenery.new();add_child(cave_scenery);cave_scenery.setup(self,Blueprint.load_layout("res://world/levels/lake_structure.json"))
	ripple=MeshInstance3D.new();var q:=PlaneMesh.new();q.size=Vector2(1.34,1.34);ripple.mesh=q
	underlayer_plate=Presentation.make_plate(self,UnderlayerArt,Rect2(Vector2.ZERO,VIEW),-18.95)
	var registration:=PackedVector3Array()
	for i in PROFILE.size():registration.append(Vector3(PROFILE[i].x,PROFILE[i].y,ART_SHORE[i]))
	underlayer_plate.material_override.set_shader_parameter("is_lake",true);underlayer_plate.material_override.set_shader_parameter("shore_map",registration)
	underlayer_plate.material_override.set_shader_parameter("shore_registration",preload("res://art/lake-shore-registration.png"))
	underlayer_plate.material_override.set_shader_parameter("region_mask",preload("res://art/lake-underlayer-regions.png"))
	wet_material=ShaderMaterial.new();wet_material.shader=preload("res://world/lake_ripple.gdshader")
	ripple.material_override=wet_material;ripple.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(ripple);ripple.hide()
const LevelStructure=preload("res://world/level_structure_3d.gd")
func _body(label:String,faces:PackedVector3Array,layer:int):
	var body:=LevelStructure.make_body(self,label,faces,layer,"floor" if layer==1 else "wall")
	collision_bodies.append(body)

func is_walkable(v:Vector3)->bool:return Geometry2D.is_point_in_polygon(source_point(Vector3(v.x,0,v.z)),walk_poly)
func height_at(p:Vector2,fallback:=-4.)->float:
	if physical_depth:return Bathymetry.height(actual_floor_faces,p,fallback)
	return 0. if is_walkable(Vector3(p.x,0,p.y)) else fallback
func in_water(v:Vector3)->bool:
	if physical_depth:return v.y<=.1 and is_walkable(v) and height_at(Vector2(v.x,v.z),0.)<-.00001
	return v.y<=.1 and is_walkable(v) and depth_at(source_point(Vector3(v.x,0,v.z)))>0.
func liquid_contact(v:Vector3)->bool:return in_water(v)
func copy_water(v:Vector3)->bool:
	if physical_depth:return in_water(v) and -height_at(Vector2(v.x,v.z),0.)>=float(COPY_DEPTH)*Bathymetry.DEPTH_SCALE-.000001
	return in_water(v) and depth_at(source_point(Vector3(v.x,0,v.z)))>=COPY_DEPTH
func set_water_contact(v:Vector3,s:=1.):
	ripple.visible=in_water(v)
	if ripple.visible:ripple.position=Vector3(v.x,.025,v.z);ripple.scale=Vector3.ONE*s
func animate(time:float):
	paint.set_shader_parameter("world_time",time);wet_material.set_shader_parameter("time_value",time)
func cycle_art():pass
func set_underlayer(enabled:bool):
	underlayer_visible=enabled;plate.visible=not enabled
	if not enabled:projection_debug=false
	_refresh_underlayer_presentation()
func set_projection_debug(enabled:bool):
	projection_debug=enabled;_refresh_underlayer_presentation()
func set_code_filter(enabled:bool):
	code_filter=enabled;_refresh_underlayer_presentation()
func _refresh_underlayer_presentation():
	var guide:=underlayer_visible and projection_debug
	LevelStructure.show_geometry(self,collision_bodies,proof_meshes,guide)
	if is_instance_valid(underlayer_water_mesh):underlayer_water_mesh.visible=guide
	if is_instance_valid(cave_scenery):cave_scenery.visible=guide
	if is_instance_valid(underlayer_plate):underlayer_plate.visible=underlayer_visible and not guide
	if is_instance_valid(underlayer_plate):underlayer_plate.material_override.set_shader_parameter("code_enabled",code_filter and not guide)
	Presentation.set_visible(code_surfaces,false)
	RenderingServer.set_default_clear_color(LevelStructure.BACKGROUND if underlayer_visible else LevelStructure.NORMAL_BACKGROUND)

func water_bodies(actors:Array):
	var living:Array=[]
	for b in actors:
		if not is_instance_valid(b):continue
		var id:int=b.get_instance_id();living.append(id)
		if not in_water(b.position):
			if body_ripples.has(id):body_ripples[id].hide()
			continue
		if not body_ripples.has(id):
			var m:=MeshInstance3D.new();m.mesh=ripple.mesh;m.material_override=wet_material;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m);body_ripples[id]=m
		var m:MeshInstance3D=body_ripples[id]
		m.position=Vector3(b.position.x,.025,b.position.z)
		m.scale=Vector3.ONE*.70
		m.show()
	for id in body_ripples.keys():
		if not living.has(id):body_ripples[id].queue_free();body_ripples.erase(id)

func set_local_glow(values:PackedVector4Array,count:int):
	if values==_local_glow_values and count==_local_glow_count:return
	_local_glow_values=values.duplicate();_local_glow_count=count
	paint.set_shader_parameter("local_glow_count",count);paint.set_shader_parameter("local_glow_sources",values)
