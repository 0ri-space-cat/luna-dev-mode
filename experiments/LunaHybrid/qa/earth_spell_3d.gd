extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var earth:Node
var fox:RigidBody3D
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func motion(at:Vector2):
	var e:=InputEventMouseMotion.new();e.position=at;root.push_input(e,true)
func button(at:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func prep(at:Vector3):
	fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",false)
	fox.global_position=at;fox.linear_velocity=Vector3.ZERO;await frames(ceili(.24*hz));assert(fox.grounded)
func select_earth_fixture():
	# Earth is a real starter slot; actual clicks/mana/rays use F5.
	g.select_tool("wand");g.select_spell(13);assert(g.spell==13);g.mana=100.;g.cooldowns.clear()
func aim(point:Vector3)->Vector2:
	var s:Vector2=w.camera.unproject_position(point)
	motion(s);key(KEY_SHIFT,true);await frames(ceili(.32*hz))
	return s
func end_aim(at:Vector2):button(at,false);key(KEY_SHIFT,false)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_EARTH_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;earth=g.earth_spell
	for b in g.foxes.values():
		if b.species=="fox":fox=b
		else:b.capture()
	w.player.global_position=preload("res://world/hybrid_stage.gd").ground_point(Vector2(640,350))+Vector3.UP*.1
	w.player.velocity=Vector3.ZERO;await frames(12)
	var origin:Vector3=w.player.global_position
	await prep(origin+Vector3(1.38,-.07,-.60))
	select_earth_fixture();var at:Vector2=await aim(fox.global_position+Vector3.UP*.43)
	var hp:int=fox.hp;var mana:float=g.mana;var releases:int=g.releases
	button(at,true);button(at,false)
	for i in hz:
		await physics_frame
		if g.releases==releases+1 and earth.shots.size()==1:break
	assert(g.releases==releases+1 and earth.shots.size()==1,str([g.releases,releases,earth.shots.size(),g.pending_spell]))
	assert(g.mana<mana);await shot("01-airborne-stone")
	key(KEY_SHIFT,false);await frames(ceili(.70*hz))
	print("earth short ",hp," -> ",fox.hp," target ",earth.last_target)
	assert(fox.hp==hp-8 and earth.last_target==fox.entity_id and earth.shots.is_empty())
	# Long ground growth: actual endpoint, a genuine upward terrain hit,
	# and a collidable boulder that later disappears without leaving walls.
	fox.capture();select_earth_fixture();var floor:Vector3=g.floor_point(origin+Vector3(-1.3,0.,.65))
	assert(floor.is_finite())
	at=await aim(floor);button(at,true);await frames(ceili(.65*hz))
	print("earth ground aim ",g.spell_aim(at)," rocks ",earth.rocks.size())
	assert(g.cast_channel and not earth.rocks.is_empty())
	var rock:Dictionary=earth.rocks[0];assert(rock.body is StaticBody3D and rock.collider.shape is ConvexPolygonShape3D and not rock.collider.disabled)
	assert(rock.colliders.size()==4 and rock.parts.size()==4)
	for part in rock.colliders.size():assert(rock.colliders[part].shape.points==earth._scaled_points(rock.parts[part],rock.growth))
	var query:=PhysicsRayQueryParameters3D.create(rock.position+Vector3.UP*2.,rock.position,1|8)
	var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(query)
	assert(hit.collider==rock.body and hit.position.y>rock.position.y+.10)
	await shot("02-rising-rock")
	end_aim(at);await frames(ceili(3.35*hz));assert(earth.rocks.is_empty())
	# Target remains one original actor, now with actual solid shell and
	# authoritative independent state. It cannot be copied or moved inside.
	assert(fox.release_at(origin+Vector3(1.3,0.,-.65)));await frames(8)
	select_earth_fixture();at=await aim(fox.global_position+Vector3.UP*.42);button(at,true);await frames(ceili(.65*hz))
	print("earth prison count ",earth.prisons.size()," fox frozen ",fox.earth_encased)
	assert(earth.prisons.has(fox.entity_id) and fox.earth_encased and fox.freeze)
	var id:String=fox.entity_id;var rid:RID=fox.get_rid();var pos:Vector3=fox.global_position
	assert(not fox.apply_changes({"size":1.8}) and not g._near(fox))
	fox.capture();assert(not fox.stored)
	var old_count:int=g.foxes.size();g.copy_entity(id);assert(g.foxes.size()==old_count)
	var prison:Dictionary=earth.prisons[id]
	assert(prison.body is StaticBody3D and prison.collider.shape is ConvexPolygonShape3D)
	assert(prison.colliders.size()==4 and prison.parts.size()==4)
	for part in prison.colliders.size():assert(prison.colliders[part].shape.points==prison.parts[part])
	query=PhysicsRayQueryParameters3D.create(prison.body.global_position+Vector3.UP*2.,prison.body.global_position,1|8)
	hit=w.get_world_3d().direct_space_state.intersect_ray(query)
	assert(hit.collider==prison.body)
	await shot("03-stone-prison")
	end_aim(at);await frames(ceili(.4*hz));assert(fox.global_position.distance_to(pos)<.02 and fox.freeze)
	await frames(ceili(3.0*hz));assert(earth.prisons.is_empty() and not fox.earth_encased and not fox.freeze and fox.entity_id==id and fox.get_rid()==rid and g.foxes.get(id)==fox)
	assert(not earth.active());await shot("04-released-same-fox")
	var rock_count:int=earth.rocks.size();earth.channel(origin+Vector3.UP,Vector3.UP,origin+Vector3.UP*4.,{},.03,true)
	assert(earth.rocks.size()==rock_count);earth.stop_channel()
	print("PASS actual F5 Earth input short contact and HP, long real growing collision / prison / same ID release, air no growth ",hz);quit()
