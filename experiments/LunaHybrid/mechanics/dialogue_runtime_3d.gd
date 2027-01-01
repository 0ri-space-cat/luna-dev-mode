extends Node
## Encounter scripts own words and context. This service owns only modal
## input, illustration state, and the same typewriter/advance law as F6.
signal ended(id:String,completed:bool)
const View=preload("res://ui/meadows_slice/meadow_dialogue_3d.gd")
const Portraits=preload("res://ui/meadows_slice/meadow_dialogue_portraits.gd")
const MAX_LINE:=240
const MAX_LINES:=32
var game:Node
var view:Control
var registered:Dictionary={}
var lines:Array[Dictionary]=[]
var line_index:=0
var source:=""
var owns_pause:=false
var stage_id:=0
var old_hud:=true

func setup(owner:Node):
	game=owner
	process_mode=Node.PROCESS_MODE_ALWAYS
	view=View.new();view.name="IllustratedDialogue";game.hud.add_child(view)
func active()->bool:return owns_pause

static func valid_lines(raw:Variant,left:="LUNA",right:="")->bool:
	if left!="LUNA" or (not right.is_empty() and (right==left or not Portraits.NAMES.has(right))):return false
	if not raw is Array or raw.is_empty() or raw.size()>MAX_LINES:return false
	for row in raw:
		if not row is Dictionary or not row.get("speaker") is String or not row.get("emotion") is String or not row.get("text") is String:return false
		if row.speaker.is_empty() or row.speaker not in [left,right] or row.text.strip_edges().is_empty() or row.text.length()>MAX_LINE:return false
		if not View.has_expression(row.speaker,row.emotion):return false
		if View.expression(row.speaker,row.emotion)==null:return false
	return true

func register_lines(id:String,raw:Array,right:="")->bool:
	if not id.is_valid_identifier() or not valid_lines(raw,"LUNA",right):return false
	registered[id]={"lines":raw.duplicate(true),"right":right}
	return true

func can_begin()->bool:
	if active() or not is_instance_valid(game) or game.modal() or game.get_tree().paused or game.world.profile_staging:return false
	# The outside realm has exclusive native movement/Home/Escape custody.
	if is_instance_valid(game.world.temporal_realm) and game.world.temporal_realm.busy():return false
	if game.world_clock.superposition_active() and game.world_clock.affects_luna:return false
	# A frozen Luna cannot initiate a physical encounter; an exempt Luna can.
	if game.world_clock.luna_scale()<=0. or game.hud.utility_artifacts.hourglass_dragging or game.hud.utility_artifacts.compass_dragging:return false
	if game.world.player_outside or not game.eyes_open() or game.health<=0. or game.world.player.has_meta("alchemy_ice_active") or game.world.player.has_meta("alchemy_sink_active"):return false
	if game.portals.player_transit.active() or game.door_runtime.busy() or game.camera_runtime.released_luna or game.phantom_wand.active() or game.ride.busy() or game.hand_carry.busy() or game.time_forward.active() or game.luna_nap.active():return false
	if game.hud.hud.bag_open or not game.inventory.dragging_id.is_empty() or not game.pockets.drag.is_empty() or game.pockets.busy():return false
	return game.world.player.is_on_floor()

# Only an authored encounter can call begin; no world NPC or fabricated
# encounter is spawned by this service. The encounter validates proximity.
func begin(id:String)->bool:
	if not registered.has(id) or not can_begin():return false
	var record:Dictionary=registered[id]
	game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false;game.magic_held=false;game.direct_hack.e_down=false
	game.world.jump_queued=false
	old_hud=game.hud.hud.visible;game.hud.hud.hide()
	stage_id=game.world.stage.get_instance_id()
	lines.assign(record.lines.duplicate(true));line_index=0;source=id
	owns_pause=true;game.get_tree().paused=true
	view.open("LUNA",record.right);view.show_line(lines[0])
	return true

func advance():
	if not active():return
	if not view.complete():view.reveal_all();return
	if line_index+1>=lines.size():finish(true);return
	line_index+=1;view.show_line(lines[line_index])

func finish(completed:=false):
	if not active():return
	var id:=source
	source="";owns_pause=false;view.close();lines.clear();line_index=0
	game.hud.hud.visible=old_hud;game.get_tree().paused=false
	ended.emit(id,completed)

func _process(_dt:float):
	if active() and (not game.get_tree().paused or game.world.stage.get_instance_id()!=stage_id):
		finish(false)

func _input(event:InputEvent):
	if not active():return
	if event is InputEventKey and event.pressed and not event.echo:
		var key:Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if key==KEY_ESCAPE:finish()
		elif key in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:advance()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and view.panel.has_point(event.position):advance()
	get_viewport().set_input_as_handled()

func _exit_tree():
	if owns_pause and get_tree()!=null:
		owns_pause=false;get_tree().paused=false
