extends Node2D
## Drawn takeoff bursts. A successful ordinary physical jump is the sole
## trigger. No new collision/support/impulse is invented by this visual.
const BANK:="res://assets/meadows_slice/fx/elemental_leap/"
const SAMPLING=preload("res://assets/meadows_slice/fx/native_world_sampling.gdshader")
const HEART=preload("res://assets/meadows_slice/fx/love_spell/heart.png")
# Reuse the approved round Love projectile as a soft trampoline.
# Its registered crown is the visual contact, not a new physics body.
const LOVE_HAMSTER=preload("res://assets/meadows_slice/fx/love_spell/hamster.webp")
const HAMSTER_CROWN:=Vector2(230.,26.)
const LOVE:=12
const DURATION:=.47
const HEART_COUNT:=26
const LOVE_MAX_DURATION:=.95
const LOVE_RETRACT:=.14
var _love_animal:Sprite2D
var _love_previous_lift:=0.
var _love_retract_start:=-1.
var _love_peak_visible:=0.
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
	if not is_instance_valid(_love_animal):
		_love_animal=Sprite2D.new()
		_love_animal.texture=LOVE_HAMSTER
		_love_animal.centered=false
		_love_animal.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_love_animal.region_enabled=true
		_love_animal.region_filter_clip_enabled=true
		add_child(_love_animal)
		_love_animal.hide()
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
	_love_peak_visible=0.
	for s in _sprites:s.hide()
	for s in _hearts:s.hide()
	if is_instance_valid(_love_animal):_love_animal.hide()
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
	if age>=(LOVE_MAX_DURATION if kind==LOVE else DURATION) or (kind==LOVE and _love_retract_start>=0. and age>=_love_retract_start+.20):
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
		_advance_love(lift,visible_lift,world_foot,visual_sole_y,gain)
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


# The hamster emerges from the original support with an actual clipped
# silhouette, makes one clear head-contact with the rising soles, then
# returns below that same ground line. No fake platform or extra thrust.
func _advance_love(physical_lift:float,visible_lift:float,world_foot:Vector2,sole_y:float,gain:float)->void:
	var size:=Vector2(LOVE_HAMSTER.get_size())
	# Crown follows the actual rise all the way from takeoff to apex;
	# use uniform scale only, never squash the existing creature into a
	# circle or stretch it into a fake new drawing.
	_love_peak_visible=maxf(_love_peak_visible,visible_lift)
	if _love_retract_start<0. and ((age>.10 and physical_lift<_love_previous_lift-.12) or age>.70):
		_love_retract_start=age
	_love_previous_lift=physical_lift
	var scale_factor:=maxf(hero_height*.64/size.y,(_love_peak_visible+2.)/maxf(1.,size.y-HAMSTER_CROWN.y))
	var rise:=clampf(visible_lift+HAMSTER_CROWN.y*scale_factor,0.,size.y*scale_factor)
	var retract:=1.
	if _love_retract_start>=0.:
		retract=1.-smoothstep(0.,LOVE_RETRACT,age-_love_retract_start)
		rise=clampf(_love_peak_visible+HAMSTER_CROWN.y*scale_factor,0.,size.y*scale_factor)
	var height:=rise*retract
	_love_animal.region_rect=Rect2(0.,0.,size.x,clampf(height/scale_factor,0.,size.y))
	_love_animal.position=to_local(origin+Vector2(-HAMSTER_CROWN.x*scale_factor,-height))
	_love_animal.scale=Vector2.ONE*scale_factor
	_love_animal.visible=height>1.0
	_love_animal.modulate.a=1.
	# Dense coral pixel hearts follow the lift immediately under the real
	# feet, departing as one small cloud rather than loose, scattered confetti.
	var fade:=1. if _love_retract_start<0. else 1.-smoothstep(0.,.20,age-_love_retract_start)
	var foot:=Vector2(world_foot.x,sole_y if is_finite(sole_y) else world_foot.y)
	var pivot:=origin.lerp(foot,smoothstep(.025,.16,age))+Vector2(0.,hero_height*.045)
	pivot.y=minf(origin.y-hero_height*.045,pivot.y)
	var bloom:=lerpf(.72,1.05,smoothstep(0.,.20,age))
	for i in HEART_COUNT:
		var s:=_hearts[i]
		var radial:=sqrt((float(i)+.5)/HEART_COUNT)
		var angle:=float(i)*2.39996323
		var seed:=float(posmod(i*43+11,97))/97.
		var displacement:=Vector2(cos(angle)*hero_height*.178,sin(angle)*hero_height*.076)*radial*bloom
		var p:=pivot+displacement
		p.y=minf(origin.y-hero_height*.035,p.y)
		s.position=to_local(p)
		s.scale=Vector2.ONE*maxf(1.,roundf(hero_height*(.052+.022*seed)/HEART.get_width()))
		s.modulate.a=gain*fade*(.84+.16*seed)
		s.visible=s.modulate.a>.015
