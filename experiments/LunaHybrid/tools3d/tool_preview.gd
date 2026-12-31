extends SubViewportContainer
## Transparent 3D tool thumbnails, same authored geometry as Luna's hands.
const Tools=preload("res://tools3d/held_tools.gd")
var viewport:SubViewport
var stage:Node3D
var camera:Camera3D
var model:Node3D
var tool_id:=""
func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	stretch=false
	viewport=SubViewport.new()
	viewport.size=Vector2i(192,192)
	viewport.transparent_bg=true
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(viewport)
	stage=Node3D.new();viewport.add_child(stage)
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;stage.add_child(camera)
	camera.current=true
	if not tool_id.is_empty():_populate()
func set_tool(id:String):
	tool_id=id
	if is_instance_valid(stage):_populate()
func preview_texture()->Texture2D:
	return viewport.get_texture() if is_instance_valid(viewport) else null
func _populate():
	if is_instance_valid(model):model.free()
	model=Tools.make(tool_id)
	if not is_instance_valid(model):return
	stage.add_child(model)
	var a:=Tools.bounds(model)
	var mid:=a.get_center()
	var side:=Vector3(2.9,1.7,2.4) if tool_id in ["gravity-gun","portal-gun","scanner"] else Vector3(1.1,2.4,4.0) if tool_id in ["time-button","laptop"] else Vector3(1.7,1.35,3.8)
	camera.position=mid+side
	camera.look_at(mid)
	camera.size=maxf(a.size.x,maxf(a.size.y,a.size.z))*1.28
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
