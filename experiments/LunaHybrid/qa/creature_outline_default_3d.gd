extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Style=preload("res://rendering/underlayer_actor_style_3d.gd")
const Width=preload("res://rendering/outline_width_3d.gd")
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func shot(name:String):
 var out:=OS.get_environment("LUNA_FINAL_INK_PROOF")
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 DirAccess.make_dir_recursive_absolute(out);await RenderingServer.frame_post_draw;assert(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK)
func tap(key:Key):
 var e:=InputEventKey.new();e.physical_keycode=key;e.keycode=key;e.pressed=true;root.push_input(e,true)
 e.pressed=false;root.push_input(e,true)
func assert_materials(actor:Node,enabled:bool):
 var mats:Dictionary={};Style._collect(actor,mats)
 assert(not mats.is_empty(),str(actor.name))
 for m:ShaderMaterial in mats.values():assert(m.get_shader_parameter("underlayer_enabled")==enabled,str(m.shader.resource_path))
func _test():
 root.size=Vector2i(1280,720);Engine.physics_ticks_per_second=30
 var w:=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w
 await frames(30)
 assert(absf(Width.get_scale(w.girl)-.75)<.00001)
 var set_species:Dictionary={}
 for b in w.gameplay.foxes.values():
  if b.species not in ["fox","turtle","axolotl","cat"]:continue
  var actual:float=Width.get_scale(b.model);assert(absf(actual-.75)<.00001,str([b.species,actual]))
  set_species[b.species]=b.get_rid()
 assert(set_species.size()==4 and w.player.is_on_floor())
 for tree in w.maples.values():
  for i in tree.outline.mesh.get_surface_count():
   var m:ShaderMaterial=tree.outline.get_surface_override_material(i);assert(absf(float(m.get_shader_parameter("outline_scale"))-.75)<.00001)
 await shot("approved-75-all-creatures")
 var phys:RID=w.player.get_rid()
 tap(KEY_F8);await frames(5);assert(w.stage.underlayer_visible)
 assert_materials(w.girl,true)
 for body in w.gameplay.foxes.values():assert_materials(body.model,true)
 for tree in w.maples.values():assert_materials(tree,true)
 await shot("02-unified-neon-all-creatures")
 var tree:Node3D=w.maples.values()[0];tree.set_alive(true);await frames(40)
 assert(tree.gait.living_face.underlayer);await shot("03-unified-neon-living-tree")
 tap(KEY_F8);await frames(8);assert(not w.stage.underlayer_visible and w.player.get_rid()==phys)
 assert_materials(w.girl,false)
 for body in w.gameplay.foxes.values():assert_materials(body.model,false)
 for t in w.maples.values():assert_materials(t,false)
 assert(not tree.gait.living_face.underlayer)
 await shot("04-restored-normal-materials")
 print("PASS unified scoped neon for Luna, native fauna and maples, same physical body and restored exact 75 percent dark stroke")
 print("PASS selected .75 dark outline default on Luna, fox, turtle, axolotl, cat and living maples, actual native fauna: ",set_species)
 quit()
