extends Node3D
## Drawn, author-approved elemental artwork. Texture planes are registered to
## the actual spatial ray and stop plane; they are not HUD overlays. Ice and
## smoke each occupy independently drifting positions in the physical volume.
const ROOT="res://assets/meadows_slice/fx/"
const SHADER=preload("res://mechanics/element_art_3d.gdshader")
const BANKS={0:"wand_fire_channel",2:"wand_bolt_channel",3:"wand_wind"}
var camera:Camera3D
var art:Dictionary={}
var pool:Array[MeshInstance3D]=[]
var used:=0
var drawn_start:=Vector3.ZERO
var drawn_end:=Vector3.ZERO
var drawn_axis:=Vector3.BACK
var drawable:=false

func setup(view:Camera3D):camera=view
func _metadata(folder:String,file:="manifest.json")->Dictionary:
	var k:=folder+"/"+file
	if not art.has(k):
		var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+k))
		assert(raw is Dictionary,"Missing authored effect bank: "+k)
		art[k]=raw
	return art[k]
func _texture(folder:String,row:Dictionary)->Texture2D:
	var k:=folder+"/"+str(row.file)
	if not art.has(k):art[k]=load(ROOT+k)
	return art[k] as Texture2D
func _mesh()->MeshInstance3D:
	var n:MeshInstance3D
	if used<pool.size():n=pool[used]
	else:
		n=MeshInstance3D.new()
		var q:=QuadMesh.new();q.size=Vector2.ONE;n.mesh=q
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m:=ShaderMaterial.new();m.shader=SHADER;n.material_override=m
		add_child(n);pool.append(n)
	used+=1;n.show()
	return n
func _begin():used=0;drawable=false
func _finish():
	for i in range(used,pool.size()):pool[i].hide()
	drawable=used>0
func _view_normal()->Vector3:return camera.global_basis.z if is_instance_valid(camera) else Vector3.BACK
func _side(axis:Vector3)->Vector3:
	var t:=_view_normal().cross(axis)
	return t.normalized() if t.length_squared()>.0001 else camera.global_basis.y if is_instance_valid(camera) else Vector3.UP
func _put(n:MeshInstance3D,tex:Texture2D,center:Vector3,x:Vector3,y:Vector3,stop:Vector3,axis:Vector3,opacity:float,fire_tail:=false):
	var z:=x.cross(y).normalized()
	if z.length_squared()<.001:z=_view_normal()
	n.global_transform=Transform3D(Basis(x,y,z),center)
	var m:=n.material_override as ShaderMaterial
	m.set_shader_parameter("cel",tex);m.set_shader_parameter("stop_point",stop)
	m.set_shader_parameter("forward_axis",axis);m.set_shader_parameter("opacity",opacity);m.set_shader_parameter("fire_tail",fire_tail)
func _ribbon(tex:Texture2D,anchor:Vector2,last:Vector2,start:Vector3,end:Vector3,height:float,stop:Vector3,fade:float,fire_tail:=false):
	var span:=start.distance_to(end)
	if span<.005:return
	var axis:=start.direction_to(end);var side:=_side(axis)
	var dims:=Vector2(tex.get_size());var sy:=height/dims.y
	var dy:float=-(last.y-anchor.y)*sy
	if absf(dy)>=span*.75:sy*=span*.75/maxf(.001,absf(dy));dy=-(last.y-anchor.y)*sy
	var dx:=sqrt(maxf(.00001,span*span-dy*dy));var sx:=dx/maxf(1.,last.x-anchor.x)
	# Solve both registered points on the straight real ray, even when
	# lightning cels have different vertical displacements at their tips.
	var angle:=atan2(dy,dx)
	var x:=axis*cos(angle)-side*sin(angle)
	var y:=axis*sin(angle)+side*cos(angle)
	var shift:=x*(dims.x*.5-anchor.x)*sx+y*(anchor.y-dims.y*.5)*sy
	_put(_mesh(),tex,start+shift,x*dims.x*sx,y*dims.y*sy,stop,axis,fade,fire_tail)
func _particle(tex:Texture2D,center:Vector3,radius:float,angle:float,stop:Vector3,axis:Vector3,fade:float):
	if fade<.02 or radius<.007:return
	var v:=camera.global_basis if is_instance_valid(camera) else Basis.IDENTITY
	var x:=v.x*cos(angle)+v.y*sin(angle);var y:=-v.x*sin(angle)+v.y*cos(angle)
	var sz:=Vector2(tex.get_size());var f:=radius/maxf(sz.x,sz.y)
	_put(_mesh(),tex,center,x*sz.x*f,y*sz.y*f,stop,axis,fade)

func projectile(kind:int,origin:Vector3,head:Vector3,axis:Vector3,age:float):
	_begin()
	var folder:="wand_projectiles"
	var bank:Dictionary=_metadata(folder).banks[str(kind)]
	var row:Dictionary=bank.frames[posmod(floori(age*7.),bank.frames.size())]
	var tex:=_texture(folder,row)
	var anchor:=Vector2(float(row.head[0]),float(row.head[1]))
	# Head is the real moving collision point. Never draw the tail through Luna.
	var scale_factor:=minf(float(bank.world_width)/float(bank.drawn_width)*.0048,origin.distance_to(head)/maxf(1.,anchor.x))
	var length:=anchor.x*scale_factor
	if length>.005:
		_ribbon(tex,Vector2(0.,anchor.y),anchor,head-axis*length,head,tex.get_height()*scale_factor,head,1.)
	drawn_start=origin;drawn_end=head;drawn_axis=axis
	_finish()

func channel(kind:int,a:Vector3,b:Vector3,age:float,life:float=-1.):
	_begin()
	var span:=a.distance_to(b)
	if span<.012:_finish();return
	var axis:=a.direction_to(b);var side:=_side(axis)
	var rise:=smoothstep(0.,.12,age)
	var fade:=1. if life<0. else 1.-smoothstep(life*.70,life,age)
	var end:=a.lerp(b,maxf(.035,rise))
	drawn_start=a;drawn_end=b;drawn_axis=axis
	if kind==1:
		var folder:="wand_ice_storm";var rows:Array=_metadata(folder).particles
		for i in 42:
			var row:Dictionary=rows[i%rows.size()];var u:=fposmod(age*2.45+float(i)/42.+.017*sin(i*7.3),1.)
			var flake:bool=row.kind=="flake"
			var wobble:=sin(age*10.+float(i)*4.3+u*5.)
			var off:=side*wobble*minf(span*.18,.36)*u+_view_normal()*cos(i*3.1+age*7.)*.10*u
			var pos:=a.lerp(end,u)+off
			var diameter:=minf((.19 if flake else .22)+float(i%4)*.025,span*.50*u)*rise
			var alpha:=smoothstep(0.,.08,u)*(1.-smoothstep(.85,1.,u))*rise*fade
			_particle(_texture(folder,row),pos,diameter,age*(3.4 if i%2==0 else -2.6)+i*.7,b,axis,alpha)
	else:
		var folder:String=BANKS[kind];var bank:=_metadata(folder)
		var row:Dictionary=bank.frames[posmod(floori(age*float(bank.fps)),bank.frames.size())]
		var tex:=_texture(folder,row)
		var anchor:=Vector2(float(row.anchor_x),float(row.anchor_y))
		var last:=Vector2(float(row.get("end_x",tex.get_width())),float(row.get("end_y",anchor.y)))
		var half_width:=minf(span*(.21 if kind==0 else .17 if kind==2 else .22),.45 if kind==0 else .34 if kind==2 else .34)*rise
		var height:=maxf(.015,half_width*tex.get_height()/float(bank.half_height))
		if kind==0:
			# Original dark smoke rolls above and behind the flame cels.
			var smokes:Array=_metadata(folder,"smoke.json").particles
			for i in 16:
				var u:=fposmod(age*1.45+float(i)/16.+.019*sin(i*5.7),1.)
				var off:=side*(.06+u*.14)*(1. if i%2==0 else -1.)+Vector3.UP*.19*u-_view_normal()*.07
				var p:=a.lerp(end,u)+off*rise
				var diameter:=minf((.34+.54*u)*rise,span*.72*u)
				var alpha:=smoothstep(.1,.30,u)*(1.-smoothstep(.70,1.,u))*rise*fade*.92
				_particle(_texture(folder,smokes[i%smokes.size()]),p,diameter,age*.6+i*.34,b,axis,alpha)
		_ribbon(tex,anchor,last,a,end,height,b,fade,kind==0)
	_finish()
