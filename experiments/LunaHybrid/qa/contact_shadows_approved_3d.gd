extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const Lake=preload("res://world/lake_stage.gd")
var host:Node
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_CONTACT_SHADOW_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.meadow_cat_enabled=true;host.preferences_path="user://shadow_approved_%d.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w
 await frames(hz/2)
 g=w.gameplay
 assert(w.contact_shadows_enabled,"04 must appear on startup, not enabled by QA")
 var origin:Vector3=Stage.ground_point(Vector2(640,455))
 var fox:RigidBody3D
 var positions:Dictionary={"fox":Vector3(-1.05,0,.3),"turtle":Vector3(1.,0,.35),"axolotl":Vector3(-1.55,0,-1.15),"cat":Vector3(1.7,0,-.8)}
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.record.set_parameter("behavior_mode","IDLE");b.capture()
  if b.species=="fox":fox=b
 w.player.global_position=origin+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/3)
 for b:RigidBody3D in g.foxes.values():
  await move_fox(b,origin+positions[b.species])
  b.model.rotation.y=.35
 var floor:Vector3=origin+Vector3(-.65,0,1.05)
 assert(g.pockets.create_consumable("QA_GROUND_DONUT","food",[],-1,floor,3))
 var at:Vector3=g.inventory.floor_anchor("remote",origin+Vector3(.66,0,1.05),4.)
 assert(at.is_finite())
 g.inventory.commit_ground("remote",at)
 await frames(hz)
 var renderer:Node3D=w.contact_shadow_renderer
 assert(w.shadow.visible)
 for b:RigidBody3D in g.foxes.values():assert(renderer.entries["fauna:"+b.entity_id].visible,str([b.species,b.global_position]))
 assert(renderer.entries["item:QA_GROUND_DONUT"].visible and renderer.entries["tool:remote"].visible)
 for id in w.maples:assert(renderer.entries["tree:"+id].visible)
 var key:String="fauna:"+fox.entity_id
 var before:float=renderer.metrics[key].fade
 var radius:Vector2=renderer.metrics[key].radius
 var strength:float=renderer.entries[key].material_override.get_shader_parameter("strength")
 assert(absf(strength-.44)<.02 and is_equal_approx(float(renderer.entries[key].material_override.get_shader_parameter("core")),.30))
 await screenshot("01-04-default-grounded")
 # Real simulation impulse, apex and natural landing; same actor and scene.
 fox.sleeping=false;fox.apply_central_impulse(Vector3.UP*fox.mass*7.0)
 var lifted:=false
 var max_y:float=fox.global_position.y
 var min_fade:=1.
 var min_radius:=radius.length()
 for i in ceili(hz*1.1):
  await frames(1)
  max_y=maxf(max_y,fox.global_position.y)
  if renderer.metrics.has(key):
   min_fade=minf(min_fade,renderer.metrics[key].fade);min_radius=minf(min_radius,renderer.metrics[key].radius.length())
  if renderer.metrics.has(key) and renderer.metrics[key].fade<before-.06 and renderer.metrics[key].radius.length()<radius.length()*.97 and fox.linear_velocity.y<=0.:
   lifted=true;break
 if not lifted:
  push_error("Physical launch did not reach measurable smaller/fainter mark: "+str([fox.global_position,fox.linear_velocity,renderer.metrics.get(key,{}),max_y,min_fade,min_radius]))
  quit(1);return
 var apex:Dictionary=renderer.metrics[key].duplicate()
 var apex_strength:float=renderer.entries[key].material_override.get_shader_parameter("strength")
 assert(apex_strength<strength and apex.radius.length()<radius.length())
 await screenshot("02-04-airborne-smaller-fainter")
 var landed:=false
 for i in ceili(hz*3.):
  await frames(1)
  if fox.grounded and renderer.metrics.has(key) and absf(renderer.metrics[key].radius.length()-radius.length())<.025 and absf(renderer.metrics[key].fade-before)<.025:
   landed=true;break
 if not landed:push_error("Landing never restored contact mark");quit(1);return
 await screenshot("03-04-landed-restored")
 # Normal size hack reuses real collider; carries don't leave duplicate marks.
 await move_fox(fox,origin+Vector3(-1.05,0.,.42))
 assert(g.ordinary_hack_reachable(fox) and fox.can_place(fox.global_position,1.5),str([fox.global_position,w.player.global_position]))
 g.apply_hack(fox.entity_id,{"size":1.5});await frames(ceili(hz*2.))
 assert(renderer.metrics[key].radius.length()>radius.length()*1.25,str([fox.size_current,fox.size_goal,renderer.metrics[key],radius]))
 fox.capture();await frames(2);assert(not renderer.entries[key].visible)
 assert(fox.release_at(origin+positions.fox));await frames(hz/2)
 g.inventory.take_record("remote");await frames(2);assert(not renderer.entries["tool:remote"].visible)
 var clone_at:Vector3=origin+Vector3(-1.8,.1,.9)
 var clone:Node3D=w.lake.spawn_portal_clone(clone_at,1.,Vector3.ZERO,.1,origin,w.stage)
 assert(is_instance_valid(clone));clone.ai_enabled=false;await frames(hz/2)
 var ck:String="clone:"+clone.entity_id
 assert(renderer.entries[ck].visible)
 await screenshot("04-04-clone-and-resized-fox")
 # Travel to the actual normal lake, validate a dry bank and reject wet floor.
 w.lake.arrive_via_portal(w.lake.cave)
 var dry:=Vector3.INF;var wet:=Vector3.INF
 for x in range(220,1080,12):
  for y in range(360,735,12):
   var q:Vector3=Lake.ground_point(Vector2(x,y))
   q.y=w.stage.height_at(Vector2(q.x,q.z),-99.)
   if q.y< -4. or not w.stage.is_walkable(q):continue
   if w.stage.liquid_contact(q) and not wet.is_finite():wet=q
   elif not w.stage.liquid_contact(q) and not dry.is_finite():dry=q
   if wet.is_finite() and dry.is_finite():break
  if wet.is_finite() and dry.is_finite():break
 assert(dry.is_finite() and wet.is_finite(),str([dry,wet]))
 w.player.global_position=dry+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz)
 assert(w.shadow.visible and renderer._receiver(wet).is_empty())
 await screenshot("05-04-normal-lake-dry-bank")
 w.player.global_position=wet+Vector3.UP*.06;w.player.velocity=Vector3.ZERO;await frames(4)
 assert(not w.shadow.visible)
 await screenshot("06-04-water-no-shadow")
 w.stage.set_underlayer(true);await frames(3);assert(not w.shadow.visible and renderer.entries.values().all(func(n):return not n.visible))
 await screenshot("07-04-underlayer-unchanged")
 w.stage.set_underlayer(false);await frames(3)
 g.foxes.erase(fox.entity_id);fox.queue_free();await frames(3);assert(not renderer.entries.has(key))
 print("PASS APPROVED CONTACT SHADOW 04: startup default, actual jump shrinks/fades and restores, resized fauna, clone, held/stored/despawn, normal lake/dry/water/underlayer, fps=",hz," shell=",is_instance_valid(host))
 quit()
