extends CanvasLayer
## Draw approved vector artwork at its original logical size on the OUTER
## viewport. Avoid the OS upscaling a 32-pixel raster on Retina displays.
## The native mouse position, shapes and input routing remain authoritative.
const Prism=preload("res://alpha2d/assets/ui/cursor/prism.svg")
const Yuki=preload("res://alpha2d/assets/ui/cursor/yuki-pointer-hd.svg")
const YukiText=preload("res://alpha2d/assets/ui/cursor/yuki-text-hd.svg")
var world:Node
var shell:Node
var art:=TextureRect.new()
var _owns_hide:=false
var _inside:=true

func setup(view:Node, host:Node=null)->void:
	world=view
	shell=host
	layer=120
	process_mode=Node.PROCESS_MODE_ALWAYS
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_SCALE
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	art.hide()
	add_child(art)
	var win:=get_window()
	win.mouse_entered.connect(_entered)
	win.mouse_exited.connect(_left)

func _entered()->void:
	_inside=true

func _left()->void:
	_inside=false
	_release()

func _release()->void:
	art.hide()
	if _owns_hide:
		if Input.mouse_mode==Input.MOUSE_MODE_HIDDEN:
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		_owns_hide=false

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release()

func _exit_tree()->void:
	_release()

func _process(_delta:float)->void:
	if not is_instance_valid(world) or not _inside or not get_window().has_focus():
		_release()
		return
	var pointer:=get_viewport().get_mouse_position()
	if not get_viewport().get_visible_rect().has_point(pointer):
		_release()
		return
	var clipped:=is_instance_valid(shell) and bool(shell.get("_cursor_clipped"))
	var shell_hidden:=clipped and bool(shell.get("_cursor_hidden_by_shell"))
	var mode:=Input.mouse_mode
	if mode!=Input.MOUSE_MODE_VISIBLE and not _owns_hide and not shell_hidden:
		art.hide()
		return
	var shape:=Input.get_current_cursor_shape()
	var notebook:Node=world.get("notebook")
	var yuki:=is_instance_valid(notebook) and bool(notebook.get("_yuki_cursor_active"))
	var image:Texture2D=Prism
	var logical_size:=Vector2(32,32)
	var hotspot:=Vector2(4,4)
	if clipped:
		pointer=shell.get("_clipped_pointer")
	elif yuki and shape in [Input.CURSOR_ARROW,Input.CURSOR_POINTING_HAND]:
		image=Yuki
		logical_size=Vector2(36,36)
		hotspot=Vector2(3,3)
	elif yuki and shape==Input.CURSOR_IBEAM:
		image=YukiText
		logical_size=Vector2(24,24)
		hotspot=Vector2(12,12)
	elif shape!=Input.CURSOR_ARROW:
		_release()
		return
	if mode==Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
		_owns_hide=true
	art.texture=image
	art.size=logical_size
	art.position=pointer-hotspot
	art.show()
