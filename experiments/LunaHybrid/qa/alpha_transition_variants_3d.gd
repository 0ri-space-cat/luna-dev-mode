extends "res://qa/alpha_desktop_3d.gd"
## Same actual game/desktop actor and alpha scene, same input path and camera
## for each proof. Only the proof-selected transient visual mode changes.
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_ALPHA_VARIANT_PROOF")
 var variant:=clampi(int(OS.get_environment("LUNA_ALPHA_VARIANT")),1,6)
 host=Session.instantiate();host.preferences_path="user://alpha_variant_%d_%d.cfg"%[variant,hz]
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 var f:RefCounted=host.frame_runtime
 var a:RefCounted=host.alpha
 var rid:RID=w.player.get_rid();var model:Node3D=w.girl
 assert(host.set_display_mode("WINDOWED"))
 g.direct_hack.flags.WINDOW_LIMIT=false;g.direct_hack.flags.DRAG_PLAYER=true
 await frames(3);assert(a.trash.visible)
 click(a.trash.get_global_rect().get_center());await frames(3)
 click(a.app.get_global_rect().get_center());await frames(7)
 assert(a.scene.prepared and not a.scene.active and a.scene.entities.list_ids()==["MEADOWS_FOX"])
 a.scene._fox.set_parameter("ai_enabled",false)
 await screenshot("chrome")
 a.transition_variant=variant
 f.solid=false
 # Same safe actual 3D desktop body, not a second visual or generated mock.
 assert(f.depart(Vector2(90,650),w.player.global_position,"VARIANT_PROOF"))
 f.outer_point=Vector2(90,650);f._position_model();await frames(3)
 var from:Vector2=f.outer_point-Vector2(0,40)
 var target:Vector2=alpha_outer(a,a.viewport.get_canvas_transform()*a.scene.entry_point)
 var to:Vector2=target-Vector2(0,40)
 motion(from);button(from,true);motion(to,true)
 assert(a.transition>=0. and a.held_transfer)
 await reel(ceili(hz*.8),"enter")
 assert(a._screen_foot().distance_to(target)<2.)
 button(to,false);await frames(2)
 assert(a.scene.active and not model.visible and a.scene.actor.visible and a.scene.entities.get_entity(a.scene.actor.entity_id)==a.scene.actor and w.player.get_rid()==rid)
 assert(not a.visual_transfer.active)
 if variant==6 and DisplayServer.get_name()!="headless":
  assert(a.visual_transfer.voxel_palette.size()>=12,"actual rendered avatar cells must be acquired")
 await screenshot("native")
 # Actual reverse mouse carry across the boundary while held. The old
 # cel stays visible beyond clipping during the first half of the fairy.
 var native_pick:=alpha_outer(a,a.scene._self_click_bounds().get_center())
 var outside:=Vector2(100.,a.content_rect().end.y+18.)
 motion(native_pick);button(native_pick,true);motion(outside,true)
 assert(a.transition>=0. and not a.entering and a.held_transfer)
 await frames(2)
 if variant==1:
  var cel:Sprite2D=a.visual_transfer.boundary_cel
  var orig:Sprite2D=a.scene.moon._sprite
  assert(is_instance_valid(cel) and cel.visible and not orig.visible and not model.visible and cel.texture==orig.texture)
  var scale_factor:Vector2=a.content_rect().size/Vector2(a.viewport.size)
  var expected:Vector2=a.content_rect().position+orig.get_global_transform_with_canvas().origin*scale_factor
  assert(cel.global_position.distance_to(expected)<.1,"exact shell projection of the native cel")
 await reel(ceili(hz*.9),"return")
 assert(not a.scene.active and model.visible and f.outside and f.drag_held and w.player.get_rid()==rid and not a.visual_transfer.active)
 button(outside,false);await frames(2)
 assert(not f.drag_held and not is_instance_valid(a.visual_transfer.boundary_cel))
 await screenshot("reverse")
 assert(f.return_to_game(true,"VARIANT_PROOF") and w.player.get_rid()==rid and model==w.girl and not f.outside)
 print("PASS actual Alpha expressive visual ",variant," ",hz," same native actor")
 quit()
