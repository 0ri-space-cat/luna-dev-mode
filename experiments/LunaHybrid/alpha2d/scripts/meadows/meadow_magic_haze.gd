extends Node2D
## Local soft, continuously rising elemental light, not stacked smoke cels.
## The whole effect remains behind the unchanged authored character.
const AURA = preload("res://alpha2d/assets/meadows_slice/fx/wand_stance_aura.gdshader")
const FLOW_SECONDS:=1.65
const HEART=preload("res://alpha2d/assets/meadows_slice/fx/love_spell/heart.png")
const CLOUD_COUNT:=38
const TRAIL_COUNT:=28
const TRAIL_LIFE:=.34
const TRAIL_RATE:=.024
var field:=ColorRect.new()
var aura_material:=ShaderMaterial.new()
var phase:=0.0
var strength:=0.0
var current_tint:=Color.WHITE
var _cloud:Array[Sprite2D]=[]
var _trail:Array[Sprite2D]=[]
var _trail_state:Array[Dictionary]=[]
var _trail_clock:=0.
var _trail_next:=0
var _previous_feet:=Vector2.INF
var love_visible:=false

func _ready()->void:
	name="MagicStanceHaze"
	z_index=-1
	field.name="RisingElementLight"
	field.mouse_filter=Control.MOUSE_FILTER_IGNORE
	aura_material.shader=AURA
	field.material=aura_material
	add_child(field)
	hide()

func _ensure_love_pool()->void:
	if not _cloud.is_empty():return
	for i in CLOUD_COUNT:
		var s:=_heart_sprite("LoveCloud_%d"%i)
		_cloud.append(s)
	for i in TRAIL_COUNT:
		var s:=_heart_sprite("LoveTrail_%d"%i)
		_trail.append(s)
		_trail_state.append({})

func _heart_sprite(id:String)->Sprite2D:
	var s:=Sprite2D.new()
	s.name=id
	s.texture=HEART
	s.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(s)
	s.hide()
	return s

func _present_heart(s:Sprite2D,point:Vector2,width:float,alpha:float)->void:
	s.position=point
	# Keep chunky pixel edges, native artwork only scales by integral
	# screen-ish increments rather than becoming soft blurry motes.
	s.scale=Vector2.ONE*maxf(1.,roundf(width/float(HEART.get_width())))
	s.modulate.a=clampf(alpha,0.,1.)
	s.visible=alpha>.018

func _clear_love()->void:
	love_visible=false
	for s in _cloud:s.hide()
	for i in _trail.size():
		_trail[i].hide()
		_trail_state[i]={}
	_trail_clock=0.
	_previous_feet=Vector2.INF

func _love_cloud(height:float,feet:Vector2)->void:
	love_visible=true
	for i in CLOUD_COUNT:
		# Individual staggered rise and soft fade. A real cloud of
		# discrete coral pixel hearts, not pink-tinted ordinary smoke.
		var seed:=float(posmod(i*73+19,101))/101.
		var u:=fposmod(phase*(.78+.45*seed)+float(i)/float(CLOUD_COUNT),1.)
		var side:=1. if i%2==0 else -1.
		var spread:=height*(.18+.36*seed)*(.74+.26*sin(u*PI))
		var x:=side*spread+sin(phase*TAU*(.7+seed)+float(i)*2.1)*height*.045
		var y:=-height*(.04+1.25*u)
		var pulse:=smoothstep(.0,.13,u)*(1.-smoothstep(.73,1.,u))
		var width:=height*(.047+.036*seed)
		_present_heart(_cloud[i],feet+Vector2(x,y),width,strength*pulse*(.68+.32*seed))

func _love_trail(height:float,feet:Vector2,time:float,emit:bool)->void:
	var world_feet:=to_global(feet)
	# If teleported/reparented, do not draw a ribbon across worlds.
	if _previous_feet.is_finite() and world_feet.distance_to(_previous_feet)>height*1.8:
		for i in TRAIL_COUNT:_trail_state[i]={}
		_trail_clock=0.
	_previous_feet=world_feet
	if emit:
		_trail_clock+=time
		while _trail_clock>=TRAIL_RATE:
			_trail_clock-=TRAIL_RATE
			var idx:=_trail_next
			_trail_next=posmod(_trail_next+1,TRAIL_COUNT)
			var side:=1. if idx%2==0 else -1.
			_trail_state[idx]={"point":world_feet+Vector2(side*(height*.055+float(idx%5)*1.8),3.),"age":0.,"side":side,"width":height*(.052+.012*float(idx%3))}
	else:_trail_clock=0.
	for i in TRAIL_COUNT:
		var row:=_trail_state[i]
		if row.is_empty():
			_trail[i].hide()
			continue
		row.age=float(row.age)+time
		var u:=float(row.age)/TRAIL_LIFE
		if u>=1.:
			_trail_state[i]={}
			_trail[i].hide()
			continue
		var p:Vector2=row.point+Vector2(float(row.side)*u*9.,u*19.)
		_present_heart(_trail[i],to_local(p),float(row.width)*(1.-.24*u),strength*(1.-smoothstep(.25,1.,u)))

func present(active:bool,tint:Color,dt:float,body_height:float,feet:Vector2,sprite_z:int,body_visible:bool,love:=false,airborne:=false,leap_owned:=false)->void:
	var time:=maxf(0.,dt)
	strength=move_toward(strength,1. if active and body_visible else 0.,time*(7. if active else 4.5))
	visible=strength>.005 and body_visible
	if not visible:
		phase=0.
		_clear_love()
		return
	current_tint=tint
	z_index=sprite_z-1
	# 64 complete phase cycles are a period for the flow and mote grid.
	phase=fposmod(phase+time/FLOW_SECONDS,64.)
	var height:=maxf(8.,body_height)
	field.visible=not love
	if love:
		_ensure_love_pool()
		love_visible=true
		if airborne:
			# One owner in the air: no upright charging halo scattered
			# around Luna while the dedicated takeoff paints the foot cloud.
			for s in _cloud:s.hide()
			if leap_owned:
				for i in TRAIL_COUNT:
					_trail[i].hide()
					_trail_state[i]={}
				_trail_clock=0.
				_previous_feet=Vector2.INF
			else:
				_love_trail(height,feet,time,active)
		else:
			_love_cloud(height,feet)
			_love_trail(height,feet,time,false)
		return
	if love_visible:_clear_love()
	field.size=Vector2(height*1.04,height*1.30)
	field.position=feet-Vector2(field.size.x*.5,field.size.y)
	aura_material.set_shader_parameter(&"element_color",tint)
	aura_material.set_shader_parameter(&"flow_phase",phase)
	aura_material.set_shader_parameter(&"charge_strength",strength)
