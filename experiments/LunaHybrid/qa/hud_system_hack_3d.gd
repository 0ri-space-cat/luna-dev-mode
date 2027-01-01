extends "res://qa/direct_hack_3d.gd"
# All true visible surfaces; no hidden UI shortcuts or invented parameters.
func _hold_hud(id:String):
 var point:Vector2=ui.hud.hack_contact_rect(id).get_center()
 assert(ui.hud.hack_hit(point)==id,str([id,point,ui.hud.hack_hit(point)]))
 motion(point);button(point,true);await frames(ceili(hz*2.7))
 assert(not ui.editor.visible and ui._hud_contact_previews.is_empty())
 await frames(ceili(hz*.4))
 assert(ui.editor.visible and ui.editor.id==id and g.script_recovery.report.access_id==id,str([id,g.direct_hack.pending]))
 var icon:TextureRect=ui.editor.get_node("TargetPortrait")
 if id=="MINIMAP":assert(icon.texture==ui.hud.map_art())
 else:assert(icon.texture.resource_path=="res://assets/meadows_slice/ui/vitals/icons/health.webp")
 button(point,false);await frames(2)
func _set_value(field:String,v:String):
 var slider:Control=ui.editor.controls[field]
 var control:LineEdit=slider.get_parent().get_node("ValueInput")
 click(control.get_global_rect().get_center());control.text=v;control.text_changed.emit(v)
 await save()
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_HUD_HACK_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=false
 var d:Node=g.direct_hack
 for b:RigidBody3D in g.foxes.values():b.capture()
 await frames(3)
 # No accidental mouse access or live passive hint before mastery.
 var mana_point:Vector2=ui.hud.hack_contact_rect("MANA").get_center()
 click(mana_point);await frames(4)
 button(mana_point,true);await frames(ceili(hz*3.1));button(mana_point,false)
 assert(not ui.editor.visible and d.pending.is_empty() and ui._hud_contact_previews.is_empty())
 g.apply_hack("VITALS",{"max_health":200});assert(g.max_health==100.)
 # Genuine facing E contact: lock the true observation camera, approach
 # a reachable HUD edge in real world coordinates, then carry the wand.
 g.select_tool("camera");await frames(2);tap(KEY_E);await frames(3)
 assert(g.camera_runtime.mode=="LOCKED")
 g.select_tool("wand");await frames(3)
 var found:=false
 for y:int in range(90,520,8):
  for x:int in range(120,1150,8):
   var at:=Stage.ground_point(Vector2(x,y))
   at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
   if not w.stage.is_walkable(at) or w.stage.in_water(at):continue
   var origin:Vector2=w.camera.unproject_position(at+Vector3.UP*.12)
   if origin.distance_to(mana_point)>d._screen_reach()+3.:continue
   w.player.position=at+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
   await frames(3)
   for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
    face(dir)
    if d._choose().get("id","")=="VITALS":found=true;break
   if found:break
  if found:break
 assert(found,"No physically reachable MANA edge with actual locked camera")
 motion(Vector2(900,650));tap(KEY_E);await frames(hz);assert(d.pending.is_empty() and not ui.editor.visible and not d.discoveries.interface)
 key(KEY_E,true);await frames(ceili(hz*2.8))
 assert(d.pending.get("id","")=="VITALS" and ui._hud_contact_previews.is_empty() and d.focus_amount<.01 and not ui.editor.visible)
 key(KEY_E,false);await frames(hz);assert(d.pending.is_empty() and not d.discoveries.interface)
 key(KEY_E,true);await frames(ceili(hz*3.3))
 assert(d.pending.get("id","")=="VITALS" and ui._hud_contact_previews==["VITALS"] and d.focus_amount>0. and not ui.editor.visible)
 await frames(ceili(hz*2.85));key(KEY_E,false);assert(ui.editor.visible and ui.editor.id=="VITALS" and ui.editor.get_node("TargetPortrait").texture.resource_path.ends_with("health.webp"))
 await screenshot("01-local-E-mana")
 g.apply_hack("VITALS",{"MANA":37});await frames(2)
 assert(not ui.editor.visible and g.mana>=37. and g.mana<38.)
 # Restore normal camera; real pointer near/facing only opens cursor.
 g.camera_runtime.return_to_luna()
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT)
 var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.7,0.));await frames(3);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 await toggle_field("HACK_VIA_CURSOR");await save();assert(d.flags.HACK_VIA_CURSOR)
 # The minimap short click STILL opens the actual map; moved hold doesn't.
 var map_point:Vector2=ui.hud.hack_contact_rect("MINIMAP").get_center()
 click(map_point);await frames(3);assert(ui.hud.map_large and not ui.editor.visible)
 tap(KEY_M);await frames(3);assert(not ui.hud.map_large)
 motion(map_point);button(map_point,true);await frames(hz)
 motion(Vector2(650,370),true);await frames(ceili(hz*2.4));button(Vector2(650,370),false);await frames(2)
 assert(not ui.hud.map_large and not ui.editor.visible and d.pending.is_empty())
 # Exact, real max HP does not heal, lowering clamps and restore keeps it.
 g.health=63.
 await _hold_hud("VITALS")
 await screenshot("02-remote-health")
 g.apply_hack("VITALS",{"max_health":201});assert(ui.editor.visible and g.max_health==100.)
 await _set_value("max_health","120.5");assert(ui.editor.visible and g.max_health==100. and not ui.editor.validation_error.is_empty())
 await _set_value("max_health","150");await frames(2)
 assert(g.max_health==150. and g.health==63. and ui.max_vitals()[0]==150.)
 await _hold_hud("VITALS");g.apply_hack("VITALS",{"max_health":45});await frames(2)
 assert(g.max_health==45. and g.health==45. and ui.max_vitals()[0]==45.)
 await _hold_hud("VITALS");g.apply_hack("VITALS",{"STAMINA":21});await frames(2)
 assert(g.stamina==21. and ui.vitals()[2]==21.)
 var old_rect:Rect2=ui.hud.map_rect()
 await _hold_hud("MINIMAP");await screenshot("03-remote-minimap")
 await _set_value("ZOOM","2");await frames(3)
 assert(ui.hud.zoom_steps==2 and ui.hud.map_rect().size.x>old_rect.size.x and not ui.hud.map_large)
 # Expiring rights closes a real system editor; forged mutation refused.
 await _hold_hud("VITALS");var token:String=g.wands.hack_wand_token()
 g.wands.modes[token]="PLAYFUL";await frames(3)
 assert(not ui.editor.visible and not d.owns_editor("VITALS"))
 var old_mana:float=g.mana;g.apply_hack("VITALS",{"MANA":0});assert(g.mana==old_mana)
 g.wands.modes[token]="DEVELOPER"
 await frames(ceili(hz*2.4));assert(not g.script_recovery.report.visible)
 print("PASS actual near E HUD, two-tier secrecy, remote 3s HUD claims, live resource/HP cap/map, ordinary map click, drag cancellation, rights revocation ",hz)
 quit()
