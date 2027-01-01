extends RefCounted
## A small, nonlethal physical swat. Contact is resolved on the strike frame,
## not when the pointer first goes down. It never works through a wall.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Fauna=preload("res://alpha2d/scripts/skeleton/fauna_body_2d.gd")
const Tools=preload("res://alpha2d/scripts/meadows/meadow_tool_showcase.gd")
const Sockets=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd")
const WINDUP:=.105
const RECOVERY:=.30
const NORMAL_PUSH_SPEED:=95.0
const MAX_COMIC_SPEED:=1800.0
const MAX_COMIC_LIFT:=250.0
# Ground-plane equivalents of the actual strike cel, measured conservatively
# from the planted foot to the hand / crescent at the east and west poses.
# The wand art reaches 94..101 world px, the palm 70..72, tool fist 65..68.
# The old 35 px foot-only reach did not even reach the visible hand.
const WAND_REACH:=90.
const PALM_REACH:=66.
const TOOL_FIST_REACH:=63.
const CONTACT_RADIUS:=8.
var age:=-1.0
var heading:=Vector2.RIGHT
var caster:Body
var tool:=""
var contacts:=0
var last_target:=""
var low_contact:=false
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
	# If the player deliberately points to a visible creature's drawn
	# head/tail, aim its body plane instead of the projected screen point.
	# This is only the initial direction, never a homing target.
	var candidates:Array[Dictionary]=[]
	for id:String in world.entities.list_ids():
		var body:Body=world.entities.get_entity(id)
		if not body is Fauna or not world._hack_body_visible(body) or body.get_world_location_id()!=caster.get_world_location_id():continue
		var art:Sprite2D=world._visual_for_target(id)
		if not is_instance_valid(art) or art.texture==null or not art.is_visible_in_tree():continue
		var local:=art.get_global_transform_with_canvas().affine_inverse()*screen
		if Sockets.visible_bounds(art).has_point(local) and art.is_pixel_opaque(local):candidates.append({"body":body,"art":art})
	var pointed:Body=world._frontmost_painted_body(candidates,screen) if not candidates.is_empty() else null
	heading=(pointed.position if is_instance_valid(pointed) else Vector2(addressed.x,addressed.y))-caster.position
	if heading.length_squared()<.01:heading=world.moon.locomotion_heading()
	if heading.length_squared()<.01:heading=Vector2.RIGHT
	heading=heading.normalized()
	last_target=""
	# Lock the presentation at wind-up from the same real reachable target
	# that the contact sweep will test again; never steer the blow afterward.
	low_contact=_is_low_target(world,_find_contact(world))
	age=0.0
	return true

func cancel()->void:
	age=-1.0
	caster=null
	tool=""
	low_contact=false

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
	var mode:=strike_mode()
	var frame:=0 if age<WINDUP else (1 if age<.19 else 2)
	# Authored full cels, grips and own drawn lens patches in all eight
	# directions; no open-eye art replaces a held closed-eye action.
	if world.moon.show_comic_nudge(facing,mode,frame,caster.motion.elevation,low_contact):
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

func strike_mode()->String:
	return "wand" if tool=="wand" else ("palm" if tool.is_empty() or tool=="luna-door" else "tool")

func strike_reach()->float:
	var amount:=PALM_REACH
	match strike_mode():
		"wand":amount=WAND_REACH
		"tool":
			# The held object is registered on the fist, not a second wand.
			# Credit its actual displayed half extent, conservatively.
			amount=TOOL_FIST_REACH+minf(24.,clampf(float(Tools.GROUND_EDGE.get(tool,32.)),32.,52.)*.42)
	return amount*maxf(.05,caster.body_size)

func _is_low_target(world:Node,target:Body)->bool:
	if not is_instance_valid(target):return false
	var art:Sprite2D=world._visual_for_target(target.entity_id)
	if not is_instance_valid(art) or art.texture==null:return false
	var drawn:=Sockets.visible_bounds(art)
	var height:=absf(drawn.size.y*art.global_scale.y)+target.motion.elevation-caster.motion.elevation
	# Match a creature’s real projected silhouette, not its species or
	# a hidden size flag. Relative visual height remains correct at scale.
	return height<world.moon.IDLE_HEIGHT_WORLD*caster.body_size*.57

func _find_contact(world:Node)->Body:
	var best:Body=null
	var best_gap:=INF
	var reach:=strike_reach()
	var tip:=caster.position+heading*reach
	var width:=CONTACT_RADIUS*maxf(.05,caster.body_size)
	for id:String in world.entities.list_ids():
		var other:Body=world.entities.get_entity(id)
		if not other is Fauna or not world._hack_body_visible(other) or not other.get_parameter("alive") or other.is_attached() or other.get_world_location_id()!=caster.get_world_location_id():continue
		if absf(other.motion.elevation-caster.motion.elevation)>maxf(10.0,caster.body_height()*.28):continue
		var gap:=other.position-caster.position
		# A swept, finite arm capsule. Large bodies can be contacted at
		# their edge, but the swing cannot hit an unrelated subject behind
		# Luna, through a solid wall, or outside the painted reach.
		if gap.dot(heading)<=0. or gap.length()>reach+other.foot_radius()+width:continue
		var closest:=Geometry2D.get_closest_point_to_segment(other.position,caster.position,tip)
		if closest.distance_to(other.position)>other.foot_radius()+width:continue
		var from:=Vector3(caster.position.x,caster.position.y,caster.motion.elevation+caster.body_height()*.55)
		var to:=Vector3(other.position.x,other.position.y,other.motion.elevation+other.body_height()*.45)
		if not Body.segment_clears_walls(from,to,world._walls):continue
		if gap.length()<best_gap:
			best_gap=gap.length()
			best=other
	return best

func _contact(world:Node)->void:
	var best:=_find_contact(world)
	if not is_instance_valid(best):return
	best.take_nonlethal_damage(1,false)
	var speed:=push_velocity(caster,best)
	var mass:=best._total_mass()
	best.apply_impulse(caster.position.direction_to(best.position)*speed.x*mass,speed.y*mass)
	world.module_runtime.respond_to_attack(caster,best)
	contacts+=1
	last_target=best.entity_id
