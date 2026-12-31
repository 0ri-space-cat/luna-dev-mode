extends "res://qa/alchemy_thermal_tempo_3d.gd"
func verify_landing(b:Node3D,origin:Vector3):
 var dest:Vector3=a.last_shift.destination
 var shape:CapsuleShape3D=w.collider.shape if b==w.player else b.collider.shape
 var excluded:Array[RID]=[b.get_rid()]
 assert((dest.x>20.)==(origin.x>20.) and Vector2(dest.x-origin.x,dest.z-origin.z).length()>=a.SHIFT_MIN)
 assert(a._shift_visible(shape,dest) and g.spatial_wand._dry_support(shape,dest,excluded) and not w.stage.in_water(dest))
 assert(b.global_position.distance_to(dest)<.16,str([b.global_position,dest]))
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ALCHEMY_SHIFT_PROOF")
 w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;a=g.alchemy;p=g.pockets
 assert(Recipes.resolve(["Electro","Cosmo"])=="ALC-R41" and Recipes.effects("ALC-R41")==[{"id":"SHIFT"}])
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var fox:RigidBody3D=g.foxes["MEADOWS_FOX"]
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.capture()
 await frames(hz/2)
 var id:String=await brew(["Electro","Cosmo"])
 var origin:Vector3=w.player.global_position;var rid:RID=w.player.get_rid();var hp:float=g.health
 var mana:float=g.mana;var releases:int=g.releases
 tap(KEY_E);await frames(ceili(hz*.32))
 assert(not p.owns(id) and a.last_shift.target=="LUNA" and w.player.get_rid()==rid and g.health==hp and g.releases==releases and g.mana>=mana)
 verify_landing(w.player,origin)
 assert(a.shift_visuals.size()==2);await shot("01-real-luna-shift")
 await frames(ceili(hz*.55));assert(a.shift_visuals.is_empty())
 # Place the same original fox in a physically usable nearby fixture.
 var near:=Vector3.INF
 for r in [.85,1.05,1.25]:
  for i in 16:
   var q:Vector3=w.player.global_position+Vector3(cos(i*TAU/16.),0.,sin(i*TAU/16.))*r
   q.y=w.stage.height_at(Vector2(q.x,q.z),-4.)
   if q.y>-3. and not w.stage.in_water(q) and fox.can_place(q,fox.size_current):
    var screen:Vector2=w.camera.unproject_position(q+Vector3.UP*.35)
    if root.get_visible_rect().has_point(screen) and not g.hud.is_pointer_over_ui(screen):near=q;break
  if near.is_finite():break
 assert(near.is_finite() and fox.release_at(near));fox.relocate_local(near);await frames(hz/2)
 var fox_rid:RID=fox.get_rid();var fox_hp:int=fox.hp;var fox_size:float=fox.size_current
 id=await brew(["Electro","Cosmo"]);origin=fox.global_position
 var screen:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.35)
 click(screen);await frames(3);assert(not p.owns(id) and a.flights.size()==1)
 for i in hz:
  await physics_frame
  if a.flights.is_empty():break
 await process_frame
 assert(a.flights.is_empty() and a.last_launch_hit.get("target")==fox.entity_id and a.last_shift.target==fox.entity_id,str([a.last_launch_hit,a.last_shift]))
 verify_landing(fox,origin)
 assert(fox.get_rid()==fox_rid and fox.hp==fox_hp and fox.size_current==fox_size and a.shift_visuals.size()==2)
 await shot("02-real-fox-shift")
 await frames(ceili(hz*.55));assert(a.shift_visuals.is_empty())
 # Real stored body and disabled eyes cannot get a free relocation.
 fox.capture();await frames(2)
 var prior:Dictionary=a.last_shift.duplicate(true)
 assert(not a._apply(fox,Recipes.effects("ALC-R41"),fox.global_position,Vector3.RIGHT) and a.last_shift==prior)
 # Check the actual screen boundary: moving the camera away makes all
 # potential shifts ineligible, not an arbitrary hidden-region warp.
 var camera_pose:Transform3D=w.camera.global_transform
 w.camera.global_position+=Vector3.RIGHT*100.
 assert(not a._shift_eligible(w.player) and not a.apply_dose(Recipes.effects("ALC-R41")) and a.last_shift==prior)
 w.camera.global_transform=camera_pose
 print("PASS R41 real lab brew/drink/throw, actual camera-bounded random dry support, same RIDs/HP, no magic spend, glitch lifetime, stored and off-screen refusal ",hz);quit()
