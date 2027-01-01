extends RefCounted
## Existing map projection of the ONE live body. WINDOW_LIMIT is the
## original canonical permission; no new visible flag or extra player.
const THRESHOLD:=6.
var pending:=false
var dragging:=false
var big:=false
var pointer_foot:=Vector2.INF
var ui:Node
var body:CharacterBody3D
var region:Node3D
var token:=""
var reset_id:=-1
var viewport_size:=Vector2.ZERO
var frame_rect:=Rect2()
var start:=Vector2.ZERO
var offset:=Vector2.ZERO
func setup(view:Node):ui=view
func busy()->bool:return pending or dragging
func cancel():
 pending=false;dragging=false;pointer_foot=Vector2.INF;body=null;region=null
func game()->Node:return ui.get_parent().gameplay
func eligible()->bool:
 if not is_instance_valid(ui) or not is_instance_valid(ui.hud):return false
 var g:Node=game();var w:Node=ui.get_parent();var hud:Control=ui.hud
 if not is_instance_valid(g) or not is_instance_valid(w.shell_host) or not w.shell_host.desktop_unlocked() or w.shell_host.minimized:return false
 if not g.self_hack.authority() or g.get_tree().paused or not g.eyes_open() or g.health<=0. or not w.player.is_on_floor() or w.window_slide.active():return false
 if g.magic_held or g.cast_button or g.cast_channel or g.pending_spell>=0 or g.pull_held or g.pockets.selected() or g.pockets.busy() or not g.inventory.dragging_id.is_empty() or g.slap.busy() or g.ride.busy() or g.hand_carry.busy() or g.phantom_wand.active() or g.flute.playing or g.alchemy.active() or g.camera_runtime.released_luna or g.door_runtime.busy() or g.portals.player_transit.active() or w.stage.underlayer_visible or w.portal_flight>0.:return false
 if ui.editor.visible or ui.remote.visible or ui.pause_menu.visible or ui.bestiary.visible or hud.wheel_open or hud.catalog_open or hud.surveying or hud.blind_map_hidden:return false
 for panel in [ui.scanner_panel,ui.stamp_panel,ui.ori_catalog,ui.notebook_panel,ui.tamagotchi_panel]:
  if is_instance_valid(panel) and panel.visible:return false
 return (not hud.map_large and hud.map_visible) or (hud.map_large and ui._location_id==ui.LevelID)
func pin_rect()->Rect2:
 return ui.hud._world_map.player_badge_screen() if ui.hud.map_large else Rect2(ui.hud._map_player_icon.position,ui.hud._map_player_icon.size)
func can_begin(at:Vector2)->bool:
 if not eligible():return false
 if not ui.hud.map_large and not ui.hud._map_player_icon.visible:return false
 var r:=pin_rect()
 return r.has_area() and r.has_point(at)
func begin_at(at:Vector2)->bool:
 if not can_begin(at):return false
 var g:Node=game();var w:Node=ui.get_parent()
 if g.direct_hack.busy():return false
 big=ui.hud.map_large;body=w.player;region=w.stage;reset_id=w.reset_count;token=g.wands.hack_wand_token()
 viewport_size=ui.get_viewport().get_visible_rect().size;frame_rect=w.shell_host.game_rect();start=at
 pointer_foot=ui.hud._world_map.player_foot_screen() if big else ui.hud.map_screen_point(ui.actor.position)
 offset=pointer_foot-start;pending=true;dragging=false
 g.click_goal=Vector3.INF;g.click_run=false
 if big:ui.hud._world_map._panning=false
 return true
func still_valid()->bool:
 if not busy() or not eligible():return false
 var w:Node=ui.get_parent();var g:Node=game()
 return body==w.player and region==w.stage and reset_id==w.reset_count and token==g.wands.hack_wand_token() and big==ui.hud.map_large and viewport_size==ui.get_viewport().get_visible_rect().size and frame_rect==w.shell_host.game_rect()
func tick():
 if busy() and not still_valid():cancel()
func destination(foot:Vector2,atlas:bool)->Vector3:
 if not still_valid():return Vector3.INF
 var map:Control=ui.hud
 var projected:Vector2=map.atlas_world_at(foot) if atlas else map.minimap_world_at(foot)
 if not projected.is_finite():return Vector3.INF
 var bounds:Rect2=ui.LakeGeometry.ART if ui._location_id in [ui.LakeGeometry.ID,"DUPLICATION_LAKE"] else map.MAP_FIELD
 if not bounds.has_point(projected):return Vector3.INF
 var uv:Vector2=(projected-bounds.position)/bounds.size
 var at:Vector3=region.ground_point(uv*region.VIEW)
 at.y=region.height_at(Vector2(at.x,at.z),-4.)
 if at.y< -3. or not region.is_walkable(at) or region.in_water(at):return Vector3.INF
 var g:Node=game();var w:Node=ui.get_parent();var shape:CapsuleShape3D=w.collider.shape
 var dest:Vector3=at+Vector3.UP*g.spatial_wand.CLEARANCE
 var excluded:Array[RID]=[body.get_rid()]
 if not g.spatial_wand._dry_support(shape,dest,excluded) or not g.spatial_wand._space(shape,dest,excluded):return Vector3.INF
 return dest
func route(e:InputEvent)->bool:
 if busy():
  if not still_valid():cancel();return e is InputEventMouse
  if e is InputEventKey:
   if e.pressed and not e.echo:cancel();return false
   return true
  if e is InputEventMouseMotion:
   if not(e.button_mask&MOUSE_BUTTON_MASK_LEFT):cancel();return true
   if e.position.distance_to(start)>=THRESHOLD:pending=false;dragging=true
   if dragging:pointer_foot=e.position+offset
   return true
  if e is InputEventMouseButton:
   if e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:
    var deliberate:bool=dragging or e.position.distance_to(start)>=THRESHOLD
    var dest:=destination(e.position+offset,big) if deliberate and not e.canceled else Vector3.INF
    var was_big:=big;cancel()
    if dest.is_finite():game().spatial_wand._move_player(dest)
    elif not deliberate and not was_big and not e.canceled:ui.hud.toggle_world_map()
    ui.hud.refresh_map_player();return true
   return true
  return e is InputEventGesture
 if not e is InputEventMouseButton or not e.pressed or e.button_index!=MOUSE_BUTTON_LEFT or e.shift_pressed or e.ctrl_pressed or e.alt_pressed or e.meta_pressed:return false
 return begin_at(e.position)
