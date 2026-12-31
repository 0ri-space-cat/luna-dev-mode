extends Node
## Four author-provided notes and phrase rules; only actual meadow effects
## are executed. No automatic song, discovery flag, or fictitious destination.
const Music=preload("res://scripts/runtime2d/flute_2d.gd")
const FONT=preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
const NOTES={KEY_UP:"U",KEY_DOWN:"D",KEY_LEFT:"L",KEY_RIGHT:"R"}
const HEARING_PIXELS:=170.
var g:Node
var w:Node
var playing:=false
var music=Music.new()
var last_melody:=""
var last_effect:=false
var attraction_remaining:=0.
var players:Dictionary={}
var note_label:=Label.new()
var draw_notes:=""
var notes_age:=0.
func setup(gameplay:Node):
	g=gameplay;w=g.world
	for letter:String in Music.GLYPHS:
		var player:=AudioStreamPlayer.new();player.volume_db=-12.;player.stream=Music.tone(letter);add_child(player);players[letter]=player
	note_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	note_label.add_theme_font_override("font",FONT)
	note_label.add_theme_font_size_override("font_size",19)
	note_label.add_theme_color_override("font_color",Color("#fff1b1"))
	note_label.add_theme_color_override("font_outline_color",Color("#472a65"))
	note_label.add_theme_constant_override("outline_size",6)
	g.hud.add_child(note_label);note_label.hide()
func available()->bool:
	return g.active_tool=="flute" and g.tool_is_carried("flute") and not g.modal() and not get_tree().paused and not g.portals.player_transit.active() and not g.door_runtime.busy() and not g.camera_runtime.released_luna and not g.phantom_wand.active() and not g.slap.busy() and g.inventory.dragging_id.is_empty() and w.player.is_on_floor()
func begin()->bool:
	if not available():return false
	g.cancel_pointer();g.click_goal=Vector3.INF;g.click_run=false;g.magic_held=false;w.jump_queued=false
	playing=true;music.clear();draw_notes="";last_melody="";last_effect=false
	return true
func cancel(stop_audio:=true):
	playing=false;music.clear();draw_notes="";note_label.hide()
	if stop_audio:
		for player:AudioStreamPlayer in players.values():player.stop()
func route(event:InputEvent)->bool:
	if not playing:return false
	if not available():cancel();return false
	if event is InputEventMouseButton and event.pressed:cancel();return false
	if not event is InputEventKey:return false
	var key:Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	if key==KEY_E:
		if not event.pressed:cancel(false)
		return true
	if NOTES.has(key):
		if event.pressed and not event.echo and music.note(NOTES[key]):
			if DisplayServer.get_name()!="headless":players[NOTES[key]].play()
			draw_notes=Music.arrows(music.phrase);notes_age=.44
			var resolved:String=Music.resolve(music.phrase)
			if not resolved.is_empty():last_melody=resolved;last_effect=perform(resolved);music.clear()
			elif music.phrase.length()>=Music.MAX_NOTES:music.clear()
		return true
	if key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT,KEY_SPACE]:return true
	if event.pressed and not event.echo:cancel()
	return false
func hears(body:Node3D)->bool:
	if not is_instance_valid(body) or body.stored or body.held or body.portal_pending() or body.in_stasis() or not body.visible or not bool(body.get_parameter("alive")):return false
	if (body.global_position.x>20.)!=(w.player.global_position.x>20.):return false
	if w.stage.source_point(body.global_position).distance_to(w.stage.source_point(w.player.global_position))>HEARING_PIXELS:return false
	var q:=PhysicsRayQueryParameters3D.create(w.player.global_position+Vector3.UP*.43,body.global_position+Vector3.UP*.35*body.size_current,1|8)
	q.exclude=[w.player.get_rid(),body.get_rid()]
	return w.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func perform(melody:String)->bool:
	if not playing or not available():return false
	match melody:
		"M02":attraction_remaining=14.;return true
		"M11":
			var heard:=false
			for body in g.foxes.values():
				if hears(body) and body.try_music_sleep(30.):heard=true
			return heard
	return false
func tick(sim_dt:float,real_dt:float):
	if playing and not available():cancel()
	attraction_remaining=maxf(0.,attraction_remaining-sim_dt)
	for body in g.foxes.values():
		if not is_instance_valid(body):continue
		body.music_goal=Vector3.INF
		if attraction_remaining<=0. or not hears(body) or not bool(body.get_parameter("ai_enabled")) or bool(body.get_parameter("asleep")):continue
		if body.get_parameter("behavior_mode") not in ["AUTO","WANDER","IDLE"] or body.get_parameter("luna_relation") in ["HOSTILE","AFRAID"]:continue
		body.music_goal=w.player.global_position
	notes_age=maxf(0.,notes_age-real_dt)
	note_label.visible=playing and not draw_notes.is_empty()
	if note_label.visible:
		var p:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*1.95*w.physical_size)
		var viewport:Vector2=w.get_viewport().get_visible_rect().size
		note_label.text=draw_notes;note_label.modulate.a=.84+.16*smoothstep(0.,.22,notes_age)
		note_label.position=Vector2(clampf(p.x+38.,10.,viewport.x-note_label.get_combined_minimum_size().x-10.),clampf(p.y-9.*(1.-notes_age/.44),10.,viewport.y-30.))
