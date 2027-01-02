extends "res://qa/rift_hourglass_3d.gd"
## Proof-only adapter. Runs the exact published real six-phase Hourglass
## input/reciprocal-camera/portable/rewind test unchanged. At its existing
## screenshots, verify the integrated renderer derives from that same clock.
const SolarCycle=preload("res://rendering/solar_shadow_cycle_3d.gd")
const Day=preload("res://world/daylight_3d.gd")
func shot(name:String):
 var native_draw:=not proof.is_empty() and DisplayServer.get_name()!="headless"
 var render:Node3D=w.contact_shadow_renderer.physical_renderer
 # History restores the authoritative clock synchronously; its normal
 # world presentation is sampled on the next engine physics callback.
 # Do not fake the light or capture a pre-physics frame after that transaction.
 if not is_equal_approx(render.sampled_minute,g.world_clock.precise_minute_of_day()):
  await physics_frame;await process_frame
  print("JOINT NATIVE RESTORE PRESENTATION BOUNDARY ",name)
 if native_draw:RenderingServer.render_loop_enabled=true
 await process_frame
 if native_draw:await RenderingServer.frame_post_draw
 await process_frame
 if native_draw:await RenderingServer.frame_post_draw
 var minute:float=g.world_clock.precise_minute_of_day()
 var expected:Dictionary=SolarCycle.at_minute(minute)
 assert(w.contact_shadow_renderer.physical_profile==4 and render.current_profile==4 and render.receiver_root.visible)
 assert(render.sampled_region=="meadow" and is_equal_approx(render.sampled_minute,minute) and render.light_sample==expected,str([name,render.sampled_minute,minute,render.light_sample,expected]))
 var day:Dictionary=Day.at_minute(minute)
 assert(is_equal_approx(w.daylight.night_mix,float(day.night)) and w.daylight.outside_ambient.is_equal_approx(day.ambient))
 if is_instance_valid(w.stage.curtain):
  var full_day:bool=float(day.night)==0. and float(day.warmth)==0. and day.ambient==Color.WHITE
  assert(w.stage.curtain.material_override==(w.stage.curtain_material if full_day and not w.stage._local_glow_active else w.stage.curtain_grade))
  assert(is_equal_approx(float(w.stage.curtain_grade.get_shader_parameter("daylight_night")),float(day.night)))
 if name=="04-real-calendar-phase-5":
  assert(float(render.light_sample.dark)<.15 and float(day.night)>.8)
 if native_draw:
  DirAccess.make_dir_recursive_absolute(proof)
  var img:=root.get_texture().get_image();assert(img.get_size()==Vector2i(1280,720))
  assert(img.save_png(proof.path_join(name+".png"))==OK)
  RenderingServer.render_loop_enabled=false
 print("JOINT ACTUAL SHADOW CLOCK ",name," minute=",minute," direction=",render.light_sample.light," strength=",render.light_sample.dark," palette=",day.ambient," camera=",g.camera_runtime.mode)
