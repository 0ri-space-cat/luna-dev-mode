extends SceneTree
const Scene=preload("res://meadow.tscn")
const Recipes=preload("res://mechanics/alchemy_recipes_3d.gd")
var w:Node;var g:Node;var a:Node;var hz:=30
func _initialize():call_deferred("run")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func run():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;a=g.alchemy
	assert(Recipes.ELEMENTS.size()==15 and Recipes.RECIPES.size()==64 and Recipes.NAMES.size()==64)
	assert(Recipes.resolve(["Cryo","Geo"])=="ALC-R46" and Recipes.resolve(["Geo","Cryo"])=="ALC-R46")
	assert(Recipes.resolve(["Hydro","Limbo"])=="" and Recipes.resolve(["Geo","Geo"])=="" and Recipes.effects("ALC-R46").is_empty())
	assert(not a.supports_dose([]) and a.supports_dose([{"id":"MORI"}]) and not a.apply_dose([{"id":"MORI"}]) and not a.supports_dose([{"id":"HEAL","value":101}]))
	var health:float=g.health;g.health=40.
	assert(a.apply_dose(Recipes.effects("ALC-R12")));assert(g.health==65.)
	await frames(hz+2);assert(g.health>=66. and g.health<=67.)
	assert(a.apply_dose(Recipes.effects("ALC-R09")));var after:float=g.health
	await frames(hz+2);assert(g.health==after)
	var initial_mass:float=w.physical_size
	assert(a.apply_dose(Recipes.effects("ALC-R43")));await frames(hz)
	assert(absf(w.physical_size-.55)<.02)
	var roof:=StaticBody3D.new();roof.collision_layer=1;w.add_child(roof)
	var roof_col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.58,.14,.58);roof_col.shape=box;roof.add_child(roof_col);roof.global_position=w.player.global_position+Vector3.UP*.77;await frames(2)
	assert(a.apply_dose(Recipes.effects("ALC-R09")));await frames(10)
	assert(w.physical_size<.60 and a.state.has(w.player.get_instance_id()))
	roof.free();await frames(hz)
	assert(absf(w.physical_size-initial_mass)<.02)
	assert(a.apply_dose(Recipes.effects("ALC-R44")));await frames(hz)
	assert(w.physical_size>1.45)
	assert(a.apply_dose(Recipes.effects("ALC-R09")));await frames(hz)
	assert(absf(w.physical_size-initial_mass)<.02)
	assert(a.apply_dose(Recipes.effects("ALC-R11")));await frames(hz);assert(w.physical_size<.60 or w.physical_size>1.45)
	assert(a.apply_dose(Recipes.effects("ALC-R09")));await frames(hz);assert(absf(w.physical_size-initial_mass)<.02)
	# One directional physical gust, not damage or a sustained fake stream.
	var b:RigidBody3D=g.foxes.values()[0];b.apply_changes({"ai_enabled":false})
	b.global_position=w.player.global_position+Vector3.RIGHT*.90;b.linear_velocity=Vector3.ZERO;await frames(2)
	var hp:int=b.hp;w.girl.rotation.y=PI/2.
	assert(a.apply_dose(Recipes.effects("ALC-R04")));await frames(1);assert(b.entity_id in a.last_contacts and b.linear_velocity.x>0. and b.hp==hp,str([b.entity_id,a.last_contacts,b.linear_velocity,b.hp,hp,b.global_position,w.player.global_position]))
	# The original lab's actual E contextual route opens the exact 15-rune panel and pauses world.
	g.select_tool("mia-lab");await frames(2)
	var event:=InputEventKey.new();event.physical_keycode=KEY_E;event.keycode=KEY_E;event.pressed=true;root.push_input(event,true)
	await process_frame;assert(a.active() and paused and a.panel._runes.size()==15 and a.panel._slots.size()==3)
	a.dismiss();await process_frame;assert(not paused and not a.active())
	g.health=health
	print("PASS real F5 64 canonical formulas, healing/regen, clear, physical size & restore, directional gust, original lab E entry ",hz)
	quit()
