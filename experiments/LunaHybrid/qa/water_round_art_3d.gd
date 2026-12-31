extends SceneTree
# Real F5 starter Water slot selection and actual cast into the living fox.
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
func check(fox:Node)->float:
 var e:Dictionary=water.bubbles[fox.get_instance_id()]
 var s:Vector3=e.mesh.global_basis.get_scale()
 assert(absf(s.x-s.y)<.00001 and absf(s.y-s.z)<.00001)
 var c:Vector3=e.node.global_position;var cam:Camera3D=w.camera
 var p:Vector2=cam.unproject_position(c)
 var rx:float=p.distance_to(cam.unproject_position(c+cam.global_basis.x*s.x))
 var ry:float=p.distance_to(cam.unproject_position(c+cam.global_basis.y*s.y))
 assert(absf(rx-ry)<.02)
 var max_distance:=0.
 for part in e.geometry:
  var n:Node3D=part.node
  if not is_instance_valid(n) or not n.is_visible_in_tree():continue
  for v:Vector3 in part.points:max_distance=maxf(max_distance,c.distance_to(n.to_global(v)))
 assert(max_distance<=s.x+.001,str([max_distance,s.x]))
 print("ROUND ",fox.species," projected radius ",rx," ",ry," exact geometry radius ",max_distance," sphere ",s.x)
 return s.x
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_WATER_ROUND_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;water=g.water_spell
 var fox:Node=g.foxes["MEADOWS_FOX"];for b in g.foxes.values():b.capture()
 g.select_tool("wand")
 var slot:int=g.hud.magic.slots.find(14);assert(slot>=0)
 var slot_screen:Vector2=g.hud.hud.spell_center(slot);motion(slot_screen);button(slot_screen,true);button(slot_screen,false);await frames(3);assert(g.spell==14)
 var at:Vector3=g.floor_point(w.player.global_position+Vector3(-1.75,0.,-.4));assert(fox.release_at(at))
 fox.record.set_parameter("ai_enabled",false);fox.record.set_parameter("behavior_mode","IDLE")
 await frames(hz/4)
 var p:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.4*fox.size_current)
 motion(p);key(KEY_SHIFT,true);await frames(ceili(.19*hz));button(p,true);button(p,false);key(KEY_SHIFT,false)
 for i in hz:
  await physics_frame
  if water.bubbles.has(fox.get_instance_id()):break
 assert(water.bubbles.has(fox.get_instance_id()))
 await frames(ceili(.85*hz));var radius:=check(fox);await shot("01-round-front")
 fox.model.rotation.y+=PI*.5;await frames(2);check(fox);await shot("02-round-side")
 assert(fox.apply_changes({"size":1.32}));await frames(ceili(.60*hz))
 assert(fox.size_current>1.2 and check(fox)>radius*1.14);await shot("03-round-live-resize")
 print("PASS actual F5 round bubble, camera-radius parity, full animated sculpt vertices at front/side and live resizing ",hz);quit()
