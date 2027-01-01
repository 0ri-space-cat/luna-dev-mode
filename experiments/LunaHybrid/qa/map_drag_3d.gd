extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
var host:Control
func outer(at:Vector2)->Vector2:return host.frame.position+at
func real_click(at:Vector2):click(outer(at))
func pin()->Vector2:
 return ui.map_drag.pin_rect().get_center()
func point(px:Vector2)->Vector2:
 var bounds:Rect2=ui.hud.MAP_FIELD
 return ui.hud.map_screen_point(bounds.position+(px/Stage.VIEW)*bounds.size)
func choose_destination(origin:Vector3)->Vector2:
 for px:Vector2 in [Vector2(890,450),Vector2(1000,470),Vector2(750,500),Vector2(580,510),Vector2(870,565),Vector2(530,530)]:
  var base:=Stage.ground_point(px);base.y=w.stage.height_at(Vector2(base.x,base.z),-4.)
  if base.distance_to(origin)<2. or not w.stage.is_walkable(base) or w.stage.in_water(base):continue
  var excluded:Array[RID]=[w.player.get_rid()]
  var dest:Vector3=base+Vector3.UP*g.spatial_wand.CLEARANCE
  if g.spatial_wand._dry_support(w.collider.shape,dest,excluded) and g.spatial_wand._space(w.collider.shape,dest,excluded):return px
 assert(false,"no safe real map destination");return Vector2.ZERO
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_MAP_DRAG_PROOF")
 host=Session.instantiate();host.preferences_path="user://map_drag_qa_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 var d:Node=g.direct_hack;var dragger=ui.map_drag;var rid:RID=w.player.get_rid()
 for b:RigidBody3D in g.foxes.values():b.capture()
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var start:=pin();var px:=choose_destination(w.player.global_position)
 assert(not dragger.can_begin(start))
 real_click(start);await frames(3);assert(ui.hud.map_large)
 tap(KEY_M);await frames(3);assert(not ui.hud.map_large)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(outer(o+Vector2(d._screen_reach()*.7,0.)));await frames(3);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 for flag:String in ["WINDOW_LIMIT","HACK_VIA_CURSOR"]:
  var c:CheckButton=ui.editor.controls[flag];real_click(c.get_global_rect().get_center());await frames(2)
 real_click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(3)
 assert(not d.flags.WINDOW_LIMIT and d.flags.HACK_VIA_CURSOR and host.desktop_unlocked())
 var origin:Vector3=w.player.global_position
 px=choose_destination(origin);start=pin();var foot:Vector2=ui.hud.map_screen_point(ui.actor.position);var dest:=point(px)-(foot-start)
 motion(outer(start));button(outer(start),true);await frames(2)
 assert(d.hud_down and d.hud_press.map_pin and not dragger.busy(),str([d.hud_press,dragger.can_begin(start),ui.hud.hit(start)]))
 motion(outer(dest),true);await frames(3)
 assert(dragger.dragging and not d.hud_down and w.player.global_position.distance_to(origin)<.12 and not ui.editor.visible)
 await screenshot("01-minimap-held-pin")
 button(outer(dest),false);await frames(5)
 assert(not dragger.busy() and w.player.get_rid()==rid and w.player.global_position.distance_to(Stage.ground_point(px))<.2,str([w.player.global_position,Stage.ground_point(px)]))
 await screenshot("02-minimap-real-destination")
 # Empty/decorative point does not move the body, even if the drag is coalesced.
 origin=w.player.global_position;start=pin();var invalid:Vector2=ui.hud.map_rect().position+Vector2(5,5)
 motion(outer(start));button(outer(start),true);button(outer(invalid),false);await frames(4)
 assert(w.player.global_position.distance_to(origin)<.12 and not dragger.busy() and not ui.hud.map_large)
 # Original long-hold hack of same minimap remains independent.
 start=pin();motion(outer(start));button(outer(start),true);await frames(ceili(hz*3.1))
 assert(ui.editor.visible and ui.editor.id=="MINIMAP" and not dragger.busy())
 button(outer(start),false);ui.close_hack();await frames(3)
 real_click(pin());await frames(3);assert(ui.hud.map_large)
 var atlas:Control=ui.hud._world_map;assert(dragger.can_begin(pin()))
 start=pin();foot=atlas.player_foot_screen();px=choose_destination(w.player.global_position)
 var screen:Vector2=atlas.get_global_transform_with_canvas()*atlas._map_point(atlas.MEADOW_AREA.position+(px/Stage.VIEW)*atlas.MEADOW_AREA.size)
 dest=screen-(foot-start)
 motion(outer(start));button(outer(start),true);motion(outer(dest),true);await frames(3)
 assert(dragger.dragging and dragger.big and w.player.global_position.distance_to(origin)<.12)
 await screenshot("03-atlas-held-pin")
 button(outer(dest),false);await frames(5)
 assert(ui.hud.map_large and w.player.get_rid()==rid and w.player.global_position.distance_to(Stage.ground_point(px))<.2,str([w.player.global_position,Stage.ground_point(px)]))
 await screenshot("04-atlas-real-destination")
 tap(KEY_M);await frames(3);assert(not ui.hud.map_large)
 # Another drag cannot be committed after authority revocation.
 start=pin();origin=w.player.global_position;px=choose_destination(origin);foot=ui.hud.map_screen_point(ui.actor.position);dest=point(px)-(foot-start)
 motion(outer(start));button(outer(start),true);motion(outer(dest),true);await frames(3);assert(dragger.dragging)
 var token:String=g.wands.hack_wand_token();g.wands.modes[token]="PLAYFUL";await frames(3);button(outer(dest),false);await frames(3)
 assert(not dragger.busy() and w.player.global_position.distance_to(origin)<.12)
 # Fixture isolates WINDOW_LIMIT: the map law never requires HACK_VIA_CURSOR.
 g.wands.modes[token]="DEVELOPER";d.flags.HACK_VIA_CURSOR=false;await frames(3)
 start=pin();origin=w.player.global_position;px=choose_destination(origin);foot=ui.hud.map_screen_point(ui.actor.position);dest=point(px)-(foot-start)
 motion(outer(start));button(outer(start),true);motion(outer(dest),true);await frames(3);assert(dragger.dragging and not d.hud_down)
 button(outer(dest),false);await frames(5)
 assert(w.player.global_position.distance_to(Stage.ground_point(px))<.2 and w.player.get_rid()==rid)
 # Ordinary physical gate -> separate lake minimap. Atlas has no lake
 # badge, and only the real dry shelf in this region may receive Luna.
 g.select_tool("remote");w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 tap(KEY_E);await frames(hz/2);assert(w.lake.inside and w.player.is_on_floor())
 g.select_tool("wand");await frames(5)
 var lake_px:=Vector2(790.,650.);var lake_at:Vector3=w.stage.ground_point(lake_px)
 assert(w.stage.is_walkable(lake_at) and not w.stage.in_water(lake_at))
 start=pin();foot=ui.hud.map_screen_point(ui.actor.position)
 var lake_bounds:Rect2=ui.LakeGeometry.ART
 dest=ui.hud.map_screen_point(lake_bounds.position+(lake_px/w.stage.VIEW)*lake_bounds.size)-(foot-start)
 motion(outer(start));button(outer(start),true);motion(outer(dest),true);await frames(3);assert(dragger.dragging)
 button(outer(dest),false);await frames(5)
 assert(w.lake.inside and w.player.global_position.distance_to(lake_at)<.2 and w.player.get_rid()==rid)
 await screenshot("05-lake-map-same-player")
 # Real lake water is not a map landing, even when visible and in-bounds.
 origin=w.player.global_position;start=pin();foot=ui.hud.map_screen_point(ui.actor.position)
 var water_px:=Vector2(790.,w.stage.shore_y(790.)-35.)
 assert(w.stage.in_water(w.stage.ground_point(water_px)))
 dest=ui.hud.map_screen_point(lake_bounds.position+(water_px/w.stage.VIEW)*lake_bounds.size)-(foot-start)
 motion(outer(start));button(outer(start),true);motion(outer(dest),true);await frames(3);assert(dragger.dragging)
 button(outer(dest),false);await frames(4);assert(w.player.global_position.distance_to(origin)<.12 and w.player.get_rid()==rid)
 tap(KEY_M);await frames(3);assert(ui.hud.map_large and not dragger.can_begin(pin()))
 tap(KEY_M);await frames(3)
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual map marker drag and true safe relocation, minimap short click/hold, atlas mapping, permission cancellation and same RID ",hz)
 quit()
