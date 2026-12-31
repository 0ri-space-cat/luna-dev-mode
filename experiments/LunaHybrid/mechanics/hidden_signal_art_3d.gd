extends Node3D
## Volumetric, deliberately damaged signal: no readable label, no billboard.
const DARK=Color("#352044")
const VIOLET=Color("#9566dd")
const PINK=Color("#ff9ed8")
const CYAN=Color("#7efaf0")
var core:Node3D
var cells:Array[MeshInstance3D]=[]
var trails:Array[MeshInstance3D]=[]
var age:=0.
var heading:=Vector3.FORWARD
var burst:=false
func _pixel(parent:Node3D,ink:Color,extent:Vector3)->MeshInstance3D:
	var m:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=Vector3.ONE;m.mesh=b
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=ink
	m.material_override=mat;m.scale=extent;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(m);return m
func start(direction:Vector3,impact:=false):
	heading=direction.normalized() if not direction.is_zero_approx() else Vector3.FORWARD
	burst=impact
	core=Node3D.new();add_child(core)
	for i in 15:
		var tint:Color=[DARK,VIOLET,PINK,CYAN,VIOLET,PINK][i%6]
		var extent:=Vector3(.080,.080,.080)*(1.6 if i==0 else .7 if i>8 else 1.)
		cells.append(_pixel(core,tint,extent))
	for i in 9:
		var tint:Color=[VIOLET,PINK,CYAN][i%3]
		trails.append(_pixel(self,tint,Vector3(.04,.04,.04)))
	_layout()
func redirect(direction:Vector3):
	heading=direction.normalized()
func _layout():
	if not is_instance_valid(core):return
	var phase:=floorf(age*14.)
	var axis:=heading.cross(Vector3.UP).normalized()
	if axis.is_zero_approx():axis=Vector3.RIGHT
	var vertical:=axis.cross(heading).normalized()
	core.rotation=Vector3(age*2.7,age*3.5,age*1.7)
	for i in cells.size():
		var q:=Vector3(float(posmod(i+int(phase)*3,5)-2),float(posmod(i*3+int(phase/2.),5)-2),float(posmod(i*7+int(phase),5)-2))
		var scatter:=.052 if not burst else .052+age*.40
		# A dense corrupted data packet remains readable at native zoom;
		# only the outside cells jump, shear and break away.
		if not burst and i<6:
			q=Vector3(0.,0.,0.) if i==0 else [Vector3.LEFT,Vector3.RIGHT,Vector3.UP,Vector3.DOWN,Vector3.BACK][i-1]*(1.+float(posmod(i+int(phase),2))*.30)
			scatter=.061
		cells[i].position=q*scatter
		cells[i].visible=i<5 or posmod(i+int(phase),5)!=0
		cells[i].scale=Vector3.ONE*(.148 if i==0 else .093 if i<6 else .070 if i<9 else .045)*(maxf(.08,1.-age/.28) if burst else 1.)
		if i in [3,7,10]:cells[i].scale.x*=1.8
	for i in trails.size():
		var t:=float(i+1)/trails.size()
		var a:=i*2.399+phase*.89
		var r:=.065+.06*t
		trails[i].position=(-heading*(.09+.55*t)+axis*cos(a)*r+vertical*sin(a)*r) if not burst else (axis*cos(a)+vertical*sin(a)+heading*sin(a*2.))*age*(.75+t)
		trails[i].scale=Vector3.ONE*(.056*(1.-t*.56))*(maxf(.06,1.-age/.30) if burst else 1.)
		trails[i].visible=posmod(i+int(phase),4)!=0
func _process(dt:float):
	age+=dt
	if burst and age>=.30:queue_free();return
	_layout()
