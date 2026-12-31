extends RefCounted
## One gameplay body, two clipped visual instances during transit. Timing is
## expressed in the authored 1280x720 world coordinates, not viewport pixels.
const Luna=preload("res://luna/luna.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const LakeGeometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const CLOSE_LIMIT:=137.
const CLOSE_SECONDS:=.66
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
var entry_progress:=0.
var exit_progress:=0.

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
	if span<=CLOSE_LIMIT:return CLOSE_SECONDS
	return lerpf(1.,1.5,smoothstep(CLOSE_LIMIT,340.,span))

func active()->bool:return not route.is_empty()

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
	var source_mat:=_material(source)
	var scale:float=source.scale.x
	var delay:=delay_for(a,b)
	var shape:CapsuleShape3D=world.collider.shape
	var entry_plane:Vector3=a.center+a.basis.x*result.entry_offset.x+a.basis.y*result.entry_offset.y
	var exit_plane:Vector3=b.center+b.basis.x*result.exit_offset.x+b.basis.y*result.exit_offset.y
	if a.normal.y<.8:entry_plane.y-=shape.height*.5
	if b.normal.y<.8:exit_plane.y-=shape.height*.5
	var yaw:float=source.rotation.y
	route={"result":result,"a":a,"b":b,"age":0.,"duration":delay,
		"entry_plane":entry_plane,"exit_plane":exit_plane,"basis":Basis(Vector3.UP,yaw).scaled_local(Vector3.ONE*scale),
		"scale":scale,"yaw":yaw,"position":world.player.global_position,"layer":world.player.collision_layer,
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
			mat.set_shader_parameter("portal_plane_origin",mouth.center+mouth.normal*.006)
			mat.set_shader_parameter("portal_plane_normal",mouth.normal)
	world.girl.hide()
	world.player.collision_layer=0;world.player.collision_mask=0
	world.player.velocity=Vector3.ZERO
	pair.reservations[world.player.get_instance_id()].expires=pair.clock+delay+.2
	_paint(0.)

func _paint(t:float):
	var a:Dictionary=route.a
	var b:Dictionary=route.b
	var close:bool=route.duration<=CLOSE_SECONDS+.001
	entry_progress=smoothstep(0.,1. if close else .30,t)
	exit_progress=smoothstep(0. if close else .82,1.,t)
	var height:float=MODEL_HEIGHT*route.scale
	var depth:float=MODEL_DEPTH*route.scale
	var entry_floor:bool=a.normal.y>.8
	var exit_floor:bool=b.normal.y>.8
	var basis:Basis=route.basis
	# Entrance and exit are moving geometry, not alpha fades; clipping
	# plane cuts the same pose and its ink wherever it intersects a mouth.
	var entry_depth:float=height if entry_floor else depth
	var entry_start:float=.02 if entry_floor else depth*.5
	var entrance:Node3D=ghosts[0]
	entrance.global_transform=Transform3D(basis,route.entry_plane+a.normal*(entry_start-entry_depth*entry_progress))
	entrance.visible=entry_progress<.999
	var exit_basis:Basis=basis*Basis(Vector3.RIGHT,PI) if exit_floor else basis
	var exit_depth:float=height if exit_floor else depth
	var exit_start:float=.0 if exit_floor else -depth*.5
	var exit:Node3D=ghosts[1]
	exit.global_transform=Transform3D(exit_basis,route.exit_plane+b.normal*(exit_start+exit_depth*exit_progress))
	exit.visible=exit_progress>.001

func advance(dt:float):
	if not active():return
	if pair.pair_mask()!=3 or pair.mouths[route.result.from].center!=route.a.center or pair.mouths[1-route.result.from].center!=route.b.center:
		cancel();return
	route.age+=dt
	var t:=clampf(route.age/route.duration,0.,1.)
	if route.a.stage!=route.b.stage and t>=.82 and not route.switched:
		route.switched=true
		world.player.global_position=route.result.position
		_switch_region(route.b.stage)
	_paint(t)
	if t<1.:return
	var result:Dictionary=route.result
	var at:Vector3=pair._arrival(route.b,world.collider,world.player,result.exit_offset)
	if not at.is_finite():
		pair._block(world.player,result.from,"occupied")
		cancel();return
	var exit_floor:bool=route.b.normal.y>.8
	var yaw:float=route.yaw
	_restore()
	world.player.global_position=at
	_switch_region(result.stage)
	world.player.velocity=result.outgoing
	world.portal_flight=.34 if not exit_floor else maxf(.34,2.*result.outgoing.y/world.GRAVITY)
	world.girl.reset_motion()
	pair.traversal_count+=1
	result.position=at;pair.last_travel=result;pair.last_rejection=""
	pair.reservations[world.player.get_instance_id()].expires=pair.clock+.12
	if exit_floor:
		flip_yaw=yaw
		flip_age=0.
		flip_duration=minf(FLOOR_FLIP_SECONDS,maxf(.16,2.*result.outgoing.y/world.GRAVITY))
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

func cancel():
	if not active():return
	var position:Vector3=route.position
	var stage:Node3D=route.a.stage
	_restore()
	world.player.global_position=position
	world.player.velocity=Vector3.ZERO
	_switch_region(stage)
	pair.reservations.erase(world.player.get_instance_id())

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
