extends "res://tests/test_meadows_luna_air_cast.gd"
## Real native F6 screenshots for short/long spell gestures and air casting.
## Use LUNA_MAGIC_PROOF and LUNA_MODULE_VIEWPORT=1280 or 1024.
var dest:String
var captured:Dictionary={}
func proof(name:String):
 await process_frame
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 assert(image!=null and not image.is_empty())
 assert(image.save_png(dest.path_join(name+".png"))==OK)
 captured[name]=true
 print("CAPTURE ",name," ",image.get_size())
func wait_finished():
 for j in hz*4:
  if w.fire.clock<0. and not w.fire.channel_active() and not is_instance_valid(w.fire.shot):break
  await physics_frame
 await process_frame
func settle(slot:int):
 await wait_finished()
 place(w.actor,Vector2(590,493))
 place(w._fox,Vector2(850,570))
 assert(w.hud.activate_tool("wand") and w.magic.select(slot))
 w.magic.cooldowns[slot]=0.
 w.mana=100.
 w.cam.position_smoothing_enabled=false
 await frames(.12)
func cursor_at(p:Vector2)->Vector2:
 return w.get_viewport().get_canvas_transform()*p
func short_spell(slot:int,label:String):
 await settle(slot)
 var p:=cursor_at(Vector2(830,493))
 aim(p)
 key(KEY_SHIFT,true)
 await frames(.08)
 click(p,true);click(p,false)
 key(KEY_SHIFT,false)
 for i in ceili(1.0*hz):
  await physics_frame
  if (slot==3 and w.fire.fx._wind_sprite.visible) or (slot!=3 and w.fire.fx._short_sprite.visible):
   await proof(label+"-short")
   break
 assert(captured.has(label+"-short"),label)
func long_spell(slot:int,label:String):
 await settle(slot)
 var p:=cursor_at(Vector2(830,415) if OS.get_environment("LUNA_MAGIC_HORIZONTAL")=="1" else Vector2(790,553))
 aim(p);key(KEY_SHIFT,true);click(p,true)
 await frames(.48)
 assert(w.fire.channel_active() and w.fire.channel_fx.drawable,str([label,w.fire.channel_active()]))
 await proof(label+"-long")
 click(p,false);key(KEY_SHIFT,false)
 assert(not w.fire.channel_active())
func air_spell(closed:bool):
 await settle(0)
 key(KEY_V,closed)
 await frames(.16)
 assert(w.observer.luna_eyes_open!=closed)
 var p:=cursor_at(Vector2(790,540))
 tap(KEY_SPACE);await frames(.12)
 aim(p);key(KEY_SHIFT,true);click(p,true)
 await frames(.29)
 assert(w.actor.motion.quick_jump and w.fire.channel_active() and w.moon.source_key.begins_with("interactions/air_cast/"),str([w.actor.motion.elevation,w.moon.source_key]))
 await proof("air-fire-"+("closed" if closed else "open"))
 await frames(.32)
 if w.actor.motion.grounded and w.fire.channel_active():
  await proof("landing-fire-"+("closed" if closed else "open"))
 click(p,false);key(KEY_SHIFT,false);key(KEY_V,false)
 await frames(.3)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
 dest=OS.get_environment("LUNA_MAGIC_PROOF")
 assert(not dest.is_empty())
 DirAccess.make_dir_recursive_absolute(dest)
 host=Session.instantiate()
 host.profile_path="user://native_magic_audit_%d.json"%OS.get_process_id()
 host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await frames(.3)
 w=host.world
 w.cam.position_smoothing_enabled=false
 assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false))
 await settle(0)
 await proof("idle")
 var names:=["fire","ice","lightning","wind"]
 for slot in 4:
  await short_spell(slot,names[slot])
  await long_spell(slot,names[slot])
 for closed:bool in [false,true]:await air_spell(closed)
 assert(captured.size()>=11,str(captured.keys()))
 print("NATIVE MAGIC AUDIT CAPTURE ",captured.size()," ",root.size)
 quit()
