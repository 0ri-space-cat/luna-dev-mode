extends "res://qa/alpha_desktop_3d.gd"
# Visual-only proof of the actual fully open ordinary editor with the
# original living coat; no production scene or controller is replaced.
func test():
 hz=30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_ALPHA_PROOF")
 host=Session.instantiate();host.preferences_path="user://alpha_editor_compact.cfg"
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 assert(host.set_display_mode("WINDOWED"))
 g.direct_hack.flags.WINDOW_LIMIT=false;g.direct_hack.flags.DRAG_PLAYER=true
 await frames(4)
 var a:RefCounted=host.alpha;var f:RefCounted=host.frame_runtime
 click(a.trash.get_global_rect().get_center());await frames(3)
 click(a.app.get_global_rect().get_center());await frames(6)
 assert(a.scene.prepared and not a.scene.active and a.scene.entities.list_ids()==["MEADOWS_FOX"])
 f.solid=false;assert(f.depart(Vector2(90,650),w.player.global_position,"EDITOR_PROOF"))
 f.outer_point=Vector2(90,650);f._position_model()
 var from:Vector2=f.outer_point-Vector2(0,40)
 var target:Vector2=alpha_outer(a,a.viewport.get_canvas_transform()*a.scene.entry_point)-Vector2(0,40)
 motion(from);button(from,true);motion(target,true);await frames(5)
 assert(not a.scene.active and w.girl.visible and f.drag_held)
 button(target,false);await frames(hz)
 var native:Node=a.scene;var fox:Node=native._fox
 assert(native.active and not native.hud.visible and native.hud.available_tools==["wand"] and not is_instance_valid(native.remote) and native.magic.selected<0)
 fox.set_parameter("behavior_mode","IDLE");fox.set_parameter("ai_enabled",true)
 fox.position=native.actor.position+Vector2(76,0)
 assert(fox.motion.start_on_safe_support(fox.position,0.,native._surfaces))
 await frames(hz/2)
 assert(native._fox_cel.coat_palette==&"original" and float(native._fox_cel.get_meta("dormant_strength",0.))<.01)
 await screenshot("01-alpha-original-coat")
 var hit:=alpha_outer(a,native._hack_pick_rect(fox).get_center());click(hit)
 await frames(ceili(hz*.65))
 assert(native.editor.visible and native.editor.modulate.a>.99 and native._target==fox.entity_id and not native.hud.visible)
 assert(fox.get_parameter("ai_enabled") and native._fox_cel.coat_palette==&"original")
 await screenshot("02-original-ordinary-editor")
 assert(native.commit_target(fox.entity_id,{"size":1.1}))
 await frames(hz)
 assert(float(fox.get_parameter("size"))>1. and not native.hud.visible and not native.editor.visible)
 await screenshot("03-original-fox-resized")
 print("PASS actual Alpha living original fox, no HUD, ordinary F6 editor fully opened and real size commit")
 quit()
