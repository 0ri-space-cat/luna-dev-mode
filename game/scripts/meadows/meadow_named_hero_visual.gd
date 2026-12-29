extends "res://scripts/meadows/meadow_hero_locomotion.gd"
## Full illustrated cels, anchored to the actual body and driven by traveled
## distance, not synchronized time. No fallback to a pixel sprite.
const GroundPose=preload("res://scripts/meadows/meadow_ground_item_pose.gd")
var _body:Node
var _previous:=Vector2.ZERO
var _shadow:Sprite2D
var _shadow_base:=Vector2.ONE

func mount(body:Node,key:String,shadow:Sprite2D)->bool:
	_body=body
	_previous=body.global_position
	_shadow=shadow
	_shadow_base=shadow.scale
	return configure(key)

func _physics_process(_dt:float)->void:
	if not is_instance_valid(_body):return
	var at:Vector2=_body.global_position
	var traveled:=at-_previous
	_previous=at
	if _body.stowed or not _body.visible:
		_sprite.hide()
		_shadow.hide()
		return
	var support:=GroundPose.support_height(_body.position,_body.motion,_body.surfaces)
	_shadow.visible=is_finite(support) and not _body.is_carried()
	if _shadow.visible:
		_shadow.position=Vector2(0.,1.-support)
	var body_size:float=_body.body_size
	_shadow.scale=_shadow_base*body_size
	var intent:Vector2=_body.direction if _body._can_act() and not _body.is_attached() else Vector2.ZERO
	set_encounter_eye(0,0.)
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
		step(traveled,intent,_body.motion.grounded,_body.motion.elevation,body_size,_body.visual_squeeze_ratio(body_size))
