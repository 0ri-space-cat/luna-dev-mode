extends "res://alpha2d/scripts/meadows/meadow_hero_locomotion.gd"
## Full illustrated cels, anchored to the actual body and driven by traveled
## distance, not synchronized time. No fallback to a pixel sprite.
const GroundPose=preload("res://alpha2d/scripts/meadows/meadow_ground_item_pose.gd")
const Fall=preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
var _body:Node
var _previous:=Vector2.ZERO
var _shadow:Sprite2D
var _shadow_base:=Vector2.ONE
var _display_size:=-1.0
var _custody_art:Sprite2D
const WAND_ART=preload("res://alpha2d/assets/meadows_slice/ui/tools/art/source/wand-moonstone.webp")

func mount(body:Node,key:String,shadow:Sprite2D)->bool:
	_body=body
	_previous=body.global_position
	_shadow=shadow
	_shadow_base=shadow.scale*Bank.stature(key)
	return configure(key)

# The editor owns only a visual draft. Reproject the currently registered
# cel immediately even while the world is paused; never move its foot or
# change the actual body, pose, shader, gaze, movement or clone stage.
func present_body_size(value:float)->void:
	_display_size=value
	_sync_size_projection()

func finish_body_size_preview()->void:
	_display_size=-1.
	_sync_size_projection()

func _visual_body_size()->float:
	return _body._active_body_size(_display_size) if _display_size>0. else _body.body_size

func _sync_size_projection()->void:
	if not is_instance_valid(_body) or _last_displayed.is_empty() or not _sprite.visible:return
	var shown:=_visual_body_size()
	var unit:float=float(_last_displayed.base_unit)*shown
	var shape:=Vector2(unit,unit*_body.visual_squeeze_ratio(shown))
	_sprite.scale=shape
	_sprite.position=-Vector2(_last_displayed.anchor)*shape-Vector2(0.,_body.motion.elevation)
	_last_displayed.unit=unit
	if is_instance_valid(_shadow):_shadow.scale=_shadow_base*shown
	if (_body.has_meta(&"meadow_real_wand_holder") or _body.has_meta(&"meadow_echo_wand_pose")):_present_custody_art(shown)

func _physics_process(_dt:float)->void:
	if not is_instance_valid(_body):return
	if is_instance_valid(_custody_art):_custody_art.hide()
	var at:Vector2=_body.global_position
	var traveled:=at-_previous
	_previous=at
	if _body.stowed or not _body.visible:
		reset_air_pose(_body.motion.grounded)
		_sprite.hide()
		_shadow.hide()
		return
	var support:=GroundPose.support_height(_body.position,_body.motion,_body.surfaces)
	_shadow.visible=is_finite(support) and not _body.is_carried()
	if _shadow.visible:
		_shadow.position=Vector2(0.,1.-support)
	var body_size:float=_visual_body_size()
	_shadow.scale=_shadow_base*body_size
	var intent:Vector2=_body.direction if _body._can_act() and not _body.is_attached() else Vector2.ZERO
	set_encounter_eye(0,0.)
	var closed_eyes:bool=_body.get_parameter("asleep")
	var swimming:bool=not _body.motion.grounded and _body.can_swim() and _body._current_water()!=null and _body._current_water().deep_basin
	if (_body.has_meta(&"meadow_real_wand_holder") or _body.has_meta(&"meadow_echo_wand_pose")):
		var speed:float=traveled.length()/maxf(_dt,0.001)
		step(traveled,intent,_body.motion.grounded,_body.motion.elevation,body_size,_body.visual_squeeze_ratio(body_size),_dt*_body.motion_time_scale(),_body.echo_run or _body.sprinting or speed>_body.WALK_SPEED*1.22,true,closed_eyes,swimming,_body.swim_intent if swimming else 0.)
		_present_custody_art(body_size)
		return
	if Fall.active(_body):
		var impact:Vector2=Fall.squash(_body)
		if present_profile_special("knockdown",Vector2(0.,-_body.motion.elevation),Fall.side(_body)<0.,Fall.frame(_body),body_size*impact.x,_body.visual_squeeze_ratio(body_size)*impact.y/impact.x,closed_eyes):return
	if not _body.miya_swat.is_empty() and _body.miya_swat.phase in ["RAISE","TOUCH","FOLLOW"] and _body.motion.grounded and _body._can_act():
		if present_miya_swat(_body.miya_swat.phase,_body.miya_swat.face<0,_body.motion.elevation,body_size,_body.visual_squeeze_ratio(body_size)):return
	if _body.hack_warning_remaining>0. and _body.motion.grounded and _body._can_act():
		var look:Vector2=_body.hack_warning_face
		if present_hack_warning(look,_body.motion.elevation,body_size,_body.visual_squeeze_ratio(body_size),_body.hack_warning_remaining):return
		step(Vector2.ZERO,look,true,_body.motion.elevation,body_size,_body.visual_squeeze_ratio(body_size))
		return
	# The sprint is a true physical movement with its own illustrated cels.
	# Choose the gait from remaining route distance so a saved run resumes
	# on the same step. If a body is blocked, stop showing footfalls.
	if _body.meeting_run and _body.motion.grounded and _body._can_act() and not traveled.is_zero_approx() and not _body.meeting_face.is_zero_approx():
		var distance:float=_body.position.distance_to(_body.meeting_goal)
		var slot:=posmod(-floori(distance/(24.*maxf(.25,body_size))),4)
		if present_named_encounter(["run_a","run_b","run_c","run_d"][slot],_body.meeting_face.x<0.,_body.motion.elevation,body_size,_body.visual_squeeze_ratio(body_size)):return
	var action:String=_body.meeting_pose
	if not action.is_empty() and _body._can_act() and not _body.meeting_face.is_zero_approx() and ((action!="hop" and _body.motion.grounded) or (action=="hop" and not _body.motion.grounded)):
		if present_named_encounter(action,_body.meeting_face.x<0.,_body.motion.elevation,body_size,_body.visual_squeeze_ratio(body_size)):
			if action=="palm":set_encounter_eye(_body.meeting_eye_mode,_body.meeting_eye_clock)
			return
	if _body.meeting_hold and _body._can_act() and _body.motion.grounded and not _body.meeting_face.is_zero_approx():
		# Actual stationary directional cel, not a fabricated special pose.
		step(Vector2.ZERO,_body.meeting_face,_body.motion.grounded,_body.motion.elevation,body_size,_body.visual_squeeze_ratio(body_size))
	else:
		var visual_dt:float=_dt*_body.motion_time_scale()
		var speed:float=traveled.length()/visual_dt if visual_dt>0. else 0.
		# Running follows real voluntary motion: actual sprint or haste/edited
		# speed, never an exaggerated walk after a blocked step or force alone.
		var running:bool=_body.sprinting or _body.meeting_run or _body.echo_run or speed>_body.WALK_SPEED*1.22
		step(traveled,intent,_body.motion.grounded,_body.motion.elevation,body_size,_body.visual_squeeze_ratio(body_size),visual_dt,running,false,closed_eyes,swimming,_body.swim_intent if swimming else 0.)


# The handle is pinned to each illustrated cel, not to an arbitrary body
# offset. All independent copies keep their normal, empty-handed poses.
func _present_custody_art(body_size:float)->void:
	var grip:=registered_grip()
	if not grip.is_finite():return
	if not is_instance_valid(_custody_art):
		_custody_art=Sprite2D.new()
		_custody_art.texture=WAND_ART
		_custody_art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(_custody_art)
	var turn_left:=facing in [&"south",&"south_east",&"west",&"north_west"]
	_custody_art.flip_h=turn_left
	var handle:=Vector2(.20,.77)
	if turn_left:handle.x=1.-handle.x
	var tilt:=deg_to_rad(20.) if facing==&"east" else (-deg_to_rad(20.) if facing==&"west" else 0.)
	_custody_art.rotation=tilt
	_custody_art.scale=Vector2.ONE*body_size*52./maxf(WAND_ART.get_width(),WAND_ART.get_height())
	_custody_art.position=grip-((handle-Vector2(.5,.5))*WAND_ART.get_size()*_custody_art.scale).rotated(tilt)
	_custody_art.show()
