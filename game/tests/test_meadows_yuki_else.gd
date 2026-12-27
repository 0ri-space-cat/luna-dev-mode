extends "res://tests/test_meadows_notebook.gd"
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Batch=preload("res://scripts/meadows/meadow_script_batch.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
var fps:=60
func frames(seconds:float):
	for i in ceili(seconds*fps):await physics_frame
	await process_frame

func trigger(w:Node,entry:Dictionary):
	entry.elapsed=float(entry.program.trigger.minutes)-.001
	await frames(.12)

func _test():
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var path:="user://yuki_else_%d_%d_%d.json"%[fps,root.size.x,OS.get_process_id()]
	var host:Node
	var w:Node
	if "--qa-else-host" in OS.get_cmdline_user_args():
		host=Session.instantiate()
		host.profile_path=path
		host.display_path=path+".cfg"
		Prefs.write_mode("FULLSCREEN",host.display_path)
		root.add_child(host)
		current_scene=host
		await frames(.3)
		w=host.world
	else:
		w=Entry.instantiate()
		w.profile_path=path
		root.add_child(w)
		current_scene=w
	await frames(.3)
	var book=w.notebook
	var bank=book._language
	var fox=w._fox
	assert(w.utility_artifacts.summons.spawn_plain("fox",1,{})==1)
	var second:Node
	for id in w.entities.list_ids():
		var body=w.entities.get_entity(id)
		if body!=fox and body.record.category=="fox":second=body
	assert(is_instance_valid(second))
	for body in [fox,second]:
		assert(body.set_parameter("ai_enabled",false) and body.set_parameter("behavior_mode","IDLE"))
	assert(Travel.move_to_address(w,second,Lake.ID))
	assert(second.location_id==Lake.ID and fox.location_id==w.LevelID)
	# Grammar rejects orphan/empty/duplicate alternatives and recursion just
	# as the primary branch. A field may occur once in *each* branch.
	var good:="EVERY 5 MIN IF ACTOR.MASS < 2 THEN SET ACTOR.MASS = 3 ELSE SET ACTOR.MASS = 1"
	var parsed:Dictionary=book._validate_source(good)
	assert(not parsed.is_empty() and bank.otherwise(parsed).size()==1)
	assert(book._validate_source(bank.format_program(parsed))==parsed)
	for bad in [
		"EVERY 5 MIN THEN SET ACTOR.MASS = 3 ELSE SET ACTOR.MASS = 1",
		"EVERY 5 MIN IF ACTOR.MASS < 2 THEN SET ACTOR.MASS = 3 ELSE",
		good+" ELSE SET ACTOR.SIZE = 1",
		good+" AND SET ACTOR.MASS = 2",
		good.replace("ELSE SET ACTOR","ELSE SET FOX"),
		"WHEN ACTOR.JUMPED IF ACTOR.MASS < 2 THEN SET ACTOR.MASS = 3 ELSE JUMP ACTOR",
		"WHEN ACTOR.HEALED IF ACTOR.MASS < 2 THEN SET ACTOR.MASS = 3 ELSE HEAL ACTOR BY 10",
		"EVERY 5 MIN IF LUNA.HP < 50 THEN SPAWN CAT ELSE SET ACTOR.SIZE = 1"]:
		assert(book._validate_source(bad).is_empty(),bad)
	assert(w.hud.activate_tool("laptop"))
	_key(w,KEY_ENTER)
	book._open_example({"source":"EVERY 5 MIN THEN SET ACTOR.MASS = 2","target":"fox","title":"Развилка"})
	await _button(book,"code")
	var initial:="NAME \"Развилка\"\nON NOTEBOOK\n\nEVERY 5 MIN\n   IF WORLD(FOX).MASS < 2\n      WORLD(FOX).MASS = 3\n   END\nEND"
	book._code.text=initial
	await _button(book,"done")
	assert(book.mode=="edit" and book._controls.has("toggle_branch"))
	assert(book._shell.get_global_rect().has_point(book._controls.toggle_branch.get_global_rect().get_center()))
	# Build ELSE through the real cards. Empty branch is visible; the
	# existing THEN remains unchanged. Same parameter can be in both.
	await _button(book,"toggle_branch")
	assert(book._else_view and not book._visible_has_actions())
	await _button(book,"plus_then")
	await _button(book,"bank")
	await _button(book,"field_mass")
	book._controls.slider.value=1.5
	await _button(book,"apply")
	assert(book.mode=="edit" and book._else_view)
	var program:Dictionary=book._validate_source(book.source)
	assert(program.action.value==3.0 and bank.otherwise(program)[0].value==1.5)
	await _button(book,"plus_then")
	await _button(book,"field_speed")
	book._controls.slider.value=1.4
	await _button(book,"apply")
	program=book._validate_source(book.source)
	assert(bank.actions(program).size()==1 and bank.otherwise(program).size()==2)
	# Removing the final guard must not silently erase alternate actions.
	book._clear_guards()
	assert(book._validate_source(book.source)==program)
	await _button(book,"plus_when")
	assert(book._controls.guard_clear.disabled)
	_key(w,KEY_ESCAPE)
	assert(book.mode=="edit")
	await _button(book,"toggle_branch")
	assert(not book._else_view and book._visible_actions(program)[0].value==3.)
	book._erase_action("mass")
	assert(book._validate_source(book.source)==program)
	var before:Array=book._draft_signature().duplicate(true)
	await _button(book,"code")
	var encoded:String=book._code.text
	assert(encoded.contains("ELSE") and encoded.contains("WORLD(FOX).MASS = 1.5"))
	# Invalid structural syntax must not alter a working document.
	for bad in [encoded.replace("ELSE","ELSE\n   ELSE"),encoded.replace("ELSE","END\n   ELSE"),encoded.replace("WORLD(FOX).MASS = 1.5","SPAWN(CAT, 1)")]:
		book._code.text=bad
		await _button(book,"done")
		assert(book.mode=="code" and not book._error.text.is_empty() and before==book._draft_signature())
	book._code.text=encoded
	await _button(book,"done")
	assert(book.mode=="edit" and before==book._draft_signature())
	await _button(book,"install")
	_key(w,KEY_ESCAPE)
	assert(not book.has_focus_mode() and book.installed.size()==1)
	var timer:Dictionary=book.installed.values()[0]
	# The actual queue only reserves the larger mutually exclusive branch.
	# One dispatch + one comparison + max(1,2) actions = four work units.
	var budget:=Batch.new()
	book._queue_body(budget,"BOOK",timer,fox)
	assert(budget.cost==4 and budget.jobs.size()==1 and not budget.overflow)
	assert(fox.set_parameter("mass",1.) and second.set_parameter("mass",3.))
	var before_runs:int=book.runs
	await trigger(w,timer)
	assert(fox.get_parameter("mass")==3.0 and second.get_parameter("mass")==1.5)
	assert(is_equal_approx(float(second.get_parameter("speed")),1.4) and book.runs==before_runs+2)
	# Both branches deliberately change the condition. They still execute
	# exactly once per recipient; on the following tick roles swap.
	await trigger(w,timer)
	assert(fox.get_parameter("mass")==1.5 and second.get_parameter("mass")==3.)
	assert(book.runs==before_runs+4)
	# Real damage event: true branch heals past threshold and may not
	# therefore also fire the ELSE action during the same event.
	_key(w,KEY_ENTER)
	book._open_example({"source":"WHEN ACTOR.HURT THEN HEAL ACTOR BY 10","target":"fox","title":"Проверка здоровья"})
	await _button(book,"code")
	book._code.text="NAME \"Проверка здоровья\"\nBIND FOX = "+JSON.stringify(fox.entity_id)+"\nON NOTEBOOK\nWHEN FOX.HURT\n   IF FOX.HEALTH < 50\n      FOX.HEAL(30)\n   ELSE\n      FOX.MASS = 4\n   END\nEND"
	await _button(book,"done")
	assert(book.mode=="edit")
	await _button(book,"install")
	_key(w,KEY_ESCAPE)
	await frames(.12)
	var hp:int=fox.get_parameter("health")
	assert(hp>50)
	fox.take_nonlethal_damage(hp-35)
	await frames(.12)
	assert(fox.get_parameter("health")==65 and fox.get_parameter("mass")==1.5)
	fox.take_nonlethal_damage(5)
	await frames(.12)
	assert(fox.get_parameter("health")==60 and fox.get_parameter("mass")==4.0)
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved))
	assert(restored.notebook.profile_snapshot().installed==saved.scripts.installed)
	var invalid:Dictionary=saved.scripts.duplicate(true)
	invalid.installed.BOOK.rows[0].source="EVERY 5 MIN THEN SET ACTOR.MASS = 3 ELSE SET ACTOR.MASS = 1"
	var prior_state:Dictionary=restored.notebook.profile_snapshot()
	assert(not restored.notebook.restore_profile(invalid))
	assert(restored.notebook.profile_snapshot()==prior_state)
	var rfox=restored.entities.get_entity(fox.entity_id)
	var rsecond=restored.entities.get_entity(second.entity_id)
	var rtimer:Dictionary=restored.notebook.installed.values()[0]
	await trigger(restored,rtimer)
	assert(rfox.get_parameter("mass")==1.5 and rsecond.get_parameter("mass")==1.5)
	assert(not w.script_recovery.busy() and w.script_recovery.serial==0)
	restored.queue_free()
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	print("YUKI ELSE OK: visual branches, code parity, real per-body condition, exclusive actions, event, profile")
	quit(0)
