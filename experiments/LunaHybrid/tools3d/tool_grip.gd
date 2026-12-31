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
	if dual and kind=="laptop":basis=Basis(Vector3.UP,PI)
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
