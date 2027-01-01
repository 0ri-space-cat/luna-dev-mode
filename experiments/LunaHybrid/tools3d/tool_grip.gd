extends RefCounted
## Tool grips and two-bone arm IK. Every grip has wrist
## anchor metadata derived from the same local solid as the instrument.
const Tools=preload("res://tools3d/held_tools.gd")
const SKIN="ffcfb4"
# Reuse the exact center of the solid star authored by HeldTools._wand.
const WAND_EMITTER=Vector3(.519,.855,0.)*.559+Vector3(.056*cos(.21)*1.34,.056*sin(.21)*1.34,0.)
const AIMED=["wand","gravity-gun","portal-gun","scanner"]
var hands:Dictionary={}
var tool:Node3D
var kind:=""
# Physical scale is separate from icons/preview geometry. Long/ranged tools
# retain their tested aiming calibration; everyday handheld props should
# fit Luna's small rounded hands instead of covering her torso.
const HELD_SCALE:Dictionary={
	"remote":.40,"compass":.51,"camera":.60,"prism":.55,
	"hourglass":.56,"time-button":.54,"flute":.70,"stamp":.59,
	"laptop":.70,"catalog":.66,"bestiary":.64,"mia-lab":.56,
	"luna-door":.58,"tamagotchi":.49,"tamagotchi-care":.48,
}
func clear():
	for hand in hands.values():
		if is_instance_valid(hand):
			if hand.get_parent()!=null:hand.get_parent().remove_child(hand)
			hand.queue_free()
	hands.clear()
func prepare(obj:Node3D,id:String):
	clear()
	tool=obj;kind=id
	# Reuse Luna's actual sculpted mitten for the remote. No separate
	# fingers, thumb, palm or other geometry attached to the hardware.
	if id=="flute":
		for side:String in ["L","R"]:
			var anchor:=Node3D.new();anchor.name="FluteWrist"+side;tool.add_child(anchor)
			anchor.set_meta("wrist_anchor",Vector3(-.25 if side=="L" else .25,.08,-.035));hands[side]=anchor
		return
	if id=="remote":
		var anchor:=Node3D.new()
		anchor.name="RemoteWristAnchor"
		tool.add_child(anchor)
		# The wrist approaches from just below the lower-right corner.
		anchor.set_meta("wrist_anchor",Vector3(.224,-.275,-.245))
		hands["R"]=anchor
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
func _arm(girl:Node3D,side:String,wrist_goal:Vector3,blend:float,pole_hint:=Vector3.DOWN):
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
	var knee:=pole_hint-dir*dir.dot(pole_hint)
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
			if n:n.visible=visible or not hands.has(side) or (kind=="remote" and side=="R")
func pose(girl:Node3D,aim:Vector3,blend:float,flute_play:=false):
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
	if kind=="flute" and flute_play:
		var head:Transform3D=girl.rig.get_bone_global_pose(girl.joints.Head)
		pos=head.origin+Vector3(0.,-.10,.34)
		basis=Basis(Vector3.RIGHT,-.08)
	elif kind=="remote":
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
			basis=Basis(Quaternion(WAND_EMITTER.normalized(),forward.normalized()))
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
	var factor:float=HELD_SCALE.get(kind,.72)
	tool.basis=basis.scaled(Vector3.ONE*factor)
	tool.position=pos
	# The right wrist and both book-carry wrists solve to the actual grip,
	# eliminating the old loose shoulder socket and fake glued-on prop.
	for side in hands:
		var anchor:Vector3=hands[side].get_meta("wrist_anchor")
		_arm(girl,side,tool.transform*anchor,blend)

	if kind=="remote":
		# Rotate the existing wrist, not a second hand. The mitten's rest
		# points down; point it upward and slightly inward towards the
		# remote case, keeping its back against the original palm.
		var rig:Skeleton3D=girl.rig
		var elbow_i:int=girl.joints.ElbowR
		var wrist_i:int=girl.joints.WristR
		var target_basis:=basis*Basis(Vector3.FORWARD,-2.83)
		var parent_basis:=rig.get_bone_global_pose(elbow_i).basis
		var wrist_rot:Quaternion=(parent_basis.inverse()*target_basis).orthonormalized().get_rotation_quaternion()
		rig.set_bone_pose_rotation(wrist_i,rig.get_bone_pose_rotation(wrist_i).slerp(wrist_rot,blend))

# A physical shove, not the magic aim pose. The same two-bone sleeve and
# original open mitten follow the one carried solid; bare hand keeps its
# own geometry. Return actual skeletal and tool geometry to the hit test.
func slap_pose(girl:Node3D,heading:Vector3,angle:float,weight:float,low:bool,show_tool:bool)->Dictionary:
	var rig:Skeleton3D=girl.rig
	var local:Vector3=(girl.global_basis.inverse()*heading).normalized().rotated(Vector3.UP,angle)
	var direction:=Vector3(local.x,-.94 if low else -.42 if show_tool and kind=="wand" else -.70,local.z).normalized()
	var w:=clampf(weight,0.,1.)
	if low:
		var feet:Dictionary={}
		for s in ["L","R"]:feet[s]=rig.get_bone_global_pose(girl.joints["Foot"+s]).origin
		var pelvis:Vector3=rig.get_bone_pose_position(girl.joints.Pelvis)
		pelvis.y-=(.49 if show_tool else .56)*w
		rig.set_bone_pose_position(girl.joints.Pelvis,pelvis)
		for s in ["L","R"]:
			var side:float=-1. if s=="L" else 1.
			girl.solve(s,pelvis+Vector3.RIGHT*preload("res://luna/build.gd").HALF_WIDTH*side,feet[s],0.)
	girl.rot("Spine",(.45 if low else .14)*w,-.055*w,angle*.34*w)
	girl.rot("ShoulderL",.25*w,-.24*w,.12*w)
	girl.rot("ElbowL",-.36*w)
	rig.force_update_all_bone_transforms()
	var shoulder_i:int=girl.joints.ShoulderR
	var elbow_i:int=girl.joints.ElbowR
	var wrist_i:int=girl.joints.WristR
	var shoulder:Vector3=rig.get_bone_global_pose(shoulder_i).origin
	var length:float=rig.get_bone_rest(elbow_i).origin.length()+rig.get_bone_rest(wrist_i).origin.length()
	var goal:=shoulder+direction*length*(.70+.28*w)
	_arm(girl,"R",goal,w)
	rig.force_update_all_bone_transforms()
	var wrist:Vector3=rig.get_bone_global_pose(wrist_i).origin
	var parent_basis:=rig.get_bone_global_pose(elbow_i).basis
	var palm_basis:=Basis(Quaternion(Vector3.DOWN,direction))
	rig.set_bone_pose_rotation(wrist_i,rig.get_bone_pose_rotation(wrist_i).slerp((parent_basis.inverse()*palm_basis).orthonormalized().get_rotation_quaternion(),w))
	var tip:=wrist+direction*.125*w
	if show_tool and is_instance_valid(tool) and hands.has("R"):
		var factor:float=HELD_SCALE.get(kind,.72)
		var dual:=kind in Tools.TWO_HANDS
		var basis:=Basis(Quaternion(WAND_EMITTER.normalized(),direction)) if kind=="wand" else Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,-.49 if kind=="remote" else -.32)
		if dual:basis=Basis(Vector3.UP,angle*.70)*Basis(Vector3.RIGHT,-.8)
		tool.basis=basis.scaled(Vector3.ONE*factor)
		var anchor:Vector3=hands["R"].get_meta("wrist_anchor")
		tool.position=wrist-tool.basis*anchor
		if dual and hands.has("L"):
			var l_anchor:Vector3=hands["L"].get_meta("wrist_anchor")
			_arm(girl,"L",tool.transform*l_anchor,w)
		restore(girl,false)
		if kind=="remote":
			var target_basis:=basis*Basis(Vector3.FORWARD,-2.83)
			rig.set_bone_pose_rotation(wrist_i,rig.get_bone_pose_rotation(wrist_i).slerp((parent_basis.inverse()*target_basis).orthonormalized().get_rotation_quaternion(),w))
		if kind=="wand":tip=tool.transform*WAND_EMITTER
		else:
			var box:=Tools.bounds(tool);var extent:=0.
			for i in 8:
				var p:=box.position+Vector3(box.size.x if i&1 else 0.,box.size.y if i&2 else 0.,box.size.z if i&4 else 0.)
				extent=maxf(extent,(tool.transform*p-wrist).dot(direction))
			# Conservative contact inside actual solid's directional bounds.
			tip=wrist+direction*maxf(.08,extent*.72)
	else:restore(girl,true)
	rig.force_update_all_bone_transforms()
	return {"shoulder":girl.to_global(shoulder),"wrist":girl.to_global(wrist),"tip":girl.to_global(tip)}

# Deliberate non-damaging wand tap: the existing rigid wand and real wrist
# meet a chosen physical surface (or a projected system surface). No scale
# stretching, fake contact, extra limbs, or magic aim pose.
func hack_bonk_pose(girl:Node3D,contact:Vector3,raise_amount:float,swing_amount:float,self_bonk:bool,cursor_bonk:=false)->Dictionary:
	if not is_instance_valid(tool) or kind!="wand" or not hands.has("R"):return {}
	var w:=clampf(raise_amount,0.,1.);var swing:=clampf(swing_amount,0.,1.)
	var local:=girl.to_local(contact)
	var rig:Skeleton3D=girl.rig
	var low:=0. if self_bonk else 1.-smoothstep(.30,1.10,local.y)
	if low>.01:
		var feet:Dictionary={}
		for side:String in ["L","R"]:feet[side]=rig.get_bone_global_pose(girl.joints["Foot"+side]).origin
		var pelvis:Vector3=rig.get_bone_pose_position(girl.joints.Pelvis)
		pelvis.y-=.50*low*w
		rig.set_bone_pose_position(girl.joints.Pelvis,pelvis)
		for side:String in ["L","R"]:
			var sign_value:float=-1. if side=="L" else 1.
			girl.solve(side,pelvis+Vector3.RIGHT*preload("res://luna/build.gd").HALF_WIDTH*sign_value,feet[side],0.)
	girl.rot("Spine",(.36*low if not self_bonk else -.06)*w,-.04*w,0.)
	girl.rot("ShoulderL",.12*w,-.19*w,.08*w)
	girl.rot("ElbowL",-.24*w)
	rig.force_update_all_bone_transforms()
	var shoulder_i:int=girl.joints.ShoulderR;var elbow_i:int=girl.joints.ElbowR;var wrist_i:int=girl.joints.WristR
	var shoulder:Vector3=rig.get_bone_global_pose(shoulder_i).origin
	var arm_length:float=rig.get_bone_rest(elbow_i).origin.length()+rig.get_bone_rest(wrist_i).origin.length()
	var scale_factor:float=HELD_SCALE.get(kind,.72)
	var anchor:Vector3=hands["R"].get_meta("wrist_anchor")
	var axis:Vector3=(WAND_EMITTER-anchor).normalized()
	var rod_length:float=(WAND_EMITTER-anchor).length()*scale_factor
	var direction:=shoulder.direction_to(local)
	if direction.length_squared()<.001:direction=Vector3.UP
	var wind_dir:=Vector3(.42,.90,.12).normalized() if self_bonk else Vector3(.35,.91,.20).normalized()
	var wind_wrist:=shoulder+(Vector3(.36,.32,.08) if self_bonk else Vector3(.18,.36,.15)).normalized()*arm_length*.98
	var contact_wrist:=local-direction*rod_length
	if self_bonk or cursor_bonk:
		# Intersection of the actual arm reach sphere and the rigid wand's
		# contact sphere. Prefer the outside of the head rather than
		# placing the wrist on the straight shoulder-to-contact line.
		var gap:=shoulder.distance_to(local)
		var reach:=arm_length*.96
		if gap>.001 and gap<reach+rod_length and gap>absf(reach-rod_length):
			var along:float=(gap*gap+reach*reach-rod_length*rod_length)/(2.*gap)
			var side:=Vector3.RIGHT+Vector3.BACK*.28
			side=(side-direction*side.dot(direction)).normalized()
			if side.is_zero_approx():side=Vector3.BACK
			contact_wrist=shoulder+direction*along+side*sqrt(maxf(0.,reach*reach-along*along))
		direction=contact_wrist.direction_to(local)
	var desired_wrist:=wind_wrist.lerp(contact_wrist,swing)
	var desired_dir:=wind_dir.lerp(direction,swing).normalized()
	if desired_dir.length_squared()<.001:desired_dir=direction
	_arm(girl,"R",desired_wrist,w,Vector3.RIGHT+Vector3.BACK*.26 if self_bonk or cursor_bonk else Vector3.DOWN)
	rig.force_update_all_bone_transforms()
	var wrist:Vector3=rig.get_bone_global_pose(wrist_i).origin
	var basis:=Basis(Quaternion(axis,desired_dir))
	tool.basis=basis.scaled(Vector3.ONE*scale_factor)
	tool.position=wrist-tool.basis*anchor
	restore(girl,w<.08)
	tool.visible=w>.08
	rig.force_update_all_bone_transforms()
	return {"shoulder":girl.to_global(shoulder),"elbow":girl.to_global(rig.get_bone_global_pose(elbow_i).origin),"wrist":girl.to_global(wrist),"tip":girl.to_global(tool.transform*WAND_EMITTER),"contact":contact}
