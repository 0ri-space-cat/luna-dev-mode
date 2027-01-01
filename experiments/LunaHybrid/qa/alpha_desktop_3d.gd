extends "res://qa/desktop_tear_3d.gd"
func alpha_outer(a:RefCounted,point:Vector2)->Vector2:
 return a.content_rect().position+point/Vector2(a.viewport.size)*a.content_rect().size
func alpha_reel(n:int,folder:String):
 if hz==30:await reel(n,folder)
 else:await frames(n)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_ALPHA_PROOF")
 host=Session.instantiate();host.preferences_path="user://alpha_test_%s.cfg"%hz
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 var f:RefCounted=host.frame_runtime
 var a:RefCounted=host.alpha
 var rid:RID=w.player.get_rid();var model:Node3D=w.girl
 assert(host.set_display_mode("WINDOWED"))
 await frames(3)
 assert(not a.trash.visible)
 g.direct_hack.flags.WINDOW_LIMIT=false
 g.direct_hack.flags.DRAG_PLAYER=true
 await frames(3)
 assert(a.trash.visible)
 # WINDOW_LIMIT unlocked the cursor, DRAG_PLAYER is also on, but solid
 # GAME_FRAME still vetoes physically extracting the same original Luna.
 var solid_start:=outer(g.self_hack.bounds().get_center())
 var solid_target:=Vector2(80,400)
 motion(solid_start);button(solid_start,true);motion(solid_start-Vector2(60,0),true);await frames(3)
 motion(solid_target,true);await frames(3);button(solid_target,false);await frames(3)
 assert(not f.outside and f.solid and w.player.get_rid()==rid and not host.cursor_clipped)
 click(a.trash.get_global_rect().get_center());await frames(3);assert(a.bin.visible)
 await screenshot("01-trash")
 click(a.app.get_global_rect().get_center());await frames(6)
 assert(is_instance_valid(a.scene) and a.scene.prepared and a.window.visible)
 assert(not a.scene.active and not a.scene.actor.visible and a.scene.actor.collision_layer==0 and a.scene.entities.get_entity(a.scene.actor.entity_id)==null)
 print("alpha registry: ",a.scene.entities.list_ids())
 await screenshot("02-empty")
 assert(not a.begin_entry("DRAG",a.content_rect().get_center()))
 f.solid=false
 # Fixture parks the actual body at its native dry support before testing
 # the desktop input seam, rather than inventing a second 3D traveler.
 assert(f.depart(Vector2(90,650),w.player.global_position,"TEST"))
 assert(f.outside and w.player.get_rid()==rid)
 f.outer_point=Vector2(90,650);f._position_model()
 var from:Vector2=f.outer_point-Vector2(0,40)
 var target:Vector2=alpha_outer(a,a.viewport.get_canvas_transform()*a.scene.entry_point)
 var to:Vector2=target-Vector2(0,40)
 motion(from);button(from,true);motion(to,true)
 assert(a.transition<0. and f.drag_held and model.visible and not a.scene.active,"hover must remain 3D")
 await alpha_reel(ceili(hz*.9),"held")
 assert(not a.scene.active and model.visible and f.drag_held)
 assert(f.outer_point.distance_to(target)<2.)
 button(to,false)
 assert(a.transition>=0. and a.entering and not a.held_transfer)
 await alpha_reel(hz,"entry")
 assert(a.scene.active and not a.scene.external_hold and not a.held_transfer)
 assert(a.scene.active and not model.visible and a.scene.actor.visible and a.scene.entities.get_entity(a.scene.actor.entity_id)==a.scene.actor)
 await screenshot("03-native")
 assert(a.scene.hud.available_tools==["wand"] and not a.scene.hud.visible and not is_instance_valid(a.scene.remote) and a.scene.magic.selected<0)
 var native:Node=a.scene
 var fox:Node=native._fox
 # Position the existing fox on actual dry ground in reach for the proof.
 fox.set_parameter("behavior_mode","IDLE");fox.set_parameter("ai_enabled",true)
 fox.position=native.actor.position+Vector2(76,0)
 fox.motion.start_on_safe_support(fox.position,0.,native._surfaces)
 await frames(4)
 var hit:=alpha_outer(a,native._hack_pick_rect(fox).get_center())
 click(hit);await frames(4)
 assert(native.editor.visible and native._target==fox.entity_id,str([native._target,native._ordinary_item_spec(fox)]))
 await frames(ceili(hz*.65))
 assert(native.editor.modulate.a>.99 and native._fox_cel.coat_palette==&"original" and float(native._fox_cel.get_meta("dormant_strength",0.))<.01)
 await screenshot("04-native-wand-live-coat")
 assert(native.commit_target(fox.entity_id,{"size":1.1}))
 await frames(hz/2)
 assert(float(fox.get_parameter("size"))>1.)
 await screenshot("05-native-fox-resized")
 assert(not native.request_cast_at(native._hack_pick_rect(fox).get_center()))
 for code:int in [KEY_TAB,KEY_I,KEY_M,KEY_Q,KEY_SHIFT,KEY_1]:
  var key:=InputEventKey.new();key.physical_keycode=code;key.pressed=true;a.route(key)
  key.pressed=false;a.route(key)
 await frames(3)
 assert(not native.hud.visible and not native.hud.wheel_open and not native.hud.bag_open and not native.hud.map_large and native.magic.selected<0 and not native.utility_artifacts.capsule.occupied())
 fox.set_parameter("behavior_mode","WANDER")
 # Focus loss/cancel after deliberate pickup returns the original native
 # actor at its prior legal point, without committing an accidental drop.
 var cancel_pick:=alpha_outer(a,native._self_click_bounds().get_center())
 motion(cancel_pick);button(cancel_pick,true);motion(cancel_pick+Vector2(20.,0.),true)
 assert(a.transition>=0. and not a.entering)
 a.cancel();await frames(ceili(hz*1.6))
 assert(native.active and not model.visible and not f.drag_held and native.entities.get_entity(native.actor.entity_id)==native.actor)
 # Pickup inside Alpha begins inverse on drag slop, not boundary. Release
 # back inside while the cursor still owns the same body re-enters.
 var pick:=alpha_outer(a,native._self_click_bounds().get_center())
 var still_inside:=pick+Vector2(20,0)
 motion(pick);button(pick,true);motion(still_inside,true)
 assert(a.transition>=0. and not a.entering and a.held_transfer)
 await alpha_reel(hz,"pickup-inside")
 assert(not native.active and model.visible and f.drag_held)
 button(still_inside,false);await alpha_reel(hz,"redrop-inside")
 assert(native.active and not model.visible and not native.hud.visible)
 a.request_exit();await alpha_reel(hz,"reverse")
 assert(not a.scene.active and model.visible and f.outside and w.player.get_rid()==rid)
 await screenshot("07-return")
 # Test an actual separate physical walking entrance, not a second avatar.
 f.outer_point=Vector2(90,a.content_rect().end.y+38);f._position_model()
 Input.action_press("walk_forward");await alpha_reel(ceili(hz*.65),"walk-start");Input.action_release("walk_forward")
 await alpha_reel(hz,"walk-entry")
 assert(a.scene.active and f.outside and not model.visible and native.entities.get_entity(fox.entity_id)==fox)
 # The original banner intentionally flashes public addresses on the
 # second visit. Alpha’s internal fixture ID must never become public.
 assert(native.route.title_for(native.actor.location_id).get("id","").is_empty())
 await frames(ceili(hz*1.1))
 assert(not native.hud.visible and not native.hud.location_banner.is_visible_in_tree())
 await screenshot("08-walk-entry")
 # Native old engine still drives real body movement and its original sprite.
 var before:Vector2=native.actor.position
 native.set_test_input(Vector2.RIGHT)
 await frames(ceili(hz*.5));native.set_test_input(Vector2.ZERO);await frames(3)
 assert(native.actor.position.distance_to(before)>4.)
 await screenshot("09-native-walk")
 # A deliberate reverse drag requires both cursor rights, not mere click.
 var old_point:=alpha_outer(a,native._self_click_bounds().get_center())
 g.direct_hack.flags.DRAG_PLAYER=false
 click(old_point);await frames(3);assert(a.scene.active)
 g.direct_hack.flags.DRAG_PLAYER=true
 old_point=alpha_outer(a,native._self_click_bounds().get_center())
 var outside_point:=Vector2(100,a.content_rect().end.y+18)
 motion(old_point);button(old_point,true);motion(outside_point,true)
 assert(a.transition>=0. and not a.entering and a.held_transfer,"reverse starts before release")
 await alpha_reel(ceili(hz*.9),"drag-hold")
 assert(not native.active and model.visible and f.drag_held,"ownership returned to desktop while down")
 var go_out:=outside_point+Vector2(28,0.)
 motion(go_out,true);await frames(2);button(go_out,false)
 await alpha_reel(hz,"drag-back")
 assert(not native.active and model.visible and f.outside,str([native.active,model.visible,f.outside,a.transition,a.drag_candidate,native.can_leave(),old_point,a.content_rect(),native._self_click_bounds(),native.actor.motion.grounded,native.pause_world.mode,host.desktop_unlocked(),g.direct_hack.flags.DRAG_PLAYER]))
 assert(f.return_to_game(true,"TEST") and not f.outside and w.girl==model and w.player.get_rid()==rid)
 print("PASS Alpha native handoff ",hz)
 quit()
