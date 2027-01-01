extends "res://qa/hybrid_hourglass.gd"
const Session=preload("res://shell/session_3d.tscn")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
func stop_input():
 var edge:Vector2=ui.hud.hourglass_arc_point(.1);var beyond:Vector2=ui.hud.hourglass_secret_point(-1)
 button(edge,true);motion(beyond);button(beyond,false)
 await frames(3)
 assert(g.world_clock.scale()==0. and g.world_clock.simulation_scale()==0. and ui.hud.hourglass_secret_side()==-1 and not g.world_clock.superposition_active())
func legal_food(r:Dictionary,exclude:Vector3)->Vector3:
 for radius:float in [.85,1.05,1.25,1.4]:
  for i:int in 16:
   var p:Vector3=w.player.global_position+Vector3(cos(i*TAU/16.),0.,sin(i*TAU/16.))*radius
   p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
   if p.distance_to(exclude)<.45:continue
   var at:Vector3=g.pockets._floor_anchor(r,p)
   if at.is_finite():return at
 return Vector3.INF
func key(code:Key,down:bool):
 var ev:=InputEventKey.new();ev.keycode=code;ev.physical_keycode=code;ev.pressed=down;root.push_input(ev,true)
func attempt_short_cast(point:Vector2):
 motion(point,false);key(KEY_SHIFT,true);await frames(6);button(point,true);button(point,false);key(KEY_SHIFT,false);await frames(5)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;var prior_scale:=Engine.time_scale
 root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_STOP_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://hourglass_stop_qa_%s_%s.cfg"%[hz,get_script().resource_path.get_file()]
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2)
 g=w.gameplay;ui=g.hud;fox=g.foxes.MEADOWS_FOX
 for b:RigidBody3D in g.foxes.values():b.capture()
 g.select_tool("hourglass");await frames(3)
 var normal:Vector2=ui.hud.hourglass_arc_point(1.)
 var beyond:Vector2=ui.hud.hourglass_secret_point(-1)
 # A leap of the pointer directly past the end does not arm a secret.
 button(normal,true);motion(beyond);button(beyond,false);await frames(3)
 assert(g.world_clock.scale()==.1 and ui.hud.hourglass_secret_side()==0)
 await rate(1.)
 # Original right endpoint remains ordinary until complete superposition.
 var right:Vector2=ui.hud.hourglass_arc_point(8.)
 button(right,true);motion(ui.hud.hourglass_secret_point(1));button(ui.hud.hourglass_secret_point(1),false);await frames(3)
 assert(g.world_clock.scale()==8. and not g.world_clock.superposition_active())
 await rate(1.)
 await put_fox_at(Stage.ground_point(Vector2(725,455)))
 fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",true)
 # Real ground artifacts and a native clone, not manufactured shadows.
 var anchor:=Vector3.INF
 for radius:float in [.85,1.05,1.25,1.4]:
  for i:int in 16:
   var p:Vector3=w.player.global_position+Vector3(cos(i*TAU/16.),0.,sin(i*TAU/16.))*radius
   p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
   anchor=g.inventory.floor_anchor("remote",p,1.6)
   if anchor.is_finite():break
  if anchor.is_finite():break
 assert(anchor.is_finite());g.inventory.commit_ground("remote",anchor)
 var artifact:Dictionary=g.inventory.record("remote");var remote:RigidBody3D=artifact.body
 var food:Dictionary=g.pockets.records.DONUT;var support:=legal_food(food,anchor)
 assert(support.is_finite());g.pockets._place(food,support)
 var c:Node3D=w.lake.spawn_portal_clone(w.player.global_position+Vector3(-1.3,.25,.6),1.,Vector3(.25,1.2,0),0.,w.player.global_position,w.stage)
 assert(is_instance_valid(c))
 await frames(3)
 fox.sim_impulse(Vector3(.7,4.0,.4)*fox.mass);remote.apply_central_impulse(Vector3(.15,2.1,.12));food.body.apply_central_impulse(Vector3(.1,2.1,-.12))
 tap(KEY_SPACE);await frames(3)
 assert(w.player.global_position.y>.02 and w.player.velocity.y>0.)
 await stop_input()
 var positions:Array=[w.player.global_position,fox.global_position,remote.global_position,food.body.global_position,c.global_position]
 var velocities:Array=[w.player.velocity,fox.sim_velocity(),StopMotion.linear(remote,float(artifact.pace)),StopMotion.linear(food.body,float(food.pace)),c.velocity]
 var bodies:Array=[w.player,fox,remote,food.body,c]
 assert(velocities[1].length()>.1 and velocities[2].length()>.05 and velocities[3].length()>.05,str(velocities))
 assert(fox.freeze and remote.freeze and food.body.freeze and fox.time_pace==0.)
 var phase:float=fox.phase_time;var clone_age:float=c.age;var clock:float=g.world_clock.world_seconds;var minute:float=g.world_clock.day_minute;var start_real:float=g.physics_clock
 g.cooldowns[0]=1.
 Input.action_press("walk_forward");Input.action_press("jump")
 await seconds(.55)
 Input.action_release("walk_forward");Input.action_release("jump")
 for i:int in bodies.size():assert(bodies[i].global_position.distance_to(positions[i])<.001,str([i,bodies[i].global_position,positions[i]]))
 assert(fox.phase_time==phase and c.age==clone_age and g.world_clock.world_seconds==clock and g.world_clock.day_minute==minute)
 assert(absf(float(g.cooldowns[0])-(1.-(g.physics_clock-start_real)))<.03 and Engine.time_scale==prior_scale)
 await shot("01-stop-real-midair-bodies")
 # Real short-cast input cannot charge/launch or replenish the frozen caster.
 g.select_tool("wand");await frames(3);g.select_spell(0);g.mana=74.;g.cooldowns.clear()
 var casts:int=g.releases;var target:Vector2=w.camera.unproject_position(w.player.global_position+Vector3(-2.,.76,-.22))
 await attempt_short_cast(target)
 assert(g.releases==casts and g.projectiles.is_empty() and g.mana==74.)
 g.select_tool("hourglass");await frames(3)
 # Same real frozen actor/RID: resume canonical momentum, never zero it
 # through a ratio or start a fresh replacement body.
 var rid:RID=fox.get_rid();var remote_rid:RID=remote.get_rid();var food_rid:RID=food.body.get_rid()
 await rate(1.)
 assert(fox.get_rid()==rid and remote.get_rid()==remote_rid and food.body.get_rid()==food_rid and not fox.freeze and not remote.freeze and not food.body.freeze)
 assert(fox.global_position.distance_to(positions[1])>.015 and c.global_position.distance_to(positions[4])>.015)
 # Wait for genuine native contacts after release, not just a changed pose.
 for i in hz*4:
  if fox.grounded and w.player.is_on_floor() and g.inventory._grounded(artifact) and food.body.get_contact_count()>0:break
  await frames(1)
 assert(fox.grounded and w.player.is_on_floor() and g.inventory._grounded(artifact) and food.body.get_contact_count()>0,str([fox.grounded,w.player.is_on_floor(),g.inventory._grounded(artifact),food.body.get_contact_count()]))
 # The actual original AFFECTS_LUNA hack previously transferred: use its
 # native ordinary editor at positive pace, then re-enter STOP.
 for b:RigidBody3D in g.foxes.values():b.capture()
 await open_affects(false)
 await stop_input()
 var start:Vector3=w.player.global_position;var t:float=g.world_clock.world_seconds
 Input.action_press("walk_forward");await seconds(.40);Input.action_release("walk_forward")
 assert(w.player.global_position.distance_to(start)>.18 and g.world_clock.world_seconds==t)
 tap(KEY_SPACE);await frames(6)
 assert(w.player.global_position.y>start.y+.10 and g.world_clock.world_seconds==t)
 await shot("02-stop-exempt-luna")
 # An exempt caster actually fires through native input, while the legal
 # projectile's native position, remaining range and artist age stay stopped.
 g.select_tool("wand");await frames(3);g.select_spell(0);g.mana=74.;g.cooldowns.clear()
 casts=g.releases;target=w.camera.unproject_position(w.player.global_position+Vector3(-2.,.76,-.22))
 await attempt_short_cast(target)
 assert(g.releases==casts+1 and g.projectiles.size()==1)
 var shot_row:Dictionary=g.projectiles[0];var projectile:Node3D=shot_row.node;var projectile_pos:Vector3=shot_row.pos;var age:float=projectile.age;var remaining:float=shot_row.left
 await seconds(.55)
 assert(is_instance_valid(projectile) and shot_row.pos==projectile_pos and projectile.global_position==projectile_pos and projectile.age==age and shot_row.left==remaining)
 assert(projectile.elemental_art.drawable and projectile.elemental_art.drawn_end.distance_to(projectile_pos)<.002 and projectile.launch==projectile_pos)
 await shot("03-stop-exempt-projectile")
 g.select_tool("hourglass");await frames(3);await rate(1.)
 assert(not is_instance_valid(projectile) or projectile.global_position.distance_to(projectile_pos)>.025)
 assert(Engine.time_scale==prior_scale and not g.world_clock.superposition_active())
 print("PASS original deliberate STOP, real native midair Luna/fox/tool/food/clone suspension, exact resume RID, stationary calendar, real contacts on resume, frozen caster vs real exempt projectile and artist age; ",hz)
 quit()
