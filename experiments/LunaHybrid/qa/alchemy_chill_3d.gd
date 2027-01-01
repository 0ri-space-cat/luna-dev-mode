extends "res://qa/alchemy_glow_3d.gd"
const Lake=preload("res://world/lake_stage.gd")
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy
 witness={"hero":sa.state[sg.world.player.get_instance_id()].chill_remaining,"fox":sa.state[b.get_instance_id()].chill_remaining,"hero_rid":sg.world.player.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func _chilled(b:Node3D)->bool:return b.has_meta("alchemy_chill_active")
func _player_walk()->float:
 Input.action_press("walk_left");await frames(ceili(hz*.65))
 var speed:=Vector2(w.player.velocity.x,w.player.velocity.z).length()
 Input.action_release("walk_left");await frames(ceili(hz*.28));return speed
func _fox_walk(b:RigidBody3D)->float:
 b.record.set_parameter("behavior_mode","WANDER");b.record.set_parameter("ai_enabled",true)
 b.wander_dir=Vector3.RIGHT;b.wander_timer=100.
 var speed:=0.
 for i in ceili(hz*.78):
  await frames(1)
  var v:Vector3=b.sim_velocity();speed=maxf(speed,Vector2(v.x,v.z).length())
 b.record.set_parameter("ai_enabled",false);b.record.set_parameter("behavior_mode","IDLE");b.linear_velocity=Vector3.ZERO
 await frames(2);return speed
func _throw_ground(id:String,at:Vector3):
 assert(p.active_id()==id);var screen:Vector2=w.camera.unproject_position(at);click(screen);await frames(3);assert(not p.owns(id) and a.flights.size()==1)
 for i in hz*2:
  if a.flights.is_empty():break
  await frames(1)
 assert(a.flights.is_empty() and a.last_launch_hit.target=="terrain",str([a.last_launch_hit,at]))
func _best_wet()->Vector3:
 var best:=0.;var pixel:=Vector2.INF
 for poly:PackedVector2Array in a.cold_surfaces.polygons.values():
  var indices:=Geometry2D.triangulate_polygon(poly)
  for i in range(0,indices.size(),3):
   var x:Vector2=poly[indices[i]];var y:Vector2=poly[indices[i+1]];var z:Vector2=poly[indices[i+2]]
   var weight:=absf((y-x).cross(z-x))
   if weight>best:best=weight;pixel=(x+y+z)/3.
 assert(pixel.is_finite(),str(a.cold_surfaces.polygons))
 return Stage.ground_point(pixel)
func _dry_near(water:Vector3)->Vector3:
 for radius:float in [.54,.70,.90,1.12]:
  for i in 16:
   var theta:=TAU*float(i)/16.
   var at:=water+Vector3(cos(theta)*radius,0.,sin(theta)*radius)
   if not w.stage.is_walkable(at) or w.stage.in_water(at):continue
   var clear:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.13,water+Vector3.UP*.13,8)
   if w.get_world_3d().direct_space_state.intersect_ray(clear).is_empty():return at
 return Vector3.INF
func _floor_hit(at:Vector3)->Dictionary:
 var q:=PhysicsRayQueryParameters3D.create(Vector3(at.x,.24,at.z),Vector3(at.x,-.14,at.z),1);q.exclude=[w.player.get_rid()]
 return w.get_world_3d().direct_space_state.intersect_ray(q)
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CHILL_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R05")==[{"id":"CHILL","value":8}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 var other:Array[RigidBody3D]=[]
 for body:RigidBody3D in g.foxes.values():
  if body.entity_id!="MEADOWS_FOX":body.capture();other.append(body)
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var hero_rid:RID=w.player.get_rid();var base_speed:float=g.luna_speed
 var normal:float=await _player_walk();assert(normal>base_speed*.9)
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2);await shot("01-real-normal-dry")
 var id:String=await brew(["Cryo"]);await drink(id);await frames(3)
 assert(_chilled(w.player) and not a.cold_surfaces.active() and a.state[w.player.get_instance_id()].chill_remaining>7.)
 var slow:float=await _player_walk()
 assert(slow>normal*.43 and slow<normal*.57 and g.luna_speed==base_speed and g.world_clock.luna_scale()==1.,str([normal,slow]))
 await shot("02-real-chilled-luna-walk")
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.05);await frames(ceili(hz*.6));var rid:RID=fox.get_rid();var fox_base:float=fox.record.get_parameter("speed");var hp:int=fox.hp;var fur:Color=fox.paint_color
 var fox_at:Vector3=fox.global_position;fox_at.y=w.stage.height_at(Vector2(fox_at.x,fox_at.z),-4.);var a0:float=await _fox_walk(fox);assert(a0>fox_base*.25,str(a0))
 fox.relocate_local(fox_at);await frames(hz/2)
 id=await brew(["Hydro"]);await throw_to(id,fox);assert(fox.has_meta("alchemy_wet_active"))
 id=await brew(["Cryo"]);await throw_to(id,fox);assert(_chilled(fox) and not fox.has_meta("alchemy_wet_active") and fox.frozen<=0. and is_equal_approx(fox.drive_speed(),fox_base*.5))
 fox.relocate_local(fox_at);await frames(hz/2)
 var a1:float=await _fox_walk(fox);assert(a1>a0*.35 and a1<a0*.67 and fox.record.get_parameter("speed")==fox_base and fox.paint_color==fur and fox.hp==hp,str([a0,a1]))
 await shot("03-real-chilled-fox-not-statue")
 fox.relocate_local(fox_at);await frames(hz/2)
 id=await brew(["Pyro"]);await throw_to(id,fox);assert(not _chilled(fox) and fox.has_meta("alchemy_burn_active"))
 id=await brew(["Cryo"]);await throw_to(id,fox);assert(_chilled(fox) and not fox.has_meta("alchemy_burn_active"));hp=fox.hp
 id=await brew(["Cryo"]);await drink(id);await frames(3)
 for i in other.size():
  var spot:Vector3=w.player.global_position+Vector3.LEFT*(1.15+float(i)*.45)+Vector3.BACK*.75
  assert(other[i].release_at(spot))
 await frames(hz/2)
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture();assert(not temporal.is_empty())
 var l:float=temporal.temporary_statuses["@LUNA"].chill;var f:float=temporal.temporary_statuses.MEADOWS_FOX.chill
 var forged:Dictionary=temporal.duplicate(true);forged.temporary_statuses.MEADOWS_FOX.wet=2.;assert(core._validate(forged).is_empty())
 await frames(ceili(hz*.5));assert(a.state[w.player.get_instance_id()].chill_remaining<l)
 assert(core.restore(temporal),core.last_rejection);assert(is_equal_approx(a.state[w.player.get_instance_id()].chill_remaining,l) and is_equal_approx(a.state[fox.get_instance_id()].chill_remaining,f) and w.player.get_rid()==hero_rid and fox.get_rid()==rid)
 await frames(4);await _quiet()
 var path:="user://luna_hybrid_profile_qa_chill_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path);l=saved.core.temporary_statuses["@LUNA"].chill;f=saved.core.temporary_statuses.MEADOWS_FOX.chill
 assert(witness.isolated and witness.hero_rid!=hero_rid and witness.fox_rid!=rid and is_equal_approx(witness.hero,l) and is_equal_approx(witness.fox,f))
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();g.set_meta(&"profile_import_staging",true);var profile:=Profile3D.new();assert(profile.restore_staging(g,saved),profile.last_rejection)
 fox=g.foxes.MEADOWS_FOX;assert(fox.get_rid()!=rid and _chilled(fox) and _chilled(w.player) and is_equal_approx(a.state[w.player.get_instance_id()].chill_remaining,l) and is_equal_approx(a.state[fox.get_instance_id()].chill_remaining,f))
 await frames(4);await shot("04-fresh-authored-chilled-bodies")
 id=await brew(["Limbo"]);await drink(id);assert(not _chilled(w.player) and _chilled(fox))
 # True physical authored shallow region; not a new bridge across deep water.
 var wet:=_best_wet();var area:String=a.cold_surfaces.area_at(wet);var dry:=_dry_near(wet)
 assert(dry.is_finite() and w.stage.in_water(wet) and w.stage.liquid_contact(wet) and _floor_hit(wet).collider==w.stage.floor,str([wet,dry,area]))
 w.player.position=wet+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 assert(w.stage.liquid_contact(w.player.global_position) and w.player.is_on_floor());await shot("05-real-wet-footprint-before")
 id=await brew(["Cryo"]);await drink(id);await frames(ceili(hz*.5))
 assert(a.cold_surfaces.patches.has(area) and a.cold_surfaces.frozen_at(wet) and not w.stage.liquid_contact(wet) and w.stage.in_water(wet),str([wet,area,a.cold_surfaces.patches.keys()]))
 var patch:Dictionary=a.cold_surfaces.patches[area];var hit:=_floor_hit(wet)
 assert(hit.collider==patch.body and absf(float(hit.position.y)-a.cold_surfaces.TOP)<.005 and patch.body.get_rid().is_valid())
 assert(g.world_history.restore_core.capture().is_empty() and g.world_history.restore_core.capture(true).is_empty())
 assert(not g.inventory.floor_anchor("remote",wet,g.inventory.REACH).is_finite())
 # Stand on the actual higher physical surface; then step away.
 assert(w.player.is_on_floor() and absf(w.player.global_position.y-a.cold_surfaces.TOP)<.05,str([w.player.global_position,hit.position]))
 await shot("06-real-ice-support")
 # Pyro at the actual support melts it, with original floor/liquid restored.
 id=await brew(["Pyro"]);await drink(id);await frames(ceili(hz*.5))
 assert(not a.cold_surfaces.active() and w.stage.liquid_contact(wet) and _floor_hit(wet).collider==w.stage.floor and absf(w.player.global_position.y)<.06)
 await shot("07-real-pyro-melt")
 w.player.position=dry+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 id=await brew(["Cryo"]);await _throw_ground(id,wet);await frames(ceili(hz*.4))
 assert(a.cold_surfaces.patches.has(area) and not w.stage.liquid_contact(wet),str([a.last_launch_hit,wet,dry,a.cold_surfaces.patches.keys()]))
 await shot("08-real-ground-throw-freeze")
 # Wait actual world time; only this physical plate is removed.
 assert(g.world_clock.set_pace_scale(4.))
 for i in hz*12:
  if not a.cold_surfaces.active():break
  await frames(1)
 assert(not a.cold_surfaces.active() and w.stage.liquid_contact(wet) and _floor_hit(wet).collider==w.stage.floor)
 assert(g.world_clock.set_pace_scale(1.));await frames(4);await shot("09-real-surface-expiry")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R05 actual Cryo brew/drink/throw, measured half-drive Luna/fox, thermal replacement, fresh portable and history, bounded physically frozen meadow support with actual Pyro melt and expiry ",normal,"/",slow," ",a0,"/",a1," ",hz," shell=",shell_mode);quit()
