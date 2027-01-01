extends Node3D
const Model = preload("res://luna/build.gd")
const Gait=preload("res://luna/gait.gd")
const Secondary=preload("res://luna/secondary_motion.gd")
const STEP = Gait.WALK_STEP
const SWING = Gait.WALK_SWING
const CYCLE_DISTANCE = STEP/(1.-SWING)
const L1 = Model.PELVIS-Model.KNEE
const L2 = Model.KNEE-Model.ANKLE

var rig: Skeleton3D
var joints: Dictionary
var wand: MeshInstance3D
var lids := []
var held_eye_amount:=0.
var nap_eye_amount:=0.
var natural_lid_index:=0
var gait:RefCounted
var secondary:RefCounted
var last_foot_targets:Dictionary={}
var down_contact_samples:Array[Dictionary]=[]
var down_contact_built:=false
static var down_contact_template:Array[Dictionary]=[]

func _ready():
	if has_node("LunaRig"):
		rig=$LunaRig
	elif ResourceLoader.exists("res://LunaRig.scn"):
		rig=load("res://LunaRig.scn").instantiate()
		add_child(rig)
	else:
		var model = Model.new()
		model.build(self)
		rig = model.skeleton
	joints={}
	for i in rig.get_bone_count():
		joints[String(rig.get_bone_name(i))]=i
	wand = rig.get_node("Wand")
	wand.hide() # Empty-handed until an actual tool action is implemented.
	for i in 6:
		lids.append(rig.get_node("Blink"+str(i)))
	gait=Gait.new(self)
	secondary=Secondary.new(self)
	pose(0.,0.,0.)
	_prepare_down_contact()

func rot(label:String,angle:float,roll:float=0.,yaw:=0.):
	rig.set_bone_pose_rotation(joints[label],Quaternion.from_euler(Vector3(angle,yaw,roll)))

func reset_motion():
	if is_instance_valid(gait):gait.reset()
	if is_instance_valid(secondary):secondary.reset()
	last_foot_targets.clear()
	if is_instance_valid(rig) and joints.has("Pelvis"):
		rot("Pelvis",0.)
		rig.set_bone_pose_position(joints.Pelvis,Vector3.UP*Model.PELVIS)

func motion_pose(phase:float,amount:float,time:float,run:float,air:float,rising:float,dt:float,velocity:Vector3,grounded:bool):
	last_foot_targets=gait.update(dt,phase,run,velocity,grounded)
	pose(phase,amount,time,run,air,rising,last_foot_targets)
	secondary.update(dt,velocity,amount,run,phase,time,air)

# Physical window slip uses the same authored skeleton and anchored feet.
# Only the torso/head counterbalance and arm openings change; no root roll,
# detached hair/hat, sprite swap or new hitbox.
func present_window_brace(impulse:Vector3):
	if impulse.length_squared()<.0001:return
	var local:Vector3=global_basis.orthonormalized().inverse()*impulse
	var lean:=Vector2(local.z,-local.x).limit_length(2.4)*.105
	var strength:=clampf(impulse.length()/2.2,0.,1.)
	var spine:Quaternion=rig.get_bone_pose_rotation(joints.Spine)
	var head:Quaternion=rig.get_bone_pose_rotation(joints.Head)
	rig.set_bone_pose_rotation(joints.Spine,spine*Quaternion.from_euler(Vector3(lean.x,0.,lean.y)))
	rig.set_bone_pose_rotation(joints.Head,head*Quaternion.from_euler(Vector3(-lean.x*.42,0.,-lean.y*.48)))
	for side:int in [-1,1]:
		var key:="ShoulderL" if side<0 else "ShoulderR"
		var shoulder:Quaternion=rig.get_bone_pose_rotation(joints[key])
		rig.set_bone_pose_rotation(joints[key],shoulder*Quaternion.from_euler(Vector3(-.12*strength,0.,.20*strength*side)))

# Samples are actual skinned vertices, not a drawn floor offset. Keep
# regular samples plus the extreme vertices from each real mesh surface.
# Each sample retains original weighted inverse-bind points. Built once
# on first fall; only the real sampled geometry is evaluated during it.
func _prepare_down_contact():
	if down_contact_built:return
	down_contact_built=true
	if not down_contact_template.is_empty():
		for row in down_contact_template:
			var mesh:Node=rig.get_node_or_null(NodePath(row.name))
			if is_instance_valid(mesh):down_contact_samples.append({"mesh":mesh,"points":row.points})
		return
	for child in rig.get_children():
		if not child is MeshInstance3D or child.skin==null or child.mesh==null or child.name=="Wand":continue
		for surface in child.mesh.get_surface_count():
			var a:Array=child.mesh.surface_get_arrays(surface)
			var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
			var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or bones.is_empty():continue
			var stride:=int(bones.size()/vertices.size())
			var indices:Dictionary={}
			var step:=maxi(1,ceili(float(vertices.size())/128.))
			for j in range(0,vertices.size(),step):indices[j]=true
			for axis:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.FORWARD,Vector3.BACK,Vector3(1,1,1).normalized(),Vector3(-1,1,1).normalized(),Vector3(1,-1,1).normalized(),Vector3(1,1,-1).normalized()]:
				var extreme:=-INF;var best:=0
				for j in vertices.size():
					var score:=vertices[j].dot(axis)
					if score>extreme:extreme=score;best=j
				indices[best]=true
			for j:int in indices:
				var skin_points:Array[Dictionary]=[]
				for k in stride:
					var v:=j*stride+k
					if weights[v]<=.0001:continue
					var bind:int=bones[v]
					if bind<0 or bind>=child.skin.get_bind_count():continue
					var bone:int=child.skin.get_bind_bone(bind)
					if bone<0:bone=rig.find_bone(child.skin.get_bind_name(bind))
					if bone>=0:skin_points.append({"bone":bone,"point":child.skin.get_bind_pose(bind)*vertices[j],"weight":weights[v]})
				if not skin_points.is_empty():
					down_contact_samples.append({"mesh":child,"points":skin_points})
					down_contact_template.append({"name":String(child.name),"points":skin_points})
func knockdown_contact_y()->float:
	_prepare_down_contact();rig.force_update_all_bone_transforms()
	var transforms:Array[Transform3D]=[]
	for bone in rig.get_bone_count():transforms.append(rig.get_bone_global_pose(bone))
	var floor_y:=INF
	for sample in down_contact_samples:
		if not is_instance_valid(sample.mesh) or not sample.mesh.is_visible_in_tree():continue
		var point:=Vector3.ZERO
		for weight in sample.points:point+=(transforms[weight.bone]*Vector3(weight.point))*float(weight.weight)
		floor_y=minf(floor_y,point.y)
	return floor_y
func _down_rotate(key:String,angles:Vector3,mix_value:float):
	var old:Quaternion=rig.get_bone_pose_rotation(joints[key])
	rig.set_bone_pose_rotation(joints[key],old.slerp(Quaternion.from_euler(angles),mix_value))
func present_knockdown(state:RefCounted):
	var weights:Vector2=state.pose_weights()
	var lie:=weights.x;var catch_pose:=weights.y
	var side:float=state.side
	var mix_value:=clampf(maxf(lie,catch_pose*.80),0.,1.)
	if mix_value<=.001:return
	var pelvis:Vector3=rig.get_bone_pose_position(joints.Pelvis)
	pelvis.y=lerpf(pelvis.y,.36,lie)-.14*catch_pose*(1.-lie)
	rig.set_bone_pose_position(joints.Pelvis,pelvis)
	# Root remains upright in world coordinates. Pelvis, spine, neck,
	# limbs and existing hat/hair hierarchy take the authored fall pose.
	var fall_axis:=Vector3.UP.cross(Vector3(state.local_direction)).normalized()
	if fall_axis.is_zero_approx():fall_axis=Vector3.FORWARD
	rig.set_bone_pose_rotation(joints.Pelvis,Quaternion(fall_axis,1.46*lie+.26*catch_pose))
	_down_rotate("Spine",Vector3(.16,.06*side,.10*side),mix_value)
	_down_rotate("Head",Vector3(-.14,-.12*side,.25*side),mix_value)
	for s:int in [-1,1]:
		var suffix:="L" if s<0 else "R"
		var low:bool=s*side>0.
		_down_rotate("Thigh"+suffix,Vector3(-(.48 if low else .72),0.,s*.13),mix_value)
		_down_rotate("Shin"+suffix,Vector3(.90 if low else 1.15,0.,0.),mix_value)
		_down_rotate("Foot"+suffix,Vector3(-.28,0.,.04*s),mix_value)
		_down_rotate("Shoulder"+suffix,Vector3(-.42 if low else -.18,.13*s,s*(.63 if low else .41)),mix_value)
		_down_rotate("Elbow"+suffix,Vector3(-.92 if low else -.65,0.,s*.12),mix_value)
		_down_rotate("Wrist"+suffix,Vector3(.18,0.,s*.10),mix_value)
	# The real bent knee/hand/hat/boot envelope determines floor clearance.
	# During catch and recovery fade this anchor into normal planted gait.
	var min_y:=knockdown_contact_y()
	if is_finite(min_y):
		pelvis=rig.get_bone_pose_position(joints.Pelvis)
		pelvis.y+=clampf(.012-min_y,-.55,.55)*smoothstep(0.,.35,mix_value)
		rig.set_bone_pose_position(joints.Pelvis,pelvis)

# Voluntary rest is a separate pose, not a replay of the impact animation.
# The same skeleton, hair/hat, face and real skin envelope are retained.
# Applied over the ordinary tick pose, then anchored to the real floor.
func present_nap(amount:float,time:float):
	var tuck:=smoothstep(0.,.39,clampf(amount,0.,1.))
	var roll:=smoothstep(.20,1.,clampf(amount,0.,1.))
	set_nap_eye_amount(smoothstep(.30,.88,amount))
	if tuck<=.001:return
	var pelvis:Vector3=rig.get_bone_pose_position(joints.Pelvis)
	# Sit down first, then ease onto one hip. The folded legs and the
	# supporting arm lead the roll rather than rotating a standing figure.
	pelvis.y=lerpf(lerpf(pelvis.y,.49,tuck),.21,roll)
	rig.set_bone_pose_position(joints.Pelvis,pelvis)
	_down_rotate("Pelvis",Vector3(.14*tuck*(1.-roll),-.13*roll,1.48*roll),maxf(tuck,roll))
	_down_rotate("Spine",Vector3(.23+sin(time*2.7)*.010,.04,.16),tuck)
	_down_rotate("Head",Vector3(.21,-.10,-.13),roll)
	_down_rotate("HatRoot",Vector3(-.12,0.,-.12),roll)
	for side:int in [-1,1]:
		var suffix:="L" if side<0 else "R"
		# Both knees genuinely fold toward the chest. The near and far
		# knees differ slightly so their shapes remain readable in depth.
		_down_rotate("Thigh"+suffix,Vector3(-1.35 if side<0 else -1.51,0.,side*.09),tuck)
		_down_rotate("Shin"+suffix,Vector3(1.91 if side<0 else 2.03,0.,0.),tuck)
		_down_rotate("Foot"+suffix,Vector3(-.30,0.,side*.05),tuck)
		# From the supporting arm while sitting to softly folded hands
		# beside the cheek and chest; both real short limbs remain intact.
		_down_rotate("Shoulder"+suffix,Vector3(lerpf(-.40,-1.34 if side<0 else -1.13,roll),side*.08,side*.18),tuck)
		_down_rotate("Elbow"+suffix,Vector3(lerpf(-.62,-1.65 if side<0 else -1.80,roll),0.,side*.12),tuck)
		_down_rotate("Wrist"+suffix,Vector3(.10,0.,side*.16),tuck)
	var min_y:=knockdown_contact_y()
	if is_finite(min_y):
		pelvis=rig.get_bone_pose_position(joints.Pelvis)
		pelvis.y+=clampf(.012-min_y,-.55,.55)*maxf(tuck,roll)
		rig.set_bone_pose_position(joints.Pelvis,pelvis)

func pose(phase:float,amount:float,time:float,run:=0.,air:=0.,rising:=0.,feet:Dictionary={}):
	var a = phase*TAU
	var swing = sin(a)
	# The older half-size stride made six tiny identical footfalls per
	# second. A lower, breathing pelvis gives room for real long steps.
	var bob = lerpf(-.021-.012*cos(2.*a+.32),-.047+.025*cos(2.*a-.69),run)
	var pelvis = Vector3(.026*swing*amount*(1.-air),Model.PELVIS+amount*bob*(1.-air)-.025*air,.018*amount*sin(a*2.+.35)*(1.-air))
	# Preserve the real stance anchor and straighten the leg instead
	# of crouching throughout the entire cycle. Lower the hips only as
	# far as the furthest reachable ankle requires at this instant.
	if not feet.is_empty() and air<.24:
		var allowed:=float(pelvis.y)
		for s:int in [-1,1]:
			var suffix: String="L" if s<0 else "R"
			if not feet.has(suffix):continue
			var foot:Vector3=feet[suffix].goal
			var horizontal:=Vector2(foot.x-(pelvis.x+Model.HALF_WIDTH*s),foot.z-pelvis.z)
			var reach:=float(L1+L2)-.009
			var cap:=foot.y+sqrt(maxf(.04,reach*reach-horizontal.length_squared()))
			allowed=minf(allowed,cap)
		pelvis.y=lerpf(allowed,pelvis.y,smoothstep(.04,.24,air))
	rig.set_bone_pose_position(joints.Pelvis,pelvis)
	rot("Pelvis",0.)
	var breath = .008*sin(2.4*time)*(1.-amount)
	rig.set_bone_pose_position(joints.Spine,Vector3.UP*(1.04-Model.PELVIS+breath))
	rot("Spine",-.035+amount*(.065+.150*run)*(1.-air)-.10*air*rising+.012*sin(2.4*time)*(1.-amount),.074*amount*swing*(1.-air)+.017*sin(time*1.6)*(1.-amount),.15*amount*cos(a-.25)*(1.-air))
	var heading:=wrapf(rotation.y,-PI,PI)
	var look:float=-signf(heading)*.47*smoothstep(.35,1.15,absf(heading))*(1.-smoothstep(1.45,2.15,absf(heading)))
	rot("Head",-.169-.042*amount-.08*amount*run+.038*amount*sin(a*2.-.42)*(1.-air)-.055*air*rising,.038*amount*swing*(1.-air)+.018*sin(time*1.31)*(1.-amount),look-.095*amount*cos(a-.3)+.025*sin(time*1.1)*(1.-amount))
	rot("Locks",0.) # Individual weighted locks are driven by secondary motion.
	for s in [-1,1]:
		var suffix = "L" if s<0 else "R"
		var p = fposmod(phase+(.5 if s>0 else 0.),1.)
		var target = stride(p,run)*amount
		# Physical ascent drives a real tucked-knee pose through existing IK.
		# Blend into the actual stride on landing, no frame switching.
		var tuck:=Vector3(.06*s,.17+.08*rising+(.065 if s>0 else 0.),.13 if s>0 else -.10)
		target=target.lerp(tuck,air)
		var standing:float=(1.-amount)*(1.-air)
		var goal = Vector3(Model.HALF_WIDTH*s+.047*s*standing,Model.ANKLE+target.y,target.z+.028*s*standing)
		var toe:float=target.x
		if feet.has(suffix) and air<.99:
			var data:Dictionary=feet[suffix]
			goal=goal.lerp(data.goal,1.-air)
			toe=lerpf(toe,float(data.toe),1.-air)
		var hip = pelvis+Vector3.RIGHT*Model.HALF_WIDTH*s
		solve(suffix,hip,goal,toe)
		# Contralateral, relaxed arm carriage. Shoulder opens as the
		# arm reaches behind, elbow folds on forward swing and the
		# wrist trails. At takeoff the arms lift independently; descending
		# hands open for balance. Don't lock both at one fixed angle.
		var arm_phase:float=TAU*p
		var forward:=sin(arm_phase-.68)
		if feet.has(suffix) and amount>.10:
			var opposite:String="R" if suffix=="L" else "L"
			if feet.has(opposite):
				var our_foot:Vector3=feet[suffix].goal
				var other_foot:Vector3=feet[opposite].goal
				var contact_swing:=clampf((our_foot.z-other_foot.z)/.52,-1.,1.)
				forward=lerpf(forward,contact_swing,.58)
		var walk_arm:=(.66+.36*run)*forward*amount
		var spread:float=.105+.065*amount+.08*run*amount*(.5+.5*cos(arm_phase))
		var idle:float=(1.-amount)*(1.-air)
		var rise_arm:=lerpf(-.22,-.78,(rising+1.)*.5)
		var jump_arm:=rise_arm+float(s)*.18*air
		var jump_spread:=.35+.24*(1.-rising)*.5
		rot("Shoulder"+suffix,walk_arm*(1.-air)+jump_arm*air+.032*sin(time*1.8+float(s))*idle,s*(spread*(1.-air)+jump_spread*air)+.022*sin(time*1.25+float(s))*idle,s*.095*amount*cos(arm_phase-.24))
		var elbow:float=-(.13+.42*run)*amount*(.65-.35*forward)*(1.-air)-(.22+.39*maxf(0.,rising))*air-.045*idle
		rot("Elbow"+suffix,elbow,s*(.042+.051*amount*cos(arm_phase))*amount)
		rot("Wrist"+suffix,-.17*amount*sin(arm_phase-1.10)*(1.-air)+.14*air*rising+.03*sin(time*1.75+float(s))*idle,s*(.07*amount*cos(arm_phase-.5)+.055*air))
	var t = fposmod(time,6.8)
	natural_lid_index = roundi(5.*(1.-smoothstep(.043,.142,minf(absf(t-3.39),absf(t-5.97)))))
	_update_lids()
	var hand = rig.get_bone_global_pose(joints.ShoulderR)
	wand.position = hand*(Model.SOCKET-Vector3(.18,1.39,0))
	wand.rotation = Vector3(-.32+.045*amount*cos(a),-.24*sin(rotation.y),-.04*amount*swing)

# During support the shoe travels at exactly the opposite ground speed.
# Hermite swing matches both contact velocities, including at the loop seam.
func stride(p:float,run:=0.)->Vector3:
	var swing_time:=lerpf(SWING,Gait.RUN_SWING,run)
	var step:=lerpf(STEP,Gait.RUN_STEP,run)
	var cycle:=step/(1.-swing_time)
	if p>=swing_time:
		return Vector3(0,0,step*.46-(p-swing_time)*cycle)
	var u = p/swing_time
	var envelope = pow(sin(PI*u),2.)
	var z = step*(smoothstep(0.,1.,u)-.54)-cycle*swing_time*u*(1.-u)*(1.-2.*u)
	return Vector3(envelope*(.115+.365*cos(PI*u)),envelope*(.139+.095*run),z)

func solve(side:String,hip:Vector3,goal:Vector3,toe:float):
	var axis = goal-hip
	var d = clampf(axis.length(),absf(L1-L2)+.0001,L1+L2-.00001)
	var dir = axis.normalized()
	var forward = (Vector3.BACK-dir*dir.z).normalized()
	var along = (L1*L1-L2*L2+d*d)/(2.*d)
	var hinge = dir*along+forward*sqrt(maxf(0.,L1*L1-along*along))
	var thigh = Quaternion(Vector3.DOWN,hinge.normalized())
	var shin = Quaternion(Vector3.DOWN,(dir*d-hinge).normalized())
	rig.set_bone_pose_rotation(joints["Thigh"+side],thigh)
	rig.set_bone_pose_rotation(joints["Shin"+side],thigh.inverse()*shin)
	rig.set_bone_pose_rotation(joints["Foot"+side],shin.inverse()*Quaternion(Vector3.RIGHT,toe))

# Held closure uses the existing six sculpted eyelid states, not a second
# face or painted overlay. Natural blinking is unchanged outside the hold.
func set_held_eye_amount(value:float):
	held_eye_amount=clampf(value,0.,1.)
	_update_lids()

func set_nap_eye_amount(value:float):
	nap_eye_amount=clampf(value,0.,1.)
	_update_lids()

func _update_lids():
	if lids.size()!=6:return
	var lid:=maxi(natural_lid_index,roundi(maxf(held_eye_amount,nap_eye_amount)*5.))
	for i in 6:lids[i].visible=i==lid
