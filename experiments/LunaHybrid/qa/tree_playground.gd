extends Node3D
## Optional scene for the art candidate. Original F5 meadow is unchanged.
## Click the maple with the wand; the stock hacking editor is used unchanged.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Maple=preload("res://world/maple_organic.gd")
var world:Node3D
var tree:CharacterBody3D
func _ready():
 world=Meadow.instantiate();world.authored_maples_enabled=false;add_child(world)
 set_variant(0)
 world.gameplay.hud.hack_commit.disconnect(world.gameplay.apply_hack)
 world.gameplay.hud.hack_commit.connect(_commit)
func set_variant(index:int):
 if is_instance_valid(tree):
  world.remove_child(tree);tree.queue_free()
 tree=Maple.new();tree.variant=index;world.add_child(tree);tree.position=Stage.ground_point(Vector2(410,489));tree.set_clock_source(world.gameplay)
func _commit(id:String,values:Dictionary):
 if id!="ITEM_MAPLE":world.gameplay.apply_hack(id,values);return
 if values.has("size"):tree.set_tree_size(float(values.size))
 if values.has("color"):tree.set_tree_hue(float(values.color))
 if values.has("is_alive"):tree.set_alive(bool(values.is_alive))
 world.gameplay.hud.close_hack()
func open_tree_hack():
 var fields:Array[Dictionary]=[
  {"id":"size","label":"SCALE","display_name":"Размер","kind":"float","value":tree.requested_size,"min":.7,"max":1.3,"step":.05},
  {"id":"color","label":"COLOR","display_name":"Оттенок листвы","kind":"float","value":tree.hue,"min":0.,"max":1.,"step":.02},
  {"id":"is_alive","label":"IS_ALIVE","caption_ru":"Живой","kind":"bool","value":tree.alive}]
 world.gameplay.click_goal=Vector3.INF
 world.gameplay.show_tool(tree.global_position+Vector3.UP*.8)
 world.gameplay.hud.show_hack("ITEM_MAPLE",{"title":"Клён","portrait":Maple.Pigment,"tabs":{"Облик":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false},world.camera.unproject_position(tree.global_position+Vector3.UP*1.1))
func pick_at(screen:Vector2)->bool:
 var camera:Camera3D=world.camera
 var origin:=camera.project_ray_origin(screen)
 var ray:=PhysicsRayQueryParameters3D.create(origin,origin+camera.project_ray_normal(screen)*70.,16)
 ray.collide_with_bodies=false;ray.collide_with_areas=true
 var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
 return not hit.is_empty() and hit.collider==tree.pick
func _input(e:InputEvent):
 if not is_instance_valid(world) or not is_instance_valid(tree):return
 if world.gameplay.has_method("eyes_open") and not world.gameplay.eyes_open():return
 if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_F8:
  if not world.gameplay.modal():set_variant(1-tree.variant);get_viewport().set_input_as_handled()
 if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_F7:
  if not world.gameplay.modal():open_tree_hack();get_viewport().set_input_as_handled()
 if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and world.gameplay.active_tool=="wand" and not world.gameplay.magic_held and not world.gameplay.modal() and not world.gameplay.hud.is_pointer_over_ui(e.position):
  if tree.global_position.distance_to(world.player.global_position)<=4.0 and pick_at(e.position):
   open_tree_hack();get_viewport().set_input_as_handled()
