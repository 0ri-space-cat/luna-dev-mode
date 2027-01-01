extends "res://qa/notebook_f6_shell_3d.gd"
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Terminal=preload("res://mechanics/eternia_terminal_3d.gd")
var host:Node
var console:Control
func outer(local:Vector2)->Vector2:
 if is_instance_valid(host):
  var rect:Rect2=host.game_rect()
  return rect.position+local*rect.size/Vector2(host.game_viewport.size)
 return local
func submit(command:String,expect:bool=true):
 click(outer(console.field.get_global_rect().get_center()));await frames(2);assert(console.field.has_focus())
 console.field.text=command;tap(KEY_ENTER);await frames(4)
 assert(console.last_command.text==command.strip_edges() and console.field.text.is_empty() and console.status_icon.text==("✓" if expect else "×"),command+" "+console.feedback.text+" "+console.last_command.text)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_CONSOLE_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://luna_qa_notebook_console_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;panel=g.notebook.panel
 var fox:Node=g.foxes.MEADOWS_FOX;var turtle:Node
 for b in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="turtle":turtle=b
 assert(turtle!=null)
 var ids:Array=[w.player.get_instance_id(),w.player.get_rid(),fox.get_instance_id(),fox.get_rid(),turtle.get_instance_id(),turtle.get_rid()]
 var original_size:float=fox.get_parameter("size");var initial_roster:Array=g.foxes.keys();var initial_wands:Dictionary=g.wands.modes.duplicate(true)
 await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3);assert(not panel.dock_by_id.console.disabled)
 click(outer(panel.dock_by_id.console.get_global_rect().get_center()));await frames(4);console=panel.console
 assert(panel.wm.active=="console" and console._eligible() and console.field.max_length==128)
 await shot("01-original-console-empty")
 await submit("GET SCALE ENTITY.FOX");assert(console.feedback.text.begins_with("OK    SIZE = "));await shot("02-original-real-get")
 await submit("GET LUNA_RELATION ENTITY.TURTLE");assert(console.feedback.text.begins_with("OK    LUNA_RELATION = "))
 await submit("set  time  night");assert(g.world_clock.minute_of_day()==0 and w.daylight.night_mix>.8);await shot("03-original-real-night")
 await submit("WORLD_TIME 19:00");assert(g.world_clock.minute_of_day()==1140)
 await submit("timespeed 2");assert(g.world_clock.scale()==2.)
 await submit("SET TIME_SPEED NORMAL");assert(g.world_clock.scale()==1.)
 for command in ["TIMESPEED 0","SET TIME_SPEED 9","SET TIME_SPEED NaN","TIME 20:75","SET GAME_MODE WINDOWED","GAMEMODE CREATIVE","SET WAND_LEVEL DEVELOPER","SET SIZE ENTITY.FOX -1","SET SEE_INVISIBLE ENTITY.FOX ON","SPAWN FOX 21","SPAWN CAT","TP FOX","TP LUNA YUKI","TELEPORT META_WHITE_VOID","OS.EXEC()"]:
  await submit(command,false)
 assert(g.world_clock.scale()==1. and g.world_clock.minute_of_day()==1140 and fox.get_parameter("size")==original_size and g.foxes.keys()==initial_roster and g.wands.modes==initial_wands)
 console._submit("TIME NIGHT\nTIME DAY");assert(console.status_icon.text=="×" and g.world_clock.minute_of_day()==1140 and console.find_children("CurrentCommand","Label",true,false).size()==1);await shot("04-original-rejected")
 # Display changes the virtual game window only; the same notebook stays live.
 if is_instance_valid(host):
  await submit("SET DISPLAY_MODE WINDOWED");assert(host.display_mode=="WINDOWED" and console._eligible());await shot("05-real-virtual-windowed")
  await submit("SET DISPLAY_MODE FULLSCREEN");assert(host.display_mode=="FULLSCREEN" and console._eligible())
 else:await submit("SET DISPLAY_MODE WINDOWED",false)
 # The actual authored two addresses, physical shape clearance and same IDs.
 await submit("TELEPORT "+Terminal.LAKE_ADDRESS);assert(w.lake.inside and w.stage==w.lake.cave and w.player.global_position.x>20. and console._eligible());await shot("06-original-real-address")
 await submit("TP LUNA "+Terminal.MEADOW_ADDRESS);assert(not w.lake.inside and w.stage==w.lake.meadow and w.player.global_position.x<20.)
 await submit("TELEPORT "+fox.entity_id+" "+Terminal.LAKE_ADDRESS);assert(fox.global_position.x>20. and w.player.global_position.x<20. and not w.lake.inside)
 var before:Vector3=w.player.global_position
 await submit("TELEPORT "+Terminal.LAKE_ADDRESS,false);assert(w.player.global_position==before and not w.lake.inside)
 await submit("TP LUNA "+fox.entity_id);assert(w.lake.inside and w.player.global_position.distance_to(fox.global_position)<2. and w.player.global_position.distance_to(fox.global_position)>.2)
 await submit("TP LUNA "+Terminal.MEADOW_ADDRESS);assert(not w.lake.inside)
 await submit("TP "+fox.entity_id+" LUNA");assert(fox.global_position.x<20. and fox.global_position.distance_to(w.player.global_position)<2.)
 await submit("TP "+fox.entity_id+" "+Terminal.LAKE_ADDRESS);assert(fox.global_position.x>20.)
 await submit("GET MASS ENTITY.FOX");assert(console.feedback.text.begins_with("OK    MASS = "))
 assert(ids==[w.player.get_instance_id(),w.player.get_rid(),fox.get_instance_id(),fox.get_rid(),turtle.get_instance_id(),turtle.get_rid()] and g.foxes.keys()==initial_roster)
 tap(KEY_ESCAPE);await frames(hz);assert(not console._eligible() and not panel.visible and not w.lake.inside)
 console._submit("TIME NIGHT");assert(g.world_clock.minute_of_day()>=1140)
 assert(fox.global_position.x>20. and not fox.portal_pending() and fox.get_instance_id()==ids[2]);await shot("07-real-game-after-console")
 # The supported commands continue through the existing actual portable
 # save transaction; the staged scene has new RIDs and same logical IDs.
 var profile:=Profile.new();var payload:=profile.capture(g)
 assert(not payload.is_empty(),profile.last_rejection)
 assert(payload.core.region=="MEADOWS" and g.world_history.address(g.world_history.restore_core.read_vec(payload.core.fauna[fox.entity_id].position))=="DUPLICATION_LAKE")
 var path:="user://luna_hybrid_profile_qa_console_%d_%s.json"%[hz,"shell" if is_instance_valid(host) else "direct"]
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 var builder:=StageBuilder.new();root.add_child(builder);var store:=Store.new();var seen:Dictionary={}
 builder.staging_restored.connect(func():
  var staged:Node=builder.staging_game;var b:Node=staged.foxes.get(fox.entity_id)
  seen["ok"]=is_instance_valid(b) and b.get_rid()!=fox.get_rid() and b.global_position.distance_to(g.world_history.restore_core.read_vec(payload.core.fauna[fox.entity_id].position))<.004 and staged.world_clock.minute_of_day()==int(payload.core.clock.minute) and staged.world.lake.inside==false)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);assert(seen.get("ok",false))
 var saved:Dictionary=store.read(Profile.valid_payload,path);assert(not saved.is_empty() and saved.core.fauna.has(fox.entity_id))
 assert(ids==[w.player.get_instance_id(),w.player.get_rid(),fox.get_instance_id(),fox.get_rid(),turtle.get_instance_id(),turtle.get_rid()])
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder.queue_free()
 print("PASS original Yuki console actual UI and exact command grammar, GET, clock/rate, virtual display, two native collision-checked addresses and stable bodies, portable staged save ",hz);quit()
