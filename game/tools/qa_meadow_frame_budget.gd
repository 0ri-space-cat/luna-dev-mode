extends SceneTree
## Native cloud rendering budget probe, not a Mac GPU benchmark.
## No artificial scene, no movie encoder or screenshot capture inside the
## measured interval. Actual session + physics and ordinary held keys.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Palette=preload("res://scripts/meadows/luna_palette.gd")
const HeroBank=preload("res://scripts/meadows/meadow_hero_pose_bank.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
var host:Node
var w:Node
var hz:=60
var dest:String
func _initialize():call_deferred("_test")
func held(code:Key,down:bool):
 var e:=InputEventKey.new()
 e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
func ticks(n:int):
 for i in n:await physics_frame
 await process_frame
func pct(sorted:Array[float],ratio:float)->float:
 return sorted[clampi(ceili(float(sorted.size())*ratio)-1,0,sorted.size()-1)]
# Rejected runtime optimization, retained solely as an opt-in comparison.
# Experimental isolated draw, never added to gameplay. Existing textures,
# distinct materials, no live pose changes or persistent viewport.
func pre_draw(heroes:bool):
 var vp:=SubViewport.new()
 vp.world_2d=World2D.new()
 vp.size=Vector2i(128,128)
 vp.transparent_bg=true
 vp.render_target_update_mode=SubViewport.UPDATE_ONCE
 root.add_child(vp)
 var start:=Time.get_ticks_usec()
 var count:=0
 if not heroes:
  var key:="empty/walk/east"
  var clip:Dictionary=w.moon._catalog[key]
  var palette:=Palette.new()
  palette.select(key,3)
  var tex:Texture2D=w.moon._motion_cel(key,clip,3)
  var finish:Vector2=w.moon.EDGE_FINISH.get(key,Vector2.ZERO)
  palette.pose_material.set_shader_parameter("edge_clarity",finish.x)
  palette.pose_material.set_shader_parameter("line_relief",finish.y)
  palette.pose_material.set_shader_parameter("outer_inset",float(clip.get("outer_inset",0.)))
  palette.pose_material.set_shader_parameter("outline_taper",float(w.moon.OUTLINE_TAPER.get(key,0.)))
  var sprite:=Sprite2D.new()
  sprite.texture=tex
  sprite.material=palette.pose_material
  sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
  sprite.position=Vector2(64,64)
  sprite.scale=Vector2.ONE*100./maxf(tex.get_width(),tex.get_height())
  vp.add_child(sprite);count+=1
 else:
  # Seven already-active heroes, one ordinary drawn east walk region each.
  for id:String in w.entities.list_ids():
   var b:Node=w.entities.get_entity(id)
   if not b.has_meta(&"named_hero_visual"):continue
   var art:Node=b.get_meta(&"named_hero_visual")
   var frame:Dictionary=art._hero.views.east.walk[0]
   var tex:Texture2D=art._atlas(frame.file)
   var rect:=Rect2(Vector2(frame.rect[0],frame.rect[1]),Vector2(frame.rect[2],frame.rect[3]))
   var mat:ShaderMaterial=art._native_material.duplicate()
   var dim:=tex.get_size()
   mat.set_shader_parameter("source_bounds",Vector4(rect.position.x/dim.x,rect.position.y/dim.y,rect.end.x/dim.x,rect.end.y/dim.y))
   var tone:=HeroBank.palette_for_file(frame.file)
   mat.set_shader_parameter("cel_palette_family",tone[0])
   mat.set_shader_parameter("cel_palette_delta",tone[1])
   var sprite:=Sprite2D.new()
   sprite.material=mat
   sprite.texture=tex
   sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
   sprite.region_enabled=true
   sprite.region_filter_clip_enabled=true
   sprite.region_rect=rect
   sprite.position=Vector2(16+32*(count%4),32+64*floori(count/4.))
   sprite.scale=Vector2.ONE*30./maxf(rect.size.x,rect.size.y)
   vp.add_child(sprite);count+=1
 await RenderingServer.frame_post_draw
 var img:=vp.get_texture().get_image()
 assert(not img.is_empty() and img.get_used_rect().has_area())
 vp.queue_free()
 print("FRAME_PRERENDER ",heroes," count ",count," wall_ms ",float(Time.get_ticks_usec()-start)/1000.)

func sample(label:String):
 var frames:=hz*2
 var wall:Array[float]=[]
 var physics:Array[float]=[]
 var process:Array[float]=[]
 var worst:Dictionary={"ms":0.}
 var spikes:Array[Dictionary]=[]
 var keys:Array[Key]=[KEY_D,KEY_S,KEY_A,KEY_W]
 var current:Key=KEY_NONE
 var previous:Vector2=w.actor.position
 var traveled:=0.
 await ticks(hz)
 await RenderingServer.frame_post_draw
 var prior:=Time.get_ticks_usec()
 for i in frames:
  var next:Key=keys[mini(floori(float(i)*4./frames),3)]
  if next!=current:
   if current!=KEY_NONE:held(current,false)
   current=next;held(current,true)
  await RenderingServer.frame_post_draw
  var now:=Time.get_ticks_usec()
  var interval:=float(now-prior)/1000.
  wall.append(interval)
  if interval>float(worst.ms):worst={"ms":interval,"sample":i,"pose":w.moon.source_key}
  if interval>150.:spikes.append({"ms":interval,"sample":i,"pose":w.moon.source_key,"physics_monitor_ms":1000.*Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),"process_monitor_ms":1000.*Performance.get_monitor(Performance.TIME_PROCESS),"render_setup_cpu_ms":RenderingServer.get_frame_setup_time_cpu()})
  prior=now
  traveled+=previous.distance_to(w.actor.position)
  previous=w.actor.position
  physics.append(1000.*Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
  process.append(1000.*Performance.get_monitor(Performance.TIME_PROCESS))
 held(current,false)
 assert(traveled>10.,str([label,traveled]))
 wall.sort();physics.sort();process.sort()
 print("FRAME_BUDGET ",JSON.stringify({"case":label,"hz":hz,"viewport":str(root.size),"bodies":w.entities.count_live(),"frames":frames,"wall_p50_ms":pct(wall,.5),"wall_p95_ms":pct(wall,.95),"wall_max_ms":wall.back(),"worst":worst,"spikes":spikes,"physics_p50_ms":pct(physics,.5),"physics_p95_ms":pct(physics,.95),"process_p50_ms":pct(process,.5),"process_p95_ms":pct(process,.95),"traveled_world":traveled}))
 if not dest.is_empty():
  await RenderingServer.frame_post_draw
  assert(root.get_texture().get_image().save_png(dest.path_join(label+".png"))==OK)
func setup(regional:bool):
 var start:=Time.get_ticks_msec()
 host=Session.instantiate()
 if regional:host.location_catalog_path="res://tests/fixtures/meadow_regional_population_catalog.json"
 host.profile_path="user://frame_budget_%d_%s.json"%[OS.get_process_id(),str(regional)]
 host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await ticks(12);w=host.world
 w.cam.position_smoothing_enabled=false
 assert(Travel._place(w,w.actor,Vector2(590,493),0.,w._entity_location(Vector2(590,493))))
 await ticks(6)
 print("FRAME_SETUP ",regional," wall_ms ",Time.get_ticks_msec()-start)
func _test():
 assert(DisplayServer.get_name()!="headless")
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
 dest=OS.get_environment("LUNA_BUDGET_PROOF")
 if not dest.is_empty():DirAccess.make_dir_recursive_absolute(dest)
 await setup(false)
 if OS.get_environment("LUNA_BUDGET_DRAW")=="1":await pre_draw(false)
 await sample("ordinary")
 if OS.get_environment("LUNA_BUDGET_REPEAT")=="1":await sample("ordinary-repeat")
 var spawn_at:=Time.get_ticks_msec()
 assert(w.spawn_named_hero_trial()==7)
 print("HERO_SETUP wall_ms ",Time.get_ticks_msec()-spawn_at)
 if OS.get_environment("LUNA_BUDGET_DRAW")=="1":await pre_draw(true)
 await sample("seven-heroes")
 if OS.get_environment("LUNA_BUDGET_REPEAT")=="1":await sample("seven-heroes-repeat")
 current_scene=null;host.queue_free()
 await process_frame
 await setup(true)
 assert(w.spawn_named_hero_trial()==7)
 var made:=0
 for address:String in w.spatial.regions:
  var region:Dictionary=w.spatial.regions[address]
  if region.kind!="POLYGON":continue
  for i in 12:
   if w.entities.count_live()>=w._entity_limit():break
   var at:Vector2=region.bounds.position+Vector2(300+i*60,430)
   var b:Node=w.create_meadow_consumable("QA_NATIVE_BUDGET_ITEM_%d"%made,"DONUT",at,0.)
   if is_instance_valid(b):made+=1
  if w.entities.count_live()>=w._entity_limit():break
 assert(w.entities.count_live()==84,str(w.entities.count_live()))
 await sample("84-world-bodies")
 if OS.get_environment("LUNA_BUDGET_REPEAT")=="1":await sample("84-world-bodies-repeat")
 print("PASS native frame budget three cases", " plus repeated paths" if OS.get_environment("LUNA_BUDGET_REPEAT")=="1" else "", "; wall intervals in software GL are not Mac FPS")
 quit()
