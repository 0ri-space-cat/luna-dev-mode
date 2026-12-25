extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Lake=preload("res://scripts/meadows/meadow_duplication_lake.gd")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
var w: Node
var born:={}
var exits:={}
var phases:={}
func _initialize()->void:call_deferred("_test")
func frames(n:int)->void:
	for i in n:await physics_frame
	await process_frame
func point(body:Node,p:Vector2)->void:
	body.position=p
	body.location_id=w._entity_location(p)
	body.motion.reset_on_surface(p,0.0)
	body.velocity=Vector2.ZERO
	body._sync_projection()
func _test()->void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Scene.instantiate()
	root.add_child(w)
	current_scene=w
	await frames(8)
	var lake: Lake=w.duplication_lake
	lake.clone_behavior_event.connect(func(id,phase):
		var body:Node=w.entities.get_entity(id)
		if is_instance_valid(body):
			if not born.has(id):born[id]=body.position
			if phase=="DEPARTED":exits[id]=body.position
		phases[phase]=true)
	point(w.actor,Geometry.MEADOW_GATE-Vector2(45,0))
	var e:=InputEventKey.new()
	e.keycode=KEY_E
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)
	await frames(12)
	assert(lake.inside())
	var contact:=Geometry.deep_contact(Geometry.ART.position.x+650)
	point(w.actor,contact)
	var max_live:=0
	var max_dry:=0
	var headings:={}
	var speeds:={}
	var dwell:={}
	var prior_birth:=0
	var last_birth:=-10000
	var proof:Dictionary={}
	for frame in 3300:
		await physics_frame
		if frame%30==0 and not Geometry.wet(w.actor.position):point(w.actor,contact)
		if lake.clone_serial>prior_birth:
			assert(lake.clone_serial==prior_birth+1 and frame-last_birth>=298,"one continuous source keeps the 5-second cooldown")
			prior_birth=lake.clone_serial
			last_birth=frame
		var count:=0
		var dry:=0
		for id in w.entities.list_ids():
			if not Lake.is_clone_id(id):continue
			var b:Node=w.entities.get_entity(id)
			assert(b.get_parameter("ai_enabled") and not b.accepts_player_input())
			assert(is_equal_approx(float(b.get_parameter("speed")),float(w.actor.get_parameter("speed"))),"choreography must not overwrite MOVE_SPEED")
			count+=1
			if lake.birth_egress.has(id):
				assert(not lake.touching.has(id) and lake.copy_body(b,b.position)==null,"newborns are sterile until dry")
			else:dry+=1
			if not lake.birth_egress.has(id) and frame%15==0 and b.velocity.length()>20.0:
				var d:Vector2=b.velocity.normalized()
				if absf(d.x)>absf(d.y):headings["left" if d.x<0 else "right"]=true
				else:headings["up" if d.y<0 else "down"]=true
				speeds[roundi(b.velocity.length()/20.0)]=true
			if lake.clone_acts.has(id):dwell[id]=float(lake.clone_acts[id].age)
		max_live=maxi(count,max_live)
		max_dry=maxi(dry,max_dry)
		assert(count<=Lake.MAX_LUNA_COPIES and lake.lake_density()<=Lake.LAKE_DENSITY_BUDGET+.01)
		if dry>=7 and proof.is_empty():proof=JSON.parse_string(JSON.stringify(Profile.make(w)))
		if dry>=7 and headings.has("left") and headings.has("right") and headings.has("down") and speeds.size()>=4 and phases.has("LOOK") and not proof.is_empty():break
	print("LAKE CROWD: peak=",max_live," dry peak=",max_dry," births=",born.size()," directions=",headings," speed bands=",speeds," phases=",phases," dwell=",dwell)
	assert(max_live>=7 and max_dry>=7,"one ordinary continuous source produces seven fully emerged copies without hacks")
	assert(headings.has("left") and headings.has("right") and headings.has("down") and speeds.size()>=4 and phases.has("LOOK"),"actual dry movements exhibit diverse pacing, heading, hesitation")
	for p in born.values():assert(Geometry.depth_at(p)>=Geometry.BIRTH_MIN_DEPTH-.01,"births originate deep, never in the shallows")
	assert(not proof.is_empty())
	var fresh:Node=Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(proof),"save a natural autonomous crowd and restore its decided gait")
	for id in proof.duplication_lake.clone_acts:
		assert(fresh.duplication_lake.clone_acts[id]==proof.duplication_lake.clone_acts[id],"saved goals and decision counters preserved")
	var tracked: String=proof.duplication_lake.clone_acts.keys()[0]
	var prior_age: float=fresh.duplication_lake.clone_acts[tracked].age
	await frames(24)
	assert(fresh.duplication_lake.clone_acts.has(tracked) and fresh.duplication_lake.clone_acts[tracked].age>prior_age,"restored independent action really resumes")
	fresh.free()
	w.cam.make_current()
	point(w.actor,Geometry.ENTRY+Vector2(0,35))
	var last_serial:int=lake.clone_serial
	for frame in 4800:
		await physics_frame
		if lake.clone_acts.is_empty():break
	assert(lake.clone_serial==last_serial and lake.clone_acts.is_empty(),"existing crowd eventually leaves actual exit, with no new births")
	for p in exits.values():assert(p.distance_to(Geometry.CAVE_GATE)<23.01)
	print("MEADOWS LAKE CROWD OK: ",max_live," simultaneous clones, ",born.size()," births, ",exits.size()," real gate departures, independent resumed decisions")
	quit()
