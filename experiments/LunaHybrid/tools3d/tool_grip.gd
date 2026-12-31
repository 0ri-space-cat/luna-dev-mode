extends RefCounted
## Physical palm/finger meshes and two-bone arm IK. Every grip has wrist
## anchor metadata derived from the same local solid as the instrument.
const Tools=preload("res://tools3d/held_tools.gd")
const SKIN="ffcfb4"
const AIMED=["wand","gravity-gun","portal-gun","scanner"]
var hands:Dictionary={}
var tool:Node3D
var kind:=""
func clear():
	for hand in hands.values():
		if is_instance_valid(hand):hand.queue_free()
	hands.clear()
func prepare(obj:Node3D,id:String):
	clear()
	tool=obj;kind=id
	# A broad rectangular remote cannot use the cylindrical tool grip.
	# Its authored casing spans x=-.16..+.16; the old .075 grip hid the
	# fingers AND the wrist inside that solid. Build its own hand around
	# the lower-right corner, off the screen, with a palm on the back.
	if id=="remote":
		_make_remote_hand()
		return
	var a:=Tools.bounds(obj)
	var dual:=id in Tools.TWO_HANDS
	# Two-handed covers span a physical edge, palms behind rather than
	# merely uncovering the original mitten through a floating prop.
	if dual:
		for s in [-1,1]:
			var contact:=Vector3(s*(a.size.x*.43),.015 if id=="laptop" else .12, .10 if id=="laptop" else .025)
			make_hand("L" if s<0 else "R",contact,s,.029,true)
	else:
		var contact:=Vector3.ZERO
		match id:
			"wand":contact=Vector3.ZERO
			"camera":contact=Vector3(-.205,.04,.05)
			"compass":contact=Vector3(0,-.10,.0)
			"prism":contact=Vector3(0,-.10,.0)
			"hourglass":contact=Vector3(0,-.16,.0)
			"flute":contact=Vector3(0,.14,.0)
			"stamp":contact=Vector3(0,.24,.0)
			"mia-lab":contact=Vector3(0,.35,.0)
			"luna-door":contact=Vector3(.155,.06,.025)
			"time-button":contact=Vector3(0,-.043,.0)
			"tamagotchi":contact=Vector3(0,-.09,.025)
			"tamagotchi-care":contact=Vector3(0,.0,.0)
			"portal-gun":contact=Vector3(0,.015,0)
		var rad:float={"wand":.036,"gravity-gun":.080,"portal-gun":.070,"scanner":.072,"remote":.075,"mia-lab":.073}.get(id,.078)
		make_hand("R",contact,1,rad,false)
func _make_remote_hand():
	var hand:=Node3D.new()
	hand.name="PhysicalGripR"
	tool.add_child(hand)
	# Wrist and heel lead up into a single relaxed palm on the *outside*
	# of the pink shell. Keep enough side projection for the unlit skin
	# to be legible at actual gameplay scale, without oversized fingers.
	var palm:MeshInstance3D=Tools._sphere(hand,Vector3(.180,-.065,-.093),Vector3(.112,.177,.104),SKIN,.002)
	palm.name="RemotePalm"
	var wrist:MeshInstance3D=Tools._sphere(hand,Vector3(.194,-.139,-.086),Vector3(.071,.100,.078),SKIN,.0015)
	wrist.name="RemoteWrist"
	# Four distinct curved fingers wrap the right edge of the casing.
	# Roots are behind the device, knuckles follow its bevel and the
	# fingertips press into the front sidewall, not the actual buttons.
	for i in 4:
		var y:float=-.123+.041*i
		var r:float=.022 if i!=0 else .019
		var reach:float=.116 if i>=1 else .136
		var curve:=PackedVector3Array([
			Vector3(.158,y-.012,-.110),Vector3(.192,y-.006,-.083),
			Vector3(.191,y,-.040),Vector3(.182,y,.012),
			Vector3(.173,y+.007,.066),Vector3(.155,y+.007,.10),
			Vector3(reach,y+.004,.103)])
		Tools._tube(hand,_smooth_digit(curve),r,r*.90,SKIN,.0008)
		# _tube attaches its mesh directly; preserve anatomical names
		# so the QA can inspect all four non-overlapping digits.
		hand.get_child(hand.get_child_count()-1).name="Finger%d"%i
	# Opposing thumb comes from the top of the palm, hooks the side and
	# rests near the lower face of the remote, below the colour wheel.
	var thumb_curve:=PackedVector3Array([
		Vector3(.153,.008,-.099),Vector3(.196,.038,-.049),
		Vector3(.184,.072,.020),Vector3(.165,.084,.085),
		Vector3(.126,.089,.147),Vector3(.098,.067,.153)])
	Tools._tube(hand,_smooth_digit(thumb_curve),.026,.022,SKIN,.0012)
	hand.get_child(hand.get_child_count()-1).name="RemoteThumb"
	# The character's skin is a clean warm cel family. A hardware
	# material's much darker violet underside made the digits look gray.
	var skin_shader:=Shader.new()
	skin_shader.code="shader_type spatial;render_mode unshaded,cull_back,fog_disabled;uniform vec4 ink:source_color=vec4(1.,.812,.706,1.);varying vec3 world_n;void vertex(){world_n=MODEL_NORMAL_MATRIX*NORMAL;}void fragment(){float d=dot(normalize(world_n),normalize(vec3(-.52,.78,.43)));ALBEDO=mix(ink.rgb*vec3(.90,.82,.83),ink.rgb,smoothstep(-.32,.08,d));}"
	for child:MeshInstance3D in hand.get_children():
		var mat:ShaderMaterial=child.material_override
		mat.shader=skin_shader
		mat.set_shader_parameter("ink",Color(SKIN))
	hand.set_meta("wrist_anchor",Vector3(.194,-.168,-.086))
	hands["R"]=hand

# Smooth the articulated finger curve before lofting it, avoiding
# hard knuckle corners on a very small hand.
func _smooth_digit(points:PackedVector3Array)->PackedVector3Array:
	var path:=PackedVector3Array()
	for i in points.size()-1:
		var pre:Vector3=points[maxi(0,i-1)]
		var post:Vector3=points[mini(points.size()-1,i+2)]
		for j in 5:path.append(points[i].cubic_interpolate(points[i+1],pre,post,float(j)/5.))
	path.append(points[-1])
	return path

func make_hand(side:String,contact:Vector3,s:int,r:float,dual:bool):
	var hand:=Node3D.new()
	hand.name="PhysicalGrip"+side
	tool.add_child(hand);hand.position=contact
	# Palm on the near side and four curved strips around the edge;
	# each finger is its own round loft, but anchored to the same palm.
	var palm:=Vector3(s*(r+.033),0.,0.)
	Tools._sphere(hand,palm,Vector3(.064,.12,.085),SKIN,.002)
	for index in 4:
		var path:=PackedVector3Array()
		var z:=.035-index*.023 if dual else 0.
		var y:=.038-index*.026 if not dual else 0.
		for j in 17:
			var a:=lerpf(0.,2.55,float(j)/16.)
			path.append(Vector3(s*cos(a)*(r+.013),y,sin(a)*(r*.71+.012)+z))
		Tools._tube(hand,path,.013,.011,SKIN,.001)
	# Opposing thumb visible on the opposite side.
	var thumb:=PackedVector3Array([palm+Vector3(0,.025,-.025),Vector3(s*r,.054,-.032),Vector3(s*.020,.062,-.045),Vector3(-s*.022,.043,-.043)])
	Tools._tube(hand,thumb,.020,.015,SKIN,.0015)
	if kind=="wand":hand.basis=Basis(Quaternion(Vector3.UP,Vector3(.519,.855,0.).normalized()))
	hand.set_meta("wrist_anchor",hand.transform*(palm+Vector3(s*.023,.028,0)))
	hands[side]=hand
func _arm(girl:Node3D,side:String,wrist_goal:Vector3,blend:float):
	var rig:Skeleton3D=girl.rig
	var shoulder_i:int=girl.joints["Shoulder"+side]
	var elbow_i:int=girl.joints["Elbow"+side]
	var wrist_i:int=girl.joints["Wrist"+side]
	var parent:=rig.get_bone_global_pose(girl.joints.Spine)
	var shoulder:=rig.get_bone_global_pose(shoulder_i).origin
	var a:Vector3=rig.get_bone_rest(elbow_i).origin
	var b:Vector3=rig.get_bone_rest(wrist_i).origin
	var dir:=wrist_goal-shoulder
	if dir.length()<.001:return
	var d:=clampf(dir.length(),absf(a.length()-b.length())+.001,a.length()+b.length()-.001)
	dir=dir.normalized()
	var knee:=Vector3.DOWN-dir*dir.dot(Vector3.DOWN)
	if knee.length()<.01:knee=Vector3.BACK
	knee=knee.normalized()
	var along:float=(a.length_squared()-b.length_squared()+d*d)/(2.*d)
	var hinge:=dir*along+knee*sqrt(maxf(0.,a.length_squared()-along*along))
	var rot_a:=Quaternion(a.normalized(),(parent.basis.inverse()*hinge).normalized())
	var rot_b:=Quaternion(b.normalized(),(Basis(rot_a).inverse()*parent.basis.inverse()*(dir*d-hinge)).normalized())
	rig.set_bone_pose_rotation(shoulder_i,rig.get_bone_pose_rotation(shoulder_i).slerp(rot_a,blend))
	rig.set_bone_pose_rotation(elbow_i,rig.get_bone_pose_rotation(elbow_i).slerp(rot_b,blend))
func restore(girl:Node3D,visible:bool):
	for side in ["L","R"]:
		for part in ["OpenPalm","OpenThumb"]:
			var n:Node3D=girl.rig.get_node_or_null(part+side)
			if n:n.visible=visible or not hands.has(side)
func pose(girl:Node3D,aim:Vector3,blend:float):
	if not is_instance_valid(tool):return
	var dual:=kind in Tools.TWO_HANDS
	restore(girl,blend<.08)
	if blend<.08:return
	var spine:Transform3D=girl.rig.get_bone_global_pose(girl.joints.Spine)
	var local_aim:=girl.to_local(aim)
	var pos:=spine.origin+Vector3(.0,.075,.248 if kind=="laptop" else .28) if dual else spine.origin+Vector3(.18,.06,.27)
	# The book's cover and laptop screen face Luna, while its open page
	# remains readable from above; aimed tools follow the actual direction.
	var basis:=Basis(Vector3.RIGHT,-1.0) if dual else Basis.IDENTITY
	if kind=="remote":
		# Rest at chest height with the top tilted slightly outward and
		# the buttons angled upward. The real wrist enters from below the
		# hand rather than driving a sleeve straight into the casing.
		pos=spine.origin+Vector3(.135,.130,.245)
		basis=Basis(Vector3.RIGHT,-.49)*Basis(Vector3.FORWARD,.18)
	elif dual and kind=="laptop":basis=Basis(Vector3.UP,PI)
	elif kind in AIMED:
		var forward:=pos.direction_to(local_aim)
		if forward.length_squared()<.01:forward=Vector3.BACK
		if kind=="wand":
			basis=Basis(Quaternion(Vector3(.519,.855,0.).normalized(),forward.normalized()))
		else:
			# The actual authored emitter sits on +Z (Godot FORWARD is -Z).
			# Keep the instrument upright and refine the direction from the
			# emitter itself, not the wrist, to prevent sideways/backwards casts.
			var muzzle:Vector3={"portal-gun":Vector3(0.,.14,.338),"gravity-gun":Vector3(0.,.146,.295),"scanner":Vector3(0.,.155,.281)}.get(kind,Vector3.BACK*.25)
			for i in 3:
				var up:=Vector3.UP if absf(forward.dot(Vector3.UP))<.96 else Vector3.FORWARD
				basis=Basis.looking_at(forward,up,true)
				if pos.distance_to(local_aim)<.6:break
				var next:= (pos+basis*muzzle*.72).direction_to(local_aim)
				if next.is_zero_approx():break
				forward=next
	elif not dual:basis=Basis(Vector3.RIGHT,-.24)
	var factor:=.72 if dual else .72
	tool.basis=basis.scaled(Vector3.ONE*factor)
	tool.position=pos
	# The right wrist and both book-carry wrists solve to the actual grip,
	# eliminating the old loose shoulder socket and fake glued-on prop.
	for side in hands:
		var anchor:Vector3=hands[side].get_meta("wrist_anchor")
		_arm(girl,side,tool.transform*anchor,blend)
