extends Node3D
## Cosmetic reactions for Earth/Water/Flora jump stances. Follow the actual
## takeoff support and present terrain contact; never create physics bodies,
## persistent terrain, damage, movement, or a new spell cast.
const ART_SHADER=preload("res://mechanics/triad_jump_surface_3d.gdshader")
const INK_SHADER=preload("res://mechanics/triad_jump_ink_3d.gdshader")
const EARTH=[Color("#ffb338"),Color("#ffe69c"),Color("#f28231"),Color("#db5835"),Color("#ff9237"),Color("#9b384a")]
const FLORA=[Color("#15926d"),Color("#52bf66"),Color("#97db4f"),Color("#c3f77e"),Color("#16636c")]
const WATER=[Color("#23dbea"),Color("#62ebff"),Color("#baeafa"),Color("#486fda")]
static var rocks:Array[Mesh]=[]
static var leaf_mesh:Mesh
static var stem_mesh:Mesh
static var plume_mesh:Mesh
static var geyser_mesh:Mesh
static var ripple_mesh:TorusMesh
static var droplet_mesh:SphereMesh
var world:Node3D
var kind:=-1
var landing:=false
var age:=0.
var duration:=0.
var size_value:=1.
var stage_id:=0
var reset_id:=0
var ground:=Vector3.ZERO
var parts:Array[Dictionary]=[]
var plants:Array[Dictionary]=[]
var drawable:=false
func start(element:int,at:Vector3,s:float,owner:Node3D,is_landing:bool):
	if element not in [13,14,15]:queue_free();return
	world=owner;kind=element;landing=is_landing;size_value=clampf(s,.55,1.55)
	ground=_support(at)
	if not ground.is_finite():queue_free();return
	global_position=ground;stage_id=world.stage.get_instance_id();reset_id=world.reset_count
	duration=([.66,.59,.78][kind-13] if landing else .52)
	name=("TriadLanding" if landing else "TriadAscent")+str(kind)
	add_to_group("triad_landing_fx" if landing else "triad_ascent_fx")
	_build_meshes()
	match kind:
		13:_setup_earth()
		14:_setup_water()
		15:_setup_flora()
	_update()
func _support(at:Vector3)->Vector3:
	var q:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.43*size_value,at-Vector3.UP*.43*size_value,1)
	var hit:=get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y<.56:return Vector3.INF
	return hit.position+Vector3.UP*.014
func _floor(offset:Vector3)->Vector3:
	var point:=_support(ground+offset)
	return point-ground if point.is_finite() else Vector3.INF
func _physics_process(real_dt:float):
	if not is_instance_valid(world) or world.stage.get_instance_id()!=stage_id or world.reset_count!=reset_id:
		queue_free();return
	if not landing and (world.magic_jump_kind!=kind or not world.gameplay.magic_held or world.gameplay.active_tool!="wand" or world.gameplay.spell!=kind):
		queue_free();return
	# Effects attached to Luna keep the exempt Luna clock, not the
	# globally accelerated world's pacing.
	age+=world.gameplay.world_clock.luna_delta(real_dt)
	if age>=duration:queue_free();return
	_update()
func _direction(a:float)->Vector3:return Vector3(cos(a),0.,sin(a))
func _material(art_kind:int,color:Color,density:=.76)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=ART_SHADER
	mat.set_shader_parameter("kind",art_kind);mat.set_shader_parameter("tint",color);mat.set_shader_parameter("water_density",density)
	if art_kind in [13,15]:
		var outline:=ShaderMaterial.new();outline.shader=INK_SHADER
		outline.set_shader_parameter("ink",Vector3(.28,.15,.13) if art_kind==13 else Vector3(.15,.30,.18));mat.next_pass=outline
	return mat
func _node(parent:Node3D,mesh:Mesh,color:Color,art_kind:int,density:=.76)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=mesh
	n.material_override=_material(art_kind,color,density);n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n);return n
func _paint(n:MeshInstance3D,presence:float):
	n.visible=presence>.015
	n.material_override.set_shader_parameter("presence",clampf(presence,0.,1.))
	if kind==14:n.material_override.set_shader_parameter("flow_phase",age*3.0)
	if is_instance_valid(n.material_override.next_pass):n.material_override.next_pass.set_shader_parameter("presence",clampf(presence,0.,1.))
func _piece(mesh:Mesh,color:Color,art_kind:int,label:String,i:int,angle:float,density:=.76)->Dictionary:
	var n:=_node(self,mesh,color,art_kind,density)
	n.name=label+str(i)
	var row:Dictionary={"node":n,"i":i,"angle":angle,"label":label}
	parts.append(row);return row
func _build_meshes():
	if rocks.is_empty():
		for i in 4:rocks.append(_rock(i))
	if not is_instance_valid(leaf_mesh):leaf_mesh=_leaf()
	if not is_instance_valid(stem_mesh):stem_mesh=_tube([Vector3.ZERO,Vector3(.022,.24,0.),Vector3(.070,.52,.025),Vector3(.12,.77,.046),Vector3(.14,1.,.04)],[.085,.080,.061,.037,.006],8)
	if not is_instance_valid(plume_mesh):plume_mesh=_tube([Vector3.ZERO,Vector3(.04,.14,0.),Vector3(.12,.33,.02),Vector3(.24,.56,.035),Vector3(.36,.77,.02),Vector3(.43,.91,.01),Vector3(.45,1.,0.)],[.46,.53,.49,.40,.30,.21,.03],20)
	if not is_instance_valid(geyser_mesh):geyser_mesh=_tube([Vector3.ZERO,Vector3(-.015,.09,0.),Vector3(.020,.22,.022),Vector3(-.016,.40,.01),Vector3(.025,.60,-.03),Vector3(.04,.79,.02),Vector3(.035,.91,.01),Vector3(.015,.98,.004),Vector3(.02,1.,0.)],[.62,.69,.63,.53,.42,.34,.23,.12,.02],28)
	if not is_instance_valid(ripple_mesh):
		ripple_mesh=TorusMesh.new();ripple_mesh.inner_radius=.77;ripple_mesh.outer_radius=1.;ripple_mesh.rings=40;ripple_mesh.ring_segments=12
	if not is_instance_valid(droplet_mesh):
		droplet_mesh=SphereMesh.new();droplet_mesh.radius=1.;droplet_mesh.height=2.;droplet_mesh.radial_segments=24;droplet_mesh.rings=14
static func _tri(mesh:ImmediateMesh,a:Vector3,b:Vector3,c:Vector3,n:Vector3,col:Color):
	var q:=b;var r:=c
	if (c-a).cross(b-a).dot(n)<0.:q=c;r=b
	for p in [a,q,r]:
		mesh.surface_set_normal(n);mesh.surface_set_color(col);mesh.surface_add_vertex(p)
static func _rock(seed:int)->ImmediateMesh:
	# Quiet chamfered facets, irregular shoulder and leaning crystal point.
	var m:=ImmediateMesh.new();m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:Array[PackedVector3Array]=[]
	for j in 4:
		var r:=PackedVector3Array()
		for i in 7:
			var a:=TAU*float(i)/7.+seed*.3
			var radius:float=[.66,1.,.82,.21][j]*(1.+.11*sin(i*2.39+seed*3.1))
			var y:float=[-.51,-.14,.28,.63][j]+.047*sin(i*2.61+seed+j)
			r.append(Vector3(cos(a)*radius*.5+y*.16,y,sin(a)*radius*.5))
		rings.append(r)
	for j in 3:
		for i in 7:
			var k:=(i+1)%7
			var a:Vector3=rings[j][i];var b:Vector3=rings[j][k];var c:Vector3=rings[j+1][i];var d:Vector3=rings[j+1][k]
			var n:=Vector3(a.x+b.x,0.,a.z+b.z).normalized();n=(n+Vector3.UP*([-.28,.12,.65][j] as float)).normalized()
			var ink:=Color.WHITE.lerp(Color("#f3d9aa"),.15+.18*sin(float(i)*2.1+j))
			_tri(m,a,b,c,n,ink);_tri(m,b,d,c,n,ink)
	for i in 7:
		var k:=(i+1)%7
		_tri(m,Vector3(0.,-.45,0.),rings[0][i],rings[0][k],Vector3.DOWN,Color("#c47a37"))
		_tri(m,Vector3(.105,.69,0.),rings[3][i],rings[3][k],Vector3.UP,Color.WHITE)
	m.surface_end();return m
static func _tube(points:Array,radii:Array,slices:int)->ImmediateMesh:
	var m:=ImmediateMesh.new();m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:Array[PackedVector3Array]=[];var normals:Array[PackedVector3Array]=[]
	for i in points.size():
		var axis:Vector3=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var x:=axis.cross(Vector3.FORWARD).normalized();if x.is_zero_approx():x=Vector3.RIGHT
		var y:=axis.cross(x).normalized()
		var ps:=PackedVector3Array();var ns:=PackedVector3Array()
		for j in slices:
			var a:=float(j)*TAU/slices;var n:=x*cos(a)+y*sin(a)
			ps.append(points[i]+n*float(radii[i]));ns.append(n)
		rings.append(ps);normals.append(ns)
	for i in points.size()-1:
		for j in slices:
			var k:=(j+1)%slices
			var n:Vector3=(normals[i][j]+normals[i][k]).normalized()
			_tri(m,rings[i][j],rings[i][k],rings[i+1][j],n,Color.WHITE)
			_tri(m,rings[i][k],rings[i+1][k],rings[i+1][j],n,Color.WHITE)
	for i in [0,points.size()-1]:
		var n:Vector3=(points[0]-points[1]).normalized() if i==0 else(points[-1]-points[-2]).normalized()
		for j in slices:_tri(m,points[i],rings[i][j],rings[i][(j+1)%slices],n,Color.WHITE)
	m.surface_end();return m
static func _leaf()->ImmediateMesh:
	# Curved leaf with a genuine raised spine and thickness, not a quad.
	var m:=ImmediateMesh.new();m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline:=PackedVector3Array()
	for i in 16:
		var a:=float(i)*TAU/16.;var t:=(1.-cos(a))*.5
		outline.append(Vector3(sin(a)*sin(PI*t)*.38,t,.06*sin(PI*t)))
	var top:=Vector3(0.,.47,.18);var bottom:=Vector3(0.,.46,-.035)
	for i in 16:
		var j:=(i+1)%16
		var color:=Color.WHITE if i<8 else Color("#dfe9c7")
		var n:=Vector3((outline[i].x+outline[j].x)*1.5,0.,1.).normalized()
		_tri(m,top,outline[i],outline[j],n,color)
		_tri(m,bottom,outline[j],outline[i],Vector3.FORWARD,Color("#b9d1b3"))
	_tri(m,Vector3(-.013,.11,.041),Vector3(.013,.11,.041),Vector3(.022,.48,.185),Vector3.BACK,Color("#efffc9"))
	_tri(m,Vector3(-.013,.11,.041),Vector3(.022,.48,.185),Vector3(-.022,.48,.185),Vector3.BACK,Color("#efffc9"))
	_tri(m,Vector3(-.022,.48,.185),Vector3(.022,.48,.185),Vector3(0.,.90,.047),Vector3.BACK,Color("#eaf5c3"))
	m.surface_end();return m
func _setup_earth():
	var count:=12 if landing else 9
	for i in count:
		var a:=float(i)*TAU/count+.16*sin(i*2.399)
		_piece(rocks[i%4],EARTH[(i*3)%EARTH.size()],13,"Stone",i,a)
	if landing:
		for i in 6:_piece(rocks[(i+2)%4],EARTH[(i+1)%EARTH.size()],13,"Slab",i,TAU*i/6.)
	for i in 9:
		_piece(droplet_mesh,Color("#ffb338").lerp(Color("#ffe69c"),float(i%3)*.27),16,"Sand",i,float(i)*TAU/9.,.52)
func _setup_water():
	if landing:
		_piece(ripple_mesh,Color("#70dbf7"),14,"Ripple",0,0.,.82)
		for i in 6:_piece(plume_mesh,WATER[(i+1)%WATER.size()],14,"Crest",i,float(i)*TAU/6.,.81)
	else:
		var row:=_piece(geyser_mesh,Color("#48b9eb"),14,"Geyser",0,0.,.88)
		row.node.material_override.set_shader_parameter("water_column",true)
	for i in (16 if landing else 8):
		_piece(droplet_mesh,WATER[(i+2)%WATER.size()],14,"Drop",i,float(i)*2.399,.71)
func _setup_flora():
	var count:=7 if landing else 3
	for i in count:
		var root:=Node3D.new();root.name="Sprout"+str(i);add_child(root)
		var stem:=_node(root,stem_mesh,FLORA[0],15)
		var leaves:Array[MeshInstance3D]=[]
		for j in 5:
			var leaf:=_node(root,leaf_mesh,FLORA[1+(i+j)%3],15)
			var side:=1. if j%2==0 else -1.
			leaf.position=Vector3(.045+.035*j,.27+.14*j,.01)
			leaf.rotation=Vector3(.16*sin(j*2.1),side*.72,side*-.94)
			leaf.scale=Vector3.ONE*(.36+.045*(j%3));leaves.append(leaf)
		var flower:=Node3D.new();flower.name="TinyBloom";root.add_child(flower);flower.position=Vector3(.14,.98,.04)
		var bloom_color:Color=[Color("#ffd7bc"),Color("#eee0fb"),Color("#ffd9e8")][i%3]
		var petals:Array[MeshInstance3D]=[]
		for j in 5:
			var a:=TAU*j/5.;var petal:=_node(flower,droplet_mesh,bloom_color,15)
			petal.position=Vector3(cos(a)*.12,0.,sin(a)*.12);petal.rotation.y=-a;petal.scale=Vector3(.13,.065,.09);petals.append(petal)
		var pollen:=_node(flower,droplet_mesh,Color("#f8c46b"),15);pollen.scale=Vector3(.075,.065,.075);pollen.position.y=.018
		plants.append({"root":root,"stem":stem,"leaves":leaves,"flower":flower,"petals":petals,"pollen":pollen,"i":i,"angle":float(i)*TAU/count})
	for i in (12 if landing else 8):
		_piece(leaf_mesh,FLORA[1+i%3],15,"Petal",i,float(i)*2.399)
func _update():
	var t:=clampf(age/duration,0.,1.)
	var s:=size_value
	var foot:Vector3=world.player.global_position-ground
	var height:=maxf(0.,foot.y)
	var fade:=1.-smoothstep(.54,1.,t)
	drawable=false
	if kind==13:
		for row in parts:
			var n:MeshInstance3D=row.node;var i:int=row.i;var d:=_direction(row.angle)
			var base:Vector3;var sz:float
			if row.label=="Stone":
				if landing:
					var travel:=.23+.46*smoothstep(0.,.72,t)
					base=_floor(d*travel*s)
					if not base.is_finite():n.hide();continue
					base+=Vector3.UP*(.025+sin(PI*t)*(.12+.075*float(i%3)))*s
					sz=(.15+.045*float(i%3))*s*fade*smoothstep(0.,.10,t)
					n.scale=Vector3(sz*1.25,sz*.65,sz)
				else:
					var layer:float=float(i%3)/2.
					var spread:=.10+.20*layer+.13*t
					# Narrow earth column follows the rising feet softly.
					base=Vector3(foot.x,0.,foot.z)*(.25+.55*layer)+d*spread*s+Vector3.UP*maxf(.03,height*(.25+.60*layer)-.09)*fade
					sz=(.11+.045*float(i%3))*s*fade*smoothstep(0.,.12,t)
					n.scale=Vector3(sz*1.18,sz*.87,sz)
				n.rotation=Vector3(i*.52+t*1.8,row.angle+t*2.,i*.34-t*.70)
				_paint(n,fade)
			elif row.label=="Slab":
				base=_floor(d*(.17+.28*t)*s)
				if not base.is_finite():n.hide();continue
				var emergence:=smoothstep(0.,.17,t)*(1.-smoothstep(.40,.82,t))
				base+=Vector3.UP*.025*s*emergence
				n.scale=Vector3(.29,.075,.22)*s*maxf(.015,emergence)
				n.rotation=Vector3(.1*sin(i),row.angle,.14*cos(i))
				_paint(n,emergence)
			else:
				var spread:float=(.14+.66*t) if landing else (.13+.33*t)
				base=_floor(d*spread*s)
				if not base.is_finite():n.hide();continue
				base+=Vector3.UP*(.06+.19*t+.04*sin(i*2.1))*s
				sz=s*(.075+.05*t)*(1.+float(i%3)*.17)
				n.scale=Vector3(sz*1.45,sz*.70,sz)
				_paint(n,.48*fade*smoothstep(0.,.20,t))
			n.position=base;drawable=drawable or n.visible
	elif kind==14:
		for row in parts:
			var n:MeshInstance3D=row.node;var i:int=row.i;var d:=_direction(row.angle)
			var base:Vector3;var sz:float
			if row.label=="Ripple":
				var rad:float=(.23+.46*smoothstep(0.,.82,t))*s
				var clear:=true
				for j in 12:
					var support:=_floor(_direction(TAU*j/12.)*rad)
					if not support.is_finite() or absf(support.y)>.065:clear=false;break
				if not clear:n.hide();continue
				base=Vector3.UP*.027*s
				n.scale=Vector3(rad,rad*.48,rad)
				_paint(n,smoothstep(0.,.1,t)*fade*.9)
			elif row.label=="Geyser":
				base=Vector3(foot.x,0.,foot.z)*.22
				n.scale=Vector3(.35*s,maxf(.07,height*.99),.35*s)
				_paint(n,fade*smoothstep(0.,.10,t))
			elif row.label=="Crest":
				if landing:
					var radius:=.15+.48*smoothstep(0.,.64,t)
					base=_floor(d*radius*s)
					if not base.is_finite():n.hide();continue
					var h:float=(.10+.27*sin(PI*t))*(.87+.13*sin(i*2.4))*s
					n.scale=Vector3(.29*s*(.62+.38*fade),h*.81,.24*s)
					n.rotation=Vector3(0.,-row.angle,0.)
				else:
					# Rounded, narrow geyser rooted in the original support.
					# Its top follows the feet while the droplets break away.
					base=d*.12*s+Vector3(foot.x,0.,foot.z)*.15
					var h:=maxf(.10,height*.73)
					n.scale=Vector3(.23*s*(.76+.24*fade),h,.21*s)
					n.rotation=Vector3(0.,-row.angle,0.)
				_paint(n,fade*smoothstep(0.,.08,t)*.86)
			else:
				if landing:
					base=_floor(d*(.17+.65*t)*s)
					if not base.is_finite():n.hide();continue
					base+=Vector3.UP*(.035+sin(PI*t)*(.25+.09*float(i%4)))*s
				else:
					var lag:=float(i%4)/4.
					base=Vector3(foot.x,0.,foot.z)*(.18+.44*lag)+d*(.13+.30*t)*s+Vector3.UP*maxf(.04,height*lag+.07*sin(i+t*7.))*fade
				sz=(.033+.013*float(i%4))*s*(.73+.27*fade)
				n.scale=Vector3(sz,sz*1.3,sz)
				_paint(n,fade*smoothstep(0.,.07,t))
			n.position=base;drawable=drawable or n.visible
	else:
		for row in plants:
			var n:Node3D=row.root;var i:int=row.i;var d:=_direction(row.angle)
			var offset:=d*(.25+.28*smoothstep(0.,.35,t))*s if landing else d*.15*s
			var base:=_floor(offset)
			if not base.is_finite():n.hide();continue
			n.show();n.position=base;n.rotation=Vector3(0.,-row.angle+sin(age*8.+i)*.16,0.)
			var grow:=smoothstep(0.,.23,t)*fade
			var h:=s*(.26+.066*float(i%3))*grow if landing else maxf(.07,height*.92)*grow
			var wid:float=lerpf(.18,.29,grow)*s
			n.scale=Vector3(maxf(.008,wid),maxf(.008,h),maxf(.008,wid))
			_paint(row.stem,fade)
			for j in row.leaves.size():
				var leaf:MeshInstance3D=row.leaves[j]
				var open:=smoothstep(.05+j*.03,.24+j*.03,t)*fade
				leaf.scale=Vector3.ONE*(.68+.12*float(j%3))*open
				# Broad leaf lobes must stay broad in the short landing plant.
				leaf.rotation.z=(1. if j%2 else -1.)*(.44+open*.82)
				_paint(leaf,fade)
			var bloom:=smoothstep(.15,.31,t)*fade
			row.flower.scale=Vector3.ONE*maxf(.015,bloom)
			for petal in row.petals:_paint(petal,bloom)
			_paint(row.pollen,bloom)
			drawable=drawable or grow>.02
		for row in parts:
			var n:MeshInstance3D=row.node;var i:int=row.i;var d:=_direction(row.angle)
			var base:Vector3
			if landing:
				base=_floor(d*(.18+.65*t)*s)
				if not base.is_finite():n.hide();continue
				base+=Vector3.UP*(.065+.27*sin(PI*t))*s
			else:
				base=Vector3(foot.x,0.,foot.z)*.53+d*(.16+.30*t)*s+Vector3.UP*maxf(.06,height*(.22+.60*float(i%4)/4.))
			var scale_value:float=(.12+.025*float(i%3))*s*(.72+.28*fade)
			n.position=base;n.scale=Vector3.ONE*scale_value
			n.rotation=Vector3(.5+sin(i+age*7.)*.6,i*2.399+age*3.1,.55*sin(i*2.4+age*6.))
			_paint(n,fade*smoothstep(.07,.22,t));drawable=drawable or n.visible
