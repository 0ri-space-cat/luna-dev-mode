extends RefCounted

# A separate indexed surface for each named feature. The generating splines,
# UVs and vertex colours are kept independent of the scene camera.
var v := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var ix := PackedInt32Array()
var row := 0

func point(p:Vector3,col:Color,t:=Vector2.ZERO):
	v.append(p)
	c.append(col)
	uv.append(t)

func triangle(a:int,b:int,d:int):
	ix.append(a)
	ix.append(b)
	ix.append(d)

func quad(a:int,b:int,d:int,e:int):
	triangle(a,b,d)
	triangle(a,d,e)

func grid_start():
	row = v.size()

# Connect last n vertices to previous n, optionally closing a ring.
func stitch(n:int,closed:=false):
	var first = v.size()-n
	if first<=row: return
	for i in range(n if closed else n-1):
		var a = first+i
		var b = first+(i+1)%n
		quad(a-n,b-n,b,a)

func surface(parent:Node3D,label:String,mat:Material,origin:=Vector3.ZERO)->MeshInstance3D:
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	var normals = PackedVector3Array()
	normals.resize(v.size())
	for i in range(0,ix.size(),3):
		var a = ix[i]
		var b = ix[i+1]
		var d = ix[i+2]
		var n = (v[d]-v[a]).cross(v[b]-v[a]).normalized()
		normals[a] += n
		normals[b] += n
		normals[d] += n
	for i in v.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared()>.00001 else Vector3.UP
		v[i] -= origin
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_INDEX] = ix
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = c
	var node = MeshInstance3D.new()
	node.mesh = ArrayMesh.new()
	node.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	node.mesh.surface_set_material(0,mat)
	node.name = label
	node.position = origin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	v = PackedVector3Array()
	ix = PackedInt32Array()
	c = PackedColorArray()
	uv = PackedVector2Array()
	row = 0
	return node

static func material(shader:Shader)->ShaderMaterial:
	var mat = ShaderMaterial.new()
	mat.shader = shader
	return mat
