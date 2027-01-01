extends Node2D
## Recovered, explicitly illustrated locomotion banks for named characters.
## Presentation only: one real body's traveled distance drives the gait. The
## caller owns physical input, state, body identity, rights, and persistence.
## No fallback into the historical pixel-art bank, and no fabricated poses.
const Bank=preload("res://alpha2d/scripts/meadows/meadow_hero_pose_bank.gd")
const ROOT:=Bank.ROOT
const EDITION:="illustrated_full_cels_v1"
const FACES:=[&"east",&"south_east",&"south",&"south_west",&"west",&"north_west",&"north",&"north_east"]
const ALIASES:={&"west":&"east",&"south_west":&"south_east",&"north_west":&"north_east"}
const OWN_FACES:=[&"south",&"south_east",&"east",&"north_east",&"north"]
const MAX_FRAME_DISTANCE:=32.0
var _registry:Dictionary={}
var _hero:Dictionary={}
var _atlases:Dictionary={}
var _sprite:=Sprite2D.new()
var _native_material:=ShaderMaterial.new()
var _palette_file:=""
var hero_key:=""
var facing:StringName=&"south"
var gait_distance:=0.
var active_cel:=-1
var _last_displayed:Dictionary={}
var _state_is_walk:=false
var _state_is_run:=false
var _air_seen:=false
var _hold_bank:Dictionary={}
var _holding:=false
var _eyes_closed:=false
var _lens_bank:Dictionary={}
var _lens_texture:Texture2D
var _lens_attempted:=false
var _special_banks:Dictionary={}
var _landing_remaining:=0.
var _air_bank:Dictionary={}
var _run_bank:Dictionary={}
var _swim_bank:Dictionary={}
var _state_is_swim:=false
var _swim_last_elevation:=NAN
var _landing_seconds:=.12
var _run_stride_factor:=1.48

func _ready()->void:
	_sprite.centered=false
	_sprite.region_enabled=true
	_sprite.region_filter_clip_enabled=true
	_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_native_material.shader=preload("res://alpha2d/assets/meadows_slice/fx/hero_locomotion_sampling.gdshader")
	_sprite.material=_native_material
	add_child(_sprite)
	_sprite.hide()

func _read_registry()->bool:
	if not _registry.is_empty():return true
	var doc:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	if not doc is Dictionary or doc.get("schema")!=1 or doc.get("edition")!=EDITION or not doc.get("heroes") is Dictionary:return false
	_registry=doc.heroes
	return true

func available_heroes()->Array[String]:
	var result:Array[String]=[]
	if _read_registry():
		for k:String in _registry:result.append(k)
	return result

func _frame_valid(cel:Variant,base_dir:="")->bool:
	return Bank.frame_valid(cel,hero_key if base_dir.is_empty() else base_dir)

func configure(key:String)->bool:
	# Never preserve the previous character on an unknown/invalid request.
	_sprite.hide()
	_sprite.texture=null
	_hero.clear()
	_last_displayed.clear()
	_atlases.clear()
	hero_key=key.to_lower()
	_palette_file=""
	_native_material.set_shader_parameter("cel_palette_family",0)
	_native_material.set_shader_parameter("cel_palette_delta",Vector4.ZERO)
	_native_material.set_shader_parameter("encounter_eye_mode",0.)
	_native_material.set_shader_parameter("peek_noise_amount",0.)
	_native_material.set_shader_parameter("lake_wading",false)
	_native_material.set_shader_parameter("lake_rise_offset",0.)
	active_cel=-1
	gait_distance=0.
	facing=&"south"
	_state_is_walk=false
	_state_is_run=false
	_air_seen=false
	_hold_bank.clear()
	_air_bank.clear()
	_run_bank.clear()
	_swim_bank.clear()
	_state_is_swim=false
	_swim_last_elevation=NAN
	_lens_bank.clear()
	_lens_texture=null
	_lens_attempted=false
	_special_banks.clear()
	_holding=false
	_eyes_closed=false
	_native_material.set_shader_parameter("profile_lens_closed",false)
	_landing_remaining=0.
	if not _read_registry() or not _registry.has(hero_key):return false
	var bank:Variant=_registry[hero_key]
	if not bank is Dictionary or not bank.get("views") is Dictionary or not float(bank.get("stride_world",0.))>0.:return false
	for face:StringName in OWN_FACES:
		var view:Variant=bank.views.get(String(face))
		if not view is Dictionary or not _frame_valid(view.get("idle")) or not view.get("walk") is Array or view.walk.size()<4:return false
		for frame:Variant in view.walk:
			if not _frame_valid(frame):return false
	_hero=bank.duplicate(true)
	# Prepare only the ordinary idle/walk atlas files of this active hero
	# while the body/profile is being configured. Action banks remain lazy;
	# idle/walk changes must not load a large new atlas in a physics tick.
	# ResourceLoader shares the same immutable texture across live clones.
	for face:StringName in OWN_FACES:
		var view:Dictionary=_hero.views[String(face)]
		for frame:Dictionary in [view.idle]+view.walk:_atlas(frame.file)
	var motion:=Bank.motion_document(hero_key)
	_air_bank=Bank.motion_group(hero_key,motion,"air")
	_run_bank=Bank.motion_group(hero_key,motion,"run")
	_swim_bank=Bank.motion_group(hero_key,motion,"swim")
	_landing_seconds=Bank.positive_setting(motion,"landing_seconds",.12,.04,.35)
	_run_stride_factor=Bank.positive_setting(motion,"run_stride_factor",1.48,1.,2.5)
	var held:=Bank.read(ROOT+hero_key+"/hold/manifest.json")
	if held.get("frames") is Dictionary:_hold_bank=held.frames
	return _present(false,0.,1.,1.)

func _atlas(path:String)->Texture2D:
	if not _atlases.has(path):
		var texture:=load(ROOT+path) as Texture2D
		if texture==null:return null
		_atlases[path]=texture
	return _atlases[path]

func _walking_slot(phase:float,count:int)->int:
	if count==4 and hero_key in ["ori","leya"]:
		# Original 191/129/191/129 ms rhythm from the archive, normalized
		# to distance: contacts settle a little longer than passing poses.
		return 0 if phase<.191/.64 else (1 if phase<.5 else (2 if phase<.511/.64 else 3))
	if count==4 and hero_key=="yuki":
		var diagonal:=facing in [&"south_east",&"south_west",&"north_east",&"north_west"]
		var contact:=.18/.76 if diagonal else 8./44.
		return 0 if phase<contact else (1 if phase<.5 else (2 if phase<.5+contact else 3))
	if count==4 and hero_key=="oni":
		return 0 if phase<.18/.76 else (1 if phase<.5 else (2 if phase<.56/.76 else 3))
	return mini(floori(phase*count),count-1)

func step(actual_delta:Vector2,voluntary_intent:Vector2,grounded:bool,elevation:float,body_size:=1.,squeeze:=1.,visual_dt:=-1.,run_mode:=false,holding:=false,closed:=false,swimming:=false,vertical_intent:=0.)->bool:
	# Input is only a facing hint when there is no walk. A shove, teleport,
	# frozen body or a blocked wall does not accumulate a fictional stride.
	if _hero.is_empty() or not actual_delta.is_finite() or not voluntary_intent.is_finite() or not is_finite(elevation) or not is_finite(body_size) or not is_finite(squeeze) or not is_finite(vertical_intent) or body_size<=0. or squeeze<=0.:
		_sprite.hide()
		return false
	_holding=holding and not _hold_bank.is_empty()
	_eyes_closed=closed
	var distance:=actual_delta.length()
	var directed:=voluntary_intent.length_squared()>.002
	var moving:=grounded and directed and distance>.002 and distance<=MAX_FRAME_DISTANCE*maxf(1.,body_size) and actual_delta.dot(voluntary_intent)>0.
	var look_hint:=actual_delta if moving else voluntary_intent
	if directed and look_hint.length_squared()>.000004:
		facing=FACES[posmod(roundi(look_hint.angle()/(PI/4.)),8)]
	# True volumetric swimming is separate from airborne jumping. Only a
	# complete registered five-facing stroke bank animates it; an NPC with
	# no stroke art retains its own idle art, never a fake airborne pose.
	if swimming:
		_air_seen=false
		_landing_remaining=0.
		_state_is_run=false
		_state_is_walk=false
		if _swim_bank.is_empty():
			_state_is_swim=false
			gait_distance=0.
			return _present(false,elevation,body_size,squeeze)
		# Only actual, voluntary progress through the water advances the
		# stroke. Vertical-only ascent/descent uses the same bank and real
		# elevation, not a jump or a time-driven idle wiggle. A STOP or
		# blocked/drifted swimmer keeps the last genuine phase.
		var vertical:=elevation-_swim_last_elevation if _state_is_swim and is_finite(_swim_last_elevation) else 0.
		_swim_last_elevation=elevation
		if not _state_is_swim:gait_distance=0.
		var limit:=MAX_FRAME_DISTANCE*maxf(1.,body_size)
		var planar_step:=distance if directed and distance>.002 and distance<=limit and actual_delta.dot(voluntary_intent)>0. else 0.
		var depth_step:=absf(vertical) if absf(vertical)>.002 and absf(vertical)<=limit and vertical*vertical_intent>0. else 0.
		var stroke:=Vector2(planar_step,depth_step).length()
		if visual_dt!=0. and stroke>0.:gait_distance=fposmod(gait_distance+stroke/maxf(body_size*Bank.stature(hero_key),.05),float(_hero.stride_world))
		_state_is_swim=true
		return _present_registered_swim(elevation,body_size,squeeze)
	if _state_is_swim:gait_distance=0.
	_state_is_swim=false
	_swim_last_elevation=NAN
	# An independent drawn aerial bank. The actual elevation/ground
	# transition chooses the pose; there is no invented vertical motion.
	# Landing is a presentation-only ease of 120ms of the body's own time.
	if not _air_bank.is_empty():
		if not grounded:
			_air_seen=true
			_landing_remaining=0.
			return _present_registered_jump("air",elevation,body_size,squeeze)
		if _air_seen:
			_air_seen=false
			_landing_remaining=_landing_seconds
		if _landing_remaining>0.:
			var elapsed:=1./float(Engine.physics_ticks_per_second) if visual_dt<0. else visual_dt
			_landing_remaining=maxf(0.,_landing_remaining-elapsed)
			return _present_registered_jump("crouch",elevation,body_size,squeeze)
	# A paused sprint retains its actual illustrated phase, rather than
	# snapping to idle on a zero-time tick. At ordinary time, a blocked or
	# released movement still returns to idle immediately.
	if not _run_bank.is_empty() and grounded and visual_dt==0. and _state_is_run:
		return _present_registered_run(elevation,body_size,squeeze)
	var running:=not _run_bank.is_empty() and moving and run_mode
	if _state_is_run!=running:gait_distance=0.
	if moving:
		var stride:=float(_hero.stride_world)*(_run_stride_factor if running else 1.)
		gait_distance=fposmod(gait_distance+distance/maxf(body_size*Bank.stature(hero_key),.05),stride)
	elif _state_is_walk:
		gait_distance=0.
	_state_is_walk=moving
	_state_is_run=running
	return _present_registered_run(elevation,body_size,squeeze) if running else _present(moving,elevation,body_size,squeeze)

func reset_air_pose(grounded:bool)->void:
	_state_is_swim=false
	_swim_last_elevation=NAN
	_state_is_run=false
	_air_seen=not grounded
	_landing_remaining=0.

func _present_registered_jump(phase:String,elevation:float,body_size:float,squeeze:float)->bool:
	var canonical:StringName=ALIASES.get(facing,facing)
	var frame:Dictionary=_air_bank.get(String(canonical)+"/"+phase,{})
	if frame.is_empty():return false
	_state_is_walk=false
	_state_is_run=false
	gait_distance=0.
	if _holding:frame=_hold_frame(canonical,phase,frame)
	return _render_frame(frame,ALIASES.has(facing),elevation,body_size,squeeze,-1,false)

func _present_registered_run(elevation:float,body_size:float,squeeze:float)->bool:
	var canonical:StringName=ALIASES.get(facing,facing)
	var stride:=float(_hero.stride_world)*_run_stride_factor
	var slot:=mini(floori(gait_distance/stride*4.),3)
	var frame:Dictionary=_run_bank.get(String(canonical)+"/run-"+str(slot),{})
	if frame.is_empty():return false
	if _holding:frame=_hold_frame(canonical,"run-"+str(slot),frame)
	return _render_frame(frame,ALIASES.has(facing),elevation,body_size,squeeze,slot,true)

func _present_registered_swim(elevation:float,body_size:float,squeeze:float)->bool:
	var canonical:StringName=ALIASES.get(facing,facing)
	var slot:=mini(floori(gait_distance/float(_hero.stride_world)*4.),3)
	var phase:="swim-"+str(slot)
	var frame:Dictionary=_swim_bank.get(String(canonical)+"/"+phase,{})
	if frame.is_empty():return false
	if _holding:frame=_hold_frame(canonical,phase,frame)
	return _render_frame(frame,ALIASES.has(facing),elevation,body_size,squeeze,slot,true)

func _present(walking:bool,elevation:float,body_size:float,squeeze:float)->bool:
	if _hero.is_empty():return false
	var canonical:StringName=ALIASES.get(facing,facing)
	var mirrored:=ALIASES.has(facing)
	var view:Dictionary=_hero.views[String(canonical)]
	var slot:=-1
	var frame:Dictionary=view.idle
	if walking:
		slot=_walking_slot(gait_distance/float(_hero.stride_world),view.walk.size())
		frame=view.walk[slot]
	if _holding:frame=_hold_frame(canonical,"walk-"+str(slot) if walking else "idle",frame)
	return _render_frame(frame,mirrored,elevation,body_size,squeeze,slot,walking)

func _hold_frame(canonical:StringName,phase:String,base:Dictionary)->Dictionary:
	var frame:Variant=_hold_bank.get(String(canonical)+"/"+phase)
	if not Bank.hold_frame(frame,hero_key):return base
	return frame

# A genuinely illustrated action cel shares exactly the normal atlas sampling
# and registered foot. It may never change the body's pose/position/size.
const ENCOUNTER_BANKS:={"leya":{"rect":[0,0,680,740],"pivot":[304,690],"actions":["recognize","point","hop"]},"toffi":{"rect":[0,0,432,520],"pivot":[216,485],"actions":["open","hug_high","hug_low"]},"miya":{"rect":[0,0,384,480],"pivot":[192,455],"actions":["nod","talk_a","talk_b","whisper"]},"yuki":{"rect":[0,0,440,512],"pivot":[220,486],"actions":["whisper","giggle","run_a","run_b","run_c","run_d"]},"ori":{"rect":[0,0,680,740],"pivot":[304,690],"actions":["show","point","giggle"]},"oni":{"rect":[0,0,440,735],"pivot":[200,703],"actions":["palm","talk_a","talk_b"]}}

func present_named_encounter(action:String,mirror:bool,elevation:float,body_size:float,squeeze:float)->bool:
	var bank:Dictionary=ENCOUNTER_BANKS.get(hero_key,{})
	if bank.is_empty() or action not in bank.actions or not is_finite(elevation) or not is_finite(body_size) or not is_finite(squeeze) or body_size<=0. or squeeze<=0.:return false
	var frame:Dictionary={"file":hero_key+"/encounter/"+action+".webp","rect":bank.rect,"pivot":bank.pivot,"unit":float(_hero.views.east.idle.unit)}
	facing=&"west" if mirror else &"east"
	gait_distance=0.
	_state_is_walk=false
	return _render_frame(frame,mirror,elevation,body_size,squeeze,-1,false)

# Independent full warning cels, with direction-specific original world
# units and the exact registered pivot. Never turn a front face backwards.
func present_hack_warning(direction:Vector2,elevation:float,body_size:float,squeeze:float,remaining:=-1.)->bool:
	if hero_key not in ["oni","yuki","miya","ori","toffi","leya"] or direction.is_zero_approx():return false
	var face:="east" if absf(direction.x)>=absf(direction.y) else ("south" if direction.y>=0. else "north")
	if face=="north":return false
	var mirror:=face=="east" and direction.x<0.
	var banks:Dictionary={"miya":{"rect":[0,0,440,480],"pivot":[220,455]},"yuki":{"rect":[0,0,440,512],"pivot":[220,486]},"oni":{"rect":[0,0,440,743],"pivot":[200,711]},"ori":{"rect":[0,0,680,740],"pivot":[304,690]},"toffi":{"rect":[0,0,432,520],"pivot":[216,485]},"leya":{"rect":[0,0,680,740],"pivot":[304,690]}}
	var bank:Dictionary=banks[hero_key]
	var folder:="reaction" if hero_key in ["toffi","leya"] else "warning"
	var action:=face
	if folder=="reaction" and remaining>=0.:
		var elapsed:=clampf(1.20-remaining,0.,1.20)
		if (hero_key=="toffi" and elapsed>.44) or (hero_key=="leya" and posmod(floori(elapsed/.18),2)==1):action+="_b"
	var frame:Dictionary={"file":hero_key+"/"+folder+"/"+action+".webp","rect":bank.rect,"pivot":bank.pivot,"unit":float(_hero.views[face].idle.unit)}
	facing=&"west" if mirror else StringName(face)
	gait_distance=0.
	_state_is_walk=false
	return _render_frame(frame,mirror,elevation,body_size,squeeze,-1,false)

func present_miya_swat(phase:String,mirror:bool,elevation:float,body_size:float,squeeze:float)->bool:
	if hero_key!="miya" or phase not in ["RAISE","TOUCH","FOLLOW"]:return false
	var frame:Dictionary={"file":"miya/warning/"+phase.to_lower()+".webp","rect":[0,0,440,480],"pivot":[220,455],"unit":float(_hero.views.east.idle.unit)}
	facing=&"west" if mirror else &"east"
	gait_distance=0.
	_state_is_walk=false
	return _render_frame(frame,mirror,elevation,body_size,squeeze,-1,false)

func _render_frame(frame:Dictionary,mirrored:bool,elevation:float,body_size:float,squeeze:float,slot:int,walking:bool)->bool:
	var tex:=_atlas(frame.file)
	if tex==null:
		_sprite.hide()
		return false
	var rect:=Rect2(Vector2(frame.rect[0],frame.rect[1]),Vector2(frame.rect[2],frame.rect[3]))
	if not Rect2(Vector2.ZERO,tex.get_size()).encloses(rect):
		_sprite.hide()
		return false
	var anchor:=Vector2(frame.pivot[0],frame.pivot[1])
	if mirrored:anchor.x=rect.size.x-anchor.x
	var base_unit:=Bank.world_unit(hero_key,float(frame.unit))
	var unit:float=base_unit*body_size
	var scale_xy:=Vector2(unit,unit*squeeze)
	_sprite.texture=tex
	_sprite.z_index=0
	_sprite.region_rect=rect
	var atlas_size:=tex.get_size()
	_native_material.set_shader_parameter("source_bounds",Vector4(rect.position.x/atlas_size.x,rect.position.y/atlas_size.y,rect.end.x/atlas_size.x,rect.end.y/atlas_size.y))
	if frame.file!=_palette_file:
		_palette_file=frame.file
		var tone:=Bank.palette_for_file(_palette_file)
		_native_material.set_shader_parameter("cel_palette_family",tone[0])
		_native_material.set_shader_parameter("cel_palette_delta",tone[1])
	_sprite.flip_h=mirrored
	_sprite.scale=scale_xy
	_sprite.position=-anchor*scale_xy-Vector2(0.,elevation)
	_sprite.show()
	active_cel=slot
	_last_displayed={"file":frame.file,"rect":rect,"original_anchor":Vector2(frame.pivot[0],frame.pivot[1]),"anchor":anchor,"unit":unit,"base_unit":base_unit,"mirror":mirrored,"walking":walking}
	_apply_lens_overlay(frame.file,rect)
	if frame.get("grip") is Array:
		var grip:=Vector2(frame.grip[0],frame.grip[1])
		if mirrored:grip.x=rect.size.x-grip.x
		_last_displayed["grip"]=grip
	return true

const PROFILE_SPECIAL_COUNTS:=Bank.SPECIAL_COUNTS

func _profile_special_frames(bank:String)->Array:
	if not PROFILE_SPECIAL_COUNTS.has(bank):return []
	if _special_banks.has(bank):return _special_banks[bank]
	var frames:=Bank.special_frames(hero_key,bank)
	_special_banks[bank]=frames
	return _special_banks[bank]

func present_profile_special(bank:String,contact:Vector2,mirrored:bool,slot:int,size:float,squeeze:float,closed:bool,layer_z:=0)->bool:
	if not contact.is_finite() or not is_finite(size) or size<=0. or not is_finite(squeeze) or squeeze<=0.:return false
	var frames:=_profile_special_frames(bank)
	if slot<0 or slot>=frames.size():return false
	_eyes_closed=closed
	_state_is_walk=false
	_state_is_run=false
	_air_seen=false
	_landing_remaining=0.
	facing=&"west" if mirrored else &"east"
	if not _render_frame(frames[slot],mirrored,0.,size,squeeze,slot,false):return false
	_sprite.position+=contact
	_sprite.z_index=layer_z
	return true

func present_profile_rider(contact:Vector2,mirrored:bool,slot:int,size:float,squeeze:float,closed:bool)->bool:
	return present_profile_special("ride",contact,mirrored,slot,size,squeeze,closed,3)

func set_profile_eyes(closed:bool)->void:
	_eyes_closed=closed
	if _last_displayed.is_empty():
		_native_material.set_shader_parameter("profile_lens_closed",false)
		return
	_apply_lens_overlay(_last_displayed.file,_last_displayed.rect)

func _load_lens_bank()->bool:
	if _lens_attempted:return not _lens_bank.is_empty() and _lens_texture!=null
	_lens_attempted=true
	var doc:=Bank.read(ROOT+hero_key+"/eyes/manifest.json")
	if not doc.get("frames") is Dictionary:return false
	_lens_texture=_atlas(hero_key+"/eyes/closed-lenses.webp")
	if _lens_texture==null:return false
	_lens_bank=doc.frames
	_native_material.set_shader_parameter("profile_lens_atlas",_lens_texture)
	return true

func _apply_lens_overlay(path:String,rect:Rect2)->void:
	_native_material.set_shader_parameter("profile_lens_closed",false)
	_last_displayed.erase("lens_patch")
	if not _eyes_closed or not _load_lens_bank():return
	var key:="%s:%d:%d"%[path,roundi(rect.position.x),roundi(rect.position.y)]
	var e:Variant=_lens_bank.get(key)
	# A rear-facing or already closed-eye art cel has no patch.
	# Deliberate exceptions are validated by the profile release gate.
	if not e is Dictionary:return
	if not e.get("patch_rect") is Array or e.patch_rect.size()!=4 or not e.get("atlas_rect") is Array or e.atlas_rect.size()!=4:return
	var p:=Rect2(Vector2(e.patch_rect[0],e.patch_rect[1]),Vector2(e.patch_rect[2],e.patch_rect[3]))
	var a:=Rect2(Vector2(e.atlas_rect[0],e.atlas_rect[1]),Vector2(e.atlas_rect[2],e.atlas_rect[3]))
	var dim:=_lens_texture.get_size()
	if p.size.x<=0. or p.size.y<=0. or p.size!=a.size or not Rect2(Vector2.ZERO,rect.size).encloses(p) or not Rect2(Vector2.ZERO,dim).encloses(a):return
	_native_material.set_shader_parameter("profile_lens_atlas",_lens_texture)
	_native_material.set_shader_parameter("profile_lens_target",Vector4(p.position.x/rect.size.x,p.position.y/rect.size.y,p.end.x/rect.size.x,p.end.y/rect.size.y))
	_native_material.set_shader_parameter("profile_lens_uv",Vector4(a.position.x/dim.x,a.position.y/dim.y,a.end.x/dim.x,a.end.y/dim.y))
	_native_material.set_shader_parameter("profile_lens_closed",true)
	_last_displayed["lens_patch"]=p

func registered_grip()->Vector2:
	if not _sprite.visible or not _last_displayed.has("grip"):return Vector2.INF
	return _sprite.transform*Vector2(_last_displayed.grip)

func registered_foot()->Vector2:
	return _sprite.transform*Vector2(_last_displayed.get("anchor",Vector2.ZERO)) if _sprite.visible else Vector2.INF

func set_encounter_eye(mode:int,elapsed:float)->void:
	if hero_key!="oni":return
	_native_material.set_shader_parameter("encounter_eye_mode",0.)
	if mode not in [1,2] or not is_finite(elapsed):return
	var mask:=_atlas("oni/encounter/palm-eye-mask.webp")
	if mask==null:return
	_native_material.set_shader_parameter("encounter_eye_mask",mask)
	_native_material.set_shader_parameter("encounter_eye_clock",elapsed)
	_native_material.set_shader_parameter("encounter_eye_mode",float(mode))

func set_remote_pigment(enabled:bool,hue:float)->void:
	_native_material.set_shader_parameter("remote_pigment_enabled",enabled)
	_native_material.set_shader_parameter("remote_pigment_hue",hue)

func set_temporary_pigment(enabled:bool,hue:float,vivid:bool)->void:
	_native_material.set_shader_parameter("temporary_pigment_enabled",enabled)
	_native_material.set_shader_parameter("temporary_pigment_hue",hue)
	_native_material.set_shader_parameter("temporary_pigment_vivid",vivid)
