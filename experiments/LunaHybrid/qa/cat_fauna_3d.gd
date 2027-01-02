extends "res://qa/direct_hack_3d.gd"
const Cat=preload("res://cat/sdf_cat.gd")
const Fox=preload("res://mechanics/fox_body.gd")
const Catalog=preload("res://mechanics/catalog_runtime_3d.gd")
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CAT_FAUNA_PROOF")
 w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 # Actual Meadow spawned the ordinary cat, not an isolated art dummy.
 var cat:RigidBody3D;var fox:RigidBody3D;var axo:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.record.set_parameter("behavior_mode","IDLE")
  if b.species=="cat":cat=b
  if b.species=="fox":fox=b
  if b.species=="axolotl":axo=b
  b.capture()
 await frames(hz/5)
 assert(is_instance_valid(cat) and cat is Fox and cat.model is Cat and cat.record.category=="cat" and g.module_bank.protected_by_nine_lives(cat))
 assert(g.profile_authored_fauna.get(cat.entity_id)=="cat" and Catalog.FORMS.has("cat"))
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 await move_fox(cat,w.player.global_position+Vector3.RIGHT*.85)
 await move_fox(fox,w.player.global_position+Vector3.LEFT*1.1)
 await move_fox(axo,w.player.global_position+Vector3(-.2,0.,-1.0))
 cat.model.rotation.y=.3;fox.model.rotation.y=.3;axo.model.rotation.y=.3
 assert(cat.grounded and is_equal_approx(cat.collider.shape.radius,Fox.radius_for("cat")) and cat.model.material.next_pass==cat.model.outline)
 var rid:RID=cat.get_rid();var model:Node3D=cat.model
 var mesh:Mesh=model.model.mesh
 var schema:Dictionary=cat.target_schema();assert(schema.title=="Котик" and schema.can_copy and not schema.can_delete and not schema.tabs["Общее"].any(func(row):return row.id=="rideable"))
 await screenshot("01-cat-with-approved-fox-and-axolotl")
 face(Vector3.RIGHT);motion(target(cat));await frames(3);tap(KEY_E)
 assert(g.direct_hack.pending.get("id","")==cat.entity_id)
 for i in ceili(hz*1.3):
  if ui.editor.visible:break
  await frames(1)
 assert(ui.editor.visible and ui.editor.id==cat.entity_id and g.direct_hack.body_lease_valid(cat))
 assert(g.direct_hack.feedback.paint_mats.has(model.material))
 await screenshot("02-real-cat-hack")
 g.apply_hack(cat.entity_id,{"mass":1.4,"speed":.8,"size":1.34,"ai_enabled":false})
 await frames(ceili(hz*2.0));assert(not ui.editor.visible and is_equal_approx(cat.mass,1.4) and absf(cat.size_current-1.34)<.005 and cat.get_rid()==rid and cat.model==model and cat.model.model.mesh==mesh)
 assert(absf(cat.collider.shape.radius-Fox.radius_for("cat")*1.34)<.005 and absf(cat.model.scale.x-Fox.display_scale_for("cat")*1.34)<.005)
 await screenshot("03-hacked-cat-real-size-and-mass")
 # This goes through the actual existing Remote action callback and PinkRain
 # material lease; no fake preview. Recolor only ginger pigment, preserves
 # calico pattern and approved dark stroke.
 g.remote_action("appearance_applied",{"entity_id":cat.entity_id,"hue":.55})
 await frames(ceili(hz*.65));assert(is_instance_valid(cat.rain_fx) and cat.rain_fx.rows.has(model.material) and cat.rain_fx.rows.has(model.outline))
 await screenshot("04-cat-real-color-rain")
 await frames(ceili(hz*2.5));assert(not is_instance_valid(cat.rain_fx) and cat.remote_hue>=0. and cat.model.last_fur==cat.paint_color and cat.model.material.get_shader_parameter("recolor_strength")>.99)
 await screenshot("05-cat-recolored")
 # Ordinary copy uses the same class/record, a new rigid body and a
 # shared immutable render mesh; no special power is invented.
 assert(g.ordinary_hack_reachable(cat));g.copy_entity(cat.entity_id);await frames(hz/2)
 var copy:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  if b!=cat and b.species=="cat":copy=b
 assert(is_instance_valid(copy) and copy.get_rid()!=rid and copy.record.category=="cat" and copy.record.get_components().is_empty() and copy.model.model.mesh==mesh and copy.collider.shape!=cat.collider.shape and copy.paint_color==cat.paint_color)
 assert(copy.get_meta("profile_spawn_origin")=="hack_copy" and copy.get_meta("profile_spawn_parent")==cat.entity_id)
 await screenshot("06-cat-real-copy")
 print("PASS ORDINARY CAT: authored Meadow actor, real E-hack, rigid identity, size/mass, exact coat/ink color rain, independent cat clone and shared native mesh")
 quit()
