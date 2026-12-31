extends SceneTree
# Loaded actual F5. Test-only static geometry creates a real low ceiling and
# intercepting wall; neither goes into the gameplay project.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var water:Node3D
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func block(at:Vector3,size:Vector3)->StaticBody3D:
 var b:=StaticBody3D.new();b.collision_layer=1;b.collision_mask=0
 var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=size;c.shape=shape;b.add_child(c);w.add_child(b);b.global_position=at;return b
func shoot(fox:Node):
 var target:Vector3=fox.global_position+Vector3.UP*.38*fox.size_current
 water.short(target+Vector3.RIGHT*1.5,Vector3.LEFT,3.)
 await frames(ceili(.30*hz))
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;water=g.water_spell
 var fox:Node=g.foxes["MEADOWS_FOX"];for b in g.foxes.values():b.capture()
 var at:Vector3=g.floor_point(w.player.global_position+Vector3(-1.75,0.,-.4));assert(fox.release_at(at))
 fox.record.set_parameter("ai_enabled",false);fox.record.set_parameter("behavior_mode","IDLE")
 await frames(hz/2);var hp:int=fox.hp;var y:float=fox.global_position.y
 var roof:=block(fox.global_position+Vector3.UP*(fox.collider.shape.height+.14),Vector3(1.7,.12,1.7))
 await frames(3)
 assert(not fox.can_place(fox.global_position+Vector3.UP*.18,fox.size_current))
 await shoot(fox);assert(water.bubbles.is_empty() and fox.hp==hp and absf(fox.global_position.y-y)<.09)
 roof.queue_free();await frames(3)
 var wall:=block(fox.global_position+Vector3(.88,.4,0.),Vector3(.10,1.15,1.5))
 await frames(3)
 await shoot(fox);assert(water.bubbles.is_empty() and water.shots.is_empty() and fox.hp==hp)
 wall.queue_free();await frames(3)
 # Stasis/portal/custody cannot retain bubble forces.
 await shoot(fox);assert(water.bubbles.has(fox.get_instance_id()))
 assert(fox.begin_magic_stasis(2.));await frames(3);assert(water.bubbles.is_empty() and not fox.has_meta("water_bubble"))
 fox.end_magic_stasis();await frames(ceili(.6*hz));assert(not fox.in_stasis())
 await shoot(fox);assert(water.bubbles.has(fox.get_instance_id()))
 # The actual portal-route preparation hides the body and reserves custody.
 fox.begin_portal_route();await frames(2);assert(water.bubbles.is_empty() and not fox.has_meta("water_bubble"))
 print("PASS F5 water actual roof/occluding wall sweep, stasis and portal route interruption ",hz);quit()
