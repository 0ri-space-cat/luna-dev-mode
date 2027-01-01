extends "res://alpha2d/scripts/meadows/stroll_interface.gd"
## Compatibility port of the authentic sprite/collision runtime.
## A latent representation is not a second active player or save profile.
signal wants_exit
var active:=false
var entry_point:=Vector2(240,440)
var entry_layer:=0
var entry_mask:=0
var prepared:=false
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
 actor.set_stowed(true)
 actor.collision_layer=0
 actor.collision_mask=0
 # The latent actor remains as the legacy controller's reference. It is
 # never a world-space resident, never pickable, visible or simulated.
 entities.unregister_entity(actor.entity_id)
 hud.hide()
func ability_owner()->EntityBody:
 return actor
func enter_native(size_value:float,hp:float,max_hp:float,energy:float,endurance:float)->bool:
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
 _update_camera();cam.reset_smoothing()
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
 if active:super._input(event)
func _pause_meadows():
 if can_leave():wants_exit.emit()
func _exit_meadows():wants_exit.emit()
func _save_from_menu():pass
func _load_from_menu():pass
