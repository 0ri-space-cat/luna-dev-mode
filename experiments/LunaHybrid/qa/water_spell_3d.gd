extends SceneTree
# F5 real scene and real wand input. Slot catalogue is supplied by integration.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var water:Node3D
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func key(k:Key,down:bool):
 var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func motion(p:Vector2):
 var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func button(p:Vector2,down:bool):
 var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func shot(name:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func aim(p:Vector3)->Vector2:return w.camera.unproject_position(p)
func prepare():
 g.cancel_pointer();g.select_tool("wand");g.mana=100.;g.cooldowns.clear()
 # Water slot catalogue is supplied by root integration. Set selected ID,
 # then all cast gestures use the normal F5 input pipeline.
 g.select_spell(14);assert(g.spell==14)
 await frames(4)
func fire(p:Vector2):
 motion(p);key(KEY_SHIFT,true);await frames(ceili(.19*hz))
 var count:int=g.releases
 button(p,true);button(p,false);key(KEY_SHIFT,false)
 for i in hz:
  await physics_frame
  if g.releases>count:break
 assert(g.releases==count+1)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_WATER_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;water=g.water_spell
 var fox:Node=g.foxes["MEADOWS_FOX"]
 for b in g.foxes.values():b.capture()
 await prepare()
 var p:=aim(w.player.global_position+Vector3(-2.2,.76,-.22))
 await fire(p);await frames(ceili(.08*hz))
 assert(water.shots.size()==1)
 var orb:Dictionary=water.shots[0]
 assert(orb.head.scale.is_equal_approx(Vector3.ONE*water.RADIUS) and orb.tail.is_empty() and orb.root.get_child_count()==1)
 await shot("01-short-water-orb")
 await frames(hz);assert(water.shots.is_empty() and water.bubbles.is_empty())
 var at:Vector3=g.floor_point(w.player.global_position+Vector3(-1.75,0.,-.4))
 assert(at.is_finite() and fox.release_at(at))
 fox.record.set_parameter("ai_enabled",false);fox.record.set_parameter("behavior_mode","IDLE")
 await frames(ceili(.25*hz));await prepare()
 var hp:int=fox.hp;var base:float=fox.global_position.y
 p=aim(fox.global_position+Vector3.UP*.4*fox.size_current)
 assert(g.target_fox(p)==fox)
 await fire(p)
 for i in hz:
  await physics_frame
  if not water.bubbles.is_empty():break
 print("CONTACT ",g.last_spell_contact," bubbles ",water.bubbles.size()," fox ",fox.global_position," base ",base)
 assert(water.bubbles.has(fox.get_instance_id()) and fox.has_meta("water_bubble"))
 await frames(ceili(1.05*hz))
 print("LIFT ",fox.global_position.y-base," HP ",hp-fox.hp)
 assert(fox.global_position.y-base>.4 and fox.hp<hp and fox.hp>=hp-2)
 assert(water.bubbles[fox.get_instance_id()].body==fox and not fox.freeze and not fox.stored)
 await shot("02-lifted-fox-in-bubble")
 await frames(ceili(3.1*hz))
 assert(not water.bubbles.has(fox.get_instance_id()) and not fox.has_meta("water_bubble") and fox.hp==hp-6)
 await frames(ceili(.8*hz))
 assert(absf(fox.global_position.y-base)<.2 and fox.grounded)
 await shot("03-real-release")
 # Active bubble interrupted by actual same-body storage. No delayed damage
 # or force leaks into the stored record, and release is the same body.
 await prepare();p=aim(fox.global_position+Vector3.UP*.4*fox.size_current);await fire(p)
 for i in hz:
  await physics_frame
  if not water.bubbles.is_empty():break
 assert(water.bubbles.has(fox.get_instance_id()))
 var before:int=fox.hp;fox.capture();await frames(2)
 assert(water.bubbles.is_empty() and not fox.has_meta("water_bubble"))
 await frames(hz);assert(fox.hp==before)
 # True long cast, fixed world reach, wand tip alignment; nearby cursor
 # must not truncate the effect, and release destroys the stream.
 await prepare()
 p=aim(w.player.global_position+Vector3(-2.2,.76,-.22))
 motion(p);key(KEY_SHIFT,true);await frames(ceili(.19*hz));button(p,true)
 await frames(ceili(.53*hz));assert(g.cast_channel and is_instance_valid(water.stream))
 var extent:float=water.stream_mesh.scale.z
 assert(extent>3.5 and water.stream.global_position.distance_to(g._muzzle(g.tool_aim))<.08)
 assert(is_equal_approx(water.stream_mesh.scale.x,water.stream_mesh.scale.y) and water.beads[0].position.z>extent)
 var before_phase:float=water.stream_mesh.material_override.get_shader_parameter("water_time")
 await shot("04-held-water-current")
 await frames(ceili(.19*hz))
 assert(float(water.stream_mesh.material_override.get_shader_parameter("water_time"))>before_phase+.10)
 await shot("04b-current-flow-phase")
 var near:=aim(w.player.global_position+Vector3(-.72,.76,-.08));motion(near);await frames(ceili(.20*hz))
 assert(absf(water.stream_mesh.scale.z-extent)<.55 and water.stream.global_basis.z.normalized().dot(g.wand_axis(g.tool_aim))>.98)
 await shot("05-near-cursor-fixed-current")
 button(near,false);key(KEY_SHIFT,false);await frames(3)
 assert(not g.cast_channel and not water.active())
 print("PASS F5 water short swept, actual bounded bubble lift/6 HP, physical release/custody interruption, held reach and cleanup ",hz);quit()
