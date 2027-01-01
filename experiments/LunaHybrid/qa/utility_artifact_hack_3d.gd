extends "res://qa/direct_hack_3d.gd"
# Real tool bodies, real E selection, real original editor fields and F pickup.
func wheel(id:String)->Vector2:
 var slot:int=ui.hud.favorites.find(id);assert(slot>=0)
 var hub:Vector2=ui.hud.wheel_center()
 return ui.hud.screen(hub)+(ui.hud.wheel_slot(hub,slot)-hub)*ui.hud.vitals_scale(root.size)
func drop_point(id:String)->Vector2:
 for radius:float in [.85,1.05,1.25,1.4]:
  for i:int in range(16):
   var at:Vector3=w.player.global_position+Vector3(cos(i*TAU/16.),0.,sin(i*TAU/16.))*radius
   at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
   var pos:Vector2=w.camera.unproject_position(at)
   if g.inventory._surface(id,pos).is_finite():return pos
 return Vector2.INF
func open_tool(id:String,editor_id:String)->RigidBody3D:
 var body:RigidBody3D=g.inventory.records[id].body
 var rid:RID=body.get_rid()
 # QA configures an existing favourite slot for hourglass through the
 # same real HUD; the actual drag, drop, E and F below remain runtime.
 if id not in ui.hud.favorites:ui.hud.favorites[5]=id
 var pnt:=drop_point(id);assert(pnt.is_finite())
 tap(KEY_TAB);await frames(2)
 var start:=wheel(id);motion(start);button(start,true);motion(pnt,true);await frames(2)
 assert(g.inventory.dragging_id==id)
 button(pnt,false);await frames(hz)
 assert(not g.inventory.carried(id) and body.get_rid()==rid)
 tap(KEY_3);await frames(3)
 var delta:Vector3=body.global_position-w.player.global_position
 var pin:Vector2=g.direct_hack._artifact_at(body);assert(pin.is_finite() and w.player.global_position.distance_to(body.global_position)<g.inventory.REACH)
 # No magic via ordinary click (even with the advanced wand).
 motion(pin);click(pin);await frames(3);assert(not ui.editor.visible)
 face(-delta.normalized());motion(Vector2(1110,400));await frames(2)
 assert(g.direct_hack._artifact_candidates().all(func(row):return row.id!=id))
 face(delta.normalized());await frames(2)
 tap(KEY_E);await frames(2)
 assert(g.direct_hack.pending.get("id","")==id and g.direct_hack.highlighted==body and not ui.editor.visible,str(g.direct_hack.pending))
 await frames(ceili(hz*2.15));assert(not ui.editor.visible)
 await frames(ceili(hz*.4));assert(ui.editor.visible and ui.editor.id==editor_id and g.direct_hack.utility_lease_valid(editor_id) and g.direct_hack.feedback.target==body)
 assert(body.get_rid()==rid)
 return body
func take_tool(id:String,body:RigidBody3D):
 var pin:Vector2=g.direct_hack._artifact_at(body);assert(pin.is_finite())
 motion(pin);tap(KEY_F);await frames(5)
 assert(g.inventory.carried(id) and g.inventory.records[id].body==body and g.active_tool==id)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_UTILITY_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 for b in g.foxes.values():b.capture()
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 # Ordinary use remains visible and the former debug editor is gone.
 tap(KEY_6);await frames(3);tap(KEY_E);await frames(3)
 assert(g.gravity_index==1)
 click(Vector2(700,400));await frames(3);assert(not ui.editor.visible)
 g.apply_hack("GRAVITY_COMPASS",{"AFFECTS_LUNA":false});assert(g.gravity_groups.AFFECTS_LUNA)
 var compass:RigidBody3D=await open_tool("compass","GRAVITY_COMPASS")
 await screenshot("01-compass-real-hack")
 await toggle_field("AFFECTS_LUNA");await toggle_field("AFFECTS_OBJECTS");await save()
 assert(not ui.editor.visible and not g.gravity_groups.AFFECTS_LUNA and g.gravity_groups.AFFECTS_CREATURES and not g.gravity_groups.AFFECTS_OBJECTS)
 await take_tool("compass",compass)
 assert(is_equal_approx(g.gravity_for("AFFECTS_LUNA"),1.) and is_equal_approx(g.gravity_for("AFFECTS_CREATURES"),g.GRAVITY_STRENGTHS[1]))
 g.set_gravity_index(0)
 g.select_tool("hourglass");await frames(3)
 click(Vector2(700,400));await frames(3);assert(not ui.editor.visible)
 g.apply_hack("HOURGLASS",{"AFFECTS_LUNA":false});assert(g.world_clock.affects_luna)
 var glass:RigidBody3D=await open_tool("hourglass","HOURGLASS")
 await screenshot("02-hourglass-real-hack")
 # Simulate externally lost access while actual editor exists; even a
 # forged apply before the next process frame must not change the setting.
 var token:String=g.wands.hack_wand_token()
 g.wands.modes[token]="PLAYFUL"
 g.apply_hack("HOURGLASS",{"AFFECTS_LUNA":false})
 await frames(3);assert(g.world_clock.affects_luna and not ui.editor.visible)
 g.wands.modes[token]="DEVELOPER"
 var d:Vector3=glass.global_position-w.player.global_position;face(d.normalized());await frames(2)
 tap(KEY_E);await frames(ceili(hz*2.65));assert(ui.editor.visible and ui.editor.id=="HOURGLASS")
 await toggle_field("AFFECTS_LUNA");await save();assert(not g.world_clock.affects_luna and not ui.editor.visible)
 await take_tool("hourglass",glass)
 assert(g.world_clock.set_pace_scale(.5));await frames(5)
 assert(is_equal_approx(g.world_clock.luna_scale(),1.) and g.world_clock.simulation_scale()<.51)
 print("PASS real compass/hourglass dropped E hack, original field changes, no carried secret or unauthorized edit, real F restore and physics ",hz)
 quit()
