extends Node
## A held instrument, using Adventure's shared four-note language and real animal
## interest. Author 30.12: a full phrase resolves immediately while E is held.
const Music = preload("res://alpha2d/scripts/runtime2d/flute_2d.gd")
const Duration = preload("res://alpha2d/scripts/runtime2d/active_duration_2d.gd")
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const NOTE_KEYS := {KEY_UP:"U", KEY_DOWN:"D", KEY_LEFT:"L", KEY_RIGHT:"R"}
const FONT = preload("res://alpha2d/assets/meadows_slice/ui/font/CodeMono.ttf")
const HEARING := 170.0
const CREATURES := ["fox","turtle","cat"]
const HINT_SECONDS := 5.0
var view: Node
var playing := false
var music := Music.new()
var attraction := Duration.new(14.0)
var last_melody := ""
var _tones := {}
var _players := {}
var _hint := Label.new()
var _hint_seen := false
var _hint_remaining := 0.0
var _notes := Label.new()
var _draw_notes := ""
var _note_age := 0.0
var _rift_notes:=Label.new()
var _rift_phrase:=""
var _rift_index:=0
var _rift_note_clock:=0.0
var _rift_source:Dictionary={}



func setup(owner: Node, overlay: CanvasLayer) -> void:
	view = owner
	for letter: String in Music.GLYPHS:
		var player := AudioStreamPlayer.new()
		player.volume_db = -12.0
		_tones[letter] = Music.tone(letter)
		player.stream = _tones[letter]
		add_child(player)
		_players[letter] = player
	_style(_hint, 13, Color("#442b63"))
	_style(_notes, 19, Color("#fff1b1"))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#fcf4ffef")
	plate.border_color = Color("#ad82d9")
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(11)
	plate.content_margin_left = 10.0
	plate.content_margin_right = 10.0
	plate.content_margin_top = 5.0
	plate.content_margin_bottom = 5.0
	_hint.add_theme_stylebox_override("normal",plate)
	_hint.add_theme_constant_override("outline_size",0)
	_hint.text = "Удерживай E   •   ↑ ↓ ← →"
	overlay.add_child(_hint)
	overlay.add_child(_notes)
	_style(_rift_notes,19,Color("#c6fbff"))
	overlay.add_child(_rift_notes)


func _style(label: Label, font_size: int, color: Color) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color("#472a65"))
	label.add_theme_constant_override("outline_size",6)
	label.hide()


func held() -> bool:
	return is_instance_valid(view.actor) and view.hud.active_tool() == "flute" and view.tool_is_carried("flute")


func available() -> bool:
	return held() and view._can_use_scene_controls() and not view.get_tree().paused \
		and not view.hud.bag_open and not view.hud.catalog_open and view._drag_id.is_empty() \
		and not view.actor.is_attached() and not view.actor.has_passenger() \
		and (not is_instance_valid(view.notebook) or not view.notebook.has_focus_mode()) \
		and (not is_instance_valid(view.remote) or not view.remote.has_focus_mode())


func begin_interaction() -> bool:
	if not available():return false
	playing = true
	music.clear()
	last_melody = ""
	_draw_notes = ""
	view.fire.cancel_windup()
	view.click_walk.cancel()
	view.apply_player_input(Vector2.ZERO)
	return true


func route(event: InputEvent) -> bool:
	if playing and not available():
		cancel()
	if not event is InputEventKey:
		if playing and event is InputEventMouseButton and event.pressed:
			cancel()
		return false
	var key: Key = view._event_key(event)
	if key == KEY_E and playing:
		if event.echo:return true
		if not event.pressed:
			cancel(false)
		return true
	if not playing:
		return false
	if NOTE_KEYS.has(key):
		if event.pressed and not event.echo and music.note(NOTE_KEYS[key]):
			# The headless physics test has no audio device. The native/Web player
			# uses four pre-bound streams instead of reallocating them per note.
			if DisplayServer.get_name() != "headless":
				(_players[NOTE_KEYS[key]] as AudioStreamPlayer).play()
			_draw_notes = Music.arrows(music.phrase)
			_note_age = .44
			var resolved := Music.resolve(music.phrase)
			if not resolved.is_empty():
				last_melody = resolved
				perform(resolved)
				music.clear()
			elif music.phrase.length() >= Music.MAX_NOTES:
				music.clear()
		return true
	# Ordinary movement cannot interfere with the melody. Opening another
	# surface or switching control cancels instead of submitting a partial tune.
	if key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_SPACE]:
		return true
	if event.pressed and not event.echo:
		cancel()
	return false


func cancel(stop_audio := true) -> void:
	playing = false
	music.clear()
	if stop_audio:
		for player: AudioStreamPlayer in _players.values(): player.stop()
		_draw_notes = ""
		_notes.hide()


func perform(melody: String) -> bool:
	if not available():
		return false
	match melody:
		"M02":
			attraction.start()
			return true
		"M11":
			var heard := false
			for id: String in view.entities.list_ids():
				var animal := view.entities.get_entity(id) as Body
				if _hears(animal) and animal.try_fall_asleep(30.0):
					heard = true
			return heard
	return false # Other canonical phrases need their actual destination/system.


func perform_ground(source:Dictionary)->bool:
	if source.get("id")!="flute" or not view.rift.source_live(source):return false
	var heard:=false
	for id:String in view.entities.list_ids():
		var animal:=view.entities.get_entity(id) as Body
		if not is_instance_valid(animal) or animal==view.actor or animal.stowed or animal.record.category not in CREATURES or not animal.get_parameter("alive") or animal.is_attached() or animal.has_passenger():continue
		if view.rift.ground_line(source,animal.position,animal.motion.elevation,HEARING) and animal.try_fall_asleep(30.):
			view.rift.affected_body(animal.entity_id,true)
			heard=true
	return heard

## Existing musical notes, not a bespoke soundtrack or simulated command.
## Local visual/audio queue only; actual command state belongs to the Rift row.
func rift_phrase(source:Dictionary,phrase:String)->bool:
	if playing or source.get("id")!="flute" or not view.rift.source_live(source):return false
	if phrase.is_empty() or phrase.length()>Music.MAX_NOTES:return false
	for letter:String in phrase:
		if not Music.GLYPHS.has(letter):return false
	_rift_source=source.duplicate()
	_rift_phrase=phrase
	_rift_index=0
	_rift_note_clock=0.
	return true

func _present_rift_phrase(dt:float)->void:
	if _rift_phrase.is_empty() or playing or not view.rift.source_live(_rift_source):
		_rift_notes.hide()
		_rift_phrase=""
		return
	_rift_note_clock+=maxf(0.,dt)
	if _rift_index==0 or _rift_note_clock>=.135:
		_rift_note_clock=0.
		if _rift_index>=_rift_phrase.length():
			_rift_phrase=""
			_rift_notes.hide()
			return
		var letter:String=_rift_phrase[_rift_index]
		if DisplayServer.get_name()!="headless":(_players[letter] as AudioStreamPlayer).play()
		_rift_index+=1
		_rift_notes.text=Music.arrows(_rift_phrase.substr(0,_rift_index))
		_rift_notes.show()
	var pos:Vector2=view.get_viewport().get_canvas_transform()*(Vector2(_rift_source.point)-Vector2(0,float(_rift_source.height)+55.))
	if _rift_source.get("held",false):pos=view.luna_screen()-Vector2(0,164.)
	var size:Vector2=view.get_viewport_rect().size
	_rift_notes.position=Vector2(clampf(pos.x+12.,12.,size.x-_rift_notes.get_combined_minimum_size().x-12.),clampf(pos.y,125.,size.y-100.))


func _hears(animal: Body) -> bool:
	if not is_instance_valid(animal) or animal == view.actor or animal.stowed \
		or animal.record.category not in CREATURES or not animal.get_parameter("alive") \
		or not animal.visible or animal.is_attached() or animal.has_passenger() \
		or animal.get_world_location_id() != view.actor.get_world_location_id():
		return false
	var from := Vector3(view.actor.position.x,view.actor.position.y,view.actor.motion.elevation+12.0)
	var to := Vector3(animal.position.x,animal.position.y,animal.motion.elevation+12.0)
	return from.distance_to(to) <= HEARING and Body.segment_clears_walls(from,to,view._walls)


func tick(dt: float) -> void:
	if playing and not available(): cancel()
	attraction.tick(dt)
	var rift_source:Dictionary=view.rift.flute_attraction_source()
	for id: String in view.entities.list_ids():
		var animal := view.entities.get_entity(id) as Body
		if not is_instance_valid(animal) or animal == view.actor or animal.record.category not in CREATURES:
			continue
		animal.music_interest = Vector2.INF
		var ordinary:=attraction.remaining>0. and _hears(animal)
		var anomalous:bool=not rift_source.is_empty() and not animal.stowed and not animal.is_attached() and not animal.has_passenger() and animal.get_parameter("alive") and view.rift.ground_line(rift_source,animal.position,animal.motion.elevation,HEARING)
		if (ordinary or anomalous) and animal.get_parameter("ai_enabled") \
			and not animal.get_parameter("asleep") and animal.get_parameter("control_source")=="NONE" \
			and animal.get_parameter("behavior_mode") in ["AUTO","WANDER","IDLE"] \
			and animal.get_parameter("luna_relation") not in ["HOSTILE","AFRAID"]:
			animal.music_interest=rift_source.point if anomalous else view.actor.position



func present(dt: float) -> void:
	_present_rift_phrase(dt if view.pause_world.mode.is_empty() else 0.)
	if playing and not available(): cancel()
	if not _hint_seen and available():
		_hint_seen = true
		_hint_remaining = HINT_SECONDS
	_hint_remaining = maxf(0.0,_hint_remaining-dt)
	_note_age = maxf(0.0,_note_age-dt)
	var anchor: Vector2 = view.luna_screen()
	var viewport: Vector2 = view.get_viewport_rect().size
	_hint.visible = available() and not playing and _hint_remaining > 0.0
	var offset := 82.0 * clampf(float(view.actor.body_size),.6,2.0)
	_hint.position = Vector2(clampf(anchor.x+offset,8.0,viewport.x-_hint.get_combined_minimum_size().x-10.0),clampf(anchor.y-181,10.0,viewport.y-34.0))
	_notes.visible = playing and not _draw_notes.is_empty()
	if _notes.visible:
		_notes.text = _draw_notes
		_notes.modulate.a = .84 + .16 * smoothstep(0.0,.22,_note_age)
		_notes.position = Vector2(clampf(anchor.x+offset,10.0,viewport.x-_notes.get_combined_minimum_size().x-10.0),clampf(anchor.y-185 - 9.0*(1.0-_note_age/.44),10.0,viewport.y-30.0))
