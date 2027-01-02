extends SceneTree
## Native collectible gallery and real physical-pocket/UI integration QA.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Bank=preload("res://items3d/item_bank_3d.gd")
const Icons=preload("res://items3d/item_icon_bank.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const Recipes=preload("res://mechanics/alchemy_recipes_3d.gd")
const SAMPLES={"vital":"ALC-R12","element":"ALC-R02","nature":"ALC-R06","energy":"ALC-R07","time":"ALC-R10","cosmic":"ALC-R11","shadow":"ALC-R30"}
var out:="";var native:=false
var w:Node;var game:Node;var p:Node;var camera:Camera3D;var viewport:SubViewport;var host:Node
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func shot(name:String):
 if not native:return
 await process_frame;await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK)
func validate_model(model:Node3D):
 var bounds:=Tools.bounds(model);assert(bounds.size.x>.10 and bounds.size.y>.075 and bounds.size.z>.055 and bounds.size.length()<.8,str([model.name,bounds]))
 var count:=0
 for m:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  assert(m.mesh!=null and m.mesh.get_surface_count()>0 and m.material_override is ShaderMaterial)
  assert(m.mesh.get_aabb().size.is_finite());count+=1
 assert(count>=(3 if str(model.name).begins_with("Potion_") else 4),str([model.name,count]))
func gallery(model:Node3D,id:String,icon:Texture2D):
 validate_model(model);assert(icon!=null and icon.get_width()>=128)
 if not native:model.free();return
 var holder:=Node3D.new();holder.name="Model";viewport.add_child(holder);holder.add_child(model)
 var aabb:=Tools.bounds(model);model.position=-aabb.get_center()
 var radius:=maxf(aabb.size.x,maxf(aabb.size.y,aabb.size.z));camera.size=radius*1.52
 for view in ["front","side","back"]:
  var angle:float={"front":.45,"side":1.63,"back":3.6}[view]
  camera.position=Vector3(sin(angle)*.70,.57,cos(angle)*.70);camera.look_at(Vector3.ZERO)
  await process_frame;await RenderingServer.frame_post_draw
  assert(viewport.get_texture().get_image().save_png(out.path_join(id+"-"+view+".png"))==OK)
 # Hero render at zoom, with live content rather than texture scaling.
 holder.scale=Vector3.ONE*4.;camera.size=radius*4.*1.42;camera.position=Vector3(1.7,2.1,2.6);camera.look_at(Vector3.ZERO)
 await process_frame;await RenderingServer.frame_post_draw
 assert(viewport.get_texture().get_image().save_png(out.path_join(id+"-zoom.png"))==OK)
 assert(icon.get_image().save_png(out.path_join(id+"-icon.png"))==OK)
 holder.queue_free();await process_frame
func tap(k:Key):
 for down in [true,false]:
  var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func run():
 root.size=Vector2i(1280,720);Engine.physics_ticks_per_second=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
 out=OS.get_environment("LUNA_CONTACT_SHADOW_PROOF");native=not out.is_empty() and DisplayServer.get_name()!="headless"
 if native:DirAccess.make_dir_recursive_absolute(out)
 var shell:=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell:
  host=Session.instantiate();host.meadow_cat_enabled=true
  host.preferences_path="user://luna_hybrid_qa_bank_shadow_%s.cfg"%Engine.physics_ticks_per_second
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w
 await frames(Engine.physics_ticks_per_second/2);game=w.gameplay;p=game.pockets
 assert(p.set_capacity(15))
 assert(p.records.has("DONUT") and p.records.has("HEALTH_POTION"))
 var ids:Array[String]=["DONUT","HEALTH_POTION"]
 for v in Bank.FOODS:
  if v=="donut":continue
  var id:=v.to_upper();assert(p.create_consumable(id,"food",[],p.first_free_slot()));ids.append(id)
 for fam in Bank.FAMILIES:
  if fam=="vital":continue
  var id:="BANK_"+fam.to_upper();var effects:Array=Recipes.effects(SAMPLES[fam]);assert(Bank.family(effects)==fam,str([fam,effects,Bank.family(effects)]));assert(p.create_consumable(id,"drink",effects,p.first_free_slot()));ids.append(id)
 assert(ids.size()==13 and w.contact_shadows_enabled)
 var renderer:Node3D=w.contact_shadow_renderer
 assert(renderer.physical_profile==4 and is_instance_valid(renderer.physical_renderer))
 for id in ids:
  var row:Dictionary=p.records[id];validate_model(row.model);assert(row.body is RigidBody3D and row.body.freeze and row.collider.shape.size.is_finite() and game.hud.hud.pocket_art(id)!=null)
  assert(not renderer.physical_renderer.metrics.has("item:"+id))
  if row.kind=="food":assert(row.effects.is_empty() and row.portions==1 and p.valid_food_size(row.size))
 # Actual gameplay-size objects placed on verified terrain using existing
 # factory + floor placement; no art panel faking object sizes.
 for b in game.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 var placed:=0;var pixel_index:=0
 for id in ids:
  var row:Dictionary=p.records[id];var at:=Vector3.INF
  while pixel_index<54 and not at.is_finite():
   var pixel:=Vector2(440+86*(pixel_index%7),300+78*(pixel_index/7));pixel_index+=1
   var surface:=Stage.ground_point(pixel);surface.y=w.stage.height_at(Vector2(surface.x,surface.z),-4.)
   if not w.stage.is_walkable(surface) or w.stage.in_water(surface):continue
   var beside:Vector3=surface+Vector3.BACK*.60;beside.y=w.stage.height_at(Vector2(beside.x,beside.z),-4.)
   if not w.stage.is_walkable(beside):continue
   w.player.position=beside+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(5)
   at=p._floor_anchor(row,surface)
  assert(at.is_finite(),str([id,pixel_index,placed]));p._place(row,at);placed+=1;await frames(2)
 p._sync();w.player.position=Stage.ground_point(Vector2(640,515))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(40);assert(placed==13)
 for id in ids:assert(not p.records[id].body.freeze and p.records[id].body.visible and p.records[id].slot==-1)
 # Each model is an actual physical custody record, not painted gallery art.
 await frames(Engine.physics_ticks_per_second)
 for id in ids:
  var key:="item:"+id;assert(renderer.physical_renderer.metrics.has(key),str([id,renderer.physical_renderer.metrics.keys()]))
  assert(renderer.physical_renderer.metrics[key].meshes>0 and renderer.physical_renderer.metrics[key].fade>.5)
 await shot("11-all-actual-geometry-food-potions")
 # Legacy 04 remains selectable for a faithful comparator.
 renderer.set_physical_profile(0);await frames(4)
 for id in ids:
  var key:="item:"+id;var row:Dictionary=p.records[id]
  if not renderer.entries.has(key) or not renderer.entries[key].visible or not renderer.metrics.has(key):
   push_error("Physical bank item lacks a ground shadow: "+str([id,row.body.global_position,row.collider.shape.size,renderer.metrics.get(key,{})]))
   quit(1);return
  assert(renderer.metrics[key].radius.length()>.035 and renderer.metrics[key].fade>.5)
  var half:Vector3=row.collider.shape.size*.5
  var bounds:AABB=row.collider.global_transform*AABB(-half,half*2.)
  var old_radius:=Vector2(bounds.size.x,bounds.size.z)*.65+Vector2.ONE*.05
  assert(renderer.metrics[key].radius.length()<old_radius.length()*.91,str([id,renderer.metrics[key].radius,old_radius]))
  var shadow_strength:float=renderer.entries[key].material_override.get_shader_parameter("strength")
  assert(shadow_strength<=.44*.78+.002,str([id,shadow_strength]))
 await shot("12-04-all-physical-food-and-potions")
 # The pollen visual does not carry a registered physics identity yet. It
 # must not fabricate a ground mark, custody or an ingestion rule.
 assert(not p.records.has("POLLEN"))
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS SHADOW BANK: all 13 real ground food and potion bodies cast actual geometry by default and retain lighter smaller legacy 04 comparator; parked pockets do not; pollen remains art-only")
 quit()
