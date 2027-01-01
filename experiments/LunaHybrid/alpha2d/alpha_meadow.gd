extends "res://alpha2d/scripts/meadows/stroll_interface.gd"
## Compatibility port of the authentic sprite/collision runtime.
## A latent representation is not a second active player or save profile.
signal wants_exit
var active:=false
var entry_point:=Vector2(240,440)
var entry_layer:=0
var entry_mask:=0
var prepared:=false
var external_hold:=false
var hold_safe:=Vector3.INF
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
func _ready():
 alpha_embedded=true
 developer_demo=true
 tool_showcase_enabled=true
 remote_enabled=true
 notebook_enabled=false
 location_catalog_path="res://alpha2d/data/meadows/alpha_catalog.json"
 super._ready()
 if not is_instance_valid(actor):return
 access.set_wand_mode(AccessState.PLAYFUL)
 hud.available_tools.assign(["wand","remote","tamagotchi"])
 hud.favorites.assign(["wand","remote","tamagotchi","","","","",""])
 hud.tool_index=0
 for i in backpack.items.size():backpack.items[i]=""
 _refresh_bag()
 entry_layer=actor.collision_layer
 entry_mask=actor.collision_mask
 _park()
 prepared=true
func _park():
 active=false
 external_hold=false
 actor.set_stowed(true)
 actor.collision_layer=0
 actor.collision_mask=0
 # The latent actor remains as the legacy controller's reference. It is
 # never a world-space resident, never pickable, visible or simulated.
 entities.unregister_entity(actor.entity_id)
 hud.hide()
func ability_owner()->EntityBody:
 return actor
func enter_native(size_value:float,hp:float,max_hp:float,energy:float,endurance:float,projected:=Vector2.INF)->bool:
 if not prepared or active:return false
 actor.set_parameter("size",size_value)
 actor.position=entry_point
 if not actor.motion.start_on_safe_support(entry_point,0.,_surfaces):return false
 if not actor.fits_walls_at(entry_point,0.,actor.foot_radius()):return false
 if not entities.register_entity(actor.entity_id,actor,_target_group(actor)):return false
 actor.collision_layer=entry_layer;actor.collision_mask=entry_mask
 actor.restore_life({"alive":true,"asleep":false,"health":roundi(hp),"max_health":roundi(max_hp)})
 mana=energy;stamina=endurance
 actor.set_stowed(false)
 active=true
 _prev=actor.position
 hud.show()
 if projected.is_finite():
  hold_safe=Vector3(entry_point.x,entry_point.y,0.)
  hold_at(projected)
 else:
  _update_camera();cam.reset_smoothing()
 return true
# The pointer owns the real native body during a desktop carry. Keep the
# existing camera projection stable across the representation boundary.
func _update_camera()->void:
 if not external_hold:super._update_camera()
func _resolve_projected(projected:Vector2)->Vector3:
 for surface:Dictionary in _surfaces:
  var at:Vector3=Motion.projected_point(surface,projected)
  var point:=Vector2(at.x,at.y)
  if actor.motion._has_support(point,at.z,_surfaces,true) and actor.fits_walls_at(point,at.z,actor.foot_radius()):return at
 return Vector3.INF
func hold_at(projected:Vector2):
 if not active or not projected.is_finite():return
 if not external_hold:
  hold_safe=Vector3(actor.position.x,actor.position.y,actor.motion.elevation) if not hold_safe.is_finite() else hold_safe
  external_hold=true;cancel_native();actor.set_physics_process(false);actor.collision_layer=0;actor.collision_mask=0
  cam.reset_smoothing();cam.force_update_scroll()
 var legal:=_resolve_projected(projected)
 if legal.is_finite():hold_safe=legal
 actor.position=projected;actor.motion.elevation=0.;actor.motion.vertical_speed=0.;actor.velocity=Vector2.ZERO
 moon.show_pose(Vector2.ZERO,0.,false,0.)
 _prev=actor.position
func release_hold()->bool:
 if not external_hold:return true
 var point:Vector2=actor.position
 var legal:=_resolve_projected(point)
 # A sky drop retains the projected XY exactly: find a real supporting
 # surface beneath this column and resume ordinary vertical gravity.
 if not legal.is_finite():
  for y in range(8,641,8):
   legal=_resolve_projected(point+Vector2(0,y))
   if legal.is_finite():break
 if not legal.is_finite():legal=hold_safe
 if not legal.is_finite():legal=Vector3(entry_point.x,entry_point.y,0.)
 var anchor:=Vector2(legal.x,legal.y)
 actor.position=anchor
 actor.motion.reset_on_surface(anchor,legal.z)
 if absf(anchor.x-point.x)<.1 and anchor.y-point.y>legal.z+.1:
  actor.motion.elevation=anchor.y-point.y;actor.motion.grounded=false
 moon.show_pose(Vector2.ZERO,0.,false,actor.motion.elevation)
 external_hold=false;hold_safe=Vector3.INF
 actor.collision_layer=entry_layer;actor.collision_mask=entry_mask;actor.set_physics_process(true)
 _prev=actor.position
 return true
func leave_native()->void:
 if not active:return
 cancel_native()
 _park()
func cancel_native():
 _cancel_pointer_gesture()
 click_walk.cancel()
 _end_magic_gesture(true)
 apply_player_input(Vector2.ZERO)
func can_leave()->bool:
 return active and not get_tree().paused and pause_world.mode.is_empty() and not editor.visible and not hud.wheel_open and not hud.bag_open and not actor.is_attached() and not actor.has_passenger() and actor.motion.grounded and not utility_artifacts.capsule.busy() and not remote.busy() and _magic_source==0 and not tool_window.visible
func _input(event:InputEvent):
 if active and not external_hold:super._input(event)
func _pause_meadows():
 if can_leave():wants_exit.emit()
func _exit_meadows():wants_exit.emit()
func _save_from_menu():pass
func _load_from_menu():pass
