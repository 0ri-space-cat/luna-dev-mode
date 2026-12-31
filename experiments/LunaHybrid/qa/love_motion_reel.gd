extends SceneTree
# Seven-second real F5 gesture reel, no synthetic visual-only rig.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
func _initialize():call_deferred("test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func key(k:Key,down:bool):
 var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func motion(p:Vector2):
 var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func button(p:Vector2,down:bool):
 var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func test():
 Engine.physics_ticks_per_second=30;root.size=Vector2i(1280,720)
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(7)
 g=w.gameplay
 for b in g.foxes.values():b.capture()
 key(KEY_Q,true);key(KEY_Q,false);await frames(3)
 assert(g.spell==12)
 var p:Vector2=w.camera.unproject_position(w.player.global_position+Vector3(-2.2,.76,-.22))
 motion(p);key(KEY_SHIFT,true);await frames(5)
 button(p,true);button(p,false);key(KEY_SHIFT,false)
 await frames(69)
 assert(g.releases==1)
 motion(p);key(KEY_SHIFT,true);await frames(4);button(p,true)
 await frames(46)
 assert(g.cast_channel and g.channel_fx.drawable)
 for i in 12:
  var target:=Vector3(-2.2,.76,lerpf(-.22,.55,float(i)/11.))
  motion(w.camera.unproject_position(w.player.global_position+target));await frames(1)
 await frames(16)
 p=w.camera.unproject_position(w.player.global_position+Vector3(-2.2,.76,.55))
 button(p,false);key(KEY_SHIFT,false);await frames(35)
 assert(not g.cast_channel and g.releases==2)
 quit()
