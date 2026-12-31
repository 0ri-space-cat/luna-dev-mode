extends SceneTree
# F5 real grounded Shift+Space, ordinary physical landing, mesh-only art.
# The independent fixture selects new IDs; the integrated game adds the
# normal seven-school catalogue and four-slot selection.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var hz:=30
var proof:=""
var landed:Array[int]=[]
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func key(k:Key,down:bool):
 var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func front():
 var d:Vector3=w.camera.global_basis.z;d.y=0.;d=d.normalized()
 var e:=InputEventMouseMotion.new();e.position=w.camera.unproject_position(w.player.global_position+d*1.5+Vector3.UP*.72);root.push_input(e,true)
func shot(name:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func mesh_count(root_node:Node)->int:
 var count:=0;var stack:Array[Node]=[root_node]
 while not stack.is_empty():
  var n:Node=stack.pop_back()
  for c in n.get_children():stack.append(c)
  if n is MeshInstance3D and n.is_visible_in_tree() and is_instance_valid(n.mesh) and n.mesh.get_aabb().size.length()>.02:count+=1
 return count
func zero_groups()->bool:return get_nodes_in_group("triad_ascent_fx").is_empty() and get_nodes_in_group("triad_landing_fx").is_empty()
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_TRIAD_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.capture()
 g.select_tool("wand");w.magic_landed.connect(func(i:int,_at:Vector3,_s:float):landed.append(i))
 var baseline_y:float=w.player.global_position.y;var hbase:=0.;var duration_base:=0
 tap(KEY_SPACE)
 for n in 2*hz:
  await physics_frame
  hbase=maxf(hbase,w.player.global_position.y-baseline_y)
  if n>1 and w.player.is_on_floor():duration_base=n;break
 assert(hbase>.22 and duration_base>0 and zero_groups())
 for id in [13,14,15]:
  # Normal starter selection for Earth and Water; test fixture enables
  # Flora purely for this dedicated effect test. The separate catalogue
  # QA proves its actual lake/editor unlock without a fixture.
  if id==15:
   g.wands.magic.set_enabled(g.wands.magic.retained,0,false)
   g.wands.magic.set_enabled(g.wands.magic.retained,15,true)
  g.select_spell(id);assert(g.spell==id and g.hud.magic.selected==id)
  await frames(3)
  var hp:int=g.health;var mana:float=g.mana;var identity:int=w.player.get_instance_id()
  var count:=landed.size();var max_height:=0.;var base:float=w.player.global_position.y;var landed_frame:=0
  front();key(KEY_SHIFT,true);await frames(ceili(.58*hz));tap(KEY_SPACE)
  await frames(ceili(.13*hz))
  assert(not w.player.is_on_floor() and w.magic_jump_kind==id)
  var effects:=get_nodes_in_group("triad_ascent_fx")
  assert(effects.size()==1 and effects[0].kind==id and effects[0].drawable and mesh_count(effects[0])>=8)
  max_height=maxf(max_height,w.player.global_position.y-base)
  await shot("%d-ascent"%id)
  for n in 2*hz:
   await physics_frame
   max_height=maxf(max_height,w.player.global_position.y-base)
   if landed.size()>count:landed_frame=n+ceili(.13*hz);break
  assert(landed.size()==count+1 and landed[-1]==id and absf(max_height-hbase)<.055)
  assert(w.player.is_on_floor() and abs(landed_frame-duration_base)<=4)
  print("TRIAD ",id," jump height ",max_height," duration ",landed_frame," baseline ",hbase," ",duration_base)
  await frames(ceili(.17*hz))
  effects=get_nodes_in_group("triad_landing_fx")
  assert(effects.size()==1 and effects[0].kind==id and effects[0].drawable and mesh_count(effects[0])>=8)
  assert(get_nodes_in_group("triad_ascent_fx").is_empty())
  await shot("%d-landing"%id)
  assert(g.health==hp and is_equal_approx(g.mana,mana) and w.player.get_instance_id()==identity and w.physical_size==1. and g.projectiles.is_empty())
  key(KEY_SHIFT,false);await frames(hz);assert(zero_groups())
 # No ordinary jump effects; cancel during ascent when Shift released.
 var before:=landed.size()
 tap(KEY_SPACE);await frames(hz);assert(zero_groups() and landed.size()==before)
 key(KEY_SHIFT,true);await frames(3);tap(KEY_SPACE);await frames(ceili(.12*hz));assert(not zero_groups())
 key(KEY_SHIFT,false);await frames(3);assert(zero_groups());await frames(hz);assert(landed.size()==before)
 print("PASS F5 triad actual Shift+Space, identical jump physics, real scoped landing effects, no damage/mana/terrain changes, canceled cleanly ",hz);quit()
