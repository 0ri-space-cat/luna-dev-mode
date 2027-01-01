extends Node2D
## Reactive magic armor. State follows the actual bearer, not species, wand,
## target selection or current player. The visual never changes body geometry.
signal blocked(source_id:String,target_id:String,effect:String)
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Thermal=preload("res://alpha2d/scripts/skeleton/thermal_reactions_2d.gd")
const Effect=preload("res://alpha2d/scripts/meadows/element_vfx.gd")
const Sockets=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd")
const ABILITY:="CRYSTAL_ARMOR"
const SHELL:=2.4
const RECOVERY:=6.0 # Includes the shell interval; attacks do not extend it.
var world:Node
var modules:Node
var states:Dictionary={}
var cues:Dictionary={}

func setup(owner:Node,runtime:Node)->void:
	world=owner
	modules=runtime
	z_index=4

func remaining(body:Body)->float:
	if not is_instance_valid(body) or not modules.active(body,ABILITY):return 0.0
	return float(states.get(body.entity_id,{}).get("shell",0.0))

func intercept(target:Body,source:Body,effect:String)->bool:
	# Only confirmed harmful magic contact can trigger the shell. Physical
	# forces, ongoing environmental burns and ordinary motion remain real.
	if effect not in ["PYRO","ICE","ELECTRO"] or not is_instance_valid(source) or not is_instance_valid(target) or source==target:return false
	if world.entities.get_entity(source.entity_id)!=source or world.entities.get_entity(target.entity_id)!=target:return false
	if not modules.living(source) or not modules.active(target,ABILITY) or source.stowed or target.stowed or target.ghost_phased or target.vortex_captured or target.has_meta(&"temporal_discrete"):return false
	if source.get_world_location_id()!=target.get_world_location_id() or source.world_motion_scale<=0.0 or target.world_motion_scale<=0.0 or not world.pause_world.mode.is_empty():return false
	# Fire that would only thaw a friend or be quenched is not damage.
	if effect=="PYRO" and (target.thermal_state.get("mode")=="frozen" or target.is_alchemically_wet() or target._current_water()!=null):return false
	if effect=="ICE" and not Thermal.can_chill(target):return false
	var id:=target.entity_id
	if states.has(id):
		if float(states[id].shell)<=0.0:return false
	else:
		states[id]={"shell":SHELL,"recovery":RECOVERY}
	blocked.emit(source.entity_id,id,effect)
	return true

func tick(dt:float)->void:
	if not is_instance_valid(world) or not world.pause_world.mode.is_empty():return
	for id in states.keys():
		var body:Body=world.entities.get_entity(id)
		if not is_instance_valid(body):
			states.erase(id)
			continue
		var row:Dictionary=states[id]
		if not modules.active(body,ABILITY) or body.stowed:row.shell=0.0
		var step:=dt*body.motion_time_scale()
		# Stowed or frozen-time creatures do not consume their recovery clock.
		if step>0.0 and not body.stowed:
			row.shell=maxf(0.0,float(row.shell)-step)
			row.recovery=maxf(0.0,float(row.recovery)-step)
		if row.recovery<=0.0:states.erase(id)

func snapshot()->Dictionary:
	var result:Dictionary={}
	for id in states:
		var body:Body=world.entities.get_entity(id)
		if not is_instance_valid(body):continue
		var row:Dictionary=states[id].duplicate()
		row.shell=remaining(body) if not body.stowed else 0.0
		result[id]=row
	return result

func restore(value:Variant)->bool:
	if not value is Dictionary or value.size()>world._entity_limit():return false
	var parsed:Dictionary={}
	for id in value:
		var row:Variant=value[id]
		if not id is String or not row is Dictionary or row.size()!=2:return false
		var shell:Variant=row.get("shell")
		var recovery:Variant=row.get("recovery")
		if not _number(shell,0.0,SHELL) or not _number(recovery,0.0,RECOVERY) or recovery<=0.0 or shell>recovery:return false
		var body:Body=world.entities.get_entity(id)
		if not is_instance_valid(body) or (shell>0.0 and (body.stowed or not modules.active(body,ABILITY))):return false
		parsed[id]={"shell":float(shell),"recovery":float(recovery)}
	states=parsed
	return true

static func _number(value:Variant,lo:float,hi:float)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=lo and float(value)<=hi

func _process(_dt:float)->void:
	if not is_instance_valid(world):return
	for id in cues.keys():
		var body:Body=world.entities.get_entity(id)
		if remaining(body)<=0.0:
			cues[id].queue_free()
			cues.erase(id)
	for id in states:
		var body:Body=world.entities.get_entity(id)
		var left:=remaining(body)
		if left<=0.0:continue
		var art:Sprite2D=world._visual_for_target(id)
		var visible_now:bool=not body.stowed and world.observer.luna_eyes_open and not world._underside_figure_active and body.get_world_location_id()==world.actor.get_world_location_id() and is_instance_valid(art) and art.texture!=null and art.is_visible_in_tree()
		if not visible_now:
			if cues.has(id):cues[id].hide()
			continue
		if not cues.has(id):
			var cue:=Effect.new()
			add_child(cue)
			cues[id]=cue
		var cel:Rect2=Sockets.visible_bounds(art)
		var top:=to_local(art.to_global(cel.position))
		var bottom:=to_local(art.to_global(cel.end))
		var bounds:=Rect2(top,bottom-top).abs()
		cues[id].show()
		cues[id].present_crystal_shell(bounds,SHELL-left,left)
