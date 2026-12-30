extends Node3D
## True spatial recreation of the meadow illustration. The reference serves
## only to place shapes/colors in the author-approved composition: no
## foreground/background bitmap surfaces, clipping polygons or painted water.
const Geo=preload("res://world/mesh_sculpt.gd")
const Cloth=preload("res://world/sculpt_material.gdshader")
const Ink=preload("res://world/sculpt_ink.gdshader")
const Turf=preload("res://world/grass.gdshader")
const Water=preload("res://world/real_water.gdshader")
const Rock=preload("res://world/rock.gdshader")
const VIEW:=Vector2(1280,720)
const HEIGHT:=7.65
const PITCH:=deg_to_rad(25.0)
const FOCUS:=Vector3(0,.70,0)
const DISTANCE:=30.0
const S:=sin(PITCH)
const C:=cos(PITCH)
const UNIT:=HEIGHT/720.0
const ART_BOUNDS:=Rect2(-255.,-170.,1790.,1140.)
const MAIN=[
	[147,179],[205,170],[279,164],[350,159],[408,169],[452,180],[461,203],[480,219],[526,220],[550,192],
	[570,153],[620,139],[692,128],[761,136],[826,133],
	[882,143],[945,150],[1009,170],[1080,198],[1149,205],
	[1224,243],[1320,280],[1335,485],[1290,540],[1190,582],[1042,603],
	[922,602],[808,581],[740,576],[672,596],[590,619],
	[530,647],[460,677],[355,700],[287,700],[218,684],
	[140,659],[63,632],[-36,586],[-42,496],[48,458],[97,422],
	[116,374],[143,343],[192,327],[236,303],[260,285],
	[242,266],[225,243],[196,226],[178,205]]
# Top silhouettes follow the reference's wide mesas, not screen-facing walls.
const LEFT=[[157,-38],[252,-45],[350,-38],[438,-31],[497,-23],[527,14],[518,36],[505,65],[471,69],[442,68],[400,70],[363,67],[345,60],[267,66],[190,59]]
const CENTRE=[[507,-23],[578,-41],[647,-37],[725,-29],[772,13],[804,38],[797,68],[790,84],[750,90],[707,89],[653,84],[623,75],[593,68],[577,66],[550,41]]
const RIGHT=[[1005,62],[1030,48],[1084,38],[1148,40],[1210,50],[1320,60],[1360,99],[1320,123],[1240,126],[1208,119],[1170,126],[1138,118],[1090,118],[1050,111],[1019,104]]
const SHELF=[[51,156],[107,149],[166,160],[207,184],[216,212],[192,229],[153,234],[100,224],[61,207]]
# Lower foreground embankment underneath bushes. The island continues
# into the foreground, rather than becoming an ocean at the foot of the camera.
const FRONT_BANK=[[-95,525],[-30,548],[72,605],[160,650],[280,691],[428,688],[559,643],[686,596],[785,567],[936,586],[1085,568],[1230,517],[1400,498],[1470,830],[-120,860]]
const LOW_FLOOR:=-.60
const WATER_Y:=-.28
var camera:Camera3D
var paint:ShaderMaterial
var turf:ShaderMaterial
var mineral:ShaderMaterial
var water_mat:ShaderMaterial
var fall_mat:ShaderMaterial
var collision_bodies:Array[StaticBody3D]=[]
var terrain_polys:Array[Dictionary]=[]
var river_polys:Array[PackedVector2Array]=[]
var foliage_batch:=Geo.new()
var foliage_solids:=Geo.new()
var tiny_plants:=Geo.new()
var flowers:=Geo.new()
var crystal_solids:=Geo.new()
var branch_solids:=Geo.new()
var cloud_batch:=Geo.new()
var city_batch:=Geo.new()
var cliffs:=Geo.new()
var grass_edges:=Geo.new()
var rng:=RandomNumberGenerator.new()
var floor:StaticBody3D
var obstacles:Array[Vector3]=[]
var foam_nodes:Array[MeshInstance3D]=[]
var water_surfaces:Array[MeshInstance3D]=[]
var foam_origins:Array[Vector3]=[]
var falls:Array[MeshInstance3D]=[]
var foreground:Array[MeshInstance3D]=[] # actual models; no matte planes.
var terrain_surfaces:Array[MeshInstance3D]=[]

static func ground_point(p:Vector2,y:=0.)->Vector3:
	var d:Vector2=(p-VIEW*.5)*UNIT
	return Vector3(d.x,y,(d.y+(y-FOCUS.y)*C)/S)
static func far_point(p:Vector2,d:float)->Vector3:
	var offset:Vector2=(p-VIEW*.5)*UNIT
	return FOCUS+Vector3.RIGHT*offset.x-Vector3(0,C,-S)*offset.y+Vector3(0,S,C)*d
func _pts(source:Array,y:float)->PackedVector2Array:
	var pts:=PackedVector2Array()
	for p:Array in source:
		var v:=ground_point(Vector2(p[0],p[1]),y)
		pts.append(Vector2(v.x,v.z))
	return pts
func _shape(label:String,g:RefCounted,mat:Material,solid:=false)->MeshInstance3D:
	assert(g.verts.size()>2,label)
	var obj:=MeshInstance3D.new()
	obj.name=label;obj.mesh=g.mesh();obj.material_override=mat
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(obj)
	if solid:
		var body:=StaticBody3D.new();body.name=label+"Collision";body.collision_layer=1;body.collision_mask=0;add_child(body)
		var cs:=CollisionShape3D.new()
		var shape:=obj.mesh.create_trimesh_shape();shape.backface_collision=true
		cs.shape=shape;body.add_child(cs);collision_bodies.append(body)
		obj.set_meta("collision_body",body.get_path())
	return obj
func _top_geo(poly:PackedVector2Array,y:float)->RefCounted:
	var g:=Geo.new()
	for p:Vector2 in poly:g.vertex(Vector3(p.x,y,p.y),Color.WHITE,Vector2.ZERO,Vector3.UP)
	var ids:=Geometry2D.triangulate_polygon(poly)
	assert(ids.size()>0)
	for i in range(0,ids.size(),3):
		var a:=ids[i];var b:=ids[i+1];var c:=ids[i+2]
		if (g.verts[b]-g.verts[a]).cross(g.verts[c]-g.verts[a]).y<0.:g.tri(a,c,b)
		else:g.tri(a,b,c)
	return g
func _plateau(label:String,source:Array,height:float,bottom:float):
	var poly:=_pts(source,height)
	terrain_polys.append({"poly":poly,"y":height})
	var top:=_shape(label+"Grass",_top_geo(poly,height),turf,true)
	terrain_surfaces.append(top)
	if label=="MainMeadow":floor=collision_bodies.back()
	# The top and cliff use the exact same perimeter; no gap and no
	# separate approximate 2D hitbox. Vertical faces are individually
	# shaped, shaded bands of rock with chamfer-like changes of direction.
	var side_geo:=Geo.new()
	var orient:=0.
	for i in poly.size():orient+=poly[i].cross(poly[(i+1)%poly.size()])
	for i in poly.size():
		var a:=poly[i];var b:=poly[(i+1)%poly.size()]
		var e:=b-a;var length:=e.length()
		var outward:=Vector2(e.y,-e.x).normalized()*signf(orient)
		var n:=maxi(1,ceili(length/.43))
		for k in n:
			var t0:=float(k)/n;var t1:=float(k+1)/n
			var x0:=a.lerp(b,t0);var x1:=a.lerp(b,t1)
			var col:=_rock(i,k)
			var mid_y0:=lerpf(height,bottom,.45+.12*sin(x0.x*3.1+x0.y*1.7))
			var mid_y1:=lerpf(height,bottom,.45+.12*sin(x1.x*3.1+x1.y*1.7))
			var inset0:=x0
			var inset1:=x1
			var v0:=Vector3(x0.x,height,x0.y);var v1:=Vector3(x1.x,height,x1.y)
			var v2:=Vector3(inset1.x,mid_y1,inset1.y);var v3:=Vector3(inset0.x,mid_y0,inset0.y)
			var v4:=Vector3(x1.x,bottom,x1.y);var v5:=Vector3(x0.x,bottom,x0.y)
			# Faceted basalt: each pillar has a subtly angled centre seam
			# and a real protruding middle ridge; neighbouring endpoints
			# remain welded, so no yellow hairline gaps in the cliffs.
			var turn:=.38+.20*sin(i*1.7+k*2.7)
			var midx:=x0.lerp(x1,turn)+outward*(.02+.035*absf(sin(i+k*1.8)))
			var vm:=Vector3(midx.x,(mid_y0+mid_y1)*.5+.03*sin(i+k),midx.y)
			var vt:=v0.lerp(v1,turn)
			var vb:=v5.lerp(v4,1.-turn*.85)
			_rock_quad(side_geo,v0,vt,vm,v3,col.lightened(.045),outward)
			_rock_quad(side_geo,vt,v1,v2,vm,col.darkened(.06),outward)
			_rock_quad(side_geo,v3,vm,vb,v5,col.darkened(.13),outward)
			_rock_quad(side_geo,vm,v2,v4,vb,col.darkened(.19),outward)
			# Fine irregular turf skirt at the true upper edge.
			var edge_col:=Color("#cadd1b");edge_col.a=.12
			var skirt0:=v0+Vector3(outward.x*.006,-.025-.025*absf(sin(x0.x*6.)),outward.y*.006)
			var skirt1:=v1+Vector3(outward.x*.006,-.025-.025*absf(sin(x1.x*6.)),outward.y*.006)
			var skirtm:=vt+Vector3(outward.x*.007,-.06-.025*absf(sin(i*3.+k)),outward.y*.007)
			_rock_quad(cliffs,v0,vt,skirtm,skirt0,edge_col,outward)
			_rock_quad(cliffs,vt,v1,skirt1,skirtm,edge_col,outward)
			# A narrow actual rock ridge on selected seams, not lines drawn
			# across the grass or random black borders on every polygon.
			if k%3==0:
				var seam:=Vector2(x0.x,x0.y)+outward*.039
				var next:=seam+e.normalized()*.014
				_rock_quad(cliffs,Vector3(seam.x,height-.08,seam.y),Vector3(next.x,height-.10,next.y),Vector3(next.x,bottom+.04,next.y),Vector3(seam.x,bottom+.04,seam.y),Color("#672797"),outward)
			# Tiny grass tufts on the same perimeter, projecting toward sky.
			var p:=a.lerp(b,(t0+t1)*.5)-outward*.017
			if k%2==0:_tuft(grass_edges,Vector3(p.x,height+.005,p.y),.11,.050,Color("#d2df17"),float(i+k)*1.8)
	var side_mesh:=_shape(label+"TerraceCliff",side_geo,mineral,true)
	terrain_surfaces.append(side_mesh)
func _rock(i:int,j:int)->Color:
	var palette:Array[Color]=[Color("#8334b5"),Color("#983fbd"),Color("#7336a8"),Color("#a746c7"),Color("#8036b8"),Color("#73349f")]
	var c:=palette[(i*3+j)%palette.size()]
	c.a=.58
	return c
func _rock_quad(g:RefCounted,a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,out:Vector2):
	var normal:Vector3=(b-a).cross(c-a)
	if Vector2(normal.x,normal.z).dot(out)>0.:g.quad(a,b,c,d,color,Vector2.ZERO)
	else:g.quad(a,d,c,b,color,Vector2.ZERO)
func height_at(p:Vector2,fallback:=LOW_FLOOR)->float:
	var y:=fallback
	for surface:Dictionary in terrain_polys:
		if Geometry2D.is_point_in_polygon(p,surface.poly):y=maxf(y,float(surface.y))
	return y
func _point(p:Vector2,height:=0.)->Vector3:
	return ground_point(p,height)
func _lowland():
	# A continuous lower island supports actual falls from the banks.
	# Water occupies an independent real depth over this solid basin.
	var bounds:=_pts([[-160,162],[-70,108],[260,67],[480,63],[600,88],[728,103],[865,113],[976,120],[1080,91],[1435,106],[1490,730],[1180,830],[30,840],[-175,725]],LOW_FLOOR)
	var low:=_shape("BasinBed",_top_geo(bounds,LOW_FLOOR),paint,true)
	var base:=ShaderMaterial.new();base.shader=Cloth
	# Paint the basin bed a dark, underwater teal using actual vertex color.
	var bed:=_top_geo(bounds,LOW_FLOOR)
	for i in bed.colors.size():bed.colors[i]=Color("#206d82")
	low.mesh=bed.mesh()
	# Shaped lower water regions. Their flat surface is not the collision;
	# the bed is, allowing feet to submerge and a real shore/fall transition.
	var water_poly:=bounds
	river_polys.append(water_poly)
	var obj:=_shape("BasinWaterSurface",_top_geo(water_poly,WATER_Y),water_mat)
	water_surfaces.append(obj)
func in_water(v:Vector3)->bool:
	if v.y>WATER_Y+.10:return false
	var p:=Vector2(v.x,v.z)
	if height_at(p)>WATER_Y+.03:return false
	for poly:PackedVector2Array in river_polys:
		if Geometry2D.is_point_in_polygon(p,poly):return true
	return false
func _waterfall(label:String,top_center:Vector3,width:float,down_z:float,height:float):
	var geo:=Geo.new()
	# A single continuous, curved 3D ribbon rolls across the crest and
	# flows into the lower water, unaffected by character depth/position.
	const ROWS:=28
	const COLS:=14
	for j in range(ROWS+1):
		var t:=float(j)/ROWS
		var forward:=lerpf(-.18,down_z,t)
		var y:=lerpf(top_center.y+.025,height+.006,smoothstep(.24,.91,t))
		for k in range(COLS+1):
			var u:=float(k)/COLS
			var width_bend:=width*(.88+.20*smoothstep(.60,1.,t))
			var side_edge:=sin(PI*u)
			var v:=Vector3(top_center.x+(u-.5)*width_bend,y+.024*sin(TAU*u*2.)*side_edge*sin(PI*t),top_center.z+forward+.055*sin(PI*t)*side_edge)
			geo.vertex(v,Color.WHITE,Vector2(u,t))
			if j and k:
				var i:=geo.verts.size()-1
				geo.tri(i,i-COLS-1,i-1);geo.tri(i-1,i-COLS-1,i-COLS-2)
	var fall:=_shape(label,geo,fall_mat)
	falls.append(fall)
	var foam:=Geo.new()
	for j in 17:
		var x:float=top_center.x+width*rng.randf_range(-.55,.55)
		var z:float=top_center.z+down_z+rng.randf_range(-.17,.23)
		var r:=rng.randf_range(.065,.14)
		foam.lobe(Vector3(x,height+.025,z),Vector3(r,.065,r*.74),Color("#defbff"),Vector2.ZERO,5,float(j),12,6)
	var node:=_shape(label+"Foam",foam,paint)
	foam_nodes.append(node);foam_origins.append(node.position)
func _tuft(g:RefCounted,p:Vector3,height:float,width:float,col:Color,angle:float):
	for j in 3:
		var a:=angle+float(j-1)*.78
		var dir:=Vector3(cos(a),0.,sin(a))
		var tip:=p+dir*height*.68+Vector3.UP*height*(.84+.16*float(j==1))
		g.leaf(p,tip,width*(1. if j==1 else .78),col,Vector2.ZERO)
func _daisy(p:Vector3,s:float,pink:bool):
	var color:=Color("#fa9bef" if pink else "#fffdf1")
	var core:=Color("#f5e63c")
	flowers.branch(p,p+Vector3.UP*(.24*s),.014*s,.011*s,[Color("#648e2b")],5)
	for j in 2:
		var a:=float(j)*PI+rng.randf_range(-.25,.25)
		var dir:=Vector3(cos(a),0.,sin(a))
		flowers.leaf(p+Vector3.UP*.04*s,p+dir*.15*s+Vector3.UP*.14*s,.055*s,Color("#79b83a"),Vector2(.40,1.))
	var c:=p+Vector3.UP*.26*s
	var normal:Vector3=Vector3(0.,.9,.45).normalized()
	var tangent:=Vector3.RIGHT
	var bitangent:=normal.cross(tangent)
	for j in 5:
		var angle:=TAU*float(j)/5.
		var dir:Vector3=tangent*cos(angle)+bitangent*sin(angle)
		flowers.lobe(c+dir*.090*s,Vector3(.078,.055,.073)*s,color,Vector2(.18,1.),5,float(j),12,6)
	flowers.lobe(c+normal*.025*s,Vector3(.060,.046,.060)*s,core,Vector2(.0,1.),5,0.,12,6)
func _flower_patch(pix:Vector2,count:int,size:float,pink:bool,height:=0.):
	var p:=_point(pix,height)
	for i in count:
		var a:=rng.randf_range(0.,TAU);var r:=rng.randf_range(0.,size*.40)
		var v:=p+Vector3(cos(a)*r,0.,sin(a)*r)
		if absf(height_at(Vector2(v.x,v.z))-height)<.15:_daisy(v,rng.randf_range(.92,1.28)*size,pink)
func _crystals(pixel:Vector2,height:float,size:float):
	var p:=_point(pixel,height)
	for i in 4:
		var off:=Vector3(float(i-1)*.17*size,0.,sin(float(i)*2.)*.10*size)
		var h:=size*(.84 if i==1 else .40+.12*sin(float(i)*1.6))
		var rad:=size*(.15 if i==1 else .105)
		crystal_solids.crystal(p+off,rad,h,Vector3(float(i-1)*.18,0.,.09*sin(float(i))),float(i)*.45)
	obstacles.append(p)
func _bush(p:Vector3,size:float,front:bool):
	# A cluster of broad, interlocking botanical silhouettes. Only the
	# thick body is solid; individual bright leaves are separate 3D shapes.
	var dark:=Color("#07556a" if front else "#176958");dark.a=.40
	var mid:=Color("#34804e" if front else "#4b9651");mid.a=.38
	var light:=Color("#84b72c");light.a=.28
	var shape_variant:=rng.randf()
	var stride:=rng.randf_range(.85,1.14)
	var loft:=rng.randf_range(.88,1.18)
	if shape_variant<.28:
		dark=Color("#044665");dark.a=.36
		mid=Color("#236e69");mid.a=.34
	elif shape_variant>.65:
		mid=Color("#4a904b");mid.a=.36
	var base:=Geo.new()
	base.lobe(p+Vector3.UP*.20*size,Vector3(.43*stride,.34*loft,.40)*size,dark,Vector2(.95,1.),7,rng.randf_range(0.,TAU),40,13)
	base.lobe(p+Vector3(-.25,.28,.03)*size,Vector3(.30*stride,.29*loft,.29)*size,mid,Vector2(.77,1.),6,rng.randf_range(0.,TAU),36,12)
	base.lobe(p+Vector3(.24,.25,-.06)*size,Vector3(.28*stride,.24*loft,.31)*size,mid.darkened(.15),Vector2(.75,1.),7,rng.randf_range(0.,TAU),36,12)
	base.lobe(p+Vector3(.02,.43,.01)*size,Vector3(.30*stride,.24*loft,.27)*size,mid.lightened(.13),Vector2(.82,1.),6,rng.randf_range(0.,TAU),36,12)
	foliage_solids.append_surface(base)
	# Broad bright sprigs, each with a genuine curved, pointed leaf volume.
	for j in 5:
		var a:=float(j)*TAU/5.+rng.randf_range(-.22,.22)
		var dir:=Vector3(cos(a),0.,sin(a))
		var root:=p+Vector3.UP*.16*size+dir*.28*size
		var reach:=.31+.17*rng.randf()
		var tip:=root+dir*reach*size+Vector3.UP*(.38+.20*rng.randf())*size
		foliage_batch.leaf(root,tip,.16*size,light if j%2==0 else Color("#a7c727"),Vector2(.74,1.))
	obstacles.append(p)
func _tree():
	var base:=_point(Vector2(75,414),0.)
	base.y=height_at(Vector2(base.x,base.z))
	var trunk_color:Array=[Color("#d9679e"),Color("#c04a89"),Color("#9d3e87"),Color("#ef86ad"),Color("#b84f8e"),Color("#d9679e")]
	# Authored split fork with a root flare, bent trunk and branches all
	# solid where Luna could reach them, without copying the ground.
	var joint:=base+Vector3(.15,1.27,-.04)
	var fork:=joint+Vector3(.31,1.19,-.10)
	branch_solids.branch(base-Vector3.UP*.10,joint,.43,.27,trunk_color,9,-.15)
	branch_solids.branch(joint,fork,.27,.20,trunk_color,9,.08)
	var ends:Array[Vector3]=[
		fork+Vector3(-.94,.97,.02),fork+Vector3(.83,.93,-.20),
		fork+Vector3(.10,1.40,.10),joint+Vector3(-.91,1.36,-.05),
		fork+Vector3(.92,.56,.31)]
	for i in ends.size():
		var end:Vector3=ends[i]
		branch_solids.branch(fork if i!=3 else joint,end,.14,.065,trunk_color,8,float(i)*.5)
	var leaf_palette:Array[Color]=[Color("#07586a"),Color("#236f65"),Color("#448e48"),Color("#82b632"),Color("#bad324"),Color("#cfdf27")]
	# Broad crown in multiple depths, with large scalloped lobes, not
	# a curtain of pixels. Branch tips actually disappear into foliage.
	for i in leaf_palette.size():leaf_palette[i].a=.33
	for i in ends.size():
		var center:Vector3=ends[i]+Vector3.UP*.22
		var s:=1.0+(.20 if i==2 else .0)
		foliage_batch.lobe(center-Vector3.UP*.05,Vector3(.96,.54,.81)*s,leaf_palette[i%2],Vector2(.96,1.),7,float(i)*1.3,48,18)
		foliage_batch.lobe(center+Vector3(-.14,.28,.12),Vector3(.79,.42,.71)*s,leaf_palette[2+i%2],Vector2(.91,1.),6,float(i)*1.1,44,16)
		foliage_batch.lobe(center+Vector3(.10,.52,.05),Vector3(.65,.32,.61)*s,leaf_palette[4+i%2],Vector2(.94,1.),7,float(i)*1.7,44,16)
	# Smaller overlapping broad crown lobes break the uniform rim into
	# authored rounded silhouettes, keeping the trunk and main crown intact.
	for i in 8:
		var a:=TAU*float(i)/8.
		var center:=fork+Vector3(cos(a)*1.01,1.0+.14*sin(a*2.),sin(a)*.58)
		var c:Color=leaf_palette[3+i%3]
		foliage_batch.lobe(center,Vector3(.47,.35,.48),c,Vector2(.94,1.),5,a,36,13)
	obstacles.append(base)
func _right_tree():
	var base:=_point(Vector2(1330,359),0.)
	base.y=height_at(Vector2(base.x,base.z))
	var fork:=base+Vector3(-.25,1.58,-.12)
	var bark:Array=[Color("#b75085"),Color("#e47fa6"),Color("#9c427f"),Color("#bf548a")]
	branch_solids.branch(base,fork,.27,.16,bark,9)
	for i in 4:
		var a:=TAU*float(i)/4.
		var end:=fork+Vector3(cos(a)*.56,.63+.15*sin(a),sin(a)*.43)
		branch_solids.branch(fork,end,.11,.06,bark,8)
		var lower:Color=Color("#176859");lower.a=.40
		var upper:Color=Color("#84b63a");upper.a=.33
		foliage_batch.lobe(end,Vector3(.66,.49,.59),lower,Vector2(.94,1.),6,a,36,13)
		foliage_batch.lobe(end+Vector3(-.12,.28,.05),Vector3(.56,.36,.53),upper,Vector2(.92,1.),6,a*.8,36,13)
	obstacles.append(base)
func _sky():
	# Sculpted distant clouds and floating city form an actual distant
	# world, while the world clear color supplies only the blue sky.
	var cloud_pal:Array[Color]=[Color("#d9b7f7"),Color("#f4c9f8"),Color("#fed9fa")]
	for row in 3:
		for i in 25:
			var p:=far_point(Vector2(-150.+float(i)*64.,-75.+float(row)*56.+16.*sin(i*1.7)), -19.-float(row)*2.)
			var h:=.45+.22*sin(float(i)*1.8+row)
			cloud_batch.lobe(p,Vector3(.62,h,.33),cloud_pal[(i+row)%3],Vector2.ZERO,6,float(i),22,9)
	# distant mountain range in soft blue / violet, actual triangular peaks
	for i in 18:
		var p:=far_point(Vector2(-170.+i*91.,102.+12.*sin(float(i))),-17.)
		var h:=.57+.32*sin(float(i)*1.9)
		var c:=Color("#858de6").lerp(Color("#b5a2ee"),float(i%3)/2.)
		var a:=p+Vector3(-.86,-.22,.26);var b:=p+Vector3(.86,-.22,.26);var tip:=p+Vector3(-.08,h,-.14)
		var back:=p+Vector3(0.,-.20,-.70)
		cloud_batch.face(a,b,tip,c);cloud_batch.face(b,back,tip,c.darkened(.12));cloud_batch.face(back,a,tip,c)
	var city:=far_point(Vector2(963,54),-16.)
	# Floating violet rock island, tower cluster, gold/pink faceted
	# roof accents and a turquoise orbital ring. Every part is spatial.
	var top:=city+Vector3.UP*.07
	var tip:=city-Vector3.UP*.48
	for i in 8:
		var a:=TAU*i/8.;var b:=TAU*(i+1)/8.
		var p:=top+Vector3(cos(a)*.58,0.,sin(a)*.29)
		var q:=top+Vector3(cos(b)*.58,0.,sin(b)*.29)
		city_batch.face(p,tip,q,Color("#a74ce9").darkened(.065*(i%3)),Vector2(.84,0.))
	city_batch.branch(top,top+Vector3.UP*.15,.27,.25,[Color("#af56e6"),Color("#e591ff")],4,.78)
	for i in 6:
		var off:=Vector3((i-2.5)*.15,.04,.08*sin(i*2.))
		var h:=.19+.30*(1.-absf(float(i)-2.5)/3.)
		var c:=Color("#e48bff" if i%2==0 else "#b754e8")
		city_batch.branch(top+off,top+off+Vector3.UP*h,.080,.072,[c,c.darkened(.17)],4,.78)
		city_batch.branch(top+off+Vector3.UP*h,top+off+Vector3.UP*(h+.12),.085,.008,[Color("#f6c6ff"),Color("#a748d8")],4,.78)
	# Long ring segments are real narrow tubes following an ellipse.
	for i in 64:
		var a:=TAU*i/64.;var b:=TAU*(i+1)/64.
		var p:=city+Vector3(cos(a)*.85,.15,sin(a)*.51)
		var q:=city+Vector3(cos(b)*.85,.15,sin(b)*.51)
		city_batch.branch(p,q,.021,.021,[Color("#c4fbfa")],6)
func setup(cam:Camera3D):
	camera=cam;rng.seed=460719
	paint=ShaderMaterial.new();paint.shader=Cloth
	var lines:=ShaderMaterial.new();lines.shader=Ink;paint.next_pass=lines
	turf=ShaderMaterial.new();turf.shader=Turf;turf.set_shader_parameter("turf_swatch",preload("res://art/turf-swatch.webp"))
	mineral=ShaderMaterial.new();mineral.shader=Rock;mineral.set_shader_parameter("rock_swatch",preload("res://art/rock-swatch.webp"))
	water_mat=ShaderMaterial.new();water_mat.shader=Water
	fall_mat=ShaderMaterial.new();fall_mat.shader=Water;fall_mat.set_shader_parameter("waterfall",true);fall_mat.set_shader_parameter("fall_swatch",preload("res://art/fall-swatch.webp"))
	_lowland()
	_plateau("ForegroundBank",FRONT_BANK,-.15,LOW_FLOOR)
	_plateau("MainMeadow",MAIN,0.,LOW_FLOOR)
	_plateau("LeftShelf",SHELF,.46,LOW_FLOOR)
	_plateau("Left",LEFT,1.29,LOW_FLOOR)
	_plateau("Centre",CENTRE,1.15,LOW_FLOOR)
	_plateau("Right",RIGHT,1.06,LOW_FLOOR)
	# Waterfalls are computed from the actual terrace edge coordinates.
	var far_top:=_point(Vector2(493,67),1.29)
	_waterfall("UpperWaterfall",far_top,.79,.43,WATER_Y)
	var near_top:=_point(Vector2(173,232),.46)
	_waterfall("LowerWaterfall",near_top,.76,.53,WATER_Y)
	# Decorate the same spatial turf mesh. Dense foreground groupings
	# repeat reference positions rather than projecting the screen mask.
	_tree()
	_right_tree()
	for p:Array in [[44,418,1.30],[123,449,.88],[748,621,1.25],[810,642,1.38],[1120,518,.94],[1220,474,1.20],[1260,573,1.36],[-15,580,1.45],[45,615,1.32],[122,650,1.25],[220,697,1.35],[927,665,1.42],[1040,637,1.37],[1150,660,1.65],[1290,673,1.55],[1350,420,1.4],[75,695,1.32],[306,725,1.25],[420,744,1.42],[505,729,1.22],[680,687,1.25],[850,695,1.38],[1000,725,1.32],[1190,728,1.4],[1270,385,.85],[1175,537,.94],[1085,592,1.08]]:
		var v:=_point(Vector2(p[0],p[1]),0.)
		v.y=height_at(Vector2(v.x,v.z))
		_bush(v,float(p[2]),true)
	for p:Array in [[360,25,1.29,.62],[465,33,1.29,.60],[595,22,1.15,.66],[766,46,1.15,.64],[1085,76,1.06,.63],[1212,73,1.06,.62],[818,124,0.,.56],[915,138,0.,.60],[1080,178,0.,.60],[255,174,0.,.53],[298,185,0.,.47],[398,184,0.,.43],[588,177,0.,.46],[818,160,0.,.48],[1021,197,0.,.42],[1168,232,0.,.39]]:
		var v:=_point(Vector2(p[0],p[1]),float(p[2]))
		if absf(height_at(Vector2(v.x,v.z))-float(p[2]))<.1:_bush(v,float(p[3]),false)
	for p:Array in [[52,419,0.,1.26],[660,152,0.,.73],[315,161,0.,.56],[1083,192,0.,.60],[1196,540,0.,1.73],[760,700,0.,1.58],[595,719,0.,1.79],[487,24,1.29,.63]]:
		var w:=_point(Vector2(p[0],p[1]),float(p[2]))
		var h:=height_at(Vector2(w.x,w.z))
		w.y=h
		var pp:Vector2=camera.unproject_position(w)
		_crystals(pp,h,float(p[3]))
	# Flowers match the warm accent placement in the reference, with
	# smaller meadow daisies and pink clumps distributed at ground level.
	for p:Array in [[170,411,4,.65,true],[344,191,5,.65,true],[496,213,6,.68,true],[732,145,5,.51,true],[1117,229,4,.70,true],[1170,370,4,.58,true],[145,566,5,.73,true],[454,555,6,.66,false],[704,431,5,.48,false],[791,371,5,.45,false],[1078,311,5,.56,false],[324,272,4,.42,false],[471,283,3,.43,false],[360,622,4,.53,false],[54,499,4,.45,false],[1070,590,4,.62,true],[974,171,3,.42,false]]:
		_flower_patch(Vector2(p[0],p[1]),int(p[2]),float(p[3]),bool(p[4]))
	for i in 140:
		var px:=Vector2(rng.randf_range(90.,1270.),rng.randf_range(137.,690.))
		var p:=_point(px,0.)
		if height_at(Vector2(p.x,p.z))!=0.:continue
		var s:=rng.randf_range(.095,.16)
		var c:=Color("#dce82a" if i%3==0 else "#bbd426");c.a=.20
		_tuft(tiny_plants,p+Vector3.UP*.007,s,rng.randf_range(.045,.075),c,rng.randf_range(0.,TAU))
	# Keep geometry batches efficient; exact large obstacle collision
	# triangles share the same source mesh as the visible sculptures.
	foreground.append(_shape("TreeTrunk",branch_solids,paint,true))
	foreground.append(_shape("DenseShrubs",foliage_solids,paint,true))
	foreground.append(_shape("MineralClusters",crystal_solids,paint,true))
	foreground.append(_shape("LeavesAndCanopy",foliage_batch,paint))
	_shape("RockSeams",cliffs,paint)
	_shape("GrassEdge",grass_edges,paint)
	_shape("MeadowGrass",tiny_plants,paint)
	_shape("MeadowFlowers",flowers,paint)
	_sky()
	_shape("DistantSkySculptures",cloud_batch,paint)
	_shape("FloatingCity",city_batch,paint)
func animate(time:float):
	water_mat.set_shader_parameter("time",time)
	fall_mat.set_shader_parameter("time",time)
	for i in foam_nodes.size():
		var node:MeshInstance3D=foam_nodes[i]
		node.position=foam_origins[i]+Vector3(0.,sin(time*2.3+float(i))*.017,sin(time*1.9+float(i))*.020)
