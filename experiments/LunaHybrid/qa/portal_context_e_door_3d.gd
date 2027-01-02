extends "res://qa/portable_profile_door_3d.gd"
func _away_portal()->Vector2:
 for y:int in range(220,625,28):
  for x:int in range(155,1130,50):
   var at:=Vector2(x,y)
   if g.portal_e_context(at).get("kind","")!="ORANGE":continue
   var c:Dictionary=g.portals.candidate(at)
   if not c.is_empty() and g.portals.slot_valid(c,1):return at
 assert(false,"no real orange aim separate from the nearby door")
 return Vector2.INF
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PORTAL_E_DOOR_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 await _travel();assert(w.lake.inside and door.known.has("DUPLICATION_LAKE"));await _travel();assert(not w.lake.inside)
 await walk_to(Stage.ground_point(Vector2(745,490)));g.select_tool("luna-door");await frames(3)
 var record:Dictionary=g.inventory.record("luna-door");var root_rid:RID=record.body.get_rid();var model_id:int=record.model.get_instance_id();var player_rid:RID=w.player.get_rid()
 var p:=Vector3.INF
 for rz in [-.9,-1.2,-1.4]:
  for x in [0.,.6,-.6,1.,-1.]:
   var q:Vector3=door._floor(w.stage,w.player.position+Vector3(x,0.,rz))
   if q.is_finite() and door._threshold(w.stage,q) and door._spaced("MEADOWS",q) and g.inventory._clear_line(q+Vector3.UP*.15):
    var hit:Dictionary=g.cursor_ray(w.camera.unproject_position(q),1|4)
    if not hit.is_empty() and hit.normal.y>.85 and (hit.position as Vector3).distance_to(q)<.06:p=q;break
  if p.is_finite():break
 assert(p.is_finite());move(w.camera.unproject_position(p));tap(KEY_E);await frames(3);assert(not door.root_row.is_empty() and record.body.freeze)
 # Ordinary advanced wand editor, actual address learned at the real gate.
 await walk_to(door.root_row.point+Vector3.BACK*.68);g.select_tool("wand");await frames(3)
 var point:=aim_door(door.root_row);move(point)
 w.girl.rotation.y=atan2(door.root_row.body.global_position.x-w.player.global_position.x,door.root_row.body.global_position.z-w.player.global_position.z)
 tap(KEY_E);await frames(ceili(hz*2.7))
 assert(g.hud.editor.visible and g.hud.editor.id==door.ROOT and door.commit(door.ROOT,{"TARGET_LOCATION":"DUPLICATION_LAKE"}))
 await frames(5);g.select_tool("portal-gun");await frames(3)
 assert(not door.nearest().is_empty() and w.stage.source_point(w.player.global_position).distance_to(w.stage.source_point(door.root_row.point))>18.)
 # Within the ordinary door reach but deliberately aiming elsewhere: E
 # must fire orange, not teleport Luna through the incidental doorway.
 var away:=_away_portal();var serial:int=g.portals.shot_serial
 move(away);tap(KEY_E);await frames(hz*2)
 assert(g.portals.portal_ready(1) and g.portals.shot_serial==serial+1 and not door.busy() and not w.lake.inside)
 assert(door.hint.visible and door.hint.text=="F · Войти",door.hint.text)
 await shot("01-E-away-from-adjacent-real-door")
 point=aim_door(door.root_row);assert(g.portal_e_context(point).get("kind","")=="DOOR")
 serial=g.portals.shot_serial;move(point);await frames(2);assert(door.hint.visible and door.hint.text=="E · Войти",door.hint.text);tap(KEY_E);await frames(3);assert(door.busy() and g.portals.shot_serial==serial)
 await frames(ceili(hz*2.1));assert(not door.busy() and w.lake.inside and door.ends.size()==1)
 assert(w.player.get_rid()==player_rid and record.body.get_rid()==root_rid and record.model.get_instance_id()==model_id)
 await shot("02-E-explicit-actual-Lake-door")
 # Real ordinary F and E door controls remain intact when another tool
 # is equipped; no portal-context policy leaks into neutral controls.
 g.select_tool("wand");await frames(3);move(aim_door(door.ends[0]));tap(KEY_F);await frames(ceili(hz*2.1))
 assert(not door.busy() and not w.lake.inside and door.ends.size()==1 and g.portal_e_context(aim_door(door.root_row)).is_empty())
 # Ordinary E with a non-wand carried tool must still enter the door.
 g.select_tool("remote");await frames(3);move(aim_door(door.root_row));tap(KEY_E);await frames(ceili(hz*2.1))
 assert(not door.busy() and w.lake.inside and door.ends.size()==1 and g.portals.shot_serial==serial)
 await shot("03-normal-E-existing-door-unchanged")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS portal contextual E near actual deployed door, deliberate aimed threshold vs world orange, normal F/E unchanged, genuine linked Lake transit and identical native root/player ",hz," shell=",shell_mode)
 quit()
