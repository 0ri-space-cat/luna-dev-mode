extends "res://qa/direct_hack_3d.gd"
const Lake=preload("res://world/lake_stage.gd")
func clone_pin(b:Node3D)->Vector2:
 for dy in [.48,.30,.68,.18]:
  var point:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*dy)
  if g.cursor_ray(point,1|2|4).get("collider")==b and not ui.is_pointer_over_ui(point):return point
 assert(false,"actual clone collider unavailable")
 return Vector2.INF
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_CLONE_DRAG_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets;var d:Node=g.direct_hack
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 for b in g.foxes.values():b.capture()
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.7,0.));await frames(3);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 # Drag and instant hacking are independent real flags; Luna's own drag
 # remains off. The creature copy must be treated as an independent entity.
 await toggle_field("DRAG_ENTITIES");await save()
 assert(d.flags.DRAG_ENTITIES and not d.flags.HACK_VIA_CURSOR and not d.flags.DRAG_PLAYER)
 w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(w.lake.inside)
 w.player.position=Lake.ground_point(Vector2(610,Lake.shore_y(610)-36.))+Vector3.UP*.06
 await frames(hz);assert(w.lake.clones.size()==1)
 var clone:Node3D=w.lake.clones.values()[0];var identity:RID=clone.get_rid();var id:String=clone.entity_id
 assert(identity!=w.player.get_rid())
 w.player.position=Lake.ground_point(Vector2(650,625))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
 clone.position=Lake.ground_point(Vector2(728,610))+Vector3.UP*.08;clone.velocity=Vector3.ZERO;clone.ai_enabled=false;clone.action="ROAM"
 await frames(hz/2);assert(clone.is_on_floor())
 var orig:Vector3=clone.global_position;var luna_pos:Vector3=w.player.global_position
 var goal:Vector3=orig+Vector3.RIGHT*.63;goal.y=w.stage.height_at(Vector2(goal.x,goal.z),-4.)
 var from:=clone_pin(clone);var to:Vector2=from+w.camera.unproject_position(goal)-w.camera.unproject_position(orig)
 motion(from);await frames(3);assert(d.highlighted==null)
 button(from,true);motion(to,true);await frames(3)
 assert(d.dragging_subject(clone) and clone.global_position.distance_to(orig)<.02 and clone.girl.global_position.distance_to(orig)>.3 and not ui.editor.visible)
 var reserved_age:float=clone.age
 await screenshot("01-independent-clone-drag")
 await frames(hz/2);assert(is_equal_approx(clone.age,reserved_age))
 assert(clone.global_position.distance_to(orig)<.02 and w.lake.clones.size()==1)
 button(to,false);await frames(4)
 assert(not d.dragging_subject(clone) and w.lake.clones[id]==clone and clone.get_rid()==identity and clone.global_position.distance_to(goal)<.16 and clone.girl.position.is_zero_approx(),str([clone.global_position,goal,d.drag]))
 assert(w.player.global_position.distance_to(luna_pos)<.06 and not clone.ai_enabled and not ui.editor.visible)
 await screenshot("02-independent-clone-dropped")
 # Real static wall across the otherwise supported floor corridor blocks
 # passage without changing either physical body. The next clear drop
 # is still possible, so this is not a permanent input lock.
 orig=clone.global_position;goal=orig+Vector3.RIGHT*1.1;goal.y=w.stage.height_at(Vector2(goal.x,goal.z),-4.)
 var barrier:=StaticBody3D.new();barrier.collision_layer=8;w.add_child(barrier)
 var col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.09,1.3,1.0);col.shape=box;barrier.add_child(col);barrier.global_position=(orig+goal)*.5+Vector3.UP*.65
 await frames(2)
 from=clone_pin(clone);to=from+w.camera.unproject_position(goal)-w.camera.unproject_position(orig)
 motion(from);button(from,true);motion(to,true);await frames(2)
 assert(d.dragging_subject(clone) and not d._drag_destination(to).is_finite())
 button(to,false);await frames(4)
 assert(not d.dragging_subject(clone) and clone.global_position.distance_to(orig)<.08 and clone.get_rid()==identity)
 barrier.queue_free();await frames(3)
 # Drop over HUD is invalid, and ordinary click still does not hack when
 # only DRAG_ENTITIES is on.
 from=clone_pin(clone);motion(from);button(from,true);motion(Vector2(220,30),true);await frames(2)
 assert(d.dragging_subject(clone));button(Vector2(220,30),false);await frames(3)
 assert(not d.dragging_subject(clone) and clone.global_position.distance_to(orig)<.08 and clone.girl.position.is_zero_approx())
 click(clone_pin(clone));await frames(3);assert(not ui.editor.visible and w.lake.clones[id]==clone)
 print("PASS independent actual clone cursor drag, same RID and real source collider, no duplicate, solid wall and HUD rejection, separate permissions ",hz)
 quit()
