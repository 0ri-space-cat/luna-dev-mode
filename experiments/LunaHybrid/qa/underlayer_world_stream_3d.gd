extends SceneTree
## Native exact before/after: 85 approved world-space labels versus 89.
const Meadow=preload("res://meadow.tscn")
const Stream=preload("res://rendering/underlayer_data_stream_3d.gd")
var w:Node
var out:=""
var hz:=30
var frame:=0
var native:=false
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func key(k:Key,down:bool,shift:=false):
 var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.shift_pressed=shift;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
func tap(k:Key,shift:=false):key(k,true,shift);key(k,false,shift)
func image()->Image:
 if not native:return null
 await process_frame;await RenderingServer.frame_post_draw
 return root.get_texture().get_image()
func shot(name:String):
 if not native:return
 var img:=await image()
 assert(img.save_png(out.path_join("shots").path_join(name+".png"))==OK)
func capture(n:int):
 for i in n:
  await physics_frame;await process_frame
  if native:
   await RenderingServer.frame_post_draw
   assert(root.get_texture().get_image().save_png(out.path_join("frames").path_join("frame_%04d.png"%frame))==OK)
  frame+=1
func active()->Node3D:
 var stream:Node3D=w.underlayer_data_stream
 assert(w.stage.underlayer_visible and not w.stage.projection_debug and stream.art.visible and stream.source_stage==w.stage)
 assert(w.stage.underlayer_plate.visible and not w.stage.code_filter and not w.stage.underlayer_plate.material_override.get_shader_parameter("code_enabled"))
 assert(stream.anchors.size()==18 and stream.lanes.size()==18 and stream.rows.size()==18)
 assert(stream.find_children("*","CanvasLayer",true,false).is_empty() and stream.find_children("*","Node2D",true,false).is_empty())
 var depth_values:Dictionary={}
 var glyph_total:=0
 for i in 18:
  var lane:Node3D=stream.lanes[i];var anchor:Vector3=stream.anchors[i]
  assert(lane.global_position.is_equal_approx(anchor) and stream.rows[i].size()==Stream.trail_count(i))
  depth_values[snappedf(anchor.z,.001)]=true
  glyph_total+=stream.rows[i].size()
  for j in Stream.trail_count(i):
   var label:Label3D=stream.rows[i][j];var pos:Vector3=label.global_position
   assert(label.get_parent()==lane and absf(pos.x-anchor.x)<.00001 and absf(pos.z-anchor.z)<.00001)
   assert(label.billboard==BaseMaterial3D.BILLBOARD_ENABLED and not label.no_depth_test and not label.fixed_size and label.outline_size==0)
   assert(label.alpha_cut==Label3D.ALPHA_CUT_DISABLED and is_equal_approx(label.pixel_size,Stream.REFERENCE_PIXEL))
   assert(label.modulate.a<=Stream.BRIGHTNESS+.001 and label.text.length()==1)
   if j>0:assert(absf(label.position.y-stream.rows[i][j-1].position.y-Stream.STEP)<.00001)
  if i<17:assert(is_equal_approx(Stream.lane_fraction(i),(float(i)+.37)/17.0))
 assert(glyph_total==89)
 assert(depth_values.size()>=8 and is_equal_approx(Stream.BRIGHTNESS,.34))
 return stream
func same_anchors(stream:Node3D,old:Array[Vector3]):
 assert(stream.anchors.size()==old.size())
 for i in old.size():assert(stream.anchors[i].distance_to(old[i])<.00001)
func density_comparison():
 if not native:return
 var stream:Node3D=w.underlayer_data_stream
 paused=true;stream.lanes[17].hide()
 var before:=await image()
 assert(before.save_png(out.path_join("shots/02a-original-04-same-camera.png"))==OK)
 stream.lanes[17].show()
 var after:=await image()
 assert(after.save_png(out.path_join("shots/02b-world-04-same-camera.png"))==OK)
 var changed:=0
 for row in stream.rows[17]:
  var label:Label3D=row
  if w.camera.is_position_behind(label.global_position):continue
  var projected:Vector2=w.camera.unproject_position(label.global_position)
  if not Rect2(12,12,1256,696).has_point(projected):continue
  var c:=Vector2i(projected.round())
  for dx in range(-10,11):
   for dy in range(-10,11):
    var a:=before.get_pixelv(c+Vector2i(dx,dy));var b:=after.get_pixelv(c+Vector2i(dx,dy))
    if b.g-a.g>.015 and b.b-a.b>.015:changed+=1
 print("DENSITY PIXEL WITNESS extra lane visible pixels=",changed)
 assert(changed>=4,"New lane not visible at the comparison camera")
 paused=false
func depth_witness():
 if not native:return
 # Render the same real glyph against a genuinely opaque 3D panel first
 # behind it and then in front. Same screen projection, same frozen world.
 # This is a pixel-level witness, not just a property assertion.
 paused=true
 var stream:Node3D=w.underlayer_data_stream;var cam:Camera3D=w.camera
 var pane:=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=Vector2(.44,.44);pane.mesh=quad
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.albedo_color=Color("#251628");pane.material_override=mat
 w.add_child(pane);pane.global_basis=cam.global_basis
 var found:=false
 for row:Array in stream.rows:
  var label:Label3D=row[0]
  if label.modulate.a<.27 or cam.is_position_behind(label.global_position):continue
  var projected:Vector2=cam.unproject_position(label.global_position)
  if not Rect2(130,100,1020,490).has_point(projected):continue
  pane.global_position=label.global_position-cam.global_basis.z*.36
  var behind:=await image()
  pane.global_position=label.global_position+cam.global_basis.z*.36
  var front:=await image()
  var changed:=0;var center:=Vector2i(projected.round())
  for dx in range(-9,10):
   for dy in range(-9,10):
    var a:=behind.get_pixelv(center+Vector2i(dx,dy));var b:=front.get_pixelv(center+Vector2i(dx,dy))
    if a.g-b.g>.035 and a.b-b.b>.035:changed+=1
  if changed>=4:
   assert(behind.save_png(out.path_join("shots/03a-glyph-visible-in-front-of-panel.png"))==OK)
   assert(front.save_png(out.path_join("shots/03b-real-panel-depth-occludes-glyph.png"))==OK)
   print("DEPTH PIXEL WITNESS changed glyph pixels=",changed," world=",label.global_position," screen=",projected);found=true;break
 pane.queue_free();await process_frame;paused=false
 assert(found,"No actual native depth occlusion witness obtained")
func travel():
 w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/2);assert(w.lake.near_gate());tap(KEY_E);await frames(hz/2)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);out=OS.get_environment("LUNA_WORLD_STREAM_PROOF");native=not out.is_empty() and DisplayServer.get_name()!="headless"
 if native:
  DirAccess.make_dir_recursive_absolute(out.path_join("shots"));DirAccess.make_dir_recursive_absolute(out.path_join("frames"))
 w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w;await frames(hz)
 var stream:Node3D=w.underlayer_data_stream;var hud:Node=w.gameplay.hud.hud
 var world_rid:RID=w.player.get_rid();var hud_visible:bool=hud.visible
 assert(not stream.art.visible and not w.stage.underlayer_visible and w.player.is_on_floor())
 await shot("01-normal-meadow-unchanged")
 tap(KEY_F8);await frames(6);active();var meadow_anchors:Array[Vector3]=stream.anchors.duplicate()
 await density_comparison()
 var old_clock:float=stream.clock
 var camera_before:Vector3=w.camera.position;var zoom_before:float=w.camera.size
 var anchor_mark:Vector3=meadow_anchors[7]+Vector3.UP*2.0
 var projected_before:Vector2=w.camera.unproject_position(anchor_mark)
 var player_before:Vector3=w.player.global_position
 key(KEY_D,true);await capture(ceili(hz*.9));key(KEY_D,false)
 tap(KEY_2);await capture(ceili(hz*.8));await frames(hz/4)
 active();same_anchors(stream,meadow_anchors)
 assert(w.player.global_position.distance_to(player_before)>.15 and w.camera.position.distance_to(camera_before)>.03 and w.camera.size<zoom_before-.2)
 assert(w.camera.unproject_position(anchor_mark).distance_to(projected_before)>12. and stream.clock>old_clock)
 assert(w.player.get_rid()==world_rid and w.gameplay.hud.hud==hud and hud.visible==hud_visible)
 await shot("04-camera-pan-close-world-lanes")
 await depth_witness()
 tap(KEY_1);await capture(hz/2);same_anchors(active(),meadow_anchors)
 tap(KEY_F8,true);await frames(3);assert(not stream.art.visible and w.stage.underlayer_visible)
 var hidden_clock:float=stream.clock;await frames(3);assert(stream.clock==hidden_clock)
 tap(KEY_F8,true);await frames(3);same_anchors(active(),meadow_anchors)
 w.stage.set_projection_debug(true);await frames(3);assert(not stream.art.visible and w.stage.underlayer_visible)
 w.stage.set_projection_debug(false);await frames(3);same_anchors(active(),meadow_anchors)
 tap(KEY_F8);await frames(3);assert(not stream.art.visible and not w.stage.underlayer_visible)
 await travel();assert(w.lake.inside and not stream.art.visible and w.player.get_rid()==world_rid)
 await shot("05-normal-lake-redraw-unchanged")
 tap(KEY_F8);await frames(6);active();var lake_anchors:Array[Vector3]=stream.anchors.duplicate()
 assert(lake_anchors[0].x-meadow_anchors[0].x>27.)
 var lake_clock:float=stream.clock;key(KEY_D,true);await capture(ceili(hz*.9));key(KEY_D,false);await capture(ceili(hz*.7))
 same_anchors(active(),lake_anchors);assert(stream.clock>lake_clock and w.player.get_rid()==world_rid)
 await shot("06-lake-world-streams")
 tap(KEY_F8);await frames(3);assert(not stream.art.visible)
 await travel();assert(not w.lake.inside and not stream.art.visible)
 tap(KEY_F8);await frames(4);same_anchors(active(),meadow_anchors)
 await shot("07-return-same-original-meadow-anchors")
 tap(KEY_F8);await frames(3);assert(not stream.art.visible and not w.stage.underlayer_visible and w.gameplay.hud.hud==hud and hud.visible==hud_visible)
 print("PASS WORLD-SPACE 04: 18 fixed stage lanes, 89 native depth-tested glyphs, alpha .34, actual D/1/2/F8 input and moving/zooming camera, both regions, exact returning anchors, no CanvasLayer, HUD/normal/guide unchanged; fps=",hz," display=",DisplayServer.get_name()," frames=",frame)
 quit()
