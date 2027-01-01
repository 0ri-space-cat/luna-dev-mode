extends Node2D
## Drawn takeoff bursts. A successful ordinary physical jump is the sole
## trigger. No new collision/support/impulse is invented by this visual.
const BANK:="res://alpha2d/assets/meadows_slice/fx/elemental_leap/"
const SAMPLING=preload("res://alpha2d/assets/meadows_slice/fx/native_world_sampling.gdshader")
const HEART=preload("res://alpha2d/assets/meadows_slice/fx/love_spell/heart.png")
const LOVE:=12
const DURATION:=.47
const HEART_COUNT:=78
const LOVE_MAX_DURATION:=.95
const LOVE_DISSOLVE:=.23
var _love_previous_lift:=0.
var _love_retract_start:=-1.
var _banks:Dictionary={}
var _sprites:Array[Sprite2D]=[]
var _hearts:Array[Sprite2D]=[]
var kind:=-1
var age:=0.
var origin:=Vector2.INF
var launch_elevation:=0.
var hero_height:=1.
var phase:=-1
var extent:=0.
var launches:=0

func _ready()->void:
	name="ElementalLeap"
	z_index=-1
	hide()

func warm()->void:
	# The active hero preloads bank cels; autonomous copies allocate only
	# if they actually become the active jumping character.
	_load_bank()

func _load_bank()->bool:
	if not _banks.is_empty():return true
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(BANK+"manifest.json"))
	if not parsed is Dictionary or parsed.get("version")!=1 or not parsed.get("banks") is Dictionary:return false
	var result:Dictionary={}
	for k in 4:
		var rows:Variant=parsed.banks.get(str(k))
		if not rows is Array or rows.size()!=3:return false
		var cels:Array=[]
		for row:Variant in rows:
			if not row is Dictionary or not row.get("anchor") is Array or row.anchor.size()!=2:return false
			var tex:=load(BANK+str(row.get("file",""))) as Texture2D
			if tex==null or tex.get_width()!=row.width or tex.get_height()!=row.height:return false
			var pin:=Vector2(row.anchor[0],row.anchor[1])
			if not Rect2(Vector2.ZERO,tex.get_size()).has_point(pin):return false
			cels.append({"texture":tex,"anchor":pin})
		result[k]=cels
	_banks=result
	for i in 2:
		var cel:=Sprite2D.new()
		cel.centered=false
		cel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var material:=ShaderMaterial.new()
		material.shader=SAMPLING
		cel.material=material
		add_child(cel)
		cel.hide()
		_sprites.append(cel)
	return true

func _prepare_hearts()->void:
	if not _hearts.is_empty():return
	for i in HEART_COUNT:
		var s:=Sprite2D.new()
		s.texture=HEART
		s.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(s)
		s.hide()
		_hearts.append(s)

func clear()->void:
	kind=-1
	phase=-1
	age=0.
	extent=0.
	origin=Vector2.INF
	_love_previous_lift=0.
	_love_retract_start=-1.
	for s in _sprites:s.hide()
	for s in _hearts:s.hide()
	hide()

func begin(spell:int,world_origin:Vector2,elevation:float,body_height:float,sprite_z:int)->bool:
	if spell not in [0,1,2,3,LOVE] or not world_origin.is_finite() or not is_finite(elevation) or body_height<=0.:return false
	if spell!=LOVE and not _load_bank():return false
	clear()
	if spell==LOVE:_prepare_hearts()
	kind=spell
	origin=world_origin
	launch_elevation=elevation
	hero_height=body_height
	phase=0
	z_index=sprite_z-1
	launches+=1
	show()
	return true

func _cel(which:int,i:int,target_height:float,opacity:float)->void:
	var art:Dictionary=_banks[kind][which]
	var s:=_sprites[i]
	s.texture=art.texture
	s.position=to_local(origin)
	s.offset=-art.anchor
	s.scale=Vector2.ONE*target_height/maxf(1.,art.anchor.y)
	s.modulate.a=opacity
	s.visible=opacity>.012

func advance(dt:float,elevation:float,world_foot:Vector2,body_visible:bool,visual_sole_y:float=INF)->void:
	if kind<0:return
	if not body_visible or not world_foot.is_finite() or world_foot.distance_to(origin)>hero_height*2.7:
		clear()
		return
	age+=maxf(0.,dt)
	if age>=(LOVE_MAX_DURATION if kind==LOVE else DURATION) or (kind==LOVE and _love_retract_start>=0. and age>=_love_retract_start+LOVE_DISSOLVE):
		clear()
		return
	# Eruption is pinned to the actual starting support, not to the sprite
	# or current camera. Height follows actual takeoff; late cels dissolve
	# even as the ordinary ballistic jump continues.
	var lift:=maxf(0.,elevation-launch_elevation)
	var gain:=smoothstep(0.,.065,age)
	var fade:=1.-smoothstep(.29,DURATION,age)
	var visible_lift:=maxf(lift,origin.y-visual_sole_y) if is_finite(visual_sole_y) else lift
	extent=minf(hero_height*1.05,maxf(hero_height*.14,visible_lift+hero_height*.10))*lerpf(.78,1.,gain)*(1.-.22*smoothstep(.29,DURATION,age))
	if kind==LOVE:
		_advance_love(lift,world_foot,visual_sole_y,gain)
		phase=mini(2,floori(age/.14))
		return
	var from:=0
	var to:=1
	var blend:=smoothstep(.065,.15,age)
	if age>=.21:
		from=1;to=2;blend=smoothstep(.21,.32,age)
	phase=from if blend<.5 else to
	# Crossfading registered complete cels removes an instantaneous
	# switch from small ignition to tall pillar; no arbitrary body warp.
	_cel(from,0,extent,(1.-blend)*gain*fade)
	_cel(to,1,extent,blend*gain*fade)


# Latest author decision: a dense, rising stream of the existing coral
# pixel hearts alone supports the visual takeoff. The source remains on
# the real launch support, the top attaches to the visible soles, and
# the whole stream dissolves upward as the physical jump turns downward.
# No creature, second entity, support or new physical impulse.
func _advance_love(physical_lift:float,world_foot:Vector2,sole_y:float,gain:float)->void:
	if _love_retract_start<0. and ((age>.10 and physical_lift<_love_previous_lift-.12) or age>.70):
		_love_retract_start=age
	_love_previous_lift=physical_lift
	var foot:=Vector2(world_foot.x,sole_y if is_finite(sole_y) else world_foot.y)
	var top:=Vector2(foot.x,minf(origin.y-hero_height*.035,foot.y+hero_height*.005))
	var height:=maxf(hero_height*.06,origin.y-top.y)
	# Compress the initial bunch rather than flooding a tiny area with the
	# full pool. More hearts join as the jet grows to the whole lift.
	var density:=clampf(height/(hero_height*.43),.35,1.)
	var dissolve:=0. if _love_retract_start<0. else smoothstep(0.,LOVE_DISSOLVE,age-_love_retract_start)
	var fade:=1.-dissolve
	extent=height
	for i in HEART_COUNT:
		var s:=_hearts[i]
		var seed:=float(posmod(i*43+11,97))/97.
		var seed2:=float(posmod(i*57+23,89))/89.
		# Continuously rise within staggered, overlapping streams. There
		# is no static grid, and the wrapped heart fades at both ends.
		var t:=fposmod((float(i)+.5)/float(HEART_COUNT)+age*1.85+seed*.035,1.)
		var density_gain:=smoothstep(seed2-.10,seed2+.10,density)
		var lane:=float(i%6)
		var lateral:=(lane+seed2)/6.*2.-1.
		# A tight base opens into a broader, organic crown immediately
		# beneath the feet: not a hard-sided rectangular column.
		var half_width:=hero_height*lerpf(.067,.151,smoothstep(0.,.75,t))
		var sway:=sin(t*TAU+age*7.+seed*TAU)*hero_height*.013
		var p:=origin.lerp(top,t)+Vector2(lateral*half_width+sway,0.)
		var width:=hero_height*(.048+.036*seed)
		var unit_scale:=maxf(1.,roundf(width/HEART.get_width()))
		var half_heart:=float(HEART.get_height())*unit_scale*.5
		p.y=clampf(p.y,top.y+half_heart*.18,origin.y-half_heart*.45) if height>half_heart else origin.y-height*.53
		# Lose the bottom of the upward stream first; retain the compact
		# crown of hearts nearest the soles until the last dissolve.
		var end_fade:=smoothstep(0.,.085,t)*(1.-.35*smoothstep(.95,1.,t))
		var upward_fade:=1. if dissolve<=0. else smoothstep(dissolve-.12,dissolve+.08,t)
		var opacity:=gain*fade*end_fade*upward_fade*density_gain*(.71+.29*seed)
		s.position=to_local(p)
		s.scale=Vector2.ONE*unit_scale
		s.modulate.a=opacity
		s.visible=opacity>.015
