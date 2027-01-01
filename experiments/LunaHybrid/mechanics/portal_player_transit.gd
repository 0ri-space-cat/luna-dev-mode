extends RefCounted
## One gameplay body, two clipped visual instances during transit. Timing is
## expressed in the authored 1280x720 world coordinates, not viewport pixels.
const Luna=preload("res://luna/luna.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const LakeGeometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const CLOSE_LIMIT:=137.
const CLOSE_SECONDS:=.56
const SCREEN_SPAN:=1280.
const MAX_LOCAL_LAG:=.94
const FLOOR_FLIP_SECONDS:=.73
# Hat tip and sole extents in Luna's local model, including attached rig.
const MODEL_HEIGHT:=2.46
const MODEL_DEPTH:=.66
var pair:Node3D
var world:Node3D
var route:Dictionary={}
var ghosts:Array[Node3D]=[]
var flip_age:=0.
var flip_duration:=0.
var flip_yaw:=0.
var return_mouth:Dictionary={}
var reentry_armed:=false
var entry_progress:=0.
var exit_progress:=0.
var last_interruption:Dictionary={}

func setup(p:Node3D,w:Node3D):
	pair=p;world=w

func delay_for(a:Dictionary,b:Dictionary)->float:
	# The original 2D addresses are canonical. The 3D cave is located
	# far offstage for rendering convenience, not at a different
	# fictional distance. Recover both authored screen coordinates.
	var pa:Vector2=a.stage.source_point(a.center)
	var pb:Vector2=b.stage.source_point(b.center)
	if a.center.x>20.:pa+=LakeGeometry.ART.position
	if b.center.x>20.:pb+=LakeGeometry.ART.position
	var span:=pa.distance_to(pb)
	if a.stage!=b.stage:return lerpf(1.5,5.,smoothstep(350.,3400.,span))
	# Only distinct screens can have the long disconnection. Within
	# one screen, the body's passage time stays fixed while the leading
	# emerging edge trails smoothly farther behind with distance.
	var fraction:=clampf((span-CLOSE_LIMIT)/(SCREEN_SPAN-CLOSE_LIMIT),0.,1.)
	return CLOSE_SECONDS+MAX_LOCAL_LAG*pow(fraction,1.65)

func active()->bool:return not route.is_empty()
func near_pair(a:Dictionary,b:Dictionary)->bool:
	return a.stage==b.stage and (a.stage.source_point(a.center) as Vector2).distance_to(b.stage.source_point(b.center))<=CLOSE_LIMIT

func _material(model:Node3D)->ShaderMaterial:
	return model.rig.get_node("body").material_override

func _ensure_ghosts():
	if not ghosts.is_empty():return
	for i in 2:
		var g:Node3D=Luna.new()
		g.name="PortalVisualOnly"+str(i)
		pair.add_child(g);g.hide();ghosts.append(g)
		# Imported LunaRig resources can be shared across scenes; isolate
		# both portal clipping passes without changing the original Luna.
		var old:=_material(g)
		var unique:ShaderMaterial=old.duplicate()
		unique.next_pass=old.next_pass.duplicate()
		for node in g.rig.get_children():
			if node is MeshInstance3D and node.material_override==old:node.material_override=unique

func begin(result:Dictionary):
	_ensure_ghosts()
	var a:Dictionary=pair.mouths[result.from].duplicate()
	var b:Dictionary=pair.mouths[1-result.from].duplicate()
	var source:Node3D=world.girl
	last_interruption={}
	var source_mat:=_material(source)
	var scale:float=source.scale.x
	var delay:=delay_for(a,b)
	var shape:CapsuleShape3D=world.collider.shape
	var entry_plane:Vector3=a.center+a.basis.x*result.entry_offset.x+a.basis.y*result.entry_offset.y
	var exit_plane:Vector3=b.center+b.basis.x*result.exit_offset.x+b.basis.y*result.exit_offset.y
	if a.normal.y<.8:entry_plane.y-=shape.height*.5
	if b.normal.y<.8:exit_plane.y-=(result.exit_shape as CapsuleShape3D).height*.5
	var yaw:float=source.rotation.y
	var out:Vector3=result.outgoing
	var exit_yaw:float=atan2(out.x,out.z) if Vector2(out.x,out.z).length()>.12 else yaw
	route={"result":result,"a":a,"b":b,"age":0.,"duration":delay,
		"entry_plane":entry_plane,"exit_plane":exit_plane,"basis":Basis(Vector3.UP,yaw).scaled_local(Vector3.ONE*scale),
		"scale":scale,"yaw":yaw,"exit_yaw":exit_yaw,"position":world.player.global_position,"safe_entry":result.get("safe_entry",world.player.global_position),"layer":world.player.collision_layer,
		"mask":world.player.collision_mask,"switched":false}
	for i in 2:
		var ghost:Node3D=ghosts[i]
		var material:=_material(ghost)
		for param in ["fabric_tint","recolor_strength","sleeve_detail","join_detail"]:
			material.set_shader_parameter(param,source_mat.get_shader_parameter(param))
		for j in source.rig.get_bone_count():ghost.rig.set_bone_pose(j,source.rig.get_bone_pose(j))
		for j in source.lids.size():ghost.lids[j].visible=source.lids[j].visible
		ghost.rig.force_update_all_bone_transforms()
		var mouth:Dictionary=a if i==0 else b
		for mat in [material,material.next_pass]:
			mat.set_shader_parameter("portal_clipping",true)
			mat.set_shader_parameter("portal_plane_origin",mouth.center+mouth.normal*pair.GAP)
			mat.set_shader_parameter("portal_plane_normal",mouth.normal)
			mat.set_shader_parameter("portal_floor_arc",mouth.normal.y>.8)
			mat.set_shader_parameter("portal_axis_x",mouth.basis.x)
			mat.set_shader_parameter("portal_axis_y",mouth.basis.y)
			mat.set_shader_parameter("portal_radii",mouth.radii)
			mat.set_shader_parameter("portal_depth_bias",float(mouth.radii.y)*2.+.75)
	world.girl.hide()
	world.player.collision_layer=0;world.player.collision_mask=0
	world.player.velocity=Vector3.ZERO
	pair.reservations[world.player.get_instance_id()].expires=pair.clock+delay+.2
	_paint(0.)

func _arc_sink(mouth:Dictionary,anchor:Vector3)->float:
	# Solve the same visible inner ellipse used by the shaders for this
	# actual offset, rather than always lowering by its full central
	# radius. At the near edge the extra physical depth is small. This
	# keeps complementary portions synchronized instead of swallowing
	# the torso early while the exiting legs are still below the rim.
	var cam:Vector3=world.camera.global_basis.z.normalized()
	var n:Vector3=mouth.normal
	var h:=cam.dot(n)
	var ray:=cam-n*h
	var r:Vector2=mouth.radii
	var dir:=Vector2(ray.dot(mouth.basis.x),ray.dot(mouth.basis.y))/r
	var unit:=dir.normalized()
	var side:=Vector2(-unit.y,unit.x)
	var delta:Vector3=anchor-mouth.center
	var uv:=Vector2(delta.dot(mouth.basis.x),delta.dot(mouth.basis.y))/r
	var lateral:=uv.dot(side)
	var depth:=maxf(0.,sqrt(maxf(0.,.83*.83-lateral*lateral))-uv.dot(unit))
	return depth*h/maxf(.001,dir.length())+.024

func _paint(t:float):
	var a:Dictionary=route.a
	var b:Dictionary=route.b
	if a.stage==b.stage:
		var lag:float=route.duration-CLOSE_SECONDS
		var elapsed:float=t*route.duration
		entry_progress=smoothstep(0.,CLOSE_SECONDS,elapsed)
		exit_progress=smoothstep(lag,lag+CLOSE_SECONDS,elapsed)
	else:
		entry_progress=smoothstep(0.,.30,t)
		exit_progress=smoothstep(.82,1.,t)
	var height:float=MODEL_HEIGHT*route.scale
	var depth:float=MODEL_DEPTH*route.scale
	var entry_floor:bool=a.normal.y>.8
	var exit_floor:bool=b.normal.y>.8
	var basis:Basis=route.basis
	# Entrance and exit are moving geometry, not alpha fades; clipping
	# plane cuts the same pose and its ink wherever it intersects a mouth.
	# The front arc is below the projected floor center. Continue the
	# actual animated descent through that extra arc depth before hiding.
	var arc_entry:float=_arc_sink(a,route.entry_plane) if entry_floor else 0.
	var arc_exit:float=_arc_sink(b,route.exit_plane) if exit_floor else 0.
	var entry_depth:float=height+arc_entry if entry_floor else depth
	var entry_start:float=.02 if entry_floor else depth*.5
	var entrance:Node3D=ghosts[0]
	entrance.global_transform=Transform3D(basis,route.entry_plane+a.normal*(entry_start-entry_depth*entry_progress))
	entrance.visible=entry_progress<.999
	var outgoing_basis:Basis=Basis(Vector3.UP,route.exit_yaw).scaled_local(Vector3.ONE*float(route.scale)*float(route.result.ratio))
	var exit_basis:Basis=outgoing_basis*Basis(Vector3.RIGHT,PI) if exit_floor else outgoing_basis
	var exit_depth:float=(height if exit_floor else depth)*float(route.result.ratio)+(arc_exit if exit_floor else 0.)
	var exit_start:float=-arc_exit if exit_floor else -exit_depth*.5
	var exit:Node3D=ghosts[1]
	exit.global_transform=Transform3D(exit_basis,route.exit_plane+b.normal*(exit_start+exit_depth*exit_progress))
	exit.visible=exit_progress>.001

func advance(dt:float):
	if not active():return
	if route.get("recovering",false):
		route.recovery_wait=float(route.get("recovery_wait",0.))+dt
		if route.recovery_wait>=.2:
			route.recovery_wait=0.;_try_return()
		return
	if not pair.pair_ready() or pair.mouths[route.result.from].get("shot_serial",-1)!=route.a.get("shot_serial",-2) or pair.mouths[1-route.result.from].get("shot_serial",-1)!=route.b.get("shot_serial",-2):
		# A disappearing physical wall is a fault, not the deliberate Void
		# interaction. Never strand or resurrect Luna at unsafe coordinates.
		_recover("aperture_fault");return
	route.age+=dt
	var t:=clampf(route.age/route.duration,0.,1.)
	if route.a.stage!=route.b.stage and t>=.82 and not route.switched:
		route.switched=true
		world.player.global_position=route.result.position
		_switch_region(route.b.stage)
	_paint(t)
	if t<1.:return
	var result:Dictionary=route.result
	var at:Vector3=pair._arrival(route.b,world.collider,world.player,result.exit_offset,result.exit_shape)
	if not at.is_finite():
		pair._block(world.player,result.from,"occupied")
		_recover("occupied_arrival");return
	var exit_floor:bool=route.b.normal.y>.8
	var exit_mouth:Dictionary=route.b
	var yaw:float=route.exit_yaw
	pair._apply_portal_size(world.player,result.target_size)
	_restore()
	world.player.global_position=at
	_switch_region(result.stage)
	world.player.velocity=result.outgoing
	var gravity:float=world.GRAVITY*world.gameplay.gravity_for("AFFECTS_LUNA")*world.gameplay.luna_gravity
	var ballistic_time:float=1.5 if gravity<=.001 else (float(result.outgoing.y)+sqrt(maxf(0.,pow(float(result.outgoing.y),2.)+2.*gravity*maxf(0.,at.y))))/gravity
	world.portal_flight=maxf(.34,ballistic_time+.08)
	# Launch lock is not a permanent ban. A floor mouth can receive the
	# same Luna again after a genuine upward excursion and downward landing.
	return_mouth={"slot":1-int(result.from),"center":exit_mouth.center,"serial":exit_mouth.get("shot_serial",-1),"stage":exit_mouth.stage} if exit_floor else {}
	reentry_armed=false
	world.girl.rotation.y=yaw
	world.girl.reset_motion()
	pair.traversal_count+=1
	result.position=at;pair.last_travel=result;pair.last_rejection=""
	pair.reservations[world.player.get_instance_id()].expires=pair.clock+.12
	if exit_floor:
		flip_yaw=yaw
		flip_age=0.
		flip_duration=minf(FLOOR_FLIP_SECONDS,maxf(.16,ballistic_time))
		_apply_flip(0.)

func _switch_region(stage:Node3D):
	if stage!=world.stage and is_instance_valid(world.lake):
		world.gameplay.hud.close_hack();world.gameplay.hud.close_remote()
		world.lake.arrive_via_portal(stage)

func _restore():
	for ghost in ghosts:ghost.hide()
	world.player.collision_layer=route.layer;world.player.collision_mask=route.mask
	world.girl.show();route.clear()
	entry_progress=0.;exit_progress=0.

# X is the intentional interruption. The current two-screen sandbox
# has no authored Void. Reject that specific distant action atomically
# instead of faking the story outcome or silently teleporting Luna back.
func request_interrupt()->bool:
	if not active():
		return_mouth.clear();reentry_armed=false;return true
	if route.get("recovering",false):return true
	if not near_pair(route.a,route.b):
		pair.last_rejection="void_unavailable";return false
	var progress:=clampf(float(route.age)/maxf(float(route.duration),.001),0.,1.)
	var floor_pair:bool=route.a.normal.y>.8 and route.b.normal.y>.8
	var can_copy:bool=progress>=.16 and progress<=(.97 if floor_pair else .84)
	var exit:Vector3=pair._arrival(route.b,world.collider,world.player,route.result.exit_offset,route.result.exit_shape)
	var safe:=_return_position()
	var clone:Node3D
	# Both endpoints are prospective real capsule placements. No half-body
	# becomes an Entity when the destination is blocked or cap is reached.
	if can_copy and exit.is_finite() and is_instance_valid(world.lake):
		var sh:CapsuleShape3D=route.result.exit_shape
		var original_shape:CapsuleShape3D=world.collider.shape
		var overlap:bool=safe.is_finite() and Vector2(safe.x-exit.x,safe.z-exit.z).length()<sh.radius+original_shape.radius+.035 and safe.y<exit.y+sh.height and exit.y<safe.y+original_shape.height
		if not overlap:
			clone=world.lake.spawn_portal_clone(exit,float(route.result.target_size),route.result.outgoing,float(route.exit_yaw),route.a.center,route.b.stage)
	last_interruption={"kind":"near","progress":progress,"clone":clone.entity_id if is_instance_valid(clone) else "","entry":route.safe_entry,"exit":exit}
	_recover("intentional_near",safe)
	return true

func _return_position()->Vector3:
	var stage:Node3D=route.a.stage
	var origin:Vector3=route.safe_entry
	var shape:CapsuleShape3D=world.collider.shape
	# Revalidate permanent dry support and the real original capsule;
	# the forgotten entrance may now be blocked by another body.
	var candidates:Array[Vector3]=[origin]
	for radius:float in [.18,.34,.50,.66,.9,1.2,1.6,2.2,3.2,4.5,6.4,8.]:
		for i in 16:
			var a:=TAU*float(i)/16.
			candidates.append(origin+Vector3(cos(a),0.,sin(a))*radius)
	for p:Vector3 in candidates:
		p.y=stage.height_at(Vector2(p.x,p.z),-99.)
		if p.y< -4. or not stage.is_walkable(p) or stage.in_water(p):continue
		var exclude:Array[RID]=[world.player.get_rid()]
		var support:Dictionary=pair._ray(p+Vector3.UP*.15,p-Vector3.UP*.18,1|2|8,exclude)
		if support.is_empty() or not support.collider is StaticBody3D or support.collider.has_meta("temporary_alchemy_support") or (support.normal as Vector3).y<cos(world.player.floor_max_angle):continue
		p.y=float(support.position.y)+.065
		if pair._clear_position(p,stage,shape,world.player):return p
	return Vector3.INF

func _recover(reason:String,prepared:=Vector3.INF):
	if not active():return
	route.recovering=true;route.recovery_reason=reason;route.recovery_wait=0.
	for ghost in ghosts:ghost.hide()
	entry_progress=0.;exit_progress=0.
	return_mouth.clear();reentry_armed=false
	pair.reservations.erase(world.player.get_instance_id())
	# A valid prepared point was checked before a distinct clone was
	# installed. Its volume is checked again by the ordinary return law.
	_try_return(prepared)

func _try_return(prepared:=Vector3.INF):
	if not active():return
	var stage:Node3D=route.a.stage
	var shape:CapsuleShape3D=world.collider.shape
	var at:Vector3=prepared if prepared.is_finite() and pair._clear_position(prepared,stage,shape,world.player) else _return_position()
	if not at.is_finite():return
	_restore()
	world.player.global_position=at;world.player.velocity=Vector3.ZERO
	world.player.reset_physics_interpolation();world.girl.reset_motion()
	_switch_region(stage)
	pair.reservations.erase(world.player.get_instance_id())

# Explicit reset_player uses the existing real reset anchor immediately
# afterwards. It is not the player's portal-disconnection action.
func cancel():
	return_mouth.clear();reentry_armed=false
	if not active():return
	var position:Vector3=route.position
	var stage:Node3D=route.a.stage
	_restore()
	world.player.global_position=position
	world.player.velocity=Vector3.ZERO
	_switch_region(stage)
	pair.reservations.erase(world.player.get_instance_id())

# Permit a deliberate ballistic loop, but never immediate same-frame
# bouncing out and back while the body is still travelling upward.
func consider_reentry(previous:Vector3,incoming:Vector3):
	if return_mouth.is_empty() or active():return
	var slot:int=return_mouth.slot
	var m:Dictionary=pair.mouths[slot]
	if m.is_empty() or m.get("shot_serial",-2)!=return_mouth.serial or m.stage!=world.stage:
		return_mouth.clear();reentry_armed=false;return
	var center:Vector3=m.center
	var h:float=world.player.global_position.y-center.y
	if h>.16:reentry_armed=true
	if not reentry_armed or incoming.y>=-.08 or h>.065:return
	if previous.y>=center.y+.045:
		# _transfer still checks the real capsule's full silhouette and
		# occupied exit. Re-arming only releases the spatial lock.
		pair.locks.erase(world.player.get_instance_id())
		return_mouth.clear();reentry_armed=false

func reset_flip():
	if flip_duration<=0.:return
	flip_duration=0.
	world.girl.rotation=Vector3(0.,flip_yaw,0.)
	world.girl.position=Vector3.ZERO

func update_flight(dt:float):
	if flip_duration<=0.:return
	flip_age+=dt
	var t:=clampf(flip_age/flip_duration,0.,1.)
	if world.player.is_on_floor() and flip_age>.09:t=1.
	_apply_flip(t)
	if t>=1.:reset_flip()

func _apply_flip(t:float):
	var scale:float=world.girl.scale.x
	var spin:=Basis(Vector3.UP,flip_yaw)*Basis(Vector3.RIGHT,PI*(1.-smoothstep(0.,1.,t)))
	var mid:=Vector3.UP*MODEL_HEIGHT*.5*scale
	world.girl.basis=spin.scaled_local(Vector3.ONE*scale)
	world.girl.position=mid-spin*mid
