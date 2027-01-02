extends Node3D
## Spatial aperture pair. A mouth is a checked plane on a real collider.
## The two live orthographic views share the same 3D simulation and do not
## include portal surfaces themselves (no recursive viewport render loop).
const Surface=preload("res://mechanics/portal_surface.gdshader")
const PlayerTransit=preload("res://mechanics/portal_player_transit.gd")
const OpeningArt=preload("res://mechanics/portal_opening_art.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const MIN_SCALE:=.36
const MAX_SCALE:=1.55
const STEP:=1.17
const PORTAL_LAYER:=1<<19
const COLORS:=[Color("#39c8ff"),Color("#ffb84c")]
const FLOOR_RADII:=Vector2(.48,.74)
const WALL_RADII:=Vector2(.48,.65)
const GAP:=.036
var player_transit:RefCounted
var world:Node3D
var gameplay:Node3D
var aim_scale:=1.
var mouths:Array[Dictionary]=[{},{}]
var surfaces:Array[MeshInstance3D]=[]
var materials:Array[ShaderMaterial]=[]
var cameras:Array[Camera3D]=[]
var viewports:Array[SubViewport]=[]
var preview:MeshInstance3D
var preview_mat:ShaderMaterial
var locks:Dictionary={}
var clock:=0.
var traversal_count:=0
var rejected_count:=0
var last_rejection:=""
var last_travel:Dictionary={}
var aimed:Dictionary={}
var fired:Dictionary={}
var effects:Array[Dictionary]=[]
var shot_serial:=0
var reservations:Dictionary={}
var other_routes:Dictionary={}
var blocked_until:=[0.,0.]
var rejected_at:=Vector2.INF
var reject_until:=0.

func setup(w:Node3D,g:Node3D):
	world=w;gameplay=g;name="SpatialPortalPair"
	player_transit=PlayerTransit.new();player_transit.setup(self,world)
	for i in 2:
		var mesh:=_disc()
		var mat:=ShaderMaterial.new();mat.shader=Surface
		mat.set_shader_parameter("ring_color",COLORS[i])
		mesh.material_override=mat
		add_child(mesh);mesh.hide();surfaces.append(mesh);materials.append(mat)
		var vp:=SubViewport.new();vp.name="PortalView"+str(i)
		vp.size=Vector2i(320,400)
		vp.world_3d=world.get_world_3d()
		vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(vp);viewports.append(vp)
		var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL
		cam.cull_mask=0xfffff & ~PORTAL_LAYER
		cam.near=.04;cam.far=85.
		vp.add_child(cam);cam.current=true;cameras.append(cam)
		mat.set_shader_parameter("other_view",vp.get_texture())
	preview=_disc()
	preview_mat=ShaderMaterial.new();preview_mat.shader=Surface
	preview_mat.set_shader_parameter("preview",true)
	preview.material_override=preview_mat
	add_child(preview);preview.hide()

func _disc()->MeshInstance3D:
	var mesh:=QuadMesh.new();mesh.size=Vector2(2.,2.)
	var model:=MeshInstance3D.new();model.mesh=mesh
	model.layers=PORTAL_LAYER
	model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model

func _aim_active()->bool:
	if is_instance_valid(gameplay) and ((is_instance_valid(gameplay.hand_carry) and gameplay.hand_carry.busy()) or (is_instance_valid(gameplay.ride) and gameplay.ride.busy())):return false
	return not player_transit.active() and is_instance_valid(gameplay) and is_instance_valid(gameplay.hud) and gameplay.eyes_open() and gameplay.tool_is_carried("portal-gun") and gameplay.active_tool=="portal-gun" and gameplay.hud.hud.active_tool()=="portal-gun" and not gameplay.hud._selected_pocket() and not gameplay.modal() and not gameplay.hud.hud.bag_open

func pair_mask()->int:
	return int(not mouths[0].is_empty())+2*int(not mouths[1].is_empty())

func portal_ready(slot:int)->bool:
	return slot in [0,1] and not mouths[slot].is_empty() and float(mouths[slot].get("opening",1.))>=1.

func pair_ready()->bool:
	return portal_ready(0) and portal_ready(1)

func clear_pair()->bool:
	if not player_transit.request_interrupt():return false
	for id in other_routes:other_routes[id].cancelled=true
	for e in effects:
		if is_instance_valid(e.model):e.model.queue_free()
	effects.clear()
	mouths=[{},{}];locks.clear();preview.hide();aimed.clear();fired.clear()
	for i in 2:
		surfaces[i].hide()
		viewports[i].render_target_update_mode=SubViewport.UPDATE_DISABLED
		materials[i].set_shader_parameter("connected",false)
		materials[i].set_shader_parameter("opening",0.)
	return true

func adjust_aim(steps:float):
	if not _aim_active():return
	aim_scale=clampf(aim_scale*pow(STEP,steps),MIN_SCALE,MAX_SCALE)

func _ray(a:Vector3,b:Vector3,mask:int=1|8,exclude:Array[RID]=[])->Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(a,b,mask)
	query.exclude=exclude
	query.hit_back_faces=true
	return world.get_world_3d().direct_space_state.intersect_ray(query)

func _screen_ray(p:Vector2,mask:int)->Dictionary:
	var a:Vector3=world.camera.project_ray_origin(p)
	return _ray(a,a+world.camera.project_ray_normal(p)*75.,mask,[world.player.get_rid()])

func _radii(n:Vector3,scale_value:float)->Vector2:
	return (FLOOR_RADII if n.y>.8 else WALL_RADII)*scale_value

func candidate(screen:Vector2,scale_value:float=-1.)->Dictionary:
	if not screen.is_finite() or not world.get_viewport().get_visible_rect().has_point(screen):return {}
	var s:=clampf(aim_scale if scale_value<0. else scale_value,MIN_SCALE,MAX_SCALE)
	var stage:Node3D=world.stage
	# Camera rays ignore invisible foreground barriers except when the
	# player intentionally opens the actual geometry, or the point lies
	# on a verified dry visible cliff face in the original illustration.
	var hit:=_screen_ray(screen,1|8)
	if not hit.is_empty() and absf(hit.normal.y)<.2:
		var wall:=_surface_candidate(hit,stage,s)
		if not wall.is_empty() and (stage.underlayer_visible or _visible_wall(stage,wall.center)):
			return wall
	hit=_screen_ray(screen,1)
	if hit.is_empty():return {}
	return _surface_candidate(hit,stage,s)

func _visible_wall(stage:Node3D,p:Vector3)->bool:
	return stage.underlayer_visible or (stage.has_method("portal_wall_visible") and stage.portal_wall_visible(p))

func _surface_candidate(hit:Dictionary,stage:Node3D,s:float)->Dictionary:
	if hit.collider.has_meta("temporary_alchemy_support"):return {}
	var center:Vector3=hit.position
	var n:Vector3=hit.normal.normalized()
	if absf(n.y)>.8:
		n=Vector3.UP
	elif absf(n.y)<.2:
		n.y=0.;n=n.normalized()
		if not stage.is_walkable(center+n*.13):n=-n
		if not stage.is_walkable(center+n*.13):return {}
	else:return {}
	var x:Vector3=Vector3.RIGHT if n.y>.8 else Vector3.UP.cross(n).normalized()
	var y:Vector3=n.cross(x).normalized()
	var basis:=Basis(x,y,n)
	var radii:=_radii(n,s)
	var out:Dictionary={"center":center,"normal":n,"basis":basis,"radii":radii,"size":s,"stage":stage,"surface":hit.rid,"valid":false}
	out.valid=_fits_surface(out) and _line_clear(out)
	return out

func _line_clear(m:Dictionary)->bool:
	var origin:Vector3=world.player.global_position+Vector3.UP*(.60*world.physical_size)
	var end:Vector3=m.center+m.normal*.025
	if origin.distance_to(end)<.04:return false
	var hit:=_ray(origin,end,1|8,[world.player.get_rid()])
	return hit.is_empty() or (hit.position as Vector3).distance_to(end)<.05

func _fits_surface(m:Dictionary)->bool:
	var n:Vector3=m.normal
	var center:Vector3=m.center
	var basis:Basis=m.basis
	var radius:Vector2=m.radii
	var stage:Node3D=m.stage
	for i in 25:
		var angle:=TAU*float(i)/24.
		var edge:=Vector2.ZERO if i==24 else Vector2(cos(angle),sin(angle))*(radius+Vector2.ONE*.035)
		var p:Vector3=center+basis.x*edge.x+basis.y*edge.y
		var touch:=_ray(p+n*.09,p-n*.09)
		if touch.is_empty() or touch.rid!=m.surface or absf(touch.normal.dot(n))<.97 or absf(touch.position.distance_to(p))>.035:return false
		if n.y>.8:
			if not stage.is_walkable(p) or stage.in_water(p):return false
		elif not _visible_wall(stage,p) or p.y<.075:return false
	return true

func slot_valid(m:Dictionary,slot:int)->bool:
	if m.is_empty() or not m.valid:return false
	return _separated_mouths(m,mouths[1-slot])

func _separated_mouths(m:Dictionary,other:Dictionary)->bool:
	if m.is_empty() or other.is_empty() or other.stage!=m.stage:return true
	# On the same plane, use the actual ellipse separation rather than
	# an arbitrary circular radius. At corners be conservative so the
	# two apertures cannot overlap or create a trivial collision loop.
	var delta:Vector3=m.center-other.center
	if absf(m.normal.dot(other.normal))>.98 and absf(delta.dot(m.normal))<.08:
		var local:Vector3=(m.basis as Basis).inverse()*delta
		var clearance:Vector2=m.radii+other.radii+Vector2.ONE*.075
		return (Vector2(local.x,local.y)/clearance).length_squared()>1. and delta.length()>.55
	return delta.length()>(m.radii as Vector2).length()+(other.radii as Vector2).length()+.06

func fire(screen:Vector2,slot:int)->bool:
	if not _aim_active() or slot not in [0,1] or gameplay.hud.is_pointer_over_ui(screen):return false
	var m:=candidate(screen)
	if not slot_valid(m,slot):
		rejected_count+=1;last_rejection="surface";rejected_at=screen;reject_until=clock+.25;return false
	# Do not strand an accepted pending shot when a second input arrives
	# in the same frame. The usual pose_tool path supplies the live emitter.
	if not fired.is_empty():emit_shot(gameplay._muzzle(fired.target))
	m["was_underlayer"]=m.stage.underlayer_visible
	shot_serial+=1
	m["shot_serial"]=shot_serial
	m["opening"]=-1.
	mouths[slot]=m
	var target:Vector3=m.center+m.normal*.045
	fired={"slot":slot,"target":target,"serial":shot_serial,"fallback":gameplay._muzzle(target),"deadline":clock+.12}
	locks.clear()
	_install(slot)
	last_rejection="";reject_until=0.
	_refresh_links()
	return true

func _install(slot:int):
	var m:Dictionary=mouths[slot]
	var r:Vector2=m.radii
	surfaces[slot].global_transform=Transform3D((m.basis as Basis).scaled_local(Vector3(r.x,r.y,1.)),m.center+m.normal*GAP)
	surfaces[slot].hide()
	materials[slot].set_shader_parameter("opening",0.)

func _refresh_links():
	var paired:bool=pair_mask()==3
	for i in 2:
		materials[i].set_shader_parameter("connected",pair_ready())
		viewports[i].render_target_update_mode=SubViewport.UPDATE_ALWAYS if paired and mouths[i].stage==world.stage and DisplayServer.get_name()!="headless" else SubViewport.UPDATE_DISABLED
		if paired:
			_update_optics(i)

func _update_optics(slot:int):
	# A live look into the other end's real world, with the original
	# hybrid art projection kept at its authored camera angle. A free
	# perspective view underneath the painted plate would expose its
	# missing backs; the camera remains intentionally 2.5D like Luna's.
	var other:Dictionary=mouths[1-slot]
	var entrance:Dictionary=mouths[slot]
	var cam:Camera3D=cameras[slot]
	# Compensate for projected floor foreshortening. A 320x400 texture on
	# a horizontal oval distorts Luna into a pancake in the aperture.
	var t:Basis=entrance.basis
	var radius:Vector2=entrance.radii
	var ex:Vector2=world.camera.unproject_position(entrance.center+t.x*radius.x)-world.camera.unproject_position(entrance.center-t.x*radius.x)
	var ey:Vector2=world.camera.unproject_position(entrance.center+t.y*radius.y)-world.camera.unproject_position(entrance.center-t.y*radius.y)
	var aspect:=clampf(ex.length()/maxf(1.,ey.length()),.6,2.1)
	var image_size:=Vector2i(320,roundi(320./aspect))
	if absi(viewports[slot].size.y-image_size.y)>2:viewports[slot].size=image_size
	cam.global_basis=world.camera.global_basis
	var target:Vector3=other.center+other.normal*.28+Vector3.UP*.15
	cam.global_position=target+cam.global_basis.z*Stage.DISTANCE
	cam.size=maxf(1.45,(other.radii as Vector2).y*2.45)

func tick(dt:float):
	clock+=dt
	_tick_effects(dt)
	for id in reservations.keys():
		if reservations[id].expires<=clock:reservations.erase(id)
	# Per-body lock survives travel until both aperture neighborhoods are
	# vacated. Replacement/clear resets the pair, never creates bodies.
	for id in locks.keys():
		var b:Variant=locks[id]
		if not is_instance_valid(b):
			locks.erase(id);continue
		if (b==world.player and player_transit.active()) or other_routes.has(id):continue
		if not _near_any(b):locks.erase(id)
	# If the physical-layer view is closed, remove an aperture that was
	# only valid on the exposed underlayer rather than leave a floating
	# door over painted bushes or sky.
	for i in 2:
		var m:Dictionary=mouths[i]
		if not m.is_empty() and m.normal.y<.8 and not m.stage.underlayer_visible and m.get("was_underlayer",false):
			if not _fits_surface(m):
				mouths[i]={};surfaces[i].hide();_refresh_links()
			else:m["was_underlayer"]=false
		materials[i].set_shader_parameter("time_value",clock)
		materials[i].set_shader_parameter("blocked",clampf((blocked_until[i]-clock)/.20,0.,1.))
	_tick_other_routes(dt)
	if pair_mask()==3:
		for i in 2:
			var live:bool=mouths[i].stage==world.stage and DisplayServer.get_name()!="headless"
			var next_mode:=SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
			if viewports[i].render_target_update_mode!=next_mode:viewports[i].render_target_update_mode=next_mode
			if live:_update_optics(i)
		_travel_rigid_bodies()
	preview.hide();aimed.clear()
	if not _aim_active():return
	var screen:Vector2=gameplay.mouse_pos
	if gameplay.hud.is_pointer_over_ui(screen):return
	var m:=candidate(screen)
	if m.is_empty():return
	aimed=m
	# When aiming at an existing mouth do not veil its true colored rim.
	for existing in mouths:
		if not existing.is_empty() and (m.center as Vector3).distance_to(existing.center)<.08 and absf(m.size-existing.size)<.02:return
	var r:Vector2=m.radii
	preview.global_transform=Transform3D((m.basis as Basis).scaled_local(Vector3(r.x,r.y,1.)),m.center+m.normal*(GAP+.012))
	var rejected_here:bool=clock<reject_until and screen.distance_to(rejected_at)<12.
	preview_mat.set_shader_parameter("valid_fit",(slot_valid(m,0) or slot_valid(m,1)) and not rejected_here)
	preview.show()

# The actual held model provides the launch point. The aperture transforms
# are reserved on accepted placement but no visible ring or traversal exists
# before this finite flight reaches the checked plane.
func emit_shot(start:Vector3):
	if fired.is_empty():return
	var shot:=fired.duplicate()
	fired.clear()
	var slot:int=shot.slot
	var m:Dictionary=mouths[slot]
	if m.is_empty() or m.get("shot_serial",-1)!=shot.serial:return
	var effect:=OpeningArt.new()
	add_child(effect)
	effect.setup(start,shot.target,world.camera,COLORS[slot],m)
	effects.append({"model":effect,"slot":slot,"serial":shot.serial})

func _tick_effects(dt:float):
	# A rapid tool switch cannot leave a hidden half-installed mouth.
	if not fired.is_empty() and clock>=float(fired.deadline):
		emit_shot(fired.fallback)
	var linked_before:=pair_ready()
	for i in range(effects.size()-1,-1,-1):
		var e:Dictionary=effects[i]
		var slot:int=e.slot
		var m:Dictionary=mouths[slot]
		if m.is_empty() or m.get("shot_serial",-1)!=e.serial:
			if is_instance_valid(e.model):e.model.queue_free()
			effects.remove_at(i);continue
		var progress:float=e.model.advance(dt)
		m["opening"]=progress
		if progress>=0.:
			surfaces[slot].show()
			materials[slot].set_shader_parameter("opening",maxf(.001,progress))
		if progress>=1.:
			e.model.queue_free();effects.remove_at(i)
	if pair_ready()!=linked_before:_refresh_links()

func _near_any(body:Node3D)->bool:
	for m in mouths:
		if m.is_empty():continue
		var p:Vector3=body.global_position+(Vector3.UP*.3 if m.normal.y<.8 else Vector3.ZERO)
		if p.distance_to(m.center)<maxf((m.radii as Vector2).length()+.40,.75):return true
	return false

func _shape(body:Node3D)->CollisionShape3D:
	if body==world.player:return world.collider
	if body==world.canonical_luna:return world.canonical_luna_state.collider_for(body)
	return body.get("collider") as CollisionShape3D

func _body_fits(m:Dictionary,shape:CapsuleShape3D)->bool:
	var r:Vector2=m.radii
	var half:float=shape.radius+.035
	# A vertical wall must hold the full standing silhouette. The floor
	# mouth fits the horizontal capsule footprint, not its standing height.
	return half<r.x*.94 and (half if m.normal.y>.8 else shape.height*.5+.045)<r.y*.94

func _inside_ellipse(m:Dictionary,p:Vector3,shape:CapsuleShape3D)->bool:
	var local:Vector3=(m.basis as Basis).inverse()*(p-m.center)
	var r:Vector2=m.radii
	var x:=maxf(.04,r.x-shape.radius*.38)
	var y:=maxf(.04,r.y-(shape.radius if m.normal.y>.8 else shape.height*.35)*.38)
	return Vector2(local.x/x,local.y/y).length_squared()<=1.

func _offset_at(m:Dictionary,body:Node3D,shape:CapsuleShape3D)->Vector2:
	var point:Vector3=body.global_position+(Vector3.UP*shape.height*.5 if m.normal.y<.8 else Vector3.ZERO)
	var local:Vector3=(m.basis as Basis).inverse()*(point-m.center)
	return Vector2(local.x,local.y)

func _offset_fits(m:Dictionary,shape:CapsuleShape3D,offset:Vector2)->bool:
	var radii:Vector2=m.radii*.97
	var radius:float=shape.radius+.012
	var rod_half:float=maxf(0.,shape.height*.5-shape.radius) if m.normal.y<.8 else 0.
	for i in 20:
		var angle:=TAU*float(i)/20.
		var sample:=Vector2(cos(angle),sin(angle))*radius
		if rod_half>0.:sample.y+=signf(sample.y)*rod_half
		if ((offset+sample)/radii).length_squared()>1.:return false
	return true

func _entry(body:Node3D,previous:Vector3,incoming:Vector3,shape:CapsuleShape3D,slot:int)->bool:
	var m:Dictionary=mouths[slot]
	var at:Vector3=body.global_position
	if (at.x>20.)!=(m.center.x>20.):return false
	if m.normal.y>.8:
		if absf(at.y-m.center.y)>.065 or incoming.y>.6:return false
		# Walking contact or falling onto the real floor disk. Stationary
		# bodies do not teleport merely because a portal was fired under them.
		return _inside_ellipse(m,at,shape) and (Vector2(incoming.x,incoming.z).length()>.06 or incoming.y<-.12 or previous.y-at.y>.015)
	var center:Vector3=at+Vector3.UP*shape.height*.5
	var dist:float=(center-m.center).dot(m.normal)
	return dist>=-.035 and dist<=shape.radius+.105 and incoming.dot(m.normal)<-.08 and _inside_ellipse(m,center,shape)

func _arrival(m:Dictionary,shape_node:CollisionShape3D,body:Node3D,offset:Vector2,scaled:CapsuleShape3D=null)->Vector3:
	var sh:CapsuleShape3D=shape_node.shape if scaled==null else scaled
	var n:Vector3=m.normal
	var point:Vector3=m.center+m.basis.x*offset.x+m.basis.y*offset.y+n*(.065 if n.y>.8 else sh.radius+.085)
	if n.y<.8:point.y-=sh.height*.5
	if point.y<.045:point.y=.045
	return point if _clear_position(point,m.stage,sh,body) else Vector3.INF

func _clear_position(point:Vector3,stage:Node3D,sh:CapsuleShape3D,body:Node3D)->bool:
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=sh;q.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP*(sh.height*.5+.008))
	q.collision_mask=1|2|4|8;q.exclude=[body.get_rid()];q.margin=.004
	if not stage.is_walkable(point) or not world.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return false
	for id in reservations:
		if id==body.get_instance_id():continue
		var other:Dictionary=reservations[id]
		var at:Vector3=other.position
		if Vector2(point.x-at.x,point.z-at.z).length() < sh.radius+other.radius+.05 and point.y<at.y+other.height and at.y<point.y+sh.height:return false
	return true

func _transfer(body:Node3D,previous:Vector3,incoming:Vector3,deferred:=false)->Dictionary:
	if body.has_meta("alchemy_sink_active") or body.has_meta("alchemy_ghost_active") or (body.has_method("in_stasis") and body.in_stasis()):return {}
	if not pair_ready() or locks.has(body.get_instance_id()):return {}
	var collider:=_shape(body)
	if not is_instance_valid(collider) or not collider.shape is CapsuleShape3D:return {}
	var shape:CapsuleShape3D=collider.shape
	for i in 2:
		var a:Dictionary=mouths[i]
		if not _entry(body,previous,incoming,shape,i):continue
		var b:Dictionary=mouths[1-i]
		var current:float=world.physical_size if body==world.player else world.canonical_luna_state.physical_size if body==world.canonical_luna else body.size_current if body is RigidBody3D else body.body_size
		var ratio:float=b.size/a.size
		var target:=current*ratio
		if not _valid_size(body,target):
			_block(body,i,"size");return {}
		var exit_shape:=CapsuleShape3D.new()
		exit_shape.radius=shape.radius*ratio;exit_shape.height=shape.height*ratio
		if not _body_fits(a,shape) or not _body_fits(b,exit_shape):
			_block(body,i,"size");return {}
		var local:=_offset_at(a,body,shape)
		if not _offset_fits(a,shape,local):continue
		# Preserve the tangential coordinate through the matched planes.
		# Preserve normalized tangential coordinate across the openings.
		# The body and its actual capsule are scaled by the same ratio.
		var exit_offset:=Vector2(-local.x,local.y)*ratio
		for j in 8:
			if _offset_fits(b,exit_shape,exit_offset):break
			exit_offset*=.70
		if not _offset_fits(b,exit_shape,exit_offset):
			_block(body,i,"size");return {}
		var at:=_arrival(b,collider,body,exit_offset,exit_shape)
		if not at.is_finite():
			_block(body,i,"occupied");return {}
		var mapping:Basis=(b.basis as Basis)*Basis(Vector3.UP,PI)*(a.basis as Basis).inverse()
		var v:Vector3=mapping*incoming
		# Ground ingress has no downwards falling vector. Give it a modest
		# outward vault so the actor visibly clears the exit instead of
		# instantly landing on (and re-entering) the same surface.
		var normal:Vector3=b.normal
		var minimum:float=(5.2 if normal.y>.8 else 3.2) if body==world.player else (3.4 if normal.y>.8 else .95)
		var push:=maxf(0.,minimum-v.dot(normal))
		v+=normal*push
		locks[body.get_instance_id()]=body
		reservations[body.get_instance_id()]={"position":at,"radius":exit_shape.radius,"height":exit_shape.height,"expires":clock+.12}
		var result:Dictionary={"id":body.get_instance_id(),"from":i,"incoming":incoming,"outgoing":v,"position":at,"stage":b.stage,"entry_offset":local,"exit_offset":exit_offset,"target_size":target,"ratio":ratio,"exit_shape":exit_shape}
		if not deferred:
			traversal_count+=1;last_rejection="";last_travel=result
		return result
	return {}

func _valid_size(body:Node3D,value:float)->bool:
	if not is_finite(value):return false
	if body is RigidBody3D:
		var spec:Dictionary=body.parameters.get_spec(body.species,"size")
		return not spec.is_empty() and value>=float(spec.min) and value<=float(spec.max)
	return value>=.55 and value<=1.55

func _apply_portal_size(body:Node3D,value:float):
	if body==world.player:
		world.size_goal=value;world.size_velocity=0.;world._write_body_size(value)
	elif body==world.canonical_luna:world.lake.control_foundation.write_original_portal_size(value)
	elif body is RigidBody3D:body.apply_portal_size(value)
	else:
		body.size_goal=value;body.size_velocity=0.;body._write_size(value)

func _block(body:Node3D,slot:int,reason:String):
	rejected_count+=1;last_rejection=reason
	locks[body.get_instance_id()]=body
	blocked_until[slot]=clock+.20

func step_player(previous:Vector3,incoming:Vector3)->bool:
	# A prone capsule is never passed to the upright portal fit law.
	# Waking restores its original actual footprint before travel.
	if is_instance_valid(gameplay.luna_nap) and gameplay.luna_nap.active():
		if _near_any(world.player):gameplay.luna_nap.request_wake()
		return false
	if (is_instance_valid(gameplay.hand_carry) and gameplay.hand_carry.busy()) or (is_instance_valid(gameplay.ride) and gameplay.ride.busy()):return false
	player_transit.consider_reentry(previous,incoming)
	var result:=_transfer(world.player,previous,incoming,true)
	if result.is_empty():return false
	player_transit.reset_flip()
	gameplay.cancel_pointer()
	gameplay.click_goal=Vector3.INF;gameplay.click_run=false
	result["safe_entry"]=previous
	player_transit.begin(result)
	return true

func _travel_rigid_bodies():
	for b:RigidBody3D in gameplay.foxes.values():
		if not is_instance_valid(b) or b.stored or b.held or b.freeze or b.portal_pending():continue
		var v:Vector3=b.sim_velocity()
		var previous:Vector3=b.previous
		var measured:Vector3=(b.global_position-previous)*Engine.physics_ticks_per_second/b.time_pace
		if measured.length()>v.length() and measured.length()<14.:v=measured
		var result:=_transfer(b,previous,v,true)
		if not result.is_empty():_begin_other_route(b,previous,result)

func step_clone(body:CharacterBody3D,previous:Vector3,incoming:Vector3):
	# The selected hero always uses the sole actual actor transit. It
	# must never also acquire a passive route in the same native tick.
	if body==world.player:return false
	var result:=_transfer(body,previous,incoming,true)
	if result.is_empty():return false
	_begin_other_route(body,previous,result)
	return true

func _begin_other_route(body:Node3D,previous:Vector3,result:Dictionary):
	var id:=body.get_instance_id()
	var a:Dictionary=mouths[result.from].duplicate()
	var b:Dictionary=mouths[1-result.from].duplicate()
	var time:float=0. if a.stage==b.stage else player_transit.delay_for(a,b)
	other_routes[id]={"body":body,"entry":previous,"a":a,"b":b,"result":result,"remaining":time,"duration":time,"cancelled":false}
	reservations[id].expires=INF
	if body==world.canonical_luna:
		var accepted:bool=world.lake.control_foundation.begin_original_route()
		assert(accepted)
	else:body.begin_portal_route()
	if time<=0.:_tick_other_routes(0.)

func _route_matches(trip:Dictionary)->bool:
	if not pair_ready():return false
	var a:Dictionary=mouths[trip.result.from]
	var b:Dictionary=mouths[1-trip.result.from]
	return a.shot_serial==trip.a.shot_serial and b.shot_serial==trip.b.shot_serial

func _find_return(trip:Dictionary)->Vector3:
	var body:Node3D=trip.body
	var sh:CapsuleShape3D=_shape(body).shape
	var original:Vector3=trip.entry
	original.y=maxf(.065,original.y)
	if _clear_position(original,trip.a.stage,sh,body):return original
	# Same region, actual capsule fit. If every safe place is obstructed,
	# keep this same traveller safely in transit and retry, not a respawn.
	for distance in [.18,.34,.50,.66,.9,1.2,1.6,2.2,3.2,4.5,6.4,8.]:
		for i in 20:
			var a:=TAU*float(i)/20.
			var at:=original+Vector3(cos(a),0.,sin(a))*float(distance)
			if _clear_position(at,trip.a.stage,sh,body):return at
	return Vector3.INF

func _tick_other_routes(dt:float):
	for id in other_routes.keys():
		var trip:Dictionary=other_routes[id]
		var body:Node3D=trip.body
		if not is_instance_valid(body):
			other_routes.erase(id);reservations.erase(id);locks.erase(id);continue
		if not _route_matches(trip):trip.cancelled=true
		trip.remaining=maxf(0.,trip.remaining-dt)
		if not trip.cancelled and trip.remaining>0.:continue
		var result:Dictionary=trip.result
		var at:=Vector3.INF
		if not trip.cancelled:
			at=_arrival(trip.b,_shape(body),body,result.exit_offset,result.exit_shape)
			if not at.is_finite():_block(body,result.from,"occupied");trip.cancelled=true
		if trip.cancelled:at=_find_return(trip)
		if not at.is_finite():continue
		if not trip.cancelled:_apply_portal_size(body,result.target_size)
		if body==world.canonical_luna:world.lake.control_foundation.finish_original_route(at,result.outgoing if not trip.cancelled else Vector3.ZERO)
		else:body.finish_portal_route(at,result.outgoing if not trip.cancelled else Vector3.ZERO)
		locks[id]=body
		reservations.erase(id)
		other_routes.erase(id)
		if not trip.cancelled:
			var shape:CapsuleShape3D=_shape(body).shape
			reservations[id]={"position":at,"radius":shape.radius,"height":shape.height,"expires":clock+.12}
			result.position=at;last_travel=result;last_rejection="";traversal_count+=1
