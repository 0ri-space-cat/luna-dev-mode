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
var body_ripples:Dictionary={}
static func ground_point(p:Vector2,y:=0.)->Vector3:
	var d:Vector2=(p-VIEW*.5)*UNIT
	return FOCUS+Vector3(d.x,y-FOCUS.y,(d.y+(y-FOCUS.y)*Stage.C)/Stage.S)
static func source_point(v:Vector3)->Vector2:
	return Vector2(v.x-FOCUS.x,v.z*Stage.S-(v.y-FOCUS.y)*Stage.C)/UNIT+VIEW*.5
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
	for i:int in Geometry2D.triangulate_polygon(walk_poly):face.append(ground_point(walk_poly[i]))
	_body("LakeShallowAndDryFloor",face,1)
	var walls:=PackedVector3Array()
	for i in walk_poly.size():
		var a:=ground_point(walk_poly[i]);var b:=ground_point(walk_poly[(i+1)%walk_poly.size()])
		walls.append_array(PackedVector3Array([a-Vector3.UP*.1,b-Vector3.UP*.1,b+Vector3.UP*2.35,a-Vector3.UP*.1,b+Vector3.UP*2.35,a+Vector3.UP*2.35]))
	_body("LakeBankBarrier",walls,8)
	ripple=MeshInstance3D.new();var q:=PlaneMesh.new();q.size=Vector2(1.34,1.34);ripple.mesh=q
	wet_material=ShaderMaterial.new();wet_material.shader=preload("res://world/lake_ripple.gdshader")
	ripple.material_override=wet_material;ripple.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(ripple);ripple.hide()
func _body(label:String,faces:PackedVector3Array,layer:int):
	var body:=StaticBody3D.new();body.name=label;body.collision_layer=layer;body.collision_mask=0
	var shape:=ConcavePolygonShape3D.new();shape.backface_collision=true;shape.set_faces(faces)
	var coll:=CollisionShape3D.new();coll.shape=shape;body.add_child(coll);add_child(body);collision_bodies.append(body)
func is_walkable(v:Vector3)->bool:return Geometry2D.is_point_in_polygon(source_point(Vector3(v.x,0,v.z)),walk_poly)
func height_at(p:Vector2,fallback:=-4.)->float:return 0. if is_walkable(Vector3(p.x,0,p.y)) else fallback
func in_water(v:Vector3)->bool:return v.y<=.1 and is_walkable(v) and depth_at(source_point(Vector3(v.x,0,v.z)))>0.
func liquid_contact(v:Vector3)->bool:return in_water(v)
func copy_water(v:Vector3)->bool:return in_water(v) and depth_at(source_point(Vector3(v.x,0,v.z)))>=COPY_DEPTH
func set_water_contact(v:Vector3,s:=1.):
	ripple.visible=in_water(v)
	if ripple.visible:ripple.position=Vector3(v.x,.025,v.z);ripple.scale=Vector3.ONE*s
func animate(time:float):
	paint.set_shader_parameter("world_time",time);wet_material.set_shader_parameter("time_value",time)
func cycle_art():pass
func set_underlayer(enabled:bool):
	underlayer_visible=enabled;plate.visible=not enabled
	if proof_meshes.is_empty():
		for body in collision_bodies:
			var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for v:Vector3 in body.get_child(0).shape.get_faces():st.add_vertex(v)
			st.generate_normals()
			var m:=MeshInstance3D.new();m.mesh=st.commit()
			var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.albedo_color=Color("#94aad3") if body.collision_layer==1 else Color("#67588f")
			m.material_override=mat;add_child(m);proof_meshes.append(m)
	for m in proof_meshes:m.visible=enabled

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
