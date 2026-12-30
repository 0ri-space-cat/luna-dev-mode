extends Node3D
const Luna = preload("res://luna/luna.gd")
var clock := 0.
var walk := false
var mannequins := []
var camera := Camera3D.new()
func _ready():
	RenderingServer.set_default_clear_color(Color("e6f4df"))
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation.x = -.45559867
	camera.size = 3.36
	camera.position = Vector3.UP*1.21 + camera.basis.z*32.
	camera.current = true
	for i in 3:
		var actor = Luna.new()
		actor.position = Vector3((i-1)*1.79-.025,0,0)
		actor.rotation.y = [.35,PI/2.,PI+.54][i]
		add_child(actor)
		mannequins.append(actor)

func _unhandled_key_input(event):
	if event.pressed and event.keycode in [KEY_1,KEY_ESCAPE]:
		get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		return
	if event.pressed and not event.echo and event.keycode==KEY_SPACE:
		walk = not walk

func _process(delta):
	clock += delta
	for actor in mannequins:
		actor.pose(clock,float(walk),clock)
