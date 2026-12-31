extends "res://qa/direct_hack_3d.gd"
# Time-resolved native proof of the actual editor and real material lease.
var reel:=""
var reel_index:=0
func shown_materials(b:Node3D)->Array[ShaderMaterial]:
 var model:Node3D=g.direct_hack.feedback.model_for(b)
 var out:Array[ShaderMaterial]=[]
 for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if mesh.material_override is ShaderMaterial and mesh.material_override not in out:out.append(mesh.material_override)
 return out
func param_f(m:ShaderMaterial,id:String)->float:
 var v:Variant=m.get_shader_parameter(id)
 return float(v) if v is float or v is int else 0.
func outline_on(b:Node3D)->bool:
 for mat:ShaderMaterial in shown_materials(b):
  var row:Material=mat
  while is_instance_valid(row):
   if row is ShaderMaterial and row.shader.resource_path in g.direct_hack.OUTLINES and param_f(row,"hack_highlight")>.5:return true
   row=row.next_pass
 return false
func paint_on(b:Node3D)->bool:
 for mat:ShaderMaterial in shown_materials(b):
  if mat.shader.resource_path in g.direct_hack.feedback.PAINTS and param_f(mat,"wand_glitch_wash")>.1:return true
 return false
func grab_reel(n:int):
 if reel.is_empty() or DisplayServer.get_name()=="headless":
  await frames(n);return
 DirAccess.make_dir_recursive_absolute(reel)
 for i in n:
  await RenderingServer.frame_post_draw
  assert(root.get_texture().get_image().save_png(reel.path_join("%04d.png"%reel_index))==OK)
  reel_index+=1
  await process_frame
func check_clean(fx:Node,body:Node3D):
 assert(fx.ghost_rows.is_empty() and fx.paint_mats.is_empty() and fx.active_cel==-1 and not paint_on(body))
 for mat:ShaderMaterial in shown_materials(body):
  var row:Material=mat
  var guard:=0
  while is_instance_valid(row) and guard<16:
   assert(not row is ShaderMaterial or row.shader.resource_path!="res://rendering/wand_glitch_ghost_3d.gdshader")
   row=row.next_pass;guard+=1
 assert(fx.pane==null or not fx.active())
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_HACK_FEEDBACK_PROOF");reel=OS.get_environment("LUNA_HACK_FEEDBACK_REEL")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 var d:Node=g.direct_hack;var fx:Node=d.feedback
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var fox:RigidBody3D=g.foxes["MEADOWS_FOX"];var turtle:RigidBody3D
 for b in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.capture()
  if b.species=="turtle":turtle=b
 await frames(hz/2)
 await move_fox(fox,w.player.global_position+Vector3.RIGHT*.85)
 await move_fox(turtle,w.player.global_position+Vector3.LEFT*.85)
 var other:RigidBody3D=g.spawn_fox(w.player.global_position+Vector3(-1.65,0.,-.8),{"ai_enabled":false})
 assert(is_instance_valid(other) and other!=fox);await frames(3)
 face(Vector3.RIGHT);motion(target(fox));await frames(3)
 assert(not fx.active() and not outline_on(fox) and not outline_on(turtle) and not outline_on(other) and not paint_on(fox))
 await screenshot("01-before-hack")
 click(target(fox));await frames(2)
 assert(not ui.editor.visible and not fx.active() and not outline_on(fox))
 face(Vector3.RIGHT);tap(KEY_E);await frames(3)
 assert(d.pending.get("id","")==fox.entity_id and outline_on(fox) and not outline_on(turtle) and not outline_on(other) and not fx.active())
 await screenshot("02-rainbow-A")
 await frames(ceili(hz*.65));await screenshot("03-rainbow-B")
 assert(outline_on(fox) and not paint_on(fox) and not paint_on(turtle) and not paint_on(other))
 # Record the actual 2.5s windup/instant editor and chromatic pass.
 await grab_reel(ceili(hz*1.40))
 for i in hz:
  if ui.editor.visible:break
  await grab_reel(1)
 assert(ui.editor.visible and ui.editor.id==fox.entity_id and fx.active() and fx.target==fox and fx.bursts==1,str([fx.editor_id,fx.bursts,d.pending]))
 assert(fx.active_cel>=0 and not fx.ghost_rows.is_empty() and paint_on(fox) and not paint_on(turtle) and not paint_on(other) and outline_on(fox) and not outline_on(other))
 var identity:RID=fox.get_rid();var pos:Vector3=fox.global_position;var shade:Color=fox.paint_color;var health:int=fox.hp
 await screenshot("04-real-glitch")
 await grab_reel(ceili(hz*.5))
 assert(fox.get_rid()==identity and fox.global_position.distance_to(pos)<.04 and fox.paint_color==shade and fox.hp==health)
 check_clean(fx,fox)
 assert(fx.active() and outline_on(fox) and not outline_on(turtle))
 await screenshot("05-editor-rainbow")
 # Real ordinary editor remains open; an isolated periodic pulse follows
 # the same live subject again, without ever altering unrelated turtle.
 var prev_bursts:int=fx.bursts
 for i in hz*5:
  if fx.bursts>prev_bursts:break
  await physics_frame
 assert(fx.bursts>prev_bursts and fx.target==fox and not paint_on(turtle))
 # Closing during the actual burst restores the Material.next_pass chain.
 assert(not fx.ghost_rows.is_empty());ui.close_hack();await frames(3)
 assert(not ui.editor.visible and not fx.active() and not outline_on(fox));check_clean(fx,fox)
 await screenshot("06-after-close")
 fox.capture();turtle.capture();other.capture();await frames(3)
 # Unlock via real close cursor position and E, not a bypass fixture.
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.7,0.));await frames(3);tap(KEY_E);await frames(ceili(hz*2.6))
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR" and fx.active() and fx.target==null and fx.pane!=null and not d.flags.HACK_VIA_CURSOR)
 await toggle_field("HACK_VIA_CURSOR");await save();assert(d.flags.HACK_VIA_CURSOR)
 # Remote hover is already rainbow, actual click opens without another
 # timer; editor burst is an independent cyan-magenta visual lease.
 await move_fox(fox,w.player.global_position+Vector3.LEFT*3.)
 assert(not g.ordinary_hack_reachable(fox))
 var point:=target(fox);motion(point);await frames(3)
 assert(outline_on(fox) and not paint_on(fox) and not fx.active())
 await screenshot("07-remote-rainbow")
 click(point);await frames(2)
 assert(ui.editor.visible and fx.active() and fx.target==fox and paint_on(fox) and d.body_lease_valid(fox))
 await screenshot("08-remote-glitch")
 ui.close_hack();await frames(3)
 check_clean(fx,fox)
 # Close and authority loss while active; no stale shader pass survives.
 motion(point);click(point);await frames(2);assert(paint_on(fox))
 var token:String=g.wands.hack_wand_token()
 g.wands.modes[token]="PLAYFUL";await frames(3)
 assert(not fx.active() and not paint_on(fox) and not outline_on(fox));check_clean(fx,fox)
 ui.close_hack();g.wands.modes[token]="DEVELOPER";fox.capture();await frames(3)
 # Deliberate self-hack: first three totally secret, second movement only,
 # then actual Luna and not her held wand gets the live visual lease.
 motion(Vector2(1100,500));face(Vector3.RIGHT);key(KEY_E,true);await frames(ceili(hz*2.8))
 assert(not fx.active() and not outline_on(w.player) and not paint_on(w.player))
 await frames(ceili(hz*2.9));assert(not fx.active() and not paint_on(w.player))
 await frames(ceili(hz*.4));assert(ui.editor.visible and ui.editor.id=="LUNA" and fx.target==w.player and paint_on(w.player))
 var held:Node3D=g.held_mesh
 if is_instance_valid(held):
  for m:MeshInstance3D in held.find_children("*","MeshInstance3D",true,false):
   if m.material_override is ShaderMaterial and m.material_override.shader.resource_path in fx.PAINTS:assert(param_f(m.material_override,"wand_glitch_wash")==0.)
 await screenshot("09-self-real-glitch")
 key(KEY_E,false);ui.close_hack();await frames(3)
 check_clean(fx,w.player)
 # Existing color rain is an actual effect on the same living body, from
 # the actual remote UI; the hack shader lease must not affect its palette.
 await move_fox(fox,w.player.global_position+Vector3.RIGHT*.85)
 g.select_tool("remote");await frames(3);var rain_target:=target(fox)
 click(rain_target);await frames(3);assert(ui.remote.visible)
 var center:Vector2=ui.remote.hue_wheel.get_global_rect().get_center()
 var radius:float=minf(ui.remote.hue_wheel.size.x,ui.remote.hue_wheel.size.y)*.425
 click(center+Vector2.from_angle(-PI*.5+TAU*.66)*radius);await frames(3)
 var old:Color=fox.paint_color;click(ui.remote.submit.get_global_rect().get_center());await frames(3)
 var rain:Node
 for child:Node in g.get_children():
  if child.get_script()!=null and child.get_script().resource_path=="res://mechanics/color_rain.gd":rain=child;break
 assert(is_instance_valid(rain) and rain.target==fox and not ui.remote.visible and not paint_on(fox))
 await frames(ceili(hz*.3));assert(fox.color_progress>0. and fox.color_progress<1.)
 await screenshot("10-color-rain")
 if not reel.is_empty():reel+="-rain";reel_index=0
 await grab_reel(ceili(hz*.8));await frames(hz/2)
 assert(fox.color_progress>=1. and fox.paint_color!=old and fox.get_rid()==identity)
 await screenshot("11-real-repaint")
 print("PASS genuine rainbow input scopes, original-pose chromatic burst, repeated lease, restore exact material chains, real cursor and self, no passive secret, no third-party body leak ",hz)
 quit()
