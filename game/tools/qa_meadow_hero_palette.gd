extends "res://tests/test_meadows_oni_profile_release.gd"
## Real F6 palette inspection. Joystick-free physical input on ordinary
## avatar and independent named actor; fixture uses existing deep basin.
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Third="QA_SPATIAL_TEMPLATE"
var dest:String
var capture:=false
var seen:Dictionary={}
func held(code:Key, down:bool):
 var e:=InputEventKey.new()
 e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
func file(v:Node)->String:return v._sprite.texture.resource_path
func inspect(v:Node,label:String,fragment:String):
 if not v._sprite.visible or v._sprite.texture==null:return
 var path:=file(v)
 if not path.contains(fragment):return
 var expected:=Bank.palette_for_file(path.trim_prefix(Bank.ROOT))
 assert(v._native_material.get_shader_parameter("cel_palette_family")==expected[0])
 assert(v._native_material.get_shader_parameter("cel_palette_delta").is_equal_approx(expected[1]))
 var k:=label+"-"+str(v.active_cel)
 if seen.has(k) or v.active_cel<0:return
 if capture:
  await RenderingServer.frame_post_draw
  if file(v)!=path:return
  var img:=root.get_texture().get_image()
  assert(img!=null and not img.is_empty())
  assert(img.save_png(dest.path_join(k+".png"))==OK)
  var rect:Rect2=v._sprite.get_rect()
  var t:Transform2D=v._sprite.get_global_transform_with_canvas()
  var view_start:Vector2=t*rect.position
  var view_end:Vector2=t*rect.end
  var from:=outer(view_start)
  var to:=outer(view_end)
  var r:=Rect2(Vector2(minf(from.x,to.x),minf(from.y,to.y)),(to-from).abs()).grow(6.)
  var safe:=Rect2i(r).intersection(Rect2i(Vector2i.ZERO,img.get_size()))
  if safe.size.x>10 and safe.size.y>10:
   assert(img.get_region(safe).save_png(dest.path_join(k+"-crop.png"))==OK)
 seen[k]=true
 print("CEL ",k," ",path)
func grant(token:String,body:Body):
 var donor:Body=w.utility_artifacts.reality_stamp.lamp
 assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"SWIM","enabled":true,"protected":false}}}))
 var bank=w.utility_artifacts.module_bank
 assert(bank.move_instance(w.actor.entity_id,donor.entity_id,token,true))
 if body!=w.actor:assert(bank.move_instance(w.actor.entity_id,body.entity_id,token,false))
 else:
  var stamp=w.utility_artifacts.reality_stamp
  assert(stamp.load_template(token) and w.hud.activate_tool("stamp"))
  var p:Vector2=w._hack_pick_rect(w.actor).get_center()
  w._aim_pointer=p
  assert(w._start_self_hold(p));w._step_self_hack(3.21)
 assert(body.can_swim())
func controlled(n:Body):
 # A fixture delivers the same physical input, not a fictional sprite gait.
 assert(n.set_parameter("ai_enabled",false))
 assert(n.set_parameter("control_source","PLAYER"))
func initial_water(n:Body,p:Vector2):
 n.position=p;n.location_id=Third;n.motion.elevation=-32.
 n.motion.grounded=false;n.motion.vertical_speed=0.
 n.velocity=Vector2.ZERO;n._impulse_velocity=Vector2.ZERO;n.direction=Vector2.ZERO
 n._sync_projection()
 assert(n.set_parameter("gravity_scale",0.))
 assert(n._current_water()!=null and n._current_water().deep_basin)
func prepare_profile(name:String):
 assert(w.hud.activate_tool("wand"))
 await align_portrait()
 choose(name)
 assert(w.active_character_key()==name)
 w.utility_artifacts.return_camera()
 assert(w.hud.activate_tool("remote"))
 await ticks(5)
func gait(actor:Body,npc:Body,hero:String,face:String,keys:Array,mode:String):
 var main:Node=w.moon._profile_visual
 var other:Node=npc.get_meta(&"named_hero_visual")
 for code:Key in keys:held(code,true)
 for i in hz*2:
  await physics_frame
  await process_frame
  await inspect(main,hero+"-"+mode+"-"+face+"-hold","/"+hero+"/hold/"+face+"-"+mode+"-")
  await inspect(other,hero+"-"+mode+"-"+face+"-free","/"+hero+"/"+mode+"/"+face+"-")
  var count:=0
  for k:String in seen:
   if k.begins_with(hero+"-"+mode+"-"+face+"-"):count+=1
  if count>=8:break
 for code:Key in keys:held(code,false)
 await ticks(2)

func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
 dest=OS.get_environment("LUNA_HERO_PALETTE_PROOF")
 capture=not dest.is_empty()
 if capture:DirAccess.make_dir_recursive_absolute(dest)
 host=Session.instantiate();host.location_catalog_path="res://tests/fixtures/meadow_basin_catalog.json"
 host.profile_path="user://native_palette_%d.json"%OS.get_process_id();host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await ticks(12);w=host.world
 w.cam.position_smoothing_enabled=false
 for id:String in [w._fox.entity_id,"LEVEL_SWIM_FOX","LEVEL_SWIM_TURTLE"]:
  var b:Node=w.entities.get_entity(id)
  if is_instance_valid(b):b.set_parameter("ai_enabled",false)
 w.qa_profile_enabled=true
 await prepare_profile("MIA")
 var actor:Body=w.actor
 var mia:Body=w.spawn_named_hero("miya",Vector2(475,414),0.,Registry.base_id("miya"))
 assert(is_instance_valid(mia));controlled(mia)
 assert(mia.set_parameter("speed",4.))
 tap(KEY_Z)
 for row in [["south",[KEY_S]],["south_east",[KEY_S,KEY_D]]]:
  assert(place(Vector2(590,390)))
  assert(Travel._place(w,mia,Vector2(730,400),0.,w._entity_location(Vector2(730,400))))
  await ticks(5)
  await gait(actor,mia,"miya",row[0],row[1],"run")
  assert(place(Vector2(730,400)))
  assert(Travel._place(w,mia,Vector2(590,390),0.,w._entity_location(Vector2(590,390))))
  await ticks(5)
  await gait(actor,mia,"miya",row[0],row[1],"run")
 tap(KEY_Z)
 assert(mia.set_parameter("control_source","NONE"))
 await prepare_profile("TOFFI")
 assert(Travel.move_to_address(w,actor,Third,"entry"))
 var toffi:Body=w.spawn_named_hero("toffi",Vector2(5150,455),0.,Registry.base_id("toffi"))
 assert(is_instance_valid(toffi));controlled(toffi)
 grant("QA_PALETTE_PLAYER_SWIM",actor)
 grant("QA_PALETTE_NPC_SWIM",toffi)
 assert(w.hud.activate_tool("remote"))
 for row in [["north",[KEY_W]],["north_east",[KEY_W,KEY_D]]]:
  # Legal in-water starting poses; movement thereafter comes from the
  # ordinary physical inputs and actual fluid/collision engine.
  initial_water(actor,Vector2(5255,562))
  initial_water(toffi,Vector2(5335,565))
  await ticks(3)
  await gait(actor,toffi,"toffi",row[0],row[1],"swim")
 assert(actor.can_swim() and toffi.can_swim())
 assert(seen.size()==32,str(seen))
 assert(Bank.CEL_PALETTE.size()==8 and Bank.palette_for_file("ori/run/south-3.webp")==[0,Vector4.ZERO])
 for f:String in Bank.CEL_PALETTE:
  var tone:Array=Bank.palette_for_file(f)
  assert(ResourceLoader.exists(Bank.ROOT+f) and tone[0] in [1,2] and tone[1].w>0. and tone[1].w<.8)
 # A reused avatar renderer must not leak the correction to another profile.
 assert(w.moon.configure_profile("MIA"))
 assert(w.moon._profile_visual._native_material.get_shader_parameter("cel_palette_family")==0)
 assert(w.moon._profile_visual._native_material.get_shader_parameter("cel_palette_delta")==Vector4.ZERO)
 print("PASS real avatar/NPC paired run and swim; four phases per direction ",seen.size()," ",hz," ",root.size)
 quit()
