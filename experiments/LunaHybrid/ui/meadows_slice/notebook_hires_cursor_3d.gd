extends CanvasLayer
## Notebook-only adaptation of F6 meadow_hires_cursor.gd. The world cursor
## outside this UI is deliberately not changed by the 3D notebook port.
const Yuki=preload("res://assets/ui/cursor/yuki-pointer-hd.svg")
const YukiText=preload("res://assets/ui/cursor/yuki-text-hd.svg")
var panel:Control
var art:=TextureRect.new()
var _owns_hide:=false
var _inside:=true
func setup(owner:Control):
	panel=owner;layer=120;process_mode=Node.PROCESS_MODE_ALWAYS;art.mouse_filter=Control.MOUSE_FILTER_IGNORE;art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_SCALE;art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;art.hide();add_child(art)
	var win:=get_window();win.mouse_entered.connect(_entered);win.mouse_exited.connect(_left)
	panel.tree_exiting.connect(queue_free)
func _entered():_inside=true
func _left():_inside=false;release()
func release():
	art.hide()
	if _owns_hide:
		if Input.mouse_mode==Input.MOUSE_MODE_HIDDEN:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		_owns_hide=false
func _notification(what:int):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:release()
func _exit_tree():release()
func _process(_delta:float):
	if not is_instance_valid(panel) or not panel.is_visible_in_tree() or not panel._yuki_cursor_active or not _inside or not get_window().has_focus():release();return
	var pointer:=get_viewport().get_mouse_position()
	if not get_viewport().get_visible_rect().has_point(pointer):release();return
	var mode:=Input.mouse_mode
	if mode!=Input.MOUSE_MODE_VISIBLE and not _owns_hide:art.hide();return
	var shape:=Input.get_current_cursor_shape();var image:Texture2D=Yuki;var logical_size:=Vector2(36,36);var hotspot:=Vector2(3,3)
	if shape==Input.CURSOR_IBEAM:image=YukiText;logical_size=Vector2(24,24);hotspot=Vector2(12,12)
	elif shape not in [Input.CURSOR_ARROW,Input.CURSOR_POINTING_HAND]:release();return
	if mode==Input.MOUSE_MODE_VISIBLE:Input.mouse_mode=Input.MOUSE_MODE_HIDDEN;_owns_hide=true
	art.texture=image;art.size=logical_size;art.position=pointer-hotspot;art.show()
