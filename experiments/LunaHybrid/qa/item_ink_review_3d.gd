extends SceneTree
## Matched native gameplay renders from the real Session/Meadow, not icons or
## artificial boards. Baseline uses this same fixture with the old materials.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const Bank=preload("res://items3d/item_bank_3d.gd")
const Recipes=preload("res://mechanics/alchemy_recipes_3d.gd")
const SAMPLES={"vital":"ALC-R12","element":"ALC-R02","nature":"ALC-R06","energy":"ALC-R07","time":"ALC-R10","cosmic":"ALC-R11","shadow":"ALC-R30"}
var hz:=60;var shell:=false;var baseline:=false;var out:="";var w:Node;var g:Node;var host:Node
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func shot(name:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image();assert(img.get_size()==Vector2i(1280,720))
 assert(img.save_png(out.path_join(name+".png"))==OK)
func dispose_world():
 if is_instance_valid(host):
  root.remove_child(host);host.queue_free();host=null
 elif is_instance_valid(w):
  root.remove_child(w);w.queue_free()
 w=null;g=null;await process_frame
func fresh():
 if is_instance_valid(w):await dispose_world()
 if shell:
  host=Session.instantiate();host.preferences_path="user://item_ink_native_%d.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host
  await frames(hz/2);assert(host.set_display_mode("FULLSCREEN"));w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay
 for b in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.capture()
 await frames(3)
func assert_ink(model:Node3D):
 if baseline:return
 var main_count:=0;var total_count:=0
 for m:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  var mat:=m.material_override as ShaderMaterial
  if mat==null:continue
  var ink:=mat.next_pass as ShaderMaterial
  if ink==null:continue
  assert(ink.shader.resource_path in ["res://tools3d/tool_line.gdshader","res://items3d/collectible_ink.gdshader"])
  if ink.shader.resource_path.ends_with("tool_line.gdshader"):assert(ink.get_shader_parameter("item_ink"))
  var weight:float=ink.get_shader_parameter("ink_weight")
  assert(is_finite(weight) and weight>=0. and weight<=1.)
  assert((ink.get_shader_parameter("ink_extent") as Vector3).is_equal_approx(m.mesh.get_aabb().size))
  if m.mesh is ArrayMesh:assert(ink.get_shader_parameter("ink_welded_normal"),str(model.name))
  if weight>.98:main_count+=1
  total_count+=1
 assert(main_count>0 and total_count>0,str(model.name))
func prism_contract(model:Node3D):
 if baseline:return
 var data:Array=model.get_child(0).mesh.surface_get_arrays(0)
 var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL];var uvs:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
 assert(uvs.size()==vertices.size())
 var seen:Dictionary={};var facets:=0
 for i in vertices.size():
  var key:=Vector3i((vertices[i]*100000.).round())
  if seen.has(key):
   var k:int=seen[key];assert(uvs[k].distance_to(uvs[i])<.0005,"crack at prism ink seam")
   if normals[k].dot(normals[i])<.98:facets+=1
  else:seen[key]=i
 assert(facets>8,"authored faceted normals lost")
 print("PRISM welded shared silhouette at ",facets," faceted duplicates")
func laptop_contract(model:Node3D):
 if baseline:return
 var lid:MeshInstance3D=model.get_child(28);var screen:MeshInstance3D=model.get_child(30);var hinge:MeshInstance3D=model.get_child(27)
 assert(absf(lid.position.x)<.001 and absf(hinge.position.x)<.001)
 var flipped:=lid.basis.inverse()
 assert((flipped*(lid.position-hinge.position)).is_equal_approx(Vector3(0,.199,0)))
 assert((flipped*(screen.position-lid.position)).is_equal_approx(Vector3(0,0,.054)))
 for i in range(29,36):
  var plane:MeshInstance3D=model.get_child(i);assert(plane.basis.is_equal_approx(lid.basis),str(i))
  if i<31:continue
  var at:Vector3=flipped*(plane.position-screen.position);var half:Vector3=plane.mesh.get_aabb().size*.5
  assert(absf(at.x)+half.x<.2315 and absf(at.y)+half.y<.1505 and at.z-half.z>=.006-1.e-5,str([i,at,half]))
 print("LAPTOP hinge and display tile planes share one aligned lid transform")
func anchor(id:String,row:Dictionary,item:bool,px:int)->Dictionary:
 var at:=Vector3.INF
 while px<100 and not at.is_finite():
  var pixel:=Vector2(470+78*(px%7),340+52*(px/7) if not item else 300+74*(px/7));px+=1
  var point:=Stage.ground_point(pixel);point.y=w.stage.height_at(Vector2(point.x,point.z),-4.)
  if not w.stage.is_walkable(point) or w.stage.in_water(point):continue
  var beside:Vector3=point+Vector3.BACK*.58;beside.y=w.stage.height_at(Vector2(beside.x,beside.z),-4.)
  if not w.stage.is_walkable(beside):continue
  w.player.position=beside+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(5)
  at=g.pockets._floor_anchor(row,point) if item else g.inventory.floor_anchor(id,point,1.6)
 assert(at.is_finite(),str([id,px]))
 return {"at":at,"px":px}
func focus_clear_meadow():
 w.player.position=Stage.ground_point(Vector2(640,515))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz*2)
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;shell=OS.get_environment("LUNA_ITEM_INK_SHELL")=="1";baseline=OS.get_environment("LUNA_ITEM_INK_BASELINE")=="1"
 out=OS.get_environment("LUNA_ITEM_INK_PROOF");Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 await fresh()
 print("REAL renderer ",RenderingServer.get_current_rendering_method()," display ",DisplayServer.get_name()," MSAA ",root.msaa_3d," game viewport ",host.game_viewport.size if is_instance_valid(host) else root.size)
 # Verify the actual tool bank incl. special held-only forms.
 for id in Tools.IDS:
  var model:=Tools.make(id);assert(is_instance_valid(model));assert_ink(model)
  if id=="prism":prism_contract(model)
  if id=="laptop":laptop_contract(model)
  model.free()
 var ids:Array[String]=["hourglass","laptop","bestiary","camera","mia-lab","remote","time-button","prism","stamp","catalog","wand","compass","gravity-gun","portal-gun","scanner","flute","tamagotchi-care"]
 var px:=0
 for id in ids:
  var row:Dictionary=g.inventory.record(id);var placement:=await anchor(id,row,false,px);px=placement.px
  g.inventory.commit_ground(id,placement.at,true);await frames(3)
  assert(not row.carried and not row.body.freeze)
 await focus_clear_meadow();await shot("01-game-tools-all")
 await fresh()
 assert(g.pockets.set_capacity(15))
 var foods:Array[String]=["DONUT","HEALTH_POTION"]
 for kind in Bank.FOODS:
  if kind=="donut":continue
  var id:=kind.to_upper();assert(g.pockets.create_consumable(id,"food",[],g.pockets.first_free_slot()));foods.append(id)
 for fam in Bank.FAMILIES:
  if fam=="vital":continue
  var id:="BANK_"+fam.to_upper();assert(g.pockets.create_consumable(id,"drink",Recipes.effects(SAMPLES[fam]),g.pockets.first_free_slot()));foods.append(id)
 assert(foods.size()==13)
 px=0
 for id in foods:
  var row:Dictionary=g.pockets.records[id];assert_ink(row.model);var place:=await anchor(id,row,true,px);px=place.px
  g.pockets._place(row,place.at);await frames(3)
  assert(row.slot==-1 and row.body.visible and not row.body.freeze)
 await focus_clear_meadow();await shot("02-game-food-potions-all")
 # Art-only pollen is not made a new interactive item by this rendering QA.
 var pollen:=Bank.food("pollen");assert_ink(pollen);pollen.free()
 await fresh()
 # The actual item in Luna's hand at gameplay and native close camera; real
 # held-model factory/grip, identical aim, no raster crop passed off as zoom.
 for id in ["wand","prism","laptop"]:
  g.select_tool(id);g.show_tool(w.player.global_position+Vector3(0,1.2,2));g.tool_show=1.5
  await frames(ceili(hz/3.0));assert(g.held_mesh.visible and g.held_name==id);assert_ink(g.held_mesh)
  await shot("03-held-"+id)
 # Actual gameplay scale law exercised in separate food_size_3d guard; here
 # confirm same material stays valid under a scaled visual transform.
 var donut:Node3D=Bank.food("donut");assert_ink(donut);donut.scale=Vector3.ONE*2.;assert_ink(donut);donut.scale=Vector3.ONE*.5;assert_ink(donut);donut.free()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS ITEM INK: 17 real dropped tools, 19 actual tool models, 13 physical items, 7 potion families, prism faceted welded hull, aligned laptop, held wand/prism/laptop ",hz," shell=",shell," baseline=",baseline)
 quit()
