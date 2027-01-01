extends "res://qa/alpha_desktop_3d.gd"
## Same actual game/desktop actor and alpha scene, same input path and camera
## for each proof. Only the proof-selected transient visual mode changes.
func held_path(from:Vector2,to:Vector2,count:int,folder:String):
 var record:=not proof.is_empty() and DisplayServer.get_name()!="headless"
 var location:=proof.path_join(folder)
 if record:DirAccess.make_dir_recursive_absolute(location)
 for i in count:
  motion(from.lerp(to,smoothstep(0.,1.,float(i)/maxf(1.,float(count-1)))),true)
  await physics_frame
  if record:
   await RenderingServer.frame_post_draw;assert(root.get_texture().get_image().save_png(location.path_join("%04d.png"%i))==OK)
 await process_frame
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_ALPHA_VARIANT_PROOF")
 var variant:=clampi(int(OS.get_environment("LUNA_ALPHA_VARIANT")),1,7)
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
 # The actual original active fox moves and animates without any fixture
 # pause; disabling AI also deliberately desaturates it in F6.
 var fox:Node=a.scene._fox;var fox_cel:Sprite2D=a.scene._fox_cel
 assert(fox.get_parameter("ai_enabled") and fox_cel.coat_palette==&"original")
 var start_fox:Vector2=fox.position;var positions:Array[Vector2]=[];var cels:Dictionary={}
 for i in ceili(hz*2.5):
  await physics_frame
  positions.append(fox.position);cels[fox_cel.cel_index]=true
 assert(positions.any(func(pt):return pt.distance_to(start_fox)>8.) and cels.size()>=2,str([start_fox,fox.position,cels,fox_cel.pose]))
 assert(float(fox_cel.get_meta("dormant_strength",0.))<.01 and fox_cel.modulate==Color.WHITE)
 await reel(ceili(hz*.65),"living-fox")
 await screenshot("chrome")
 a.transition_variant=variant
 f.solid=false
 # Same safe actual 3D desktop body, not a second visual or generated mock.
 assert(f.depart(Vector2(90,650),w.player.global_position,"VARIANT_PROOF"))
 f.outer_point=Vector2(90,650);f._position_model();await frames(3)
 var from:Vector2=f.outer_point-Vector2(0,40)
 var target:Vector2=alpha_outer(a,a.viewport.get_canvas_transform()*a.scene.entry_point)
 var to:Vector2=target-Vector2(0,40)
 motion(from);button(from,true)
 await held_path(from,to,ceili(hz*.32),"approach")
 assert((a.transition>=0. or a.scene.active) and a.held_transfer)
 await reel(ceili(hz*.8),"enter")
 assert(a._screen_foot().distance_to(target)<2.)
 var to_inside:=to+Vector2(30.,0.)
 await held_path(to,to_inside,ceili(hz*.24),"inside")
 assert(a._screen_foot().distance_to(target+Vector2(30.,0.))<2.)
 button(to_inside,false);await frames(2)
 assert(a.scene.active and not model.visible and a.scene.actor.visible and a.scene.entities.get_entity(a.scene.actor.entity_id)==a.scene.actor and w.player.get_rid()==rid)
 assert(not a.visual_transfer.active)
 if variant==6 and DisplayServer.get_name()!="headless":
  assert(a.visual_transfer.voxel_palette.size()>=12,"actual rendered avatar cells must be acquired")
 await screenshot("native")
 # Actual reverse mouse carry across the boundary while held. The old
 # cel stays visible beyond clipping during the first half of the fairy.
 var native_pick:=alpha_outer(a,a.scene._self_click_bounds().get_center())
 var offset:Vector2=a._screen_foot()-native_pick
 # The selected foot is outside Alpha, but completely on the real screen.
 # No video-only cursor trick, no invisible clipping at the display edge.
 var target_foot:=Vector2(140.,minf(host.size.y-18.,maxf(a.content_rect().end.y+12.,host.game_rect().end.y+8.)))
 assert(not a.contains(target_foot) and Rect2(Vector2.ZERO,host.size).has_point(target_foot))
 var outside:Vector2=target_foot-offset
 motion(native_pick);button(native_pick,true)
 await held_path(native_pick,outside,ceili(hz*.34),"reverse-approach")
 assert(a.transition>=0. and not a.entering and a.held_transfer)
 await frames(2)
 if variant in [1,7] and a.scene.active:
  var cel:Sprite2D=a.visual_transfer.boundary_cel
  var orig:Sprite2D=a.scene.moon._sprite
  assert(is_instance_valid(cel) and cel.visible and not orig.visible and not model.visible and cel.texture==orig.texture,str([is_instance_valid(cel),cel.visible if is_instance_valid(cel) else false,orig.visible,model.visible,a.transition,a.visual_transfer.kind,a.visual_transfer.point,a._screen_foot(),a.content_rect()]))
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
