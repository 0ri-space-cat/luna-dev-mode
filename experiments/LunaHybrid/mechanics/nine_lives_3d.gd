extends RefCounted
## Lethal contact only. The same physical carrier retreats, then recovers
## on its local simulation clock. No death counter or duplicate body.
const Puff=preload("res://mechanics/physical_drop_puff_3d.gd")
const DURATION:=4.
var remaining:=0.
var flee:=0.
var credit:=0.
static var cry:AudioStreamWAV

func recovering()->bool:return remaining>0.
func busy()->bool:return recovering() or flee>0.

func scare(body:RigidBody3D):
	body.record.set_parameter("luna_relation","AFRAID")
	body.voluntary_nap_remaining=0.
	body.sleeping=false
	flee=2.

func _safe_point(game:Node,body:RigidBody3D)->Vector3:
	var origin:=body.global_position
	var away:Vector3=origin-game.world.player.global_position
	away.y=0.
	if away.length_squared()<.001:away=Vector3.RIGHT
	var query:=PhysicsRayQueryParameters3D.create(origin+Vector3.UP*.3,origin,1|8)
	query.exclude=[body.get_rid()]
	for radius in [1.85,1.15,.72]:
		for step in [0,1,-1,2,-2,3,-3,4,-4,5,-5,6]:
			var p:Vector3=game.floor_point(origin+away.normalized().rotated(Vector3.UP,step*PI/6.)*radius)
			if not p.is_finite() or (p.x>20.)!=(origin.x>20.) or game.world.stage.in_water(p):continue
			p.y+=.045
			if not body.can_place(p,body.size_current):continue
			query.to=p+Vector3.UP*.3
			if body.get_world_3d().direct_space_state.intersect_ray(query).is_empty():return p
	return Vector3.INF

func rescue(body:RigidBody3D)->bool:
	var game:=body.get_parent()
	if not is_instance_valid(game) or not ("module_bank" in game) or not game.module_bank.protected_by_nine_lives(body):return false
	# Collapse simultaneous contacts. Never wrench a held, riding or
	# immobilised body out of another subsystem's physical custody.
	body.burned=0.
	if remaining>DURATION-.3:return true
	var point:=Vector3.INF
	if not (body.held or body.hand_carried or body.mounted or body.earth_encased or body.in_stasis() or body.portal_pending() or body.has_meta("water_bubble") or body.has_meta("alchemy_rooted") or body.has_meta("flora_rooted")):
		point=_safe_point(game,body)
	var puff:=Puff.new()
	puff.emit_for(game.world,body,.95*body.size_current)
	puff.global_position.y+=.24*body.size_current
	if body.species=="cat":_mew(puff.global_position,game.world)
	body.hp=1
	body.record.set_parameter("health",1)
	body.local_history_epoch+=1
	remaining=DURATION
	flee=1.2
	credit=0.
	if point.is_finite():body.relocate_local(point)
	return true

func tick(body:RigidBody3D,dt:float):
	flee=maxf(0.,flee-dt)
	if not recovering():return
	if body.hp<=0 or not body.record.get_parameter("alive"):
		remaining=0.
		return
	var missing:int=int(body.get_parameter("max_health"))-body.hp
	if missing>0:
		credit+=dt*(int(body.get_parameter("max_health"))-1)/DURATION
		var amount:=missing if dt>=remaining else floori(credit)
		if amount>0:
			body.heal_body(amount)
			credit-=amount
	remaining=maxf(0.,remaining-dt)

# Short voiced startled squeak, with a rising vowel and a falling tail.
func _mew(at:Vector3,world:Node3D):
	if cry==null:
		cry=AudioStreamWAV.new()
		cry.format=AudioStreamWAV.FORMAT_16_BITS
		cry.mix_rate=22050
		var samples:=PackedByteArray()
		var count:=int(.34*cry.mix_rate)
		samples.resize(count*2)
		var phase:=0.
		for i in count:
			var t:=float(i)/count
			var hz:=520.+370.*sin(pow(t,.65)*PI)-160.*t
			phase+=TAU*hz/cry.mix_rate
			var tone:=sin(phase)+(.25+.26*sin(t*PI))*sin(phase*2.)+.14*sin(phase*3.)
			samples.encode_s16(i*2,int(10500.*tone*smoothstep(0.,.09,t)*(1.-smoothstep(.48,1.,t))))
		cry.data=samples
	var voice:=AudioStreamPlayer3D.new()
	world.add_child(voice)
	voice.global_position=at
	voice.stream=cry
	voice.finished.connect(voice.queue_free)
	voice.play()
