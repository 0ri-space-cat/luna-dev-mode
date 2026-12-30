extends RefCounted
## A small, nonlethal physical swat. Contact is resolved on the strike frame,
## not when the pointer first goes down. It never works through a wall.
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Fauna=preload("res://scripts/skeleton/fauna_body_2d.gd")
const WINDUP:=.105
const RECOVERY:=.30
const NORMAL_PUSH_SPEED:=95.0
const MAX_COMIC_SPEED:=1800.0
const MAX_COMIC_LIFT:=250.0
var age:=-1.0
var heading:=Vector2.RIGHT
var caster:Body
var tool:=""
var contacts:=0
var last_target:=""
func busy()->bool:return age>=0.0
func available(world:Node)->bool:
	return world._can_use_scene_controls() and world.active_character_key()=="LUNA" and not world._selected_pocket() and not world._magic_shift and not world.fire.channel_active() and world.fire.clock<0.0 and world._drag_id.is_empty() and not world.actor.is_attached() and not world.actor.has_passenger() and not world.module_runtime.hug.involved(world.actor)
func begin(world:Node,screen:Vector2)->bool:
	if busy() or not available(world) or not screen.is_finite() or not world.get_viewport_rect().has_point(screen) or not world.hud.hit(screen).is_empty():return false
	caster=world.actor
	tool=world.hud.active_tool() if world.tool_is_carried(world.hud.active_tool()) else ""
	if tool=="portal-gun":return false
	var projected:Vector2=world.get_viewport().get_canvas_transform().affine_inverse()*screen
	var addressed:Vector3=world.fire.point_for_click(projected)
	heading=Vector2(addressed.x,addressed.y)-caster.position
	if heading.length_squared()<.01:heading=world.moon.locomotion_heading()
	if heading.length_squared()<.01:heading=Vector2.RIGHT
	heading=heading.normalized()
	last_target=""
	age=0.0
	return true

func cancel()->void:
	age=-1.0
	caster=null
	tool=""

func tick(world:Node,dt:float)->void:
	if not busy():return
	if not available(world) or not is_instance_valid(caster) or caster!=world.actor or tool!=(world.hud.active_tool() if world.tool_is_carried(world.hud.active_tool()) else ""):
		cancel()
		return
	var before:=age
	age+=dt
	if before<WINDUP and age>=WINDUP:_contact(world)
	if age>=RECOVERY:
		cancel()
		return
	var facing:StringName=world.moon.DIRECTIONS[posmod(roundi(heading.angle()/(PI/4.0)),8)]
	var mode:="wand" if tool=="wand" else ("palm" if tool.is_empty() else "tool")
	var frame:=0 if age<WINDUP else (1 if age<.19 else 2)
	# Authored full cels and grips in all eight directions. A face-visible
	# closed-eye action keeps compatible fallback art until its eyes are drawn.
	if world.moon.show_comic_nudge(facing,mode,frame,caster.motion.elevation):
		# The actual held tool follows the new grip in this same physics
		# frame (the usual render pass also reconciles it). No one-frame lag.
		world._present_equipped_art()
		return
	if tool=="wand":
		# Existing authored physical wand cels; no magic or spell is emitted.
		world.moon.show_cast(facing,world.moon.CAST_READY if age<WINDUP else (world.moon.CAST_LEVEL if age<.19 else world.moon.CAST_LOWER),caster.motion.elevation)
	else:
		# Preserve the actual body and current held art, rather than borrowing
		# the wand from a casting frame. The dedicated hand cels are next.
		world.moon.show_pose(Vector2.ZERO,0.0,false,caster.motion.elevation,heading)
		world.moon.present_handheld_idle(caster.motion.elevation)

func swing_angle()->float:
	if not busy() or tool=="wand":return 0.0
	var side:=signf(heading.x) if absf(heading.x)>.01 else 1.0
	return side*deg_to_rad(lerpf(-24.,38.,smoothstep(0.0,WINDUP+.055,age)))*(1.0-smoothstep(WINDUP+.055,RECOVERY,age))

# Size and mass are separate existing laws: resizing changes the visual
# form, editing MASS changes its resistance. Convert the chosen velocity
# to a real impulse so both still matter. A tiny body gets a comic arc;
# a huge one barely budges, but every collision remains in the motion engine.
static func push_velocity(source:Body,target:Body)->Vector2:
	var size_ratio:=maxf(.05,source.body_size)/maxf(.05,target.body_size)
	var mass_ratio:=maxf(.001,source._total_mass())/maxf(.001,target._total_mass())
	var mass_factor:=sqrt(mass_ratio)
	var planar:=clampf(NORMAL_PUSH_SPEED*pow(size_ratio,2.0)*mass_factor,1.0,MAX_COMIC_SPEED)
	var loft:=MAX_COMIC_LIFT*smoothstep(1.05,4.0,size_ratio)*clampf(mass_factor,.15,1.0)
	return Vector2(planar,loft)

func _contact(world:Node)->void:
	var best:Body=null
	var best_gap:=INF
	for id:String in world.entities.list_ids():
		var other:Body=world.entities.get_entity(id)
		if not other is Fauna or not world._hack_body_visible(other) or not other.get_parameter("alive") or other.is_attached() or other.get_world_location_id()!=caster.get_world_location_id():continue
		if absf(other.motion.elevation-caster.motion.elevation)>maxf(10.0,caster.body_height()*.28):continue
		var gap:=other.position-caster.position
		var reach:=maxf(clampf(35.0*caster.body_size,24.0,56.0),caster.foot_radius()+12.0)+other.foot_radius()
		if gap.length()>reach or gap.normalized().dot(heading)<.54 or not caster._clear_step(other.position,minf(caster.motion.elevation,other.motion.elevation),other):continue
		if gap.length()<best_gap:
			best_gap=gap.length()
			best=other
	if not is_instance_valid(best):return
	best.take_nonlethal_damage(1,false)
	var speed:=push_velocity(caster,best)
	var mass:=best._total_mass()
	best.apply_impulse(caster.position.direction_to(best.position)*speed.x*mass,speed.y*mass)
	world.module_runtime.respond_to_attack(caster,best)
	contacts+=1
	last_target=best.entity_id
