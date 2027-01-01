extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
var host:Node
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_CONTACT_SHADOW_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.meadow_cat_enabled=true;host.preferences_path="user://shadow_qa_%d.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w
 await frames(hz/2)
 g=w.gameplay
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
 w.contact_shadows_enabled=true
 await frames(3)
 var renderer:Node3D=w.contact_shadow_renderer
 assert(w.shadow.visible)
 for b:RigidBody3D in g.foxes.values():
  assert(renderer.entries["fauna:"+b.entity_id].visible,str([b.species,b.global_position]))
 assert(renderer.entries["item:QA_GROUND_DONUT"].visible)
 assert(renderer.entries["tool:remote"].visible)
 for id in w.maples:assert(renderer.entries["tree:"+id].visible)
 # Stop simulation across all five native captures. No invented lighting,
 # camera, actors or composition change between alternatives.
 paused=true
 w.contact_shadows_enabled=false;renderer.update()
 await screenshot("00-approved-no-shadow")
 for style in range(1,6):
  w.contact_shadows_enabled=true;w.contact_shadow_style=style;renderer.update()
  await screenshot("0%d-contact-shadow"%style)
 paused=false;await frames(3)
 # Moving real actor: broad, fading mark while airborne; stored entities and
 # water/underlayer never retain a dark decal.
 var key:String="fauna:"+fox.entity_id
 var before:float=renderer.metrics[key].fade
 var start:Vector3=fox.global_position
 fox.sleeping=false;fox.apply_central_impulse(Vector3.UP*fox.mass*5.0)
 var lifted:=false
 for i in ceili(hz*.65):
  await frames(1)
  if renderer.metrics.has(key) and renderer.metrics[key].fade<before-.04:
   lifted=true;break
 if not lifted:
  push_error("Physical launch did not reach measurable airborne fade: "+str([fox.global_position,start,fox.linear_velocity,renderer.metrics.get(key,{})]))
  quit(1);return
 await screenshot("06-airborne-fade")
 fox.capture();await frames(2);assert(not renderer.entries[key].visible)
 assert(fox.release_at(start));await frames(hz/3)
 w.stage.set_underlayer(true);await frames(2);assert(not w.shadow.visible and renderer.entries.values().all(func(n):return not n.visible))
 w.stage.set_underlayer(false)
 await frames(2)
 # Water is not a shadow receiver, even where an underwater floor exists.
 var wet:=Vector3.INF
 for x in range(100,1200,12):
  for y in range(150,650,12):
   var q:Vector3=Stage.ground_point(Vector2(x,y))
   if w.stage.liquid_contact(q):wet=q;break
  if wet.is_finite():break
 assert(wet.is_finite());assert(renderer._receiver(wet).is_empty())
 # Despawn cleans up the generated rendering component.
 g.foxes.erase(fox.entity_id);fox.queue_free();await frames(3);assert(not renderer.entries.has(key))
 print("PASS CONTACT SHADOWS: five native profiles, Luna and fauna/maples/ground items, airborne height, stored/despawn, water and underlayer, fps=",hz," shell=",is_instance_valid(host))
 quit()
