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
 await process_frame;await RenderingServer.frame_post_draw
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
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_TAMA_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;tama=g.tama_runtime;shell=tama.shell
 tama.colors.preferences_path="user://tama-test-%d-%d.cfg"%[hz,OS.get_process_id()]
 var fox:RigidBody3D
 var turtle:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="fox":fox=b
  elif b.species=="turtle":turtle=b
  else:b.capture()
 assert(is_instance_valid(fox) and is_instance_valid(turtle))
 var roster:int=g.foxes.size()
 var rid:RID=fox.get_rid()
 var record:RefCounted=fox.record
 for part in ["ball","handheld"]:
  for palette in tama.colors.IDS:assert(tama.colors.available(part,palette),str([part,palette]))
 await select_handheld()
 tap(KEY_Q);await frames(1);assert(not shell.visible)
 await open_handheld()
 assert(shell._empty.text=="Покебол пуст" and not shell._care["treat"].visible and not tama.apply_care("treat"))
 await shot("01-empty-handheld")
 await click(shell._palette_button.get_global_rect().get_center())
 assert(shell.palette_open())
 for row in [["ball","mint"],["handheld","lilac"],["window","sky"]]:
  var b:Button=shell._palette._states[row[0]][row[1]]
  await click(b.get_global_rect().get_center())
  assert(tama.colors.selected(row[0])==row[1] and b.button_pressed)
 assert(shell._window_palette=="sky")
 assert(not tama.apply_care("play"))
 await shot("02-original-independent-palettes")
 tap(KEY_ESCAPE);await frames(1);assert(shell.visible and not shell.palette_open() and root.get_tree().paused)
 tap(KEY_ESCAPE);await frames(1);assert(not shell.visible and ui.hud.visible and not root.get_tree().paused)
 var prefs=tama.colors.get_script().new()
 prefs.preferences_path=tama.colors.preferences_path;prefs.load_preferences()
 assert(prefs.selected("ball")=="mint" and prefs.selected("handheld")=="lilac" and prefs.selected("window")=="sky")
 var held:Node3D=g.inventory.records[HANDHELD].model
 assert(material_ink(held,"fac72e").is_equal_approx(Color("d0a6f1")) and not detail_visible(held))
 # Real wounded and recoloured pet, preserving its actual identity and attributes.
 fox.damage(53);fox.record.set_parameter("speed",1.3);fox.begin_recolor(Color("c673e9"),.72)
 await frames(ceili(1.5*hz))
 assert(fox.get_parameter("health")==47)
 tap(KEY_7);await frames(2);tap(KEY_ENTER);await frames(1);assert(not shell.visible)
 await capture(fox)
 assert(g.foxes.size()==roster and fox.get_rid()==rid and fox.record==record)
 assert(detail_visible(g.inventory.records[BALL].model))
 assert(material_ink(g.inventory.records[BALL].model,"f9ca4e").is_equal_approx(Color("a4e7bd")))
 await select_handheld();await frames(ceili(.20*hz))
 await shot("03a-occupied-3d-handheld")
 await open_handheld()
 assert(shell._heading.text==fox.species_label and shell._middle_meter_title.text=="Энергия")
 assert(tama.preview_source_id==fox.entity_id and tama.preview_mesh_count>0)
 assert(is_equal_approx(shell._health,.47) and tama.meters(fox).is_equal_approx(Vector2(.55,.66)))
 assert(detail_visible(g.inventory.records[HANDHELD].model))
 var steps:int=w.steps
 await frames(ceili(.4*hz));assert(w.steps==steps and fox.get_parameter("health")==47)
 await shot("03-real-captured-painted-pet")
 var before:Vector2=tama.meters(fox)
 await care("treat")
 assert(fox.get_parameter("health")==57 and is_equal_approx(shell._health,.57) and tama.meters(fox)==before)
 await care("wash");assert(is_equal_approx(tama.meters(fox).x,before.x+.15))
 await care("play");assert(is_equal_approx(tama.meters(fox).y,before.y+.30))
 await care("sleep");assert(tama.meters(fox).x==1.)
 var after:Vector2=tama.meters(fox)
 assert(fox.get_meta(tama.CARED_META,false))
 await shot("04-healed-care-meters")
 # No care may resurrect or heal another body or stale lease.
 var hp:int=fox.hp;fox.hp=0;fox.record.set_parameter("alive",false)
 assert(not tama.apply_care("treat") and fox.hp==0)
 fox.hp=hp;fox.record.set_parameter("alive",true)
 tap(KEY_ENTER);await frames(2)
 assert(not shell.visible and not tama.owns_pause and not root.get_tree().paused and fox.stored)
 await release(fox)
 assert(fox.get_rid()==rid and fox.record==record and g.foxes.size()==roster and fox.get_parameter("health")==57)
 assert(tama.meters(fox)==after and is_equal_approx(fox.get_parameter("speed"),1.3))
 assert(not detail_visible(g.inventory.records[BALL].model))
 await shot("05-same-pet-released")
 # A different real pet has its own untouched care reserve.
 assert(tama.meters(turtle).is_equal_approx(Vector2(.55,.66)))
 # Fixture separates the second living target from the released fox, not
 # a respawn. The following capture is the same actual pointer/ball route.
 var placed:=false
 for off in [Vector3(1.20,0.,-.45),Vector3(1.45,0.,.40),Vector3(-.75,0.,-.9)]:
  var target:Vector3=g.floor_point(w.player.global_position+off)
  if target.is_finite() and turtle.can_place(target,turtle.size_current):
   turtle.relocate_local(target+Vector3.UP*.04);placed=true;break
 assert(placed)
 await frames(ceili(.25*hz))
 await capture(turtle)
 await select_handheld();await open_handheld()
 assert(tama.preview_source_id==turtle.entity_id and shell._heading.text==turtle.species_label)
 assert(tama.meters(turtle).is_equal_approx(Vector2(.55,.66)) and tama.meters(fox)==after)
 await shot("06-distinct-real-turtle")
 tap(KEY_ENTER);await frames(1);await release(turtle)
 assert(not turtle.stored and g.capsule==null and g.foxes.size()==roster)
 DirAccess.remove_absolute(tama.colors.preferences_path)
 print("PASS Tamagotchi: original modal and seven palettes, true stored identity, actual tinted portrait, healing/energy/mood, no decay, distinct pet and same release")
 quit()
