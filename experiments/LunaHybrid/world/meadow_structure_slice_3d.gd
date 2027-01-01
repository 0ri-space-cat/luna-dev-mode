extends RefCounted
## Generic registered art occluder. Its projected polygon and depth anchor
## now come from the versioned level blueprint instead of hardcoded geometry.
static func curtain_view(stage:Node3D,texture:Texture2D,descriptor:Dictionary)->MeshInstance3D:
	# One occluder layer, registered in the same fixed-camera projection as
	# geometry, not a second background. Behind the waterfall is a real lane.
	var r:Array=descriptor.rect
	var rect:=Rect2(float(r[0]),float(r[1]),float(r[2]),float(r[3]))
	var points:=[rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
	var verts:=PackedVector3Array();var uvs:=PackedVector2Array()
	# Choose world depth of the actual mouth, just inside the entry.
	var depth:float=(stage.ground_point(Vector2(float(descriptor.depth_anchor[0]),float(descriptor.depth_anchor[1])))-stage.FOCUS).dot(Vector3(0,stage.S,stage.C))
	for p:Vector2 in points:
		verts.append(stage.billboard_point(p,depth));uvs.append(p/stage.VIEW)
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	var geometry:=ArrayMesh.new();geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat:=StandardMaterial3D.new();mat.albedo_texture=texture;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var cover:=MeshInstance3D.new();cover.name=descriptor.id;cover.mesh=geometry;cover.material_override=mat;cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(cover);return cover
