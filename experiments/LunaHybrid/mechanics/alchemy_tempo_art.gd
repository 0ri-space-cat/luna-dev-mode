extends Node3D
## Two real, slim studio-style tempo arcs; visual sign of the authoritative
## local clock, never a changes-to-world-time or collision effect.
var arcs:Array[MeshInstance3D]=[]
var rate:=1.
var amount:=1.
var age:=0.
func _ready():
	for i in 2:
		var n:=MeshInstance3D.new();n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(n);arcs.append(n)
		n.rotation.y=i*PI
		var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.albedo_color=Color("#fcc277") if rate>1. else Color("#96d3ff");n.material_override=mat
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var end:=1.6 if rate>1. else .65
		for j in 28:
			var a:=lerpf(.1,end,float(j)/28.);var b:=lerpf(.1,end,float(j+1)/28.)
			for k in 6:
				var t:=TAU*float(k)/6.;var u:=TAU*float(k+1)/6.
				for pair in [[a,t],[b,t],[b,u],[a,t],[b,u],[a,u]]:
					var r:=.45+.020*cos(pair[1]);var p:=Vector3(cos(pair[0])*r,.02*sin(pair[1]),sin(pair[0])*r);st.add_vertex(p)
		st.generate_normals();n.mesh=st.commit()
func present(size:float,dt:float):
	age+=dt*rate;position=Vector3.UP*.055;scale=Vector3.ONE*size;rotation.y=age*(.8 if rate>1. else -.45)
	for n in arcs:
		var c:Color=n.material_override.albedo_color;c.a=.78+.15*sin(age*4.);n.material_override.albedo_color=c
