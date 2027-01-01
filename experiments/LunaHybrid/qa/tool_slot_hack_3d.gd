extends "res://qa/direct_hack_3d.gd"
var d:Node
func hold_slot(tool:String,expected:String,first:bool):
 g.select_tool(tool);await frames(4)
 var point:Vector2=ui.hud.tool_center()
 assert(ui.hud.hit(point)=="WAND_SLOT" and d.slot_record().slot_editor==expected)
 motion(point);button(point,true);await frames(ceili(hz*(5.7 if first else 2.7)))
 assert(not ui.editor.visible and d.pending.get("id","")=="WAND_SLOT" and d.pending.slot_tool==tool,str([tool,d.pending]))
 await frames(ceili(hz*.45));assert(ui.editor.visible and ui.editor.id==expected and d.slot_lease_valid(expected) and d.feedback.visual_id=="WAND_SLOT",str([tool,ui.editor.id,d.lease,d.pending]))
 button(point,false);await frames(2)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets;d=g.direct_hack
 for body:RigidBody3D in g.foxes.values():body.capture()
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 # Actual wand contact has a separate faint pulse, not a target-sized wash.
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.record.set_parameter("ai_enabled",false)
 await move_fox(fox,w.player.global_position+Vector3.RIGHT*.70);face(Vector3.RIGHT);motion(target(fox));await frames(2)
 tap(KEY_E);assert(not ui.editor.visible)
 for i in ceili(hz*1.35):
  if ui.editor.visible:break
  await frames(1)
 assert(ui.editor.visible and ui.editor.id==fox.entity_id and d.wand_pulse.active() and d.wand_pulse.model==g.held_mesh and d.wand_pulse.count==1)
 for mat:ShaderMaterial in d.wand_pulse.paints:assert(float(mat.get_shader_parameter("wand_glitch_wash"))<=.13)
 await frames(ceili(hz*.4));assert(not d.wand_pulse.active() and d.wand_pulse.rows.is_empty())
 ui.close_hack();fox.capture();await frames(hz)
 # First cursor discovery uses its actual near-Luna position, not a flag fixture.
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.7,0.));await frames(3);key(KEY_E,true);await frames(ceili(hz*6.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 await toggle_field("HACK_VIA_CURSOR");await save();assert(d.flags.HACK_VIA_CURSOR);await frames(hz)
 # The regular short tool-slot click still opens the native ring.
 click(ui.hud.tool_center());await frames(3);assert(ui.hud.wheel_open and not ui.editor.visible);tap(KEY_TAB);await frames(3);assert(not ui.hud.wheel_open)
 # Same real retained wand profile, not a new icon object.
 var identity:String=g.wands.hack_wand_token()
 await hold_slot("wand",identity,true)
 assert(d.discoveries.wand_slot and ui.editor.controls.has("SPELL_ENABLED_13"))
 var slot_id:int=int(g.wands.magic.loadouts[identity].slots[0])
 g.apply_hack(identity,{"SPELL_ENABLED_"+str(slot_id):false,"SPELL_ENABLED_13":true})
 assert(not ui.editor.visible and g.wands.magic.loadouts[identity].slots.has(13) and g.wands.can_cast_profile_spell(13));await frames(hz)
 # A profile editor may enable Phantom on the retained original, no
 # unrelated second physical wand required; actual cast and cleanup.
 await hold_slot("wand",identity,false)
 g.apply_hack(identity,{"SPELL_ENABLED_13":false,"SPELL_ENABLED_9":true})
 g.select_spell(9);await frames(3)
 assert(not g.wands.duplicate_exists and g.phantom_wand.authorized())
 motion(ui.hud.tool_center());key(KEY_SHIFT,true);await frames(1);tap(KEY_Q);key(KEY_SHIFT,false);await frames(2)
 assert(g.phantom_wand.active());tap(KEY_ESCAPE);await frames(3);assert(not g.phantom_wand.active())
 await frames(hz)
 # Real carried tools retain their own existing parameters.
 await hold_slot("compass","GRAVITY_COMPASS",false)
 g.apply_hack("GRAVITY_COMPASS",{"AFFECTS_LUNA":false});assert(not g.gravity_groups.AFFECTS_LUNA and not ui.editor.visible);await frames(hz)
 await hold_slot("hourglass","HOURGLASS",false)
 g.apply_hack("HOURGLASS",{"AFFECTS_LUNA":false});assert(not g.world_clock.affects_luna and not ui.editor.visible);await frames(hz)
 await hold_slot("gravity-gun","GRAVITY_GUN",false)
 g.apply_hack("GRAVITY_GUN",{"REVERSE_PULL_THRESHOLD":2.4});assert(is_equal_approx(g.reverse_pull_threshold,2.4) and not ui.editor.visible);await frames(hz)
 await hold_slot("camera","CAMERA",false)
 g.apply_hack("CAMERA",{"CAMERA_MODE":"LOCKED"});assert(g.camera_runtime.mode=="LOCKED" and not ui.editor.visible);assert(g.camera_runtime.configure("FOLLOW",""));await frames(hz)
 await hold_slot("luna-door",g.door_runtime.ROOT,false)
 g.apply_hack(g.door_runtime.ROOT,{"TARGET_LOCATION":"DUPLICATION_LAKE"});assert(g.door_runtime.target=="DUPLICATION_LAKE" and g.door_runtime.root_row.is_empty() and not ui.editor.visible)
 # Forged commit without the exact real slot lease does nothing.
 g.apply_hack(g.door_runtime.ROOT,{"TARGET_LOCATION":"MEADOWS"});assert(g.door_runtime.target=="DUPLICATION_LAKE")
 print("PASS real contained tool slot editors, independent cursor scope, same carried identity, normal ring click, actual wand pulse, all six live schemas ",hz)
 quit()
