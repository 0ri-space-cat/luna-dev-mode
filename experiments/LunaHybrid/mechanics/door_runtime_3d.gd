extends Node3D
## The one physical carried root and temporary address thresholds. A threshold
## is not an inventory artifact; no address can create a room that is absent.
const Tools=preload("res://tools3d/held_tools.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
const ID:="luna-door"
const ROOT:="LUNA_ROOM_DOOR"
const PREFIX:="LUNA_TEMP_DOOR_"
const SCALE:=2.05
const HALF_WIDTH:=.44
const OPEN_WIDTH:=.74
const OPEN_HEIGHT:=1.12
const DEPTH:=.68
const REACH:=1.6
const MAX_ENDS:=12
const WALK_SPEED:=1.65
const ENTRY_SECONDS:=.55
const EXIT_SECONDS:=.63
var world:Node3D
var gameplay:Node
var inventory:Node3D
var root_row:Dictionary={}
var ends:Array[Dictionary]=[]
var target:="" # No inaccessible pocket or unvisited address is invented.
var known:Dictionary={"MEADOWS":true}
var trip:Dictionary={}
var age:=0.
var fade:ColorRect
var hint:Label3D
var proof_log:Array[String]=[]
func setup(g:Node):
	gameplay=g;world=g.world;inventory=g.inventory
	name="AddressDoorRuntime"
	var layer:=CanvasLayer.new();layer.layer=68;add_child(layer)
	fade=ColorRect.new();fade.color=Color("#181226");fade.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.add_child(fade);fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);fade.hide()
	hint=Label3D.new();hint.billboard=BaseMaterial3D.BILLBOARD_ENABLED;hint.font_size=29;hint.pixel_size=.005;hint.outline_size=5;hint.modulate=Color("#f9eaff");add_child(hint);hint.hide()
func busy()->bool:return not trip.is_empty()
func region()->String:return "DUPLICATION_LAKE" if world.lake.inside else "MEADOWS"
func _stage(id:String)->Node3D:
	return world.lake.cave if id=="DUPLICATION_LAKE" else world.lake.meadow if id=="MEADOWS" else null
func _address_ok(value:Variant)->bool:
	return value is String and value.is_valid_identifier() and value.length()<=96 and is_instance_valid(_stage(value))
func _valid()->bool:
	return not world.player.has_meta("alchemy_sink_active") and not busy() and not gameplay.modal() and gameplay.eyes_open() and not gameplay.portals.player_transit.active() and not get_tree().paused and world.player.is_on_floor() and (not ("phantom_wand" in gameplay) or not gameplay.phantom_wand.active()) and (not ("camera_runtime" in gameplay) or not gameplay.camera_runtime.released_luna)
func _floor(stage:Node3D,p:Vector3)->Vector3:
	if not is_instance_valid(stage):return Vector3.INF
	p.y=stage.height_at(Vector2(p.x,p.z),-99.)
	if p.y< -4. or not stage.is_walkable(p) or stage.in_water(p):return Vector3.INF
	var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.15,p-Vector3.UP*.18,1)
	var h:=world.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or h.collider.has_meta("temporary_alchemy_support") or h.normal.y<.85 or absf(h.position.y-p.y)>.07:return Vector3.INF
	return Vector3(p.x,h.position.y,p.z)
func _shape_clear(p:Vector3,shape:Shape3D,exclude:Array[RID])->bool:
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,p);q.collision_mask=1|2|4|8;q.exclude=exclude
	return world.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func _rids(extra:RID=RID())->Array[RID]:
	var result:Array[RID]=[world.player.get_rid()]
	if extra.is_valid():result.append(extra)
	return result
func _fits_luna()->bool:
	var shape:CapsuleShape3D=world.collider.shape
	return shape.radius*2.+.05<OPEN_WIDTH and shape.height+.07<OPEN_HEIGHT
func _stand(stage:Node3D,p:Vector3,except:RID=RID())->bool:
	var f:=_floor(stage,p)
	if not f.is_finite() or absf(f.y-p.y)>.08:return false
	var cap:CapsuleShape3D=world.collider.shape
	for off:Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var edge:=_floor(stage,f+off*cap.radius)
		if not edge.is_finite() or absf(edge.y-f.y)>.085:return false
	return _shape_clear(f+Vector3.UP*(cap.height*.5+.055),cap,_rids(except))
func _path(stage:Node3D,a:Vector3,b:Vector3,except:RID=RID())->bool:
	for i in 9:
		if not _stand(stage,a.lerp(b,float(i)/8.),except):return false
	return true
func _threshold(stage:Node3D,p:Vector3,except:RID=RID())->bool:
	for x:float in [-HALF_WIDTH,0.,HALF_WIDTH]:
		for z:float in [-.12,.0,.12]:
			var f:=_floor(stage,p+Vector3(x,0,z))
			if not f.is_finite() or absf(f.y-p.y)>.055:return false
	var envelope:=BoxShape3D.new();envelope.size=Vector3(HALF_WIDTH*2.,1.24,.24)
	if not _shape_clear(p+Vector3.UP*.66,envelope,_rids(except)):return false
	return _fits_luna() and _path(stage,p+Vector3.BACK*DEPTH,p-Vector3.BACK*.20,except)
func _spaced(id:String,p:Vector3)->bool:
	var gate:Vector3=Lake.ground_point(Lake.GATE) if id=="DUPLICATION_LAKE" else Stage.ground_point(world.lake.MEADOW_GATE)
	if gate.distance_to(p)<1.85:return false
	for row in [root_row]+ends:
		if not row.is_empty() and row.location==id and row.point.distance_to(p)<1.40:return false
	return true
func _model(row:Dictionary,model:Node3D)->Node3D:
	# Reuse the approved portable model as the leaf, not a pasted image.
	# Its frame remains anchored while the original model swings on a hinge.
	var art:=Node3D.new();art.name="DoorThreshold";row.body.add_child(art)
	var frame:=Node3D.new();frame.name="FixedFrame";art.add_child(frame)
	for x in [-.40,.40]:Tools._box(frame,Vector3(x,.59,0.),Vector3(.095,1.18,.18),.025,"c565e3",.008)
	Tools._box(frame,Vector3(0,1.18,0),Vector3(.89,.10,.18),.028,"d384e5",.007)
	Tools._box(frame,Vector3(0,.035,0),Vector3(.89,.07,.22),.018,"9667c9",.005)
	var hinge:=Node3D.new();hinge.name="Hinge";art.add_child(hinge);hinge.position.x=-.40
	model.reparent(hinge,false);model.transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*SCALE),Vector3(.40,.12*SCALE,0.));model.show()
	var interior:=MeshInstance3D.new();interior.name="DarkAddressPlane";var plane:=QuadMesh.new();plane.size=Vector2(OPEN_WIDTH,OPEN_HEIGHT);interior.mesh=plane
	interior.position=Vector3(0,OPEN_HEIGHT*.5+.05,-.13)
	var paint:=StandardMaterial3D.new();paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;paint.albedo_color=Color("#35244d");paint.cull_mode=BaseMaterial3D.CULL_DISABLED;interior.material_override=paint;art.add_child(interior);interior.hide()
	row.hinge=hinge;row.art=art;row.interior=interior;row.open=0.
	frame.hide();row.frame=frame
	var closed:CollisionShape3D=row.body.get_node_or_null("DoorClosedCollision")
	if closed==null:
		for c in row.body.get_children():
			if c is CollisionShape3D:closed=c;break
	row.closed_collider=closed
	var rails:Array[CollisionShape3D]=[]
	for x in [-.40,.40]:
		var col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.095,1.18,.18);col.shape=box;col.position=Vector3(x,.59,0.);col.disabled=true;row.body.add_child(col);rails.append(col)
	var top:=CollisionShape3D.new();var top_box:=BoxShape3D.new();top_box.size=Vector3(.89,.10,.18);top.shape=top_box;top.position=Vector3(0,1.18,0);top.disabled=true;row.body.add_child(top);rails.append(top)
	row.rails=rails
	return art
func _open(row:Dictionary,t:float):
	if row.is_empty() or not is_instance_valid(row.get("art")):return
	var old:bool=row.open>.1
	row.open=clampf(t,0.,1.);row.hinge.rotation.y=PI*.57*row.open
	if old!=(row.open>.1):
		row.closed_collider.set_deferred("disabled",row.open>.1)
		for col in row.rails:col.set_deferred("disabled",row.open<=.1)
	row.frame.visible=row.open>.001;row.interior.visible=row.open>.1
func place_from_screen(screen:Vector2)->bool:
	if not inventory.carried(ID):return false
	if not _valid() or not screen.is_finite() or gameplay.hud.is_pointer_over_ui(screen):return false
	var hit:Dictionary=gameplay.cursor_ray(screen,1|4)
	if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<.85:return false
	var at:=_floor(world.stage,hit.position)
	if not at.is_finite() or at.distance_to(world.player.position)>REACH or at.distance_to(world.player.position)<DEPTH+.10 or not inventory._clear_line(at+Vector3.UP*.15) or not _spaced(region(),at) or not _threshold(world.stage,at):return false
	var r:Dictionary=inventory.record(ID)
	# Same physical RID/model and ordinary active selection, but upright
	# instead of the loose-artifact fall. The threshold is anchored.
	r.carried=false;gameplay.detach_held_artifact(ID)
	var b:RigidBody3D=r.body;b.freeze=true;b.global_transform=Transform3D(Basis.IDENTITY,at);b.show();b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO
	r.collider.shape=BoxShape3D.new();r.collider.shape.size=Vector3(.89,1.30,.20);r.collider.position=Vector3.UP*.65
	b.collision_layer=4;b.collision_mask=1|2|4|8
	root_row={"id":ROOT,"location":region(),"point":at,"body":b,"target":target}
	_model(root_row,r.model)
	gameplay.hud.hud.queue_redraw();proof_log.append("deploy");return true
func owns(id:String)->bool:return id==ROOT or id.begins_with(PREFIX)
func _row(id:String)->Dictionary:
	if id==ROOT:return root_row
	for r in ends:
		if r.id==id:return r
	return {}
func _near(row:Dictionary)->bool:
	if row.is_empty() or row.location!=region() or not world.player.is_on_floor():return false
	var point:Vector3=row.point
	if point.distance_to(world.player.position)>REACH or absf(point.y-world.player.position.y)>.13 or world.player.position.z<point.z+.05:return false
	return _path(world.stage,world.player.position,point+Vector3.BACK*DEPTH,row.body.get_rid())
func nearest()->Dictionary:
	var best:Dictionary={};var d:=INF
	for r in [root_row]+ends:
		if _near(r) and (r.point as Vector3).distance_to(world.player.position)<d:best=r;d=(r.point as Vector3).distance_to(world.player.position)
	return best
func pointed(screen:Vector2)->Dictionary:
	if not screen.is_finite() or gameplay.hud.is_pointer_over_ui(screen):return {}
	var hit:Dictionary=gameplay.cursor_ray(screen,1|4)
	if hit.is_empty():return {}
	for row in [root_row]+ends:
		if not row.is_empty() and hit.collider==row.body:return row
	return {}
func _can_edit(row:Dictionary)->bool:
	return not busy() and _near(row) and gameplay.eyes_open() and gameplay.active_tool=="wand" and gameplay.wands.hack_wand_developer() and not gameplay.portals.player_transit.active()
func open_editor(screen:Vector2)->bool:
	var row:=pointed(screen)
	if row.is_empty():return false
	if not _can_edit(row):return true
	var fields:Array[Dictionary]=[{"id":"TARGET_LOCATION","label":"TARGET_LOCATION","kind":"address","value":row.target,"caption_ru":"Адрес назначения"}]
	var portrait:Texture2D=gameplay.hud.tool_preview_texture(ID)
	gameplay.click_goal=Vector3.INF;gameplay.cancel_pointer()
	gameplay.hud.show_hack(row.id,{"title":"Дверь Луны","portrait":portrait,"tabs":{"Общее":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true},screen)
	return true
func slot_spec()->Dictionary:
	return {"title":"Дверь Луны","portrait":gameplay.hud.tool_preview_texture(ID),"tabs":{"Общее":[{"id":"TARGET_LOCATION","label":"TARGET_LOCATION","kind":"address","value":target,"caption_ru":"Адрес назначения"}]},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true}
func commit(id:String,values:Dictionary)->bool:
	if id==ROOT and gameplay.direct_hack.slot_lease_valid(id) and root_row.is_empty():
		if values.is_empty():gameplay.hud.close_hack();return true
		if values.size()!=1 or not values.has("TARGET_LOCATION") or not _address_ok(values.TARGET_LOCATION):return false
		target=values.TARGET_LOCATION;gameplay.hud.close_hack();return true
	var row:=_row(id)
	if not _can_edit(row) or not gameplay.hud.editor.visible or gameplay.hud.editor.id!=id:return false
	if values.is_empty():gameplay.hud.close_hack();return true
	if values.size()!=1 or not values.has("TARGET_LOCATION") or not _address_ok(values.TARGET_LOCATION):return false
	var destination:String=values.TARGET_LOCATION
	var idx:=_index(id)
	if idx>0 and idx<ends.size() and destination!=_at(idx-1).location and destination!=_at(idx+1).location:return false
	row.target=destination
	if id==ROOT:target=destination
	gameplay.hud.close_hack();return true
func _index(id:String)->int:
	if id==ROOT:return 0
	for i in ends.size():
		if ends[i].id==id:return i+1
	return -1
func _at(i:int)->Dictionary:return root_row if i==0 else ends[i-1] if i>0 and i<=ends.size() else {}
func _new_end(id:String)->Dictionary:
	if not _address_ok(id) or ends.size()>=MAX_ENDS:return {}
	var stage:=_stage(id)
	var start:Vector3=Lake.ground_point(Lake.ENTRY) if id=="DUPLICATION_LAKE" else Stage.ground_point(world.lake.MEADOW_RETURN)
	for radius:float in [.7,1.0,1.5,2.,2.8,3.8]:
		for i in 12:
			var a:=TAU*float(i)/12.;var point:=_floor(stage,start+Vector3(cos(a),0,sin(a))*radius)
			if point.is_finite() and _spaced(id,point) and _threshold(stage,point):return {"id":PREFIX+str(ends.size()+1),"point":point,"location":id}
	return {}
# Both live traversal and a verified time transaction build the exact
# native threshold with the same model, hinge and closed collision.
func _build_end(row:Dictionary,reverse:String)->StaticBody3D:
	var b:=StaticBody3D.new();b.name=row.id;b.collision_layer=4;b.collision_mask=1|2|4|8
	var col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.89,1.30,.20);col.shape=box;col.position.y=.65;b.add_child(col)
	row.body=b;row.target=reverse
	var model:=Tools.make(ID);b.add_child(model);_model(row,model)
	return b
func _mount(row:Dictionary,reverse:String):
	var b:=_build_end(row,reverse);add_child(b);b.global_position=row.point;ends.append(row)
func _clear_ends():
	for row in ends:
		if is_instance_valid(row.body):row.body.queue_free()
	ends.clear()
func pickup_or_collapse()->bool:
	if not _valid() or gameplay.active_tool=="portal-gun":return false
	var near:=nearest()
	if near.is_empty():return false
	if not ends.is_empty():_clear_ends();proof_log.append("collapse");return true
	if near.id!=ROOT:return false
	var r:Dictionary=inventory.record(ID)
	r.model.reparent(r.body,false);r.model.transform=r.floor_transform
	for col in root_row.rails:col.queue_free()
	root_row.art.queue_free();inventory.take_record(ID);root_row={}
	gameplay.select_tool(ID);gameplay.hud.hud.queue_redraw();proof_log.append("pickup");return true
func interact(screen:Vector2)->bool:
	if not _valid():return false
	var row:=nearest()
	if not row.is_empty():
		var p:=pointed(screen)
		# Nearby physical interaction wins only when no other pointed loose item.
		if p.is_empty() and not inventory.pointed_tool(screen).is_empty():return false
		use(row);return true
	if gameplay.active_tool==ID and inventory.carried(ID):place_from_screen(screen);return true
	return false
func use(row:Dictionary)->bool:
	if not _valid() or not _near(row) or not _fits_luna():return false
	var i:=_index(row.id);var dest:Dictionary={};var fresh:=false
	if i==0 and not ends.is_empty():dest=ends[0]
	elif i>0:
		if _at(i-1).location==row.target:dest=_at(i-1)
		elif not _at(i+1).is_empty() and _at(i+1).location==row.target:dest=_at(i+1)
	if dest.is_empty():
		if i!=ends.size() or not _address_ok(row.target):return false
		dest=_new_end(row.target);fresh=true
	if dest.is_empty():return false
	var exclude:RID=dest.body.get_rid() if not fresh else RID()
	if not _threshold(_stage(dest.location),dest.point,exclude):return false
	var front:Vector3=row.point+Vector3.BACK*DEPTH
	var origin:Vector3=world.player.position
	if not _path(world.stage,origin,front,row.body.get_rid()):return false
	trip={"source":row,"dest":dest,"fresh":fresh,"origin":origin,"front":front,"approach":maxf(.08,origin.distance_to(front)/WALK_SPEED),"crossed":false}
	age=0.;gameplay.cancel_pointer();gameplay.release_pull();gameplay.click_goal=Vector3.INF;gameplay.click_run=false
	world.window_slide.clear(world.player,true);world.player.velocity=Vector3.ZERO;world.portal_flight=0.;world.jump_queued=false;world.magic_jump_kind=-1
	fade.modulate.a=0.;fade.show();hint.hide();proof_log.append("enter")
	return true
func advance(dt:float):
	if not busy():return
	var before:Vector3=world.player.position;age+=dt
	var src:Dictionary=trip.source;var dest:Dictionary=trip.dest;var a:float=trip.approach
	if age<a:
		_open(src,smoothstep(0.,minf(.30,a),age));world.player.position=trip.origin.lerp(trip.front,clampf(age/a,0.,1.))
		var move:Vector3=world.player.position-before
		if move.length()>.001:world.girl.rotation.y=atan2(move.x,move.z)
	elif age<a+ENTRY_SECONDS:
		_open(src,1.);world.girl.rotation.y=PI
		var t:=clampf((age-a)/ENTRY_SECONDS,0.,1.);world.player.position=trip.front.lerp(src.point-Vector3.BACK*.25,t);fade.modulate.a=smoothstep(.70,1.,t)
	else:
		if not trip.crossed:
			var exclude:RID=dest.body.get_rid() if not trip.fresh else RID()
			if not _threshold(_stage(dest.location),dest.point,exclude):_abort();return
			if trip.fresh:_mount(dest,src.location)
			trip.crossed=true;_open(src,0.);_open(dest,1.);world.lake.arrive_via_portal(_stage(dest.location));known[dest.location]=true
			world.player.position=dest.point-Vector3.BACK*.25;world.girl.rotation.y=0.;before=world.player.position;proof_log.append("cross")
		var t:=clampf((age-a-ENTRY_SECONDS)/EXIT_SECONDS,0.,1.)
		world.player.position=(dest.point-Vector3.BACK*.25).lerp(dest.point+Vector3.BACK*DEPTH,t);world.girl.rotation.y=0.;fade.modulate.a=1.-smoothstep(0.,.26,t)
		if t>.65:_open(dest,1.-smoothstep(.65,1.,t))
		if t>=1.:_finish();return
	var moved:=Vector2(world.player.position.x-before.x,world.player.position.z-before.z).length()
	world.phase=fposmod(world.phase+moved/.56,1.);world.girl.motion_pose(world.phase,1.,world.clock,0.,0.,0.,dt,Vector3.ZERO,true)
func _finish():
	_open(trip.dest,0.);world.player.velocity=Vector3.ZERO;fade.hide();trip.clear();proof_log.append("exit")
func _abort():
	world.player.position=trip.origin;world.player.velocity=Vector3.ZERO;_open(trip.source,0.);fade.hide();trip.clear();proof_log.append("abort")
func tick():
	if busy():hint.hide();return
	known[region()]=true
	var row:=nearest() if _valid() else {}
	# Keep the existing hint truthful under contextual portal E. X belongs
	# to the equipped portal pair, never to the nearby deployed door.
	var context:Dictionary=gameplay.portal_e_context(gameplay.mouse_pos)
	if not context.is_empty():
		var kind:String=context.get("kind","")
		if kind=="DOOR":row=context.row
		var usable:bool=not row.is_empty() and (not row.target.is_empty() or not ends.is_empty())
		hint.visible=usable and (kind=="DOOR" or (kind in ["ORANGE","CLEAR","LAKE"] and gameplay.inventory.pointed_tool(gameplay.mouse_pos).is_empty()))
		if hint.visible:
			hint.global_position=row.point+Vector3.UP*1.48
			hint.text=("E" if kind=="DOOR" else "F")+" · Войти"
		return
	hint.visible=not row.is_empty()
	if not row.is_empty():
		hint.global_position=row.point+Vector3.UP*1.48
		var use_label:bool=not row.target.is_empty() or not ends.is_empty()
		var enter_key:="F" if gameplay.self_hack.authority() else "E"
		hint.text=(enter_key+" · Войти  /  " if use_label else "")+("X · Закрыть" if not ends.is_empty() else "X · Поднять")
