extends "res://qa/alchemy_glow_3d.gd"
func open_lab():
 motion(Vector2(640,90));await super.open_lab()
func _remaining(b:Node3D)->float:return float(a.state.get(b.get_instance_id(),{}).get("magnet_remaining",0.))
func _witness():
 var sg:Node=builder.staging_game;var b:RigidBody3D=sg.foxes.MEADOWS_FOX;var sa:Node=sg.alchemy
 witness={"hero":sa.state[sg.world.player.get_instance_id()].magnet_remaining,"fox":sa.state[b.get_instance_id()].magnet_remaining,"hero_rid":sg.world.player.get_rid(),"fox_rid":b.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"transient":sg.world.magnetic_slide.active()}
func _dist(b:Node3D,origin:Vector3)->float:return Vector2(b.global_position.x-origin.x,b.global_position.z-origin.z).length()
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_MAGNET_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R19")==[{"id":"MAGNET","value":14}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var origin:Vector3=w.player.global_position;var rid:RID=w.player.get_rid()
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;var turtle:RigidBody3D=g.foxes.MEADOWS_TURTLE_2;var axo:RigidBody3D=g.foxes.MEADOWS_AXOLOTL_4
 fox.relocate_local(origin+Vector3.RIGHT*1.35);turtle.relocate_local(origin+Vector3.BACK*1.35);axo.relocate_local(origin+Vector3.RIGHT*2.7);await frames(hz/2)
 assert(turtle.apply_changes({"mass":5.}));var fox_rid:RID=fox.get_rid();var hp:int=fox.hp;var hero_hp:float=g.health
 var inv:Node=g.inventory;var item_at:Vector3=inv.floor_anchor("catalog",origin+Vector3.LEFT*1.24,inv.REACH);assert(item_at.is_finite())
 inv.commit_ground("catalog",item_at);await frames(hz/2);var item:RigidBody3D=inv.records.catalog.body;var item_rid:RID=item.get_rid()
 var food_at:Vector3=p._floor_anchor(p.records.DONUT,origin+Vector3.FORWARD*1.2);assert(food_at.is_finite())
 p._place(p.records.DONUT,food_at);p._sync();await frames(hz/2);var food:RigidBody3D=p.records.DONUT.body;var food_rid:RID=food.get_rid()
 var d0:=_dist(fox,origin);var d1:=_dist(item,origin);var d2:=_dist(food,origin);var heavy_at:Vector3=turtle.global_position
 var id:String=await brew(["Electro","Geo"]);await drink(id);await frames(ceili(hz*.65))
 print("MAGNET movement ",[d0-_dist(fox,origin),d1-_dist(item,origin),d2-_dist(food,origin)]," contacts ",a.magnet.contacts)
 assert(_remaining(w.player)>12. and d0-_dist(fox,origin)>.65 and d1-_dist(item,origin)>.10 and d2-_dist(food,origin)>.10,str([d0,_dist(fox,origin),d1,_dist(item,origin),d2,_dist(food,origin)]))
 assert(turtle.global_position.distance_to(heavy_at)<.08 and fox.hp==hp and g.health==hero_hp and fox.get_rid()==fox_rid and item.get_rid()==item_rid and food.get_rid()==food_rid and not inv.carried("catalog") and p.records.DONUT.slot==-1)
 await shot("01-real-creature-and-items-pull")
 # Real obstacle interrupts attraction to a newly light target.
 assert(turtle.apply_changes({"mass":1.}));var wall:=StaticBody3D.new();wall.collision_layer=8;w.add_child(wall)
 var col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.60,1.3,.12);col.shape=box;wall.add_child(col)
 wall.global_position=(turtle.global_position+origin)*.5+Vector3.UP*.32;await frames(hz/2)
 assert(turtle.global_position.distance_to(heavy_at)<.08,str([turtle.global_position,heavy_at]))
 wall.free()
 id=await brew(["Limbo"]);await drink(id);assert(_remaining(w.player)==0.)
 # A creature emitter pulls the real Luna CharacterBody with its own
 # collision-solved velocity channel, without changing her input or mass.
 fox.relocate_local(origin+Vector3.RIGHT*1.28);await frames(hz/2)
 # Restore the carried items using the original custody route to clear shot path.
 assert(p._store(p.records.DONUT,p.first_free_slot()));p.deselect()
 motion(w.camera.unproject_position(item.global_position));tap(KEY_E);await frames(4)
 id=await brew(["Electro","Geo"]);await throw_to(id,fox);await frames(ceili(hz*.75))
 assert(_remaining(fox)>12. and w.player.global_position.x-origin.x>.12 and w.magnetic_slide.active() and not w.window_slide.active() and w.player.get_rid()==rid and g.health==hero_hp,str([w.player.global_position,origin,w.magnetic_slide.velocity]))
 assert(g.world_history.restore_core.capture().is_empty())
 await shot("02-real-magnetic-pull-on-luna")
 # Put sources in distinct parts of the existing meadow, so no portable
 # snapshot is taken mid-impulse.
 fox.relocate_local(origin+Vector3.RIGHT*2.8);await frames(ceili(hz*1.6))
 assert(not w.magnetic_slide.active())
 id=await brew(["Electro","Geo"]);await drink(id);await frames(4)
 assert(_remaining(w.player)>12. and _remaining(fox)>0.)
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.temporary_statuses["@LUNA"].magnet>0. and temporal.temporary_statuses.MEADOWS_FOX.magnet>0.)
 var l:float=temporal.temporary_statuses["@LUNA"].magnet;var f:float=temporal.temporary_statuses.MEADOWS_FOX.magnet
 var forged:Dictionary=temporal.duplicate(true);forged.temporary_statuses.MEADOWS_FOX.magnet=31.;assert(core._validate(forged,true).is_empty())
 await frames(ceili(hz*.3));assert(_remaining(fox)<f)
 assert(core.restore(temporal),core.last_rejection);assert(is_equal_approx(_remaining(fox),f) and is_equal_approx(_remaining(w.player),l) and fox.get_rid()==fox_rid and w.player.get_rid()==rid)
 await frames(3);await _quiet()
 var path:="user://luna_hybrid_profile_qa_magnet_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.hero_rid!=rid and witness.fox_rid!=fox_rid and not witness.transient and is_equal_approx(witness.hero,saved.core.temporary_statuses["@LUNA"].magnet) and is_equal_approx(witness.fox,saved.core.temporary_statuses.MEADOWS_FOX.magnet))
 builder.queue_free();await shot("03-real-two-magnetic-sources")
 id=await brew(["Limbo"]);await drink(id);assert(_remaining(w.player)==0.)
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+16.
 while fox.has_meta("alchemy_magnet_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(not fox.has_meta("alchemy_magnet_active") and _remaining(fox)==0. and fox.get_rid()==fox_rid)
 assert(g.world_clock.set_pace_scale(1.));await frames(4);await shot("04-real-magnet-expiry")
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R19 real magnet on fauna/custody items and Luna, heavy & LOS gates, collision impulses, independent profile and expiry ",hz," shell=",shell_mode);quit()
