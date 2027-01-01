extends Node3D
## The recognisable illustration elements have a semantic, projection-anchored
## 3D schematic representation. Decorative scenery never pretends that an
## unreachable leaf is a solid collider. Terrain colliders remain the authority.
const Geo=preload("res://world/mesh_sculpt.gd")
const INK=preload("res://world/underlayer_scenic_ink.gdshader")
const FALL=preload("res://world/underlayer_fall_3d.gdshader")
const WATER=preload("res://world/underlayer_water_3d.gdshader")
var foliage_mat:StandardMaterial3D
var wood_mat:StandardMaterial3D
var stage:Node3D
var rng:=RandomNumberGenerator.new()
var forms:Array[MeshInstance3D]=[]

func _mat(base:Color,ink_color:Color,line_width:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=base
	var outline:=ShaderMaterial.new();outline.shader=INK;outline.set_shader_parameter("ink",ink_color);outline.set_shader_parameter("width_px",line_width);m.next_pass=outline
	return m
func _mesh(id:String,g:RefCounted,mat:Material,role:String):
	if g.verts.size()<3:return
	var m:=MeshInstance3D.new();m.name=id;m.mesh=g.mesh();m.material_override=mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_meta("schematic_role",role);add_child(m);forms.append(m)
func _anchor(a:Array,height:=0.)->Vector3:
	return stage.ground_point(Vector2(float(a[0]),float(a[1])),height)
func _tree(d:Dictionary):
	var s:float=d.scale;var base:=_anchor(d.anchor);var stem:=Geo.new();var crown:=Geo.new()
	var fork:=base+Vector3(.34,2.38,-.09)*s;var joint:=base+Vector3(.12,1.18,-.045)*s
	var bark:Array=[Color.WHITE]
	stem.branch(base-Vector3.UP*.1*s,joint,.41*s,.26*s,bark,12)
	stem.branch(joint,fork,.26*s,.18*s,bark,10)
	var ends:=[Vector3(-.92,1.03,.04),Vector3(.83,.94,-.20),Vector3(.1,1.41,.10),Vector3(-.98,.67,-.05),Vector3(.94,.56,.31)]
	for i in ends.size():
		var end:Vector3=fork+ends[i]*s
		stem.branch(fork if i!=3 else joint,end,.14*s,.065*s,bark,9)
		crown.lobe(end+Vector3.UP*.17*s,Vector3(.90,.55,.79)*s,Color.WHITE,Vector2.ONE,7,float(i)*1.3,36,14)
		crown.lobe(end+Vector3(-.08,.44,.03)*s,Vector3(.66,.38,.63)*s,Color.WHITE,Vector2.ONE,6,float(i)*1.2,32,12)
	for i in 3:
		var a:=TAU*float(i)/3.;var root:=base+Vector3(cos(a)*.56,-.04,sin(a)*.38)*s
		stem.branch(base+Vector3.UP*.19*s,root,.16*s,.045*s,bark,8)
	_mesh(String(d.id)+"Trunk",stem,wood_mat,"decorative_trunk_outside_play_area")
	_mesh(String(d.id)+"Crown",crown,foliage_mat,"ornamental_canopy")
func _bush(d:Dictionary):
	var s:float=d.scale;var p:=_anchor(d.anchor);var g:=Geo.new();var phase:float=float(d.variant)*1.77
	for i in 3:
		var offset:=Vector3(float(i-1)*.32,.22+.10*float(i==1),.065*sin(float(i)*2.1+phase))*s
		var rr:=Vector3(.43,.29+.065*float(i==1),.34)*s
		g.lobe(p+offset,rr,Color.WHITE,Vector2.ONE,7,phase+float(i),28,10)
	g.lobe(p+Vector3(.02,.48,-.10)*s,Vector3(.33,.27,.31)*s,Color.WHITE,Vector2.ONE,6,phase,28,10)
	_mesh(String(d.id),g,foliage_mat,"fore_edge_ornament")
func _rock(d:Dictionary):
	var s:float=d.scale;var p:=_anchor(d.anchor);var g:=Geo.new();var phase:float=float(d.variant)*.73
	# Rounded rock silhouette with broad geometric facets, not tiny clutter.
	g.lobe(p+Vector3.UP*.36*s,Vector3(.58,.50,.40)*s,Color.WHITE,Vector2.ONE,5,phase,14,7)
	g.lobe(p+Vector3(.25,.15,-.06)*s,Vector3(.26,.26,.27)*s,Color.WHITE,Vector2.ONE,5,phase+.7,12,6)
	_mesh(String(d.id),g,wood_mat,"decorative_cave_rock_outside_walk_area")
func _sky_island(d:Dictionary):
	var a:Array=d.anchor;var c:Vector3=stage.billboard_point(Vector2(float(a[0]),float(a[1])),-16.0);var g:=Geo.new();var tip:=c-Vector3.UP*.48
	for i in 8:
		var f:=TAU*float(i)/8.;var n:=TAU*float(i+1)/8.
		var v:=c+Vector3(cos(f)*.57,0.,sin(f)*.31);var w:=c+Vector3(cos(n)*.57,0.,sin(n)*.31)
		g.face(c,v,w,Color.WHITE);g.face(v,tip,w,Color.WHITE)
	for i in 5:
		var v:=c+Vector3((float(i)-2.)*.15,0.,.07*sin(float(i)*2.));var h:=.18+.31*(1.-absf(float(i)-2.)/3.)
		g.branch(v,v+Vector3.UP*h,.045,.04,[Color.WHITE],5)
		g.branch(v+Vector3.UP*h,v+Vector3.UP*(h+.10),.05,.001,[Color.WHITE],5)
	_mesh(String(d.id),g,_mat(Color("#071a2b"),Color("#246776"),1.25),"distant_noninteractive_landmark")
func _water_edge(poly:PackedVector2Array,id:String):
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in poly.size():
		var a:Vector3=stage.ground_point(poly[i])+Vector3.UP*.019;var b:Vector3=stage.ground_point(poly[(i+1)%poly.size()])+Vector3.UP*.019
		var tangent:Vector3=(b-a).normalized()
		for pair:Array in [[a,-1.],[a,1.],[b,1.],[a,-1.],[b,1.],[b,-1.]]:st.set_normal(tangent);st.set_uv(Vector2(float(pair[1]),0.));st.add_vertex(pair[0])
	var m:=MeshInstance3D.new();m.name=id+"WetEdge";m.mesh=st.commit();m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new();mat.shader=preload("res://world/underlayer_edge_3d.gdshader");mat.set_shader_parameter("ink",Color("#68dce9"));m.material_override=mat;add_child(m);forms.append(m)
func _water_surface(poly:PackedVector2Array,id:String):
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in Geometry2D.triangulate_polygon(poly):
		var v:Vector3=stage.ground_point(poly[i]);st.add_vertex(v+Vector3.UP*.012)
	var m:=MeshInstance3D.new();m.name=id;m.mesh=st.commit();m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new();mat.shader=WATER;m.material_override=mat;m.set_meta("schematic_role","physical_wet_footprint");add_child(m);forms.append(m)
	_water_edge(poly,id)
func _waterfall(d:Dictionary):
	var top:=_anchor(d.top,float(d.top[2]));var bottom:=_anchor(d.bottom,float(d.bottom[2]))
	var geo:=Geo.new();const ROWS:=26;const COLS:=12
	for j in range(ROWS+1):
		var t:=float(j)/ROWS
		var center:=top.lerp(bottom,t);center.y=lerpf(top.y,bottom.y,smoothstep(.1,.96,t));center.z=lerpf(top.z,bottom.z,smoothstep(.11,.9,t))
		for k in range(COLS+1):
			var u:=float(k)/COLS
			var v:=center+Vector3((u-.5)*float(d.width)*lerpf(.88,1.10,t),.012*sin(u*TAU*2.)*sin(PI*t),.035*sin(PI*t)*sin(PI*u))
			geo.vertex(v,Color.WHITE,Vector2(u,t))
			if j and k:
				var i:=geo.verts.size()-1;geo.tri(i,i-COLS-1,i-1);geo.tri(i-1,i-COLS-1,i-COLS-2)
	var mat:=ShaderMaterial.new();mat.shader=FALL
	_mesh(String(d.id)+"Flow",geo,mat,"water_fall_actual_profile")
func setup(authored:Node3D,layout:Dictionary,wet_polygons:Array=[]):
	stage=authored;name="AuthoredSchematicScenery";rng.seed=2007
	foliage_mat=_mat(Color("#061d2d"),Color("#39cedd"),1.6)
	wood_mat=_mat(Color("#071e31"),Color("#49dce8"),1.68)
	for d:Dictionary in layout.get("scenery",[]):
		match String(d.kind):
			"tree":_tree(d)
			"bush":_bush(d)
			"rock":_rock(d)
			"sky_island":_sky_island(d)
	for i in wet_polygons.size():_water_surface(wet_polygons[i],"LiveWaterFootprint%d"%i)
	for d:Dictionary in layout.get("waterfalls",[]):_waterfall(d)
	hide()
