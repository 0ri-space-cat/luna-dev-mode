extends "res://qa/desktop_tear_3d.gd"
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
 var to:Vector2=a.content_rect().get_center()-Vector2(0,40)
 motion(from);button(from,true);motion(to,true);button(to,false)
 await frames(hz)
 assert(a.scene.active and not model.visible and a.scene.actor.visible and a.scene.entities.get_entity(a.scene.actor.entity_id)==a.scene.actor)
 await screenshot("03-native")
 assert(a.scene.hud.available_tools==["wand","remote","tamagotchi"])
 a.request_exit();await frames(hz)
 assert(not a.scene.active and model.visible and f.outside and w.player.get_rid()==rid)
 await screenshot("04-return")
 assert(f.return_to_game(true,"TEST") and not f.outside and w.girl==model and w.player.get_rid()==rid)
 print("PASS Alpha native handoff ",hz)
 quit()
