extends "res://qa/notebook_console_3d.gd"
const State=preload("res://mechanics/eternia_console_state_3d.gd")
func open_console():
 await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3)
 click(outer(panel.dock_by_id.console.get_global_rect().get_center()));await frames(4);console=panel.console;assert(console._eligible())
func actual_bodies(species:String)->Array:
 var result:Array=[]
 for b in g.foxes.values():
  if b.species==species:result.append(b)
 return result
func new_species(old:Array,species:String)->Node:
 for b in actual_bodies(species):
  if b.entity_id not in old:return b
 return null
func quiet_profile()->Dictionary:
 var profile:=Profile.new()
 for i in 200:
  var state:=profile.capture(g)
  if not state.is_empty():return state
  await frames(1)
 assert(false,profile.last_rejection);return {}
func start_world(tag:String):
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://luna_qa_console_species_%s_%d.cfg"%[tag,hz];DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;panel=g.notebook.panel
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_SPECIES_PROOF")
 await start_world("original")
 var fox:Node=g.foxes.MEADOWS_FOX;var initial:Array=g.foxes.keys();var serial_before:int=g.serial
 for b in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await open_console();await submit("SPAWN FOX");assert(console.feedback.text=="OK    SPAWN FOX × 1" and g.serial==serial_before+1)
 var other:Node=new_species(initial,"fox");assert(other!=null and other.entity_id!=fox.entity_id and other.get_rid()!=fox.get_rid() and other.record.get_components().is_empty() and other.get_meta(&"profile_spawn_origin")=="console_spawn")
 other.record.set_parameter("behavior_mode","IDLE");other.record.set_parameter("ai_enabled",false)
 var other_id:String=other.entity_id;var ids:Array=[fox.get_instance_id(),fox.get_rid(),other.get_instance_id(),other.get_rid()]
 await submit("TP FOX "+Terminal.LAKE_ADDRESS,false)
 await submit("TP "+other_id+" "+Terminal.LAKE_ADDRESS);assert(other.global_position.x>20. and fox.global_position.x<20.)
 var pairs=[["MASS","mass","3.5"],["GRAVITY_SCALE","gravity_scale","0.24"],["BOUNCINESS","bounciness","0.6"],["LUNA_RELATION","luna_relation","LOVE"],["MOVE_SPEED","speed","0.5"],["BODY_SIZE","size","1.2"]]
 for p in pairs:
  await submit("SET %s ENTITY.FOX %s"%[p[0],p[2]])
  var raw:Variant=p[2] if p[1]=="luna_relation" else float(p[2]);var actual:Variant=State.actual("fox",p[1],raw)
  for b in [fox,other]:
   assert(b.get_parameter(p[1])==actual or (actual is float and is_equal_approx(float(b.get_parameter(p[1])),actual)),str([p,actual,b.get_parameter(p[1])]))
 assert(is_equal_approx(other.gravity_scale,.24) and is_equal_approx(fox.physics_material_override.bounce,.6) and is_equal_approx(fox.mass,float(fox.get_parameter("mass"))))
 await submit("GET MASS ENTITY.FOX");assert(console.feedback.text=="OK    MASS = 3.5");await shot("01-original-global-dial-exact")
 var prior:Dictionary=g.notebook.terminal.defaults.duplicate(true);other.set_meta(&"temporal_discrete",true)
 await submit("SET GRAVITY_SCALE ENTITY.FOX 2",false);assert(g.notebook.terminal.defaults==prior and is_equal_approx(float(fox.get_parameter("gravity_scale")),.24));other.remove_meta(&"temporal_discrete")
 for command in ["SET GRAVITY_SCALE ENTITY.FOX -1","SET MASS ENTITY.FOX 0","SET BOUNCINESS ENTITY.FOX NAN","SET LUNA_RELATION ENTITY.FOX TRUE","SET LUNA_RELATION ENTITY.FOX UNKNOWN","SET MASS "+fox.entity_id+" 2","SET SEE_INVISIBLE ENTITY.FOX ON","SPAWN FOX 21","SPAWN CAT"]:await submit(command,false)
 assert(g.notebook.terminal.defaults==prior)
 var before_spawn:Array=g.foxes.keys();await submit("SPAWN FOX");var third:Node=new_species(before_spawn,"fox");assert(third!=null and third.record.get_components().is_empty())
 third.record.set_parameter("behavior_mode","IDLE");third.record.set_parameter("ai_enabled",false)
 for p in pairs:
  assert(third.get_parameter(p[1])==fox.get_parameter(p[1]) or (third.get_parameter(p[1]) is float and is_equal_approx(float(third.get_parameter(p[1])),float(fox.get_parameter(p[1])))))
 await submit("GET MASS ENTITY.FOX");assert(console.feedback.text=="OK    MASS = 3.5")
 # Original F6 individual editing law: no override of species defaults.
 assert(third.apply_changes({"mass":1.0}));await submit("GET MASS ENTITY.FOX");assert(console.feedback.text=="OK    MASS = 1.0 … 3.5",console.feedback.text)
 before_spawn=g.foxes.keys();await submit("SPAWN TURTLE");var turtle:Node=new_species(before_spawn,"turtle");assert(turtle!=null)
 turtle.record.set_parameter("behavior_mode","IDLE");turtle.record.set_parameter("ai_enabled",false)
 await submit("SET MASS ENTITY.TURTLE 2");await submit("SET GRAVITY_SCALE ENTITY.TURTLE 1.2")
 for b in actual_bodies("turtle"):assert(is_equal_approx(b.mass,float(State.actual("turtle","mass",2.))) and is_equal_approx(float(b.get_parameter("gravity_scale")),1.2))
 await shot("02-original-real-turtle-dial")
 assert(ids==[fox.get_instance_id(),fox.get_rid(),other.get_instance_id(),other.get_rid()])
 tap(KEY_ESCAPE);await frames(hz*2);assert(not console._eligible() and g.foxes.size()==initial.size()+3 and other.global_position.x>20. and fox.size_current>original_size_for(fox)-.02)
 for b in g.foxes.values():assert(not b.portal_pending())
 await shot("03-real-native-plain-spawns")
 var payload:Dictionary=await quiet_profile();var saved_ids:Array=g.foxes.keys();var saved_serial:int=g.serial;var defaults:Dictionary=g.notebook.terminal.defaults.duplicate(true);var live_rids:Dictionary={}
 for id:String in g.foxes:live_rids[id]=g.foxes[id].get_rid()
 assert(payload.core.console_state.births.size()==3 and payload.core.console_state.defaults==defaults and payload.core.console_state.dials.has(fox.entity_id))
 for id in payload.core.console_state.births:assert(payload.core.fauna[id].spawn_origin=="console_spawn" and payload.core.fauna[id].components.is_empty() and not payload.core.fauna[id].catalog_printed)
 var malformed:=payload.duplicate(true);malformed.core.console_state.births[other_id].serial=2147483647;assert(not Profile.valid_payload(malformed))
 malformed=payload.duplicate(true);malformed.core.console_state.births.erase(other_id);assert(not Profile.valid_payload(malformed))
 malformed=payload.duplicate(true);malformed.core.console_state.defaults.fox.gravity_scale=-1;assert(not Profile.valid_payload(malformed))
 malformed=payload.duplicate(true);malformed.core.console_state.dials[fox.entity_id].mass.actual=999.;assert(not Profile.valid_payload(malformed))
 # Nonportable raw edits never manufacture console history or defaults.
 var current:Dictionary=g.world_history.restore_core.capture(false)
 assert(not current.is_empty());var forged:=current.duplicate(true);forged.console_state.defaults.fox.gravity_scale=.5
 assert(g.world_history.restore_core._validate(forged).is_empty() and g.notebook.terminal.defaults==defaults)
 var path:="user://luna_hybrid_profile_qa_console_species_%d_%s.json"%[hz,"shell" if is_instance_valid(host) else "direct"]
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 var builder:=StageBuilder.new();root.add_child(builder);var store:=Store.new();var seen:Dictionary={}
 builder.staging_restored.connect(func():
  var staged:Node=builder.staging_game;seen["ok"]=staged.notebook.terminal.defaults==defaults and staged.foxes.keys()==saved_ids and staged.foxes[other_id].global_position.x>20. and staged.foxes[other_id].get_rid()!=live_rids[other_id] and staged.foxes[other_id].record.get_components().is_empty())
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);assert(seen.get("ok",false))
 var saved:Dictionary=store.read(Profile.valid_payload,path);assert(not saved.is_empty())
 if is_instance_valid(host):host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);host=null;await start_world("restored")
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,saved),profile.last_rejection)
 assert(g.notebook.terminal.defaults==defaults and g.foxes.keys()==saved_ids and g.serial==saved_serial and g.foxes[other_id].get_rid()!=live_rids[other_id]);await frames(hz);await shot("04-real-portable-loaded-fauna")
 await open_console();await submit("GET MASS ENTITY.FOX");assert(console.feedback.text=="OK    MASS = 1.0 … 3.5")
 before_spawn=g.foxes.keys();await submit("SPAWN FOX");var newborn:Node=new_species(before_spawn,"fox");assert(newborn!=null and g.serial==saved_serial+1 and not newborn.entity_id in saved_ids)
 for p in pairs:
  var raw:Variant=p[2] if p[1]=="luna_relation" else float(p[2]);var actual:Variant=State.actual("fox",p[1],raw)
  assert(newborn.get_parameter(p[1])==actual or (actual is float and is_equal_approx(float(newborn.get_parameter(p[1])),actual)))
 await shot("05-real-restored-default-spawn")
 await submit("SET GRAVITY_SCALE ENTITY.FOX 0")
 for b in actual_bodies("fox"):assert(is_zero_approx(float(b.get_parameter("gravity_scale"))) and is_zero_approx(b.gravity_scale))
 tap(KEY_ESCAPE);await frames(hz)
 # The actual original zero-gravity law suspends a free real native body,
 # not merely a label. Give the same authored fox an isolated airborne pose.
 var subject:RigidBody3D=g.foxes.MEADOWS_FOX;subject.record.set_parameter("ai_enabled",false)
 var at:Vector3=subject.global_position+Vector3.UP*.65
 subject.global_position=at;subject.linear_velocity=Vector3.ZERO;subject.angular_velocity=Vector3.ZERO;PhysicsServer3D.body_set_state(subject.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,subject.global_transform);PhysicsServer3D.body_set_state(subject.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,Vector3.ZERO)
 await frames(hz/2);assert(absf(subject.global_position.y-at.y)<.035 and absf(subject.linear_velocity.y)<.035);await shot("06-real-zero-gravity")
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder.queue_free();print("PASS F6 actual global SET arcades, cross-region native bodies, bounded plain SPAWN and portable logical provenance/defaults, malformed and raw history refusal ",hz);quit()
func original_size_for(b:Node)->float:return float(b.size_goal)
