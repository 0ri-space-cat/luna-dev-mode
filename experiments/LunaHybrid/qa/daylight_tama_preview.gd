extends SceneTree
# F5 real selected handheld, original UI, actual PokeBall capture/release.
const Meadow=preload("res://meadow.tscn")
const BALL:="tamagotchi"
const HANDHELD:="tamagotchi-care"
var w:Node
var g:Node
var ui:Node
var tama:Node
var shell:Control
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func key(k:Key,down:bool):
 var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func click(p:Vector2):
 var move:=InputEventMouseMotion.new();move.position=p;root.push_input(move,true)
 for down in [true,false]:
  var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
 await process_frame
func shot(name:String):
 if DisplayServer.get_name()=="headless" or proof.is_empty():return
 await process_frame;RenderingServer.force_draw();await process_frame
 DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func select_handheld():
 tap(KEY_TAB);await frames(1)
 assert(ui.hud.wheel_open)
 await click(ui.hud.screen(ui.hud.wheel_center()));await frames(1)
 assert(ui.hud.catalog_open)
 var rect:Rect2=ui.hud.catalog_tile(ui.hud.catalog_tools().find(HANDHELD))
 var visible:Vector2=ui.hud.get_viewport_rect().size
 await click(visible*.5+(rect.get_center()-ui.hud.DESIGN*.5)*ui.hud.vitals_scale(visible))
 await frames(1)
 assert(g.active_tool==HANDHELD and not ui.hud.catalog_open)
func open_handheld():
 tap(KEY_ENTER);await frames(2)
 assert(tama.owns_pause and shell.visible and root.get_tree().paused and not ui.hud.visible)
func care(action:String):
 var button:Button=shell._care[action]
 assert(button.visible and not button.disabled)
 await click(button.get_global_rect().get_center());await frames(1)
func material_ink(model:Node3D,base:String)->Color:
 for child:Node in model.get_children():
  if child.has_meta("tama_base_ink") and child.get_meta("tama_base_ink")==base:
   return child.material_override.get_shader_parameter("ink")
 assert(false,"missing material "+base)
 return Color.BLACK
func detail_visible(model:Node3D)->bool:
 for child:Node in model.get_children():
  if child.has_meta("tama_occupied_detail") and child.visible:return true
 return false
func settle():
 for i in 2*hz:
  if g.capsule_flight.is_empty():break
  await physics_frame
 await process_frame
 assert(g.capsule_flight.is_empty())
func capture(body:RigidBody3D):
 tap(KEY_7);await frames(2)
 var p:Vector2=w.camera.unproject_position(body.global_position+Vector3.UP*.38*body.size_current)
 assert(g.target_fox(p)==body)
 await click(p)
 assert(not g.capsule_flight.is_empty())
 if body.species=="fox":
  g.select_tool(HANDHELD)
  assert(not tama.open() and not shell.visible and not g.capsule_flight.is_empty())
 await settle()
 assert(body.stored and g.capsule==body and not body.visible)
func release(body:RigidBody3D):
 tap(KEY_7);await frames(2)
 var done:=false
 for radius in [1.05,1.35,1.70,2.1]:
  if done:break
  for i in 16:
   var a:=TAU*float(i)/16.
   var target:Vector3=g.floor_point(w.player.global_position+Vector3(cos(a),0.,sin(a))*float(radius))
   if not target.is_finite() or not body.can_place(target,body.size_current):continue
   var p:Vector2=w.camera.unproject_position(target)
   if ui.is_pointer_over_ui(p):continue
   var hit:Dictionary=g.cursor_ray(p)
   if hit.is_empty() or not hit.collider is StaticBody3D:continue
   await click(p)
   if not g.capsule_flight.is_empty():done=true;break
 assert(done)
 await settle()
 assert(not body.stored and g.capsule==null and body.visible)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_TAMA_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;tama=g.tama_runtime;shell=tama.shell
 tama.colors.preferences_path="user://night-preview-%d.cfg"%OS.get_process_id()
 var fox:RigidBody3D
 for body:RigidBody3D in g.foxes.values():
  body.record.set_parameter("behavior_mode","IDLE");body.record.set_parameter("ai_enabled",false)
  if body.species=="fox":fox=body
  else:body.capture()
 assert(g.world_clock.set_time_of_day(30.));await frames(5)
 var source:ShaderMaterial
 for mesh:MeshInstance3D in fox.model.find_children("*","MeshInstance3D",true,false):
  if mesh.material_override is ShaderMaterial and mesh.material_override.shader.resource_path=="res://fox/paint.gdshader":source=mesh.material_override;break
 var dark:Vector3=source.get_shader_parameter("daylight_ambient")
 assert(dark!=Vector3.ONE and source.next_pass.get_shader_parameter("daylight_ambient")==dark)
 await capture(fox);await select_handheld();await open_handheld()
 assert(tama.preview_source_id==fox.entity_id)
 var copied:ShaderMaterial
 for mesh:MeshInstance3D in tama.preview_viewport.find_children("*","MeshInstance3D",true,false):
  if mesh.material_override is ShaderMaterial and mesh.material_override.shader.resource_path=="res://fox/paint.gdshader":copied=mesh.material_override;break
 assert(is_instance_valid(copied) and copied!=source)
 var fixed:=OS.get_environment("LUNA_EXPECT_PREVIEW_WHITE")!="0"
 assert(copied.get_shader_parameter("daylight_ambient")== (Vector3.ONE if fixed else dark))
 assert(copied.next_pass.get_shader_parameter("daylight_ambient")== (Vector3.ONE if fixed else dark))
 assert((copied.next_pass!=source.next_pass)==fixed)
 assert(source.get_shader_parameter("daylight_ambient")==dark and source.next_pass.get_shader_parameter("daylight_ambient")==dark)
 await shot("actual-tamagotchi-night-preview")
 print("PASS actual captured pet preview material ","white private copy" if fixed else "reproduced inherited night tint",", source unmodified")
 quit()
