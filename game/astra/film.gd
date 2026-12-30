extends RefCounted
var failed=false

func expect(ok,label):
 if not ok:
  failed=true
  push_error("Eternia check: "+label)
 else:print("OK ",label)

func key(w,k):
 var e=InputEventKey.new()
 e.keycode=k
 e.physical_keycode=k
 e.pressed=true
 w._input(e)
 e.pressed=false
 w._input(e)

func run(w):
 var out=OS.get_environment("LUNA_FILM")
 var stats=OS.get_environment("LUNA_QA")=="1"
 var recording=not out.is_empty() and DisplayServer.get_name()!="headless"
 if stats:RenderingServer.render_loop_enabled=false
 var high=0.
 var start=w.actor.position
 var mana=w.mana
 var releases=w.fire.releases
 var before=w._fox.body_size
 var closed=false
 var blinked=false
 if is_instance_valid(w._hires_cursor):w._hires_cursor.visible=false
 var tick=Time.get_ticks_msec()
 for i in 269:
  await w.get_tree().process_frame
  high=maxf(high,w.actor.motion.elevation)
  closed=closed or w.stage.parts.Blink5.visible
  blinked=blinked or w.stage.animal.get_node("Head/Gaze5").visible
  match i:
   5:
    var direct=w.stage.get_world_3d().direct_space_state
    var ray=PhysicsRayQueryParameters3D.create(Vector3.UP*2.,Vector3.DOWN,4)
    expect(direct.intersect_ray(ray).get("collider")==w.stage.ground,"ground")
    var origin=w.stage.at(w.TREE_FOOT)+Vector3.UP
    ray=PhysicsRayQueryParameters3D.create(origin-Vector3.RIGHT,origin+Vector3.RIGHT,8)
    expect(direct.intersect_ray(ray).get("collider")==w.stage.trunk,"maple collider")
    expect(w.dialogue.is_inside_tree() and w.hud.is_visible_in_tree(),"native dialogue and HUD")
   76:
    expect(w.actor.position.x-start.x>300. and high>60. and w.actor.motion.grounded,"movement and jump")
   115:expect(w._fox.body_size>before and not w.editor.visible,"committed size")
   154:expect(w.hud.wheel_open,"wheel")
   180:expect(w.hud.active_tool()=="prism" and w._prism_glass.visible,"prism")
   200:expect(w.hud.bag_open,"inventory")
   12:w.set_test_input(Vector2.RIGHT,true)
   23:key(w,KEY_SPACE)
   57:w.set_test_input(Vector2.ZERO)
   63:w.zoom_goal=1.53
   84:
    var mouse=w.stage.lens.unproject_position(w.stage.animal.position+Vector3.UP*.53)
    expect(w.stage.pick(mouse),"3D fox ray")
    var click=InputEventMouseButton.new()
    click.button_index=MOUSE_BUTTON_LEFT
    click.position=mouse
    click.pressed=true
    w._input(click)
    click.pressed=false
    w._input(click)
    expect(w.editor.visible and w._target==w._fox.entity_id,"native left click hack")
   89:
    if w.editor.visible:w.editor.show_tab("Физика")
   94:
    expect(w.editor.controls.has("size"),"physics controls")
    if w.editor.controls.has("size"):
     w.editor.controls["size"].value=2.5
   113:
    if w.editor.visible:w._submit_wand_editor(w._target,w.editor.pending.duplicate())
   145:key(w,KEY_TAB)
   171:
    key(w,KEY_TAB)
    print("TOOL ",w.hud.activate_tool("prism"))
   190:
    w.hud.activate_tool("wand")
    key(w,KEY_I)
   210:
    key(w,KEY_I)
    w.zoom_goal=1.17
    w.set_test_input(Vector2.LEFT,true)
   222:w.set_test_input(Vector2.ZERO)
   225:
    w.magic.selected=0
    print("FIRE ",w.request_cast_at(Vector2(133,310)))
  if i%10==0:print("AT ",i," ",w.actor.position," ",w._fox.position," ",w.actor.motion.elevation," ",w._fox.body_size," ",w.hud.active_tool()," ",w.editor.visible," ",w.hud.wheel_open," ",w.hud.bag_open)
  if recording and (not stats or i in [9,31,76,108,136,157,184,199,223]):
   if stats:
    RenderingServer.force_draw()
   else:await RenderingServer.frame_post_draw
   w.get_viewport().get_texture().get_image().save_png(out+"/%03d.png"%i)
 print("END ",Time.get_ticks_msec()-tick," peak ",high)
 expect(closed and blinked,"blink masks")
 expect(w.fire.releases>releases and w.mana<mana,"wand cast")
 if DisplayServer.get_name()=="headless":
  w.zoom_goal=1.94
  w.set_test_input(Vector2.LEFT,true)
  for i in 65:await w.get_tree().process_frame
  var feet=w.stage.lens.unproject_position(w.stage.girl.global_position)
  print("EDGE ",w.actor.position," screen ",feet," canvas ",w.get_viewport().get_canvas_transform()*w.actor.position," 3D ",w.stage.girl.position," center ",w.cam.get_screen_center_position()," ",w.cam.zoom)
  expect(w.actor.position.x<205 and w.get_viewport_rect().has_point(feet) and feet.distance_to(w.get_viewport().get_canvas_transform()*w.actor.position)<1.,"edge camera and matching canvas")
 w.get_tree().quit(1 if failed else 0)
