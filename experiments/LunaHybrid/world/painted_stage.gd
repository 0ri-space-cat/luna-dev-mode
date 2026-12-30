extends Node3D
## Reference-camera projection, not a series of independently painted planes.
## All visible points are recorded in the source illustration's pixel space.
## Surfaces are converted to spatial geometry once; UVs stay on the authored
## artwork when the world moves. Physics has its own real, editable triangles.
const SOURCE:=preload("res://art/meadow.webp")
const MARGIN:=preload("res://art/meadow-camera.webp")
const ART_BOUNDS:=Rect2(-112,-152,1504,912)
const FAR:=preload("res://art/falls_far.webp")
const NEAR:=preload("res://art/falls_near.webp")
const FALL_SHADER:=preload("res://world/falls.gdshader")
const PAINT_SHADER:=preload("res://world/painted_projection.gdshader")
const VIEW:=Vector2(1280,720)
const HEIGHT:=7.65
const PITCH:=deg_to_rad(25.0)
const FOCUS:=Vector3(0,.70,0)
const DISTANCE:=30.0
const S:=sin(PITCH)
const C:=cos(PITCH)
const UNIT:=HEIGHT/720.0
var paint:ShaderMaterial
var falls:Array[ShaderMaterial]=[]
var collision_bodies:Array[StaticBody3D]=[]
var foreground:Array[MeshInstance3D]=[]
var floor:StaticBody3D
var camera:Camera3D

# Source-space authored surface contours. The grass can extend behind painted
# foliage; the real plateau drops away at its painted rock lip.
const GROUND = [
	[146,179],[205,170],[279,164],[350,159],[408,169],[473,180],
	[524,170],[570,153],[620,139],[692,128],[761,136],[826,133],
	[882,143],[945,150],[1009,170],[1080,198],[1149,205],
	[1224,243],[1278,280],[1278,530],[1177,582],[1042,603],
	[922,602],[808,581],[740,576],[672,596],[590,619],
	[530,647],[460,677],[355,700],[287,700],[218,684],
	[140,659],[63,632],[5,586],[2,496],[48,458],[97,422],
	[116,374],[143,343],[192,327],[236,303],[260,285],
	[242,266],[225,243],[196,226],[178,205]
]
const LOWER_FRONT = [
	[0,526],[31,526],[52,545],[62,570],[85,583],[105,609],
	[138,620],[157,640],[180,639],[198,651],[220,654],[248,678],
	[273,697],[301,685],[330,675],[353,688],[380,685],[401,668],
	[423,675],[452,650],[477,661],[502,649],[529,665],[555,661],
	[578,679],[607,665],[632,666],[654,647],[674,632],[699,620],
	[729,607],[755,618],[786,635],[820,660],[852,686],[1280,690],
	[1280,720],[0,720]
]
const RIGHT_FRONT = [
	[1280,345],[1256,359],[1240,378],[1219,390],[1199,404],
	[1178,418],[1154,440],[1135,443],[1116,453],[1092,473],
	[1069,492],[1046,508],[1022,524],[1001,529],[981,546],
	[951,542],[932,530],[910,535],[889,526],[870,530],
	[849,516],[825,509],[801,511],[776,524],[751,523],
	[730,532],[716,546],[710,560],[725,575],[742,585],
	[728,601],[711,614],[690,632],[665,647],[642,659],
	[615,674],[600,700],[600,720],[1280,720]
]
const LEFT_TREE = [
	[0,0],[376,0],[379,23],[364,44],[339,70],[310,79],
	[300,106],[283,124],[259,141],[238,141],[221,152],
	[200,153],[181,165],[171,188],[154,210],[135,233],
	[124,256],[117,281],[113,311],[105,334],[99,374],
	[91,400],[66,419],[39,432],[0,437]
]
const LEFT_CRYSTALS = [
	[0,349],[27,331],[36,307],[45,300],[63,313],[73,348],
	[93,340],[112,316],[126,329],[118,370],[133,380],
	[127,402],[153,416],[148,439],[127,456],[113,479],
	[84,495],[59,503],[38,502],[0,521]
]
const BACK_RIGHT = [
	[1019,67],[1060,61],[1133,57],[1190,65],[1241,76],[1280,93],
	[1280,122],[1233,123],[1207,121],[1180,124],[1149,124],
	[1114,119],[1082,117],[1050,111],[1019,104]
]
const BACK_LEFT = [
	[347,26],[386,22],[429,23],[470,29],[501,42],[505,65],
	[471,64],[442,65],[400,66],[363,67],[345,60]
]
const BACK_CENTRE = [
	[571,41],[615,39],[655,45],[703,34],[749,37],[788,48],
	[788,87],[750,90],[707,89],[653,84],[612,78],[577,66]
]

func setup(cam:Camera3D):
	camera=cam
	paint=ShaderMaterial.new()
	paint.shader=PAINT_SHADER
	paint.set_shader_parameter("plate",SOURCE)
	paint.set_shader_parameter("reserve",MARGIN)
	# Full painterly far layer. The matching pieces in front carry real z
	# and can occlude Luna without redrawing or approximating the art.
	_margin()
	_billboard("FarPainting",[[0,0],[1280,0],[1280,720],[0,720]],-19.0,false)
	floor=_horizontal("MeadowSurface",GROUND,0.,true)
	# Real terraces, in the same exact silhouette and camera as the original.
	_horizontal("LeftTerraceTop",BACK_LEFT,1.29,true)
	_horizontal("CentreTerraceTop",BACK_CENTRE,1.15,true)
	_horizontal("RightTerraceTop",BACK_RIGHT,1.06,true)
	_cliff("LeftTerraceCliff",[[345,60],[363,67],[400,66],[442,65],[471,64],[505,65]],[[345,157],[363,160],[400,171],[442,175],[471,177],[505,160]],1.29)
	_cliff("CentreTerraceCliff",[[577,66],[612,78],[653,84],[707,89],[750,90],[788,87]],[[577,151],[612,145],[653,134],[707,128],[750,132],[788,129]],1.15)
	_cliff("RightTerraceCliff",[[1019,104],[1050,111],[1082,117],[1114,119],[1149,124],[1180,124],[1207,121],[1233,123],[1280,122]],[[1019,168],[1050,176],[1082,186],[1114,194],[1149,195],[1180,204],[1207,213],[1233,217],[1280,222]],1.06)
	# Actual water ribbons turn from a high source to a vertical sheet and
	# a lower pool. Their animation is the original artist-approved atlas.
	_water("FarWaterfall",Rect2(477,29,133,139),FAR,1.29,0.0)
	_water("NearWaterfall",Rect2(106,195,145,142),NEAR,.50,-.22)
	# The main island has a real cliff lip, too. Its lower edge sits behind
	# the foreground plant layer and does not invent an artificial mountain.
	_side_lip()
	_vertical("LeftTree",LEFT_TREE,365.0)
	_vertical("LeftCrystalBed",LEFT_CRYSTALS,460.0)
	_vertical("RightForest",RIGHT_FRONT,604.0)
	_vertical("LowerForest",LOWER_FRONT,675.0)

static func as_points(values:Array)->PackedVector2Array:
	var points:=PackedVector2Array()
	for p:Array in values:points.append(Vector2(float(p[0]),float(p[1])))
	return points

static func ground_point(p:Vector2,y:=0.)->Vector3:
	var d:Vector2=(p-VIEW*.5)*UNIT
	return Vector3(d.x,y,(d.y+(y-FOCUS.y)*C)/S)

static func billboard_point(p:Vector2,depth:float)->Vector3:
	var d:Vector2=(p-VIEW*.5)*UNIT
	return FOCUS+Vector3.RIGHT*d.x-Vector3(0,C,-S)*d.y+Vector3(0,S,C)*depth

static func vertical_point(p:Vector2,z:float)->Vector3:
	var d:Vector2=(p-VIEW*.5)*UNIT
	return Vector3(d.x,FOCUS.y+(z*S-d.y)/C,z)

func _mesh(label:String, vertices:PackedVector3Array,uv:PackedVector2Array,indices:PackedInt32Array,material:Material,collide:=false)->MeshInstance3D:
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mi:=MeshInstance3D.new()
	mi.name=label
	mi.mesh=mesh
	mi.material_override=material
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if collide:
		var body:=StaticBody3D.new()
		body.name=label+"Collision"
		body.collision_layer=1
		body.collision_mask=0
		add_child(body)
		var shape:=CollisionShape3D.new()
		var tri:=mesh.create_trimesh_shape()
		tri.backface_collision=true
		shape.shape=tri
		body.add_child(shape)
		collision_bodies.append(body)
	return mi

func _horizontal(label:String,outline:Array,y:float,collide:bool)->StaticBody3D:
	var pts:=as_points(outline)
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for p:Vector2 in pts:
		vertices.append(ground_point(p,y))
		uv.append(p/VIEW)
	var indices:=Geometry2D.triangulate_polygon(pts)
	assert(indices.size()>=3,label)
	_mesh(label,vertices,uv,indices,paint,collide)
	return collision_bodies.back() if collide else null

func _margin():
	# Approved original camera reserve; the exact main illustration
	# completely covers its temporary centre. No new painted assets.
	var material:=StandardMaterial3D.new()
	material.albedo_texture=MARGIN
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	material.disable_receive_shadows=true
	var p:=ART_BOUNDS.position
	var end:=ART_BOUNDS.end
	var points:=PackedVector2Array([p,Vector2(end.x,p.y),end,Vector2(p.x,end.y)])
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for point:Vector2 in points:
		vertices.append(billboard_point(point,-20.))
		uv.append((point-p)/ART_BOUNDS.size)
	_mesh("CameraReserve",vertices,uv,PackedInt32Array([0,1,2,0,2,3]),material)

func _billboard(label:String,outline:Array,depth:float,is_front:bool):
	var pts:=as_points(outline)
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for p:Vector2 in pts:
		vertices.append(billboard_point(p,depth))
		uv.append(p/VIEW)
	var indices:=Geometry2D.triangulate_polygon(pts)
	var mi:=_mesh(label,vertices,uv,indices,paint)
	if is_front:foreground.append(mi)

func _vertical(label:String,outline:Array,base_pixel:float):
	var pts:=as_points(outline)
	var z:=ground_point(Vector2(640.,base_pixel)).z
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for p:Vector2 in pts:
		vertices.append(vertical_point(p,z))
		uv.append(p/VIEW)
	var inds:=Geometry2D.triangulate_polygon(pts)
	assert(inds.size()>=3,label)
	foreground.append(_mesh(label,vertices,uv,inds,paint))

func _cliff(label:String,top_coords:Array,bottom_coords:Array,height:float,bottom_height:=0.):
	var top:=as_points(top_coords)
	var bottom:=as_points(bottom_coords)
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for i in top.size():
		vertices.append(ground_point(top[i],height))
		vertices.append(ground_point(bottom[i],bottom_height))
		uv.append(top[i]/VIEW)
		uv.append(bottom[i]/VIEW)
		if i<top.size()-1:
			var j:=i*2
			indices.append_array(PackedInt32Array([j,j+1,j+2,j+2,j+1,j+3]))
	_mesh(label,vertices,uv,indices,paint,true)

func _side_lip():
	var points:Array=[[140,659],[218,684],[287,700],[355,700],[460,677],[530,647],[590,619],[672,596],[740,576]]
	var lower:Array=[]
	for p:Array in points:lower.append([p[0],minf(719.,p[1]+35.)])
	_cliff("IslandLip",points,lower,0.,-.38)

func _water(label:String,rect:Rect2,atlas:Texture2D,source_height:float,pool_height:float):
	var material:=ShaderMaterial.new()
	material.shader=FALL_SHADER
	material.set_shader_parameter("frames",atlas)
	material.set_shader_parameter("cell_size",rect.size)
	falls.append(material)
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for row in 25:
		var t:=float(row)/24.
		# Rounded crest, continuous fall, broad shallow pool.
		var h:=lerpf(source_height,pool_height,smoothstep(.15,.80,t))
		for col in 5:
			var u:=float(col)/4.
			var p:=rect.position+Vector2(u,t)*rect.size
			var v:=ground_point(p,h)
			# The art and physics use one camera; a very small depth offset
			# prevents the ribbon from z-fighting its matching cliff pixels.
			v+=Vector3(0,S,C)*.018
			vertices.append(v)
			uv.append(Vector2(u,t))
			if row<24 and col<4:
				var j:=row*5+col
				indices.append_array(PackedInt32Array([j,j+5,j+1,j+1,j+5,j+6]))
	_mesh(label,vertices,uv,indices,material)

func animate(time:float):
	for material:ShaderMaterial in falls:
		material.set_shader_parameter("phase",fmod(time*12.,12.))
