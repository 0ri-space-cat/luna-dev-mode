extends RefCounted
## Fictional recycle bin and original 2D Alpha runtime. One active traveler:
## old native physics is activated only after the actual model has flattened;
## the same original 3D body returns after the inverse hand-off.
const TITLE="LUNA_alpha_0.0.1"
const TransferFX=preload("res://shell/alpha_transition_fx.gd")
const LEGACY_PATH="res://alpha2d/alpha_meadow.tscn"
const DESK=preload("res://shell/virtual_desktop_3d.gd")
const FONT=preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const APP_ICON=preload("res://alpha2d/assets/meadows_slice/ui/vitals/portrait-luna-clean-v1.webp")
var host:Control
var trash:Control
var bin:Control
var app:Control
var window:Control
var content:TextureRect
var fx:Control
# Approved fairy animation. Other variants remain selectable only by QA.
var transition_variant:=1
var visual_transfer:=TransferFX.new()
var window_shake:=preload("res://shell/alpha_window_shake_3d.gd").new()
var apparent_ratio:=1.
var viewport:SubViewport
var scene:Node2D
var transition:=-1.
var entering:=true
var original_basis:=Basis.IDENTITY
var source_point:=Vector2.ZERO
var destination:=Vector2.ZERO
var return_point:=Vector2.ZERO
var exit_hold:=0.
var drag_candidate:=false
var drag_start:=Vector2.ZERO
var drag_last:=Vector2.ZERO
var held_transfer:=false
var grab_offset:=Vector2.ZERO
var grab_pointer:=Vector2.ZERO
var last_inside:=Vector2.ZERO
var held_release:=false
var grab_origin:=Vector2.ZERO
var grab_canceled:=false
var native_drag_offset:=Vector2.ZERO
var close_after:=false
var opened:=false
var old_hp:=0.
var old_max:=0.
var cooldown:=0.
func setup(owner:Control):
 host=owner
 trash=Control.new();trash.mouse_filter=Control.MOUSE_FILTER_IGNORE;trash.z_index=7;host.add_child(trash);trash.draw.connect(_paint_trash)
 bin=Control.new();bin.mouse_filter=Control.MOUSE_FILTER_IGNORE;bin.z_index=7;host.add_child(bin);bin.draw.connect(_paint_bin);bin.hide()
 app=Control.new();app.mouse_filter=Control.MOUSE_FILTER_IGNORE;bin.add_child(app);app.draw.connect(_paint_app)
 window=Control.new();window.mouse_filter=Control.MOUSE_FILTER_IGNORE;window.z_index=6;host.add_child(window);window.hide();window.draw.connect(_paint_window)
 content=TextureRect.new();content.mouse_filter=Control.MOUSE_FILTER_IGNORE;content.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;content.stretch_mode=TextureRect.STRETCH_SCALE;content.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;window.add_child(content)
 fx=Control.new();fx.mouse_filter=Control.MOUSE_FILTER_IGNORE;fx.z_index=11;host.add_child(fx);fx.draw.connect(_paint_transfer);fx.hide()
 window_shake.setup(self)
 layout()
func layout():
 if not is_instance_valid(trash):return
 trash.position=host.size-Vector2(120,115);trash.size=Vector2(102,92)
 bin.position=host.size-Vector2(338,340);bin.size=Vector2(305,210)
 app.position=Vector2(16,46);app.size=Vector2(273,115)
 fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var width:=minf(host.size.x*.70,host.size.y*.76*1280./800.)
 window.size=Vector2(width,width*800./1280.+30);window.position=window_shake.position_for(Vector2(22,92))
 content.position=Vector2(0,30);content.size=window.size-Vector2(0,30)
 trash.queue_redraw();bin.queue_redraw();app.queue_redraw();window.queue_redraw()
func _panel(c:Control,title:String):
 var box:=DESK.rounded_style(Color("#fff0f8"),Color("#cba6e5"),10,1)
 c.draw_style_box(box,Rect2(Vector2.ZERO,c.size))
 c.draw_line(Vector2(0,30),Vector2(c.size.x,30),Color("#cba6e5"),1.2,true)
 c.draw_circle(Vector2(15,15),6.,Color("#f08e9f"),true,-1.,true)
 c.draw_string(FONT,Vector2(31,20),title,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#71469e"))
func _paint_trash():
 var color:=Color("#fff0f8");var ink:=Color("#8d67ad")
 trash.draw_style_box(DESK.rounded_style(color,ink,6,2),Rect2(23,18,40,44))
 trash.draw_style_box(DESK.rounded_style(color,ink,3,2),Rect2(18,12,50,9))
 trash.draw_line(Vector2(34,12),Vector2(34,6),ink,2.,true);trash.draw_line(Vector2(34,6),Vector2(52,6),ink,2.,true);trash.draw_line(Vector2(52,6),Vector2(52,12),ink,2.,true)
 for x:float in [34.,43.,52.]:trash.draw_line(Vector2(x,26),Vector2(x,52),ink,2.,true)
 _center_label(trash,"Корзина",81.,14,color)
func _paint_bin():_panel(bin,"Корзина")
func _center_label(control:Control,label:String,y:float,font_size:int,tone:Color):
 var width:=FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
 control.draw_string(FONT,Vector2((control.size.x-width)*.5,y),label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,tone)
func _paint_app():
 var pos:=Vector2((app.size.x-64.)*.5,4.)
 app.draw_style_box(DESK.rounded_style(Color("#f7d9f1"),Color("#cba6e5"),12,2),Rect2(pos,Vector2.ONE*64.))
 app.draw_texture_rect(APP_ICON,Rect2(pos+Vector2.ONE*5.,Vector2.ONE*54.),false)
 _center_label(app,TITLE,92.,13,Color("#71469e"))
func _paint_transfer():
 if transition<0.:return
 if transition_variant>0:
  visual_transfer.paint(fx);return
 var t:=clampf(transition/.75,0.,1.)
 var k:=1.-smoothstep(.0,.21,absf(t-.5))
 if k<=.01:return
 # A brief pair of restrained chromatic scan bands marks the file-format
 # change. The character is always the real 3D rig or the original 2D cel.
 var foot:Vector2=host.frame_runtime.outer_point if not scene.active else _screen_foot()
 var h:=maxf(70.,host.frame_runtime.margins.y*apparent_ratio)
 for i in 3:
  var y:=foot.y-h*(.24+.25*float(i))
  var reach:=10.+9.*sin(float(i)*1.8+t*4.)
  fx.draw_line(Vector2(foot.x-reach-5.,y),Vector2(foot.x-4.,y),Color(.28,.92,1.,.55*k),1.6,true)
  fx.draw_line(Vector2(foot.x+4.,y-2.),Vector2(foot.x+reach+5.,y-2.),Color(1.,.52,.83,.50*k),1.6,true)
func _paint_window():
 # Match the actual main-game shell, including the 9 px inset beneath the
 # viewport. This is chrome around native content, not a rescaled overlay.
 var border:=Rect2(Vector2(0,30),content.size).grow(9.)
 border.position.y-=30.;border.size.y+=30.
 var outer:=DESK.rounded_style(Color("#fff0f8"),Color("#6d428f"),18,2)
 outer.shadow_color=Color(.25,.12,.42,.25);outer.shadow_size=5;outer.shadow_offset=Vector2(0,3)
 window.draw_style_box(outer,border)
 var title:=DESK.rounded_style(Color("#fff0f8"),Color("#fff0f8"),11,0)
 title.corner_radius_bottom_left=0;title.corner_radius_bottom_right=0
 window.draw_style_box(title,Rect2(Vector2.ZERO,Vector2(window.size.x,30.)))
 window.draw_line(Vector2(0,29),Vector2(window.size.x,29),Color("#d9b5ed"),1.2,true)
 var colors:=[Color("#f08ca7"),Color("#ffd574"),Color("#88dfbd")]
 var rims:=[Color("#c46c8e"),Color("#c9a653"),Color("#56b394")]
 for i in 3:
  var c:=Vector2(20.5+i*27.,15.)
  window.draw_circle(c,9.5,rims[i],true,-1.,true);window.draw_circle(c,8.5,colors[i],true,-1.,true)
 window.draw_string(FONT,Vector2(100,DESK.centered_baseline(15.,16)),TITLE,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#71469e"))
func can_open()->bool:return host.display_mode==host.WINDOWED and host.desktop_unlocked() and not host.frame_runtime.in_meta_test_space
func refresh():
 var permitted:=can_open()
 trash.visible=permitted
 if not permitted:bin.hide()
 if is_instance_valid(scene) and not owns_outside():window.visible=permitted and opened
func content_rect()->Rect2:return content.get_global_rect() if is_instance_valid(content) else Rect2()
func contains(point:Vector2)->bool:return window.visible and content_rect().has_point(point)
func owns_outside()->bool:return transition>=0. or is_instance_valid(scene) and scene.active
func open_app()->bool:
 if not can_open():return false
 bin.hide()
 if not is_instance_valid(scene):
  viewport=SubViewport.new();viewport.world_2d=World2D.new();viewport.size=Vector2i(1280,800)
  viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
  viewport.process_mode=Node.PROCESS_MODE_ALWAYS
  window.add_child(viewport)
  var legacy:PackedScene=load(LEGACY_PATH)
  scene=legacy.instantiate();viewport.add_child(scene)
  scene.wants_exit.connect(request_exit)
  if not scene.prepared:
   viewport.queue_free();scene=null;return false
  content.texture=viewport.get_texture()
 opened=true;window.show();return true
func close_app():
 if owns_outside():
  close_after=true;request_exit()
 else:
  opened=false;window.hide()
func walk_contact(before:Vector2,after:Vector2)->bool:
 if not contains(after) or contains(before):return false
 if host.frame_runtime.solid:return false
 return begin_entry("WALK",after)
func begin_entry(reason:String,point:Vector2)->bool:
 var f=host.frame_runtime
 if not can_open() or not contains(point) or not is_instance_valid(scene) or not scene.prepared or owns_outside() or not f.outside or f.solid:return false
 if reason=="DRAG" and not f._can_cursor_drag():return false
 if host.minimized:host.restore_window()
 host.cancel_world_capture()
 source_point=point
 return_point=point
 destination=point
 # Enter only at the release edge; the 3D actor owns the entire hold.
 held_transfer=false;held_release=false;grab_canceled=false
 f.drag_held=false;f.drag_from_world=false;f.drag_from_alpha=false
 original_basis=host.world.girl.basis
 var measured:float=maxf(20.,f.margins.y+f.margins.w)
 var expected:float=scene.moon.IDLE_HEIGHT_WORLD*scene.cam.zoom.y*content_rect().size.y/float(viewport.size.y)*host.world.physical_size
 apparent_ratio=clampf(expected/measured,.65,1.8)
 entering=true;transition=0.;fx.show()
 if transition_variant>0:visual_transfer.start(self,transition_variant)
 old_hp=host.world.gameplay.health;old_max=host.world.gameplay.max_health
 return true
func request_exit(drag_exit:=false,point:=Vector2.INF):
 if transition>=0. or not is_instance_valid(scene) or (not drag_exit and not scene.can_leave()) or (drag_exit and not scene.external_hold):return
 var f=host.frame_runtime
 if f.solid:return
 source_point=point if drag_exit else _screen_foot()
 destination=source_point if drag_exit else return_point
 var r:=content_rect()
 # The logical exit is just beyond the same side of the real window,
 # never an arbitrary teleport into the main game.
 if not drag_exit:
  destination.x=r.position.x-32. if source_point.x<r.get_center().x else r.end.x+32.
  if host.game_rect().has_point(destination) or not Rect2(Vector2.ZERO,host.size).has_point(destination):destination=Vector2(r.position.x+20.,r.end.y+32.)
  destination=f._clamp_outside(destination)
 scene.cancel_native()
 entering=false;transition=0.;drag_candidate=false;fx.show()
 if transition_variant>0:visual_transfer.start(self,transition_variant)
func _screen_foot()->Vector2:
 var r:=content_rect()
 var world_foot:Vector2=scene.actor.position-Vector2(0.,scene.actor.motion.elevation)
 return r.position+(viewport.get_canvas_transform()*world_foot/Vector2(viewport.size))*r.size
func _projected_world(point:Vector2)->Vector2:
 var r:=content_rect()
 return viewport.get_canvas_transform().affine_inverse()*((point-r.position)*Vector2(viewport.size)/r.size)
func _anchor_at(point:Vector2):
 if scene.active:scene.hold_at(_projected_world(point))
 else:
  host.frame_runtime.outer_point=point;host.frame_runtime._position_model()
func _release_grab():
 held_transfer=false;held_release=false;drag_candidate=false
 if scene.active:scene.release_hold()
func _track_grab(point:Vector2):
 grab_pointer=point
 var at:=point+grab_offset
 if transition>=0.:
  if entering and contains(at):
   last_inside=at;source_point=at;destination=at;_anchor_at(at)
  elif not entering:
   source_point=at;destination=at;_anchor_at(at)
  return
 if scene.active and not host.frame_runtime.solid and host.frame_runtime._can_cursor_drag():
  _anchor_at(at);request_exit(true,at)
func _grab_event(event:InputEventMouse)->bool:
 if not host.frame_runtime._can_cursor_drag() or host.frame_runtime.solid:
  held_release=true;grab_canceled=true
 elif event is InputEventMouseMotion:
  if event.button_mask&MOUSE_BUTTON_MASK_LEFT:_track_grab(event.position)
  else:held_release=true;grab_canceled=true
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
  if not event.canceled:_track_grab(event.position)
  else:grab_canceled=true
  held_release=true
 if held_release and transition<0.:_release_grab()
 return true
func _write_vitals():
 var g:Node=host.world.gameplay
 g.health=clampf(float(scene.actor.get_parameter("health"))+(old_hp-roundf(old_hp)),0.,old_max)
 g.mana=scene.mana;g.stamina=scene.stamina
func _compressed_basis(amount:float,ratio:float)->Basis:
 var camera_basis:Basis=host.frame_runtime.desktop_camera.global_basis
 return camera_basis*Basis.from_scale(Vector3(amount,1.,1.)*ratio)*camera_basis.inverse()*original_basis
func step(dt:float):
 cooldown=maxf(0.,cooldown-dt)
 if not owns_outside():return
 if held_transfer and (not host.frame_runtime._can_cursor_drag() or host.frame_runtime.solid):
  held_release=true;grab_canceled=true
  if transition<0.:_release_grab()
 var f=host.frame_runtime
 var model:Node3D=host.world.girl
 if transition>=0.:
  transition+=dt
  if transition_variant>0:
   _step_expressive(dt);return
  var t:=clampf(transition/.75,0.,1.)
  var half:=smoothstep(0.,.5,t)
  if entering:
   if t<.5:
    # Render the actual three-dimensional rig as it compresses into a cel.
    f.outer_point=source_point.lerp(destination,smoothstep(0.,.5,t));f._position_model()
    model.basis=_compressed_basis(maxf(.04,1.-half),lerpf(1.,apparent_ratio,half))
   elif not scene.active:
    if not scene.enter_native(host.world.physical_size,old_hp,old_max,host.world.gameplay.mana,host.world.gameplay.stamina):
     model.basis=original_basis;transition=-1.;return
    model.hide()
   if scene.active:scene.moon.scale=Vector2(maxf(.04,smoothstep(.5,1.,t)),1.)
  else:
   if t<.5:scene.moon.scale=Vector2(maxf(.04,1.-half),1.)
   elif scene.active:
    _write_vitals();scene.leave_native();scene.moon.scale=Vector2.ONE;scene.moon.position=native_drag_offset
    f.outer_point=source_point;f._position_model();model.show()
   if not scene.active:
    f.outer_point=source_point.lerp(destination,smoothstep(.5,1.,t));f._position_model()
    var unroll:=smoothstep(.5,1.,t)
    model.basis=_compressed_basis(maxf(.04,unroll),lerpf(apparent_ratio,1.,unroll))
  fx.queue_redraw()
  if t>=1.:
   fx.hide();transition=-1.;scene.moon.scale=Vector2.ONE;model.basis=original_basis;cooldown=.6
   if not entering and close_after:close_after=false;opened=false;window.hide()
  return
 # A deliberate walk back out of the original meadow's left edge.
 if held_transfer:return
 if scene.active and cooldown<=0. and scene.can_leave():
  if scene.actor.position.x<=scene.entry_point.x-24 and (Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)):exit_hold+=dt
  else:exit_hold=0.
  if exit_hold>.18:exit_hold=0.;request_exit()
func _step_expressive(dt:float):
 var f:RefCounted=host.frame_runtime
 var model:Node3D=host.world.girl
 var t:=clampf(transition/TransferFX.DUR,0.,1.)
 if entering:
  if t<.5:
   f.outer_point=source_point.lerp(destination,smoothstep(0.,.5,t));f._position_model()
  elif not scene.active:
   if not scene.enter_native(host.world.physical_size,old_hp,old_max,host.world.gameplay.mana,host.world.gameplay.stamina,_projected_world(destination)):
    visual_transfer.finish();model.basis=original_basis;transition=-1.;fx.hide();return
   model.hide()
 else:
  if t>=.5 and scene.active:
   _write_vitals();scene.leave_native()
   scene.moon.scale=Vector2.ONE;scene.moon.rotation=0.;scene.moon.position=native_drag_offset
   f.outer_point=source_point;f._position_model();model.show()
  if not scene.active:
   f.outer_point=source_point.lerp(destination,smoothstep(.5,1.,t));f._position_model()
 visual_transfer.visual(dt,t)
 fx.queue_redraw()
 if t>=1.:
  visual_transfer.finish();scene.moon.scale=Vector2.ONE;scene.moon.rotation=0.;scene.moon.position=native_drag_offset
  model.basis=original_basis;fx.hide();transition=-1.;cooldown=.6
  if entering:
   if held_transfer and not held_release:_track_grab(grab_pointer)
   else:_release_grab()
  else:
   var carried:=held_transfer
   var released:=held_release
   var aborted:=grab_canceled
   held_transfer=false;held_release=false;drag_candidate=false;grab_canceled=false
   if carried and not released:
    f.drag_held=true;f.drag_from_world=false;f.drag_from_alpha=true;f.drag_start=grab_origin;f.drag_offset=grab_offset
   elif carried and released:
    if aborted:
     f.outer_point=grab_origin;f._position_model()
     if not f.solid and contains(grab_origin):begin_entry("WALK",grab_origin)
    elif not (contains(grab_pointer) and begin_entry("DRAG",f.outer_point)) and not host.minimized and host.game_rect().has_point(f.outer_point):
     f.return_to_game(true,"DRAG")
   if close_after:close_after=false;opened=false;window.hide()
func _local(event:InputEventMouse)->InputEventMouse:
 var e:InputEventMouse=event.duplicate()
 var r:=content_rect();var scale_factor:=Vector2(viewport.size)/r.size
 e.position=(event.position-r.position)*scale_factor;e.global_position=e.position
 if e is InputEventMouseMotion:e.relative*=scale_factor
 return e
func route(event:InputEvent)->bool:
 if not is_instance_valid(trash):return false
 if held_transfer and event is InputEventMouse:return _grab_event(event)
 if transition>=0.:return true
 if window_shake.route(event):return true
 if scene!=null and scene.active:
  if event is InputEventMouse:
   var e:=event as InputEventMouse
   if drag_candidate:
    if e is InputEventMouseMotion:
     if not e.button_mask&MOUSE_BUTTON_MASK_LEFT:drag_candidate=false
     elif e.position.distance_to(drag_start)>12.:
      drag_candidate=false;held_transfer=true;held_release=false;grab_pointer=e.position
      grab_origin=_screen_foot();grab_canceled=false
      scene.hold_at(_projected_world(grab_origin))
      _track_grab(e.position)
     return true
    if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:
     drag_candidate=false
     return true
   if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed and window.get_global_rect().has_point(e.position) and e.position.y<window.position.y+30:
    if e.position.x<window.position.x+61:close_app()
    return true
   if contains(e.position):
    if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed and host.frame_runtime._can_cursor_drag() and not host.frame_runtime.solid and scene.can_leave() and scene._self_click_bounds().has_point(_local(e).position):
     drag_candidate=true;drag_start=e.position;drag_last=e.position;native_drag_offset=scene.moon.position;grab_offset=_screen_foot()-e.position
     return true
    viewport.push_input(_local(e),true)
   elif e is InputEventMouseButton and not e.pressed:viewport.push_input(_local(e),true)
   return true
  if event is InputEventKey:viewport.push_input(event,true);return true
 if not can_open():return false
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
  if trash.get_global_rect().has_point(event.position):bin.visible=not bin.visible;return true
  if bin.visible and bin.get_global_rect().has_point(event.position):
   if app.get_global_rect().has_point(event.position):open_app()
   elif event.position.y<bin.position.y+30 and event.position.x<bin.position.x+29:bin.hide()
   return true
  if window.visible and window.get_global_rect().has_point(event.position):
   if event.position.y<window.position.y+30 and event.position.x<window.position.x+61:close_app()
   return true
 return window.visible and event is InputEventMouse and window.get_global_rect().has_point(event.position)
func cancel():
 # Finish the in-flight visual transaction and restore its original native
 # point rather than stranding the model inside a foreign viewport.
 if held_transfer and transition>=0. and not entering:
  held_release=true;grab_canceled=true;drag_candidate=false
  return
 if held_transfer and is_instance_valid(scene) and scene.active:scene.release_hold()
 held_transfer=false;held_release=false;drag_candidate=false
 if transition>=0. and entering and not scene.active:
  if transition_variant>0:visual_transfer.finish()
  host.world.girl.basis=original_basis;host.frame_runtime.outer_point=source_point;host.frame_runtime._position_model();transition=-1.;fx.hide()
 if is_instance_valid(scene) and scene.active:scene.cancel_native()
