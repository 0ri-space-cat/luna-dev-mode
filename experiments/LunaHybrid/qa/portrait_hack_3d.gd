extends "res://qa/direct_hack_3d.gd"
# The portrait is a genuine interface route to the same living player,
# never a new avatar or free profile unlock.
func portrait_pin()->Vector2:
 var at:Vector2=ui.hud.hack_contact_rect("PORTRAIT").get_center()
 assert(ui.hud.hit(at)=="PORTRAIT");return at
func hold_portrait():
 var at:=portrait_pin()
 motion(at);button(at,true);await frames(ceili(hz*2.7))
 assert(not ui.editor.visible and ui._hud_contact_previews.is_empty())
 await frames(ceili(hz*.4))
 assert(ui.editor.visible and ui.editor.id=="PORTRAIT" and g.direct_hack.system_lease_valid("PORTRAIT") and g.script_recovery.report.access_id=="PORTRAIT")
 assert(ui.editor.get_node("TargetPortrait").texture==ui.hud._portrait)
 assert(not ui.editor.get_global_rect().intersects(ui.hud.hack_contact_rect("PORTRAIT")))
 assert(not ui.editor.get_global_rect().intersects(ui.hud.hack_contact_rect("HEALTH")))
 assert(ui.editor.controls.has_all(["size","speed","gravity_scale"]) and not ui.editor.controls.has("PROFILE") and not ui.editor.controls.has("SEE_INVISIBLE"))
 assert(g.direct_hack.feedback.target==null)
 button(at,false);await frames(2)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_PORTRAIT_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 var d:Node=g.direct_hack
 for b:RigidBody3D in g.foxes.values():b.capture()
 var rid:RID=w.player.get_rid();var model:Node3D=w.girl;var collider:CollisionShape3D=w.collider
 var initial_speed:float=g.luna_speed
 var at:=portrait_pin()
 g.apply_hack("PORTRAIT",{"speed":2.});assert(g.luna_speed==initial_speed)
 click(at);await frames(3);assert(not ui.editor.visible)
 motion(at);button(at,true);await frames(ceili(hz*3.1));button(at,false);await frames(2)
 assert(not ui.editor.visible and not d.flags.HACK_VIA_CURSOR and ui._hud_contact_previews.is_empty())
 # Canonical near-E route. Lock the actual camera, then find an ordinary
 # walkable spot at the real visible portrait edge, without synthetic hits.
 # Close view locks at a different legitimate observation position,
 # so the top-left HUD need not coincide with the painted cliff.
 var lock_at:=Stage.ground_point(Vector2(970.,510.))
 lock_at.y=w.stage.height_at(Vector2(lock_at.x,lock_at.z),-4.)
 assert(w.stage.is_walkable(lock_at) and not w.stage.in_water(lock_at))
 w.player.position=lock_at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 tap(KEY_2);await frames(hz*2)
 g.select_tool("camera");await frames(2);tap(KEY_E);await frames(3);assert(g.camera_runtime.mode=="LOCKED")
 g.select_tool("wand");await frames(3)
 var found:=false
 for y:int in range(75,560,8):
  for x:int in range(85,1165,8):
   var base:=Stage.ground_point(Vector2(x,y))
   base.y=w.stage.height_at(Vector2(base.x,base.z),-4.)
   if not w.stage.is_walkable(base) or w.stage.in_water(base):continue
   var origin:Vector2=w.camera.unproject_position(base+Vector3.UP*.12)
   if origin.distance_to(at)>d._screen_reach()+60.:continue
   w.player.position=base+Vector3.UP*.08;w.player.velocity=Vector3.ZERO;await frames(3)
   for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
    face(dir)
    if d._choose().get("id","")=="PORTRAIT":found=true;break
   if found:break
  if found:break
 assert(found,"No real physically reachable PORTRAIT edge with locked camera")
 motion(Vector2(930,640));key(KEY_E,true);await frames(ceili(hz*.6))
 assert(d.pending.get("id","")=="PORTRAIT" and ui._hud_contact_previews==["PORTRAIT"])
 await frames(ceili(hz*2.55));key(KEY_E,false);assert(ui.editor.visible and ui.editor.id=="PORTRAIT" and not d.flags.HACK_VIA_CURSOR,str([d.pending,d.last_bonk_failure,d.last_bonk,ui.editor.id]))
 assert(is_equal_approx(float(ui.editor.controls["size"].value),1.) and is_equal_approx(float(ui.editor.controls["speed"].value),initial_speed))
 assert(not ui.editor.get_global_rect().intersects(ui.hud.hack_contact_rect("PORTRAIT")))
 await screenshot("01-portrait-local-E")
 # Invalid fields never partially mutate the player.
 g.apply_hack("PORTRAIT",{"size":1.56,"speed":1.8});assert(ui.editor.visible and g.luna_speed==initial_speed and w.size_goal==1.)
 g.apply_hack("PORTRAIT",{"PROFILE":"CHIBI_LUNA","speed":1.8});assert(ui.editor.visible and g.luna_speed==initial_speed)
 g.apply_hack("PORTRAIT",{"speed":1.5});assert(not ui.editor.visible and is_equal_approx(g.luna_speed,1.5))
 # Actual cursor unlock without granting any new profile.
 g.camera_runtime.return_to_luna();tap(KEY_1);await frames(hz)
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.7,0.));await frames(3);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false);assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 await toggle_field("HACK_VIA_CURSOR");await save();assert(d.flags.HACK_VIA_CURSOR)
 click(portrait_pin());await frames(3);assert(not ui.editor.visible)
 var point:=portrait_pin();motion(point);button(point,true);await frames(hz);motion(Vector2(650,350),true);await frames(ceili(hz*2.3));button(Vector2(650,350),false);await frames(2)
 assert(not ui.editor.visible and d.pending.is_empty())
 await hold_portrait()
 await screenshot("02-portrait-cursor")
 var before_size:float=w.physical_size
 for row:Array in [["size","1.20"],["speed","1.72"],["gravity_scale","0.80"]]:
  var slider:Control=ui.editor.controls[row[0]]
  var field:LineEdit=slider.get_parent().get_node("ValueInput")
  click(field.get_global_rect().get_center());field.text=row[1];field.text_changed.emit(row[1])
 await save();await frames(hz)
 assert(not ui.editor.visible and absf(w.physical_size-1.2)<.01 and is_equal_approx(g.luna_speed,1.72) and is_equal_approx(g.luna_gravity,.8),str([ui.editor.visible,w.physical_size,g.luna_speed,g.luna_gravity,ui.editor.validation_error]))
 assert(w.player.get_rid()==rid and w.girl==model and w.collider==collider and w.physical_size>before_size and ui.active_character_key()=="LUNA")
 # Other entry point is the same player; reads back the values changed
 # through the portrait and doesn't leak the self secret before six sec.
 motion(Vector2(1120,440));face(Vector3.RIGHT);key(KEY_E,true);await frames(ceili(hz*5.7));assert(not ui.editor.visible)
 await frames(ceili(hz*.4));assert(ui.editor.visible and ui.editor.id=="LUNA")
 key(KEY_E,false);await frames(2)
 assert(is_equal_approx(float(ui.editor.controls["speed"].value),1.72) and is_equal_approx(float(ui.editor.controls["gravity_scale"].value),.8))
 await screenshot("03-same-player-self-editor");ui.close_hack();await frames(2)
 await hold_portrait();var token:String=g.wands.hack_wand_token()
 g.wands.modes[token]="PLAYFUL";await frames(3)
 assert(not ui.editor.visible and not d.owns_editor("PORTRAIT"))
 g.apply_hack("PORTRAIT",{"speed":4.});assert(is_equal_approx(g.luna_speed,1.72))
 print("PASS actual local E and cursor portrait, same controlled body and same physics as secret self editor, atomic validation and no profile bypass ",hz)
 quit()
