extends "res://qa/alchemy_chill_3d.gd"
func _charge(b:Node3D)->Dictionary:return a.state.get(b.get_instance_id(),{}).get("charge",{})
func _same_charge(x:Dictionary,y:Dictionary)->bool:return is_equal_approx(float(x.remaining),float(y.remaining)) and int(x.entry_damage)==int(y.entry_damage) and x.armed==y.armed
func throw_to(id:String,b:RigidBody3D):
 assert(p.active_id()==id);a.last_launch_hit.clear();var screen:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.35)
 click(screen);await frames(1);assert(not p.owns(id))
 for i in ceili(hz*.65):
  if a.flights.is_empty():break
  await frames(1)
 assert(a.flights.is_empty() and a.last_launch_hit.get("target")==b.entity_id,str([a.last_launch_hit,b.global_position,w.player.global_position]))
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy
 witness={"hero":sa.state[sg.world.player.get_instance_id()].charge.duplicate(),"fox":sa.state[b.get_instance_id()].charge.duplicate(),"hero_rid":sg.world.player.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ELECTRO_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R07")==[{"id":"ELECTRO","value":8}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;var others:Array[RigidBody3D]=[]
 for b:RigidBody3D in g.foxes.values():
  if b!=fox:others.append(b)
 print("BODIES ",g.foxes.keys())
 assert(others.size()>=2)
 fox.relocate_local(w.player.global_position+Vector3.RIGHT*.66)
 others[0].relocate_local(w.player.global_position+Vector3.RIGHT*1.25)
 others[1].relocate_local(w.player.global_position+Vector3.RIGHT*1.87)
 for i in range(2,others.size()):others[i].relocate_local(w.player.global_position+Vector3.LEFT*(2.+float(i)*.45))
 await frames(hz/2)
 var hero_rid:RID=w.player.get_rid();var rid:RID=fox.get_rid()
 var hp0:float=g.health;var hp1:int=fox.hp;var hp2:int=others[0].hp;var hp3:int=others[1].hp
 var id:String=await brew(["Electro"]);tap(KEY_E)
 for i in hz:
  if not a.electro.flashes.is_empty():break
  await frames(1)
 assert(not p.owns(id) and not a.electro.flashes.is_empty());await shot("00-real-chain-flash")
 await frames(ceili(hz*.4))
 print("PULSE ",a.electro.last_contacts," ",a.electro.last_powers," hp ",[g.health,fox.hp,others[0].hp,others[1].hp]," positions ",[w.player.global_position,fox.global_position,others[0].global_position,others[1].global_position])
 assert(a.electro.last_contacts==["LUNA",fox.entity_id,others[0].entity_id,others[1].entity_id] and a.electro.last_powers==[8,6,4,2])
 assert(g.health==hp0-8. and fox.hp==hp1-6 and others[0].hp==hp2-4 and others[1].hp==hp3-2)
 assert(w.player.get_rid()==hero_rid and fox.get_rid()==rid and _charge(w.player).entry_damage==24 and _charge(fox).entry_damage==18)
 await shot("01-real-chain-charge")
 await _quiet()
 var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.temporary_statuses["@LUNA"].electric.armed)
 var l:Dictionary=temporal.temporary_statuses["@LUNA"].electric;var f:Dictionary=temporal.temporary_statuses.MEADOWS_FOX.electric
 var forged:Dictionary=temporal.duplicate(true);forged.temporary_statuses.MEADOWS_FOX.electric.entry_damage=49;assert(core._validate(forged,true).is_empty())
 await frames(ceili(hz*.3));assert(_charge(fox).remaining<f.remaining)
 assert(core.restore(temporal),core.last_rejection);assert(_charge(fox)==f and _charge(w.player)==l and w.player.get_rid()==hero_rid and fox.get_rid()==rid)
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_electro_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.hero_rid!=hero_rid and witness.fox_rid!=rid and _same_charge(witness.hero,saved.core.temporary_statuses["@LUNA"].electric) and _same_charge(witness.fox,saved.core.temporary_statuses.MEADOWS_FOX.electric))
 await shot("02-real-profile-charge")
 builder.queue_free()
 var wet:Vector3=_best_wet();var dry:Vector3=_dry_near(wet);assert(dry.is_finite())
 var before:int=fox.hp;fox.relocate_local(wet+Vector3.UP*.01);await frames(4)
 assert(not a.electro.water_at(fox.global_position).is_empty() and _charge(fox).entry_damage==0 and fox.hp==maxi(1,before-18),str([fox.global_position,wet,_charge(fox),before,fox.hp]))
 await shot("03-real-entry-discharge")
 before=fox.hp;fox.relocate_local(dry);await frames(4);fox.relocate_local(wet+Vector3.UP*.01);await frames(4);assert(fox.hp==before and _charge(fox).entry_damage==0)
 # An actual second bottle reacts with a wet creature.
 for i in others.size():others[i].relocate_local(w.player.global_position+Vector3.LEFT*(2.+float(i)*.45))
 fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.05);await frames(hz/2)
 id=await brew(["Hydro"]);await throw_to(id,fox);assert(fox.has_meta("alchemy_wet_active"))
 before=fox.hp;id=await brew(["Electro"]);await throw_to(id,fox)
 assert(fox.hp==maxi(1,before-16) and _charge(fox).remaining>9. and _charge(fox).entry_damage==24)
 await shot("04-real-wet-charge")
 id=await brew(["Limbo"]);await throw_to(id,fox);assert(not fox.has_meta("alchemy_charge_active") and _charge(fox).is_empty())
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+20.
 while w.player.has_meta("alchemy_charge_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(not w.player.has_meta("alchemy_charge_active"));assert(g.world_clock.set_pace_scale(1.));await frames(4)
 await shot("05-real-expired")
 # Real terrain-hit bottle on bare water spreads to a neighboring swimmer.
 g.select_tool("wand");await frames(3);w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);tap(KEY_E);await frames(hz/2);assert(w.lake.inside)
 var water_px:=Vector2(650,Lake.shore_y(650)-12.)
 wet=Lake.ground_point(water_px)
 var wet_aim:=Lake.ground_point(Vector2(704,Lake.shore_y(704)-12.))
 var shooter:=Lake.ground_point(Vector2(704,Lake.shore_y(704)+44.))
 assert(a.electro.water_at(wet)=="lake" and a.electro.water_at(wet_aim)=="lake" and a.electro.water_at(shooter).is_empty())
 w.player.position=shooter+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;fox.relocate_local(wet+Vector3.UP*.01);await frames(hz/2)
 id=await brew(["Electro"]);a.last_launch_hit.clear();before=fox.hp
 click(w.camera.unproject_position(wet_aim));await frames(1);assert(not p.owns(id))
 for i in hz*2:
  if a.flights.is_empty():break
  await frames(1)
 assert(a.last_launch_hit.get("target")=="terrain" and not a.electro.water_at(a.last_launch_hit.point).is_empty(),str([a.last_launch_hit,wet_aim,shooter,wet]))
 assert(a.electro.last_contacts.has(fox.entity_id) and fox.hp==maxi(1,before-16),str([a.electro.last_contacts,before,fox.hp,fox.global_position]))
 await shot("06-real-water-origin-chain")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual Electro chain max4, wet once, real profile and clear ",hz," shell=",shell_mode);quit()
