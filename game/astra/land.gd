extends Node3D
const Tilt=.51
const Bank=preload("res://scripts/meadows/meadow_ground_contour.gd")
var paint=ShaderMaterial.new()
var lens=Camera3D.new()
var pen=ShaderMaterial.new()
var shore=StaticBody3D.new()
var ground=StaticBody3D.new()
var trunk=StaticBody3D.new()

# Oblique extrusion. Projected contact points use the original screen coordinates.
static func at(p:Vector2,lift:=0.)->Vector3:
 return Vector3((p.x-640.)*.01,lift*.01/cos(Tilt),(p.y-360.)*.01/sin(Tilt))
static func planar(p:Vector3)->Vector2:
 return Vector2(p.x*100.+640.,p.z*100.*sin(Tilt)+360.)
static func project(p:Vector3)->Vector2:
 return planar(p)-Vector2(0,p.y*100.*cos(Tilt))

func relief(x,y):
 var dist=clampf((176.-y)*.013,0.,1.)
 var sky=smoothstep(730.,834.,x)*(1.-smoothstep(1004.,1050.,x))
 var cliffs=-2.6*dist*sky+.85*(1.-sky)*(1.-smoothstep(43.,149.,y))
 var left=1.-smoothstep(70.,157.,x)
 var front=smoothstep(602.-165.*smoothstep(683.,1260.,x),721.-156.*smoothstep(690.,1230.,x),y)
 return cliffs+left*(.72+1.6*(1.-smoothstep(112.,350.,y)))+front*(1.15+.18*sin(.03*x))

func build():
 add_child(lens)
 lens.projection=Camera3D.PROJECTION_ORTHOGONAL
 lens.rotation.x=-Tilt
 lens.near=.1
 lens.far=54.
 lens.make_current()
 var sun=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-56,-36,0)
 sun.layers=1
 sun.shadow_enabled=true
 sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
 sun.directional_shadow_max_distance=39.
 sun.shadow_bias=.022
 sun.shadow_normal_bias=.7
 add_child(sun)
 paint.shader=preload("res://astra/wash.gdshader")
 paint.set_shader_parameter("paint",preload("res://astra/eternia.webp"))
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in 121:
  for i in 201:
   var p=Vector2(i*6.4,j*6.)
   var h=relief(p.x,p.y)
   var pt=at(p)+Vector3(0,h,h/tan(Tilt))
   st.set_uv(p/Vector2(1280,720))
   st.set_normal(Vector3.UP)
   st.add_vertex(pt)
   if i*j:
    var k=j*201+i
    for v in [k-202,k-1,k,k-202,k,k-201]:st.add_index(v)
 var terrain=MeshInstance3D.new()
 terrain.mesh=st.commit()
 terrain.material_override=paint
 terrain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(terrain)
 add_child(ground)
 add_child(shore)
 add_child(trunk)
 ground.collision_layer=4
 shore.collision_layer=8
 trunk.collision_layer=8
 var rim=PackedVector2Array(Bank.RIM)
 var triangles=Geometry2D.triangulate_polygon(rim)
 var floor_verts=PackedVector3Array()
 for i in triangles:floor_verts.append(at(rim[i]))
 var shape=ConcavePolygonShape3D.new()
 shape.backface_collision=true
 shape.set_faces(floor_verts)
 attach(ground,shape,Vector3.ZERO)
 for i in rim.size():
  var a=at(rim[i-1])
  var b=at(rim[i])
  var box=BoxShape3D.new()
  box.size=Vector3(a.distance_to(b)+.01,5.,.025)
  attach(shore,box,(a+b)*.5+Vector3.UP).rotation.y=-atan2(b.z-a.z,b.x-a.x)
 var bark=CylinderShape3D.new()
 bark.radius=.216
 bark.height=1.98
 attach(trunk,bark,at(Vector2(970,500))+Vector3.UP*.99)
 var tree=Sprite3D.new()
 tree.texture=preload("res://assets/meadows_slice/world/maple.webp")
 tree.modulate=Color(.74,.87,1.)
 tree.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
 tree.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
 tree.position=at(Vector2(977,500),121.)
 tree.scale.y=1./cos(Tilt)
 add_child(tree)
 var occluder=tree.duplicate()
 occluder.layers=2
 occluder.modulate=Color.BLACK
 occluder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(occluder)
 var quad=MeshInstance3D.new()
 quad.mesh=QuadMesh.new()
 quad.mesh.size=Vector2(2,2)
 quad.extra_cull_margin=128.
 quad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 pen.shader=preload("res://astra/ink.gdshader")
 pen.render_priority=-100
 quad.material_override=pen
 lens.add_child(quad)
 quad.position.z=-1.

func attach(parent,shape,pt):
 var c=CollisionShape3D.new()
 c.shape=shape
 parent.add_child(c)
 c.position=pt
 return c
