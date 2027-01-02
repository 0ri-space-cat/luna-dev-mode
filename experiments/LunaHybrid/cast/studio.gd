extends Node3D
const Actor=preload("res://cast/actor.gd")
const GROUPS=[["luna","chibi"],["headphones","ponytail","courier","beanie","reader"],["ori","miya","yuki"],["oni","toffi","leya"],["oracle","administrator"]]
const LABELS=["clones","city","friends","friends2","keepers"]
var group:=0
var angle:=0.
var clock:=0.
var walking:=false
var models:=[]
var camera:=Camera3D.new()

func _ready():
	RenderingServer.set_default_clear_color(Color("fff1e0"))
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	camera.current=true
	present(0)

func present(index:int):
	for actor in models:actor.free()
	models.clear()
	group=wrapi(index,0,GROUPS.size())
	var ids:Array=GROUPS[group]
	var gap:=1.96 if group==4 else 1.52 if ids.size()<5 else 1.12
	camera.size=maxf(3.05,gap*ids.size()*.595)
	var focus:=Vector3(0,1.32 if group==4 else 1.20 if ids.size()<5 else .99,0)
	camera.look_at_from_position(focus+Vector3(0,1.0,9),focus)
	for i in ids.size():
		var actor=Actor.new()
		actor.character=ids[i]
		actor.name=ids[i]
		add_child(actor)
		models.append(actor)
		actor.position.x=(float(i)-.5*(ids.size()-1))*gap

func show_pose(yaw:float,t:float,moving:bool):
	for actor in models:
		actor.rotation.y=yaw
		var local_t:float=t+.21*models.find(actor)
		actor.pose(fposmod(t,1.),float(moving),local_t)

func _process(dt):
	clock+=dt
	angle+=dt*(Input.get_axis("ui_left","ui_right"))
	show_pose(angle,clock,walking)

func _unhandled_key_input(event):
	if event.pressed and not event.echo:
		match event.keycode:
			KEY_DOWN:present(group+1)
			KEY_UP:present(group-1)
			KEY_SPACE:walking=not walking

func _exit_tree():
	RenderingServer.set_default_clear_color(ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color"))
