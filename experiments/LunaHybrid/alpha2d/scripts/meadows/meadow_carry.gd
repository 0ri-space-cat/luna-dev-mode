extends RefCounted
## F6's ordinary hand interaction and presentation. The actual attachment
## belongs to the existing entity graph; tracks here are only drawing state.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const FaunaArt=preload("res://alpha2d/scripts/meadows/meadow_fox_visual.gd")
const CatArt=preload("res://alpha2d/scripts/meadows/meadow_cat_visual.gd")
const Sockets=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd")
const Fall=preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
const LIFT_SECONDS:=.25
var tracks:Dictionary={}

func interact(view:Node,pointed:Body=null)->bool:
	var actor:Body=view.actor
	if not view._can_use_scene_controls(true) or hud_blocks(view) or not is_instance_valid(actor) or not actor._can_act() or actor.ghost_phased or actor.is_attached() or Fall.active(actor):return false
	if actor.has_passenger():
		if not actor._rider.is_carried_by(actor) or not actor.try_drop():return false
		_finish(actor.entity_id)
		return true
	if not actor.motion.grounded:return false
	var candidates:Array[Body]=[]
	for id:String in view.entities.list_ids():
		var body:=view.entities.get_entity(id) as Body
		if is_instance_valid(pointed) and body!=pointed:continue
		if not view._hack_body_visible(body) or body.location_id!=actor.location_id or body.is_queued_for_deletion() or not body.motion.grounded or body.ghost_phased or body.vortex_captured or body.sink_remaining>0. or body.has_meta(&"temporal_discrete") or body.accepts_player_input():continue
		if not body.get_parameter("alive") and (view._starts_alive(body.record.category) or body.record.has_role("CREATURE")):continue
		if not body._allows_pickup() or body.position.distance_to(actor.position)>actor.BOARD_RADIUS or not view._item_is_in_front(body):continue
		var art:Sprite2D=view._visual_for_target(id)
		if not is_instance_valid(art) or art.texture==null or not art.is_visible_in_tree():continue
		candidates.append(body)
	candidates.sort_custom(func(a:Body,b:Body):
		var da:=actor.position.distance_squared_to(a.position)
		var db:=actor.position.distance_squared_to(b.position)
		return a.entity_id<b.entity_id if is_equal_approx(da,db) else da<db)
	for body:Body in candidates:
		if not _free_hand_volume(view,actor,body):continue
		var art:Sprite2D=view._visual_for_target(body.entity_id)
		var row:=_record(actor,body,art,0.)
		if not actor.try_pick_up(body):continue
		_finish(actor.entity_id)
		tracks[actor.entity_id]=row
		view.fire.cancel_windup()
		view.volume_drive.release(body)
		return true
	return false

func hud_blocks(view:Node)->bool:
	return not is_instance_valid(view.utility_artifacts) or view.hud.catalog_open or not view._drag_id.is_empty() or view.utility_artifacts.portals.takes_input() or view.utility_artifacts.capsule.busy()

# At pickup, the target moves to the carrier's existing physical hold
# height. A bystander above the carrier must not be intersected.
func _free_hand_volume(view:Node,actor:Body,body:Body)->bool:
	if not actor._can_attach(body,true):return false
	var feet:=actor.motion.elevation+actor._attachment_height(true)
	if not view.native_perimeter_clear(actor.position,feet,body.foot_radius(),true):return false
	for id:String in view.entities.list_ids():
		var other:=view.entities.get_entity(id) as Body
		if not is_instance_valid(other) or other==actor or other==body or other.stowed or other.ghost_phased:continue
		if feet<other.motion.elevation+other.body_height() and other.motion.elevation<feet+body.body_height() and actor.position.distance_to(other.position)<other.foot_radius()+body.foot_radius():return false
	return true

func _contact(body:Body,art:Sprite2D)->Sprite2D:
	if art is FaunaArt:return art.ground_contact
	if art is CatArt:return art.shadow
	if body.has_meta(&"loose_contact"):return body.get_meta(&"loose_contact") as Sprite2D
	return body.get_meta(&"meadow_ground_contact") as Sprite2D if body.has_meta(&"meadow_ground_contact") else null

func _record(carrier:Body,body:Body,art:Sprite2D,progress:float)->Dictionary:
	var contact:=_contact(body,art)
	return {"carrier":carrier,"body":body,"art":art,"location":carrier.location_id,"progress":progress,"steps":0.,"palm":Vector2.INF,
		"entry":carrier.to_local(art.global_position),"base_position":art.position,"base_elevation":body.motion.elevation,"z":art.z_index,
		"contact":contact,"contact_visible":is_instance_valid(contact) and contact.visible}

func _current(row:Dictionary)->bool:
	return is_instance_valid(row.carrier) and is_instance_valid(row.body) and is_instance_valid(row.art) and row.body.is_carried_by(row.carrier)

func _finish(id:String)->void:
	if not tracks.has(id):return
	var row:Dictionary=tracks[id]
	tracks.erase(id)
	var art:Variant=row.art
	if is_instance_valid(art) and art is Sprite2D:
		if art is FaunaArt:
			art.clear_carry_palm()
		else:
			art.z_index=row.z
			if is_instance_valid(row.body):
				art.position=Vector2(row.base_position)-Vector2(0,row.body.motion.elevation-row.base_elevation)
	if is_instance_valid(row.contact):row.contact.visible=row.contact_visible

# Update the real selected hero and every independently controlled/AI
# duplicate. A restored or previously inactive group needs no saved
# animation state: the ordinary graph is enough to reconstruct its grip.
func step(view:Node,dt:float,world_dt:float)->void:
	for id:String in tracks.keys():
		if not _current(tracks[id]):_finish(id)
	if not is_instance_valid(view.duplication_lake):return
	for id:String in view.duplication_lake.hero_art:
		var carrier:=view.entities.get_entity(id) as Body
		if not is_instance_valid(carrier) or not carrier.has_passenger() or not carrier._rider.is_carried_by(carrier):continue
		var body:=carrier._rider as Body
		var art:Sprite2D=view._visual_for_target(body.entity_id)
		var hero:Node2D=view.duplication_lake.hero_art[id]
		if not is_instance_valid(art) or art.texture==null or not is_instance_valid(hero):continue
		if tracks.has(id) and (tracks[id].body!=body or tracks[id].art!=art):_finish(id)
		if not tracks.has(id):tracks[id]=_record(carrier,body,art,1.)
		var row:Dictionary=tracks[id]
		var step_dt:=dt if carrier==view.actor else world_dt
		if carrier.location_id!=row.location:
			row.location=carrier.location_id
			row.progress=1.
		row.progress=minf(1.,float(row.progress)+step_dt/LIFT_SECONDS)
		row.steps=float(row.steps)+step_dt*13. if carrier.velocity.length()>5. else 0.
		var grip:Vector2=hero.show_fox_carry(carrier.motion.elevation,row.steps)
		if not (art is FaunaArt and art.fox_motion):hero.visual_state="carry"
		row.palm=body.to_local(hero.to_global(grip))
		if art is FaunaArt:art.set_carry_palm(row.palm,row.entry,row.progress)
		if is_instance_valid(row.contact):row.contact.hide()

# Fauna's own cel updater already pins the authored fox or generic turtle.
# Other existing sprites (loose food, lamps, cat, visible Emot) are moved
# after their native presentation, not replaced by a new sprite or ID.
func present()->void:
	for id:String in tracks.keys():
		var row:Dictionary=tracks[id]
		if not _current(row):
			_finish(id)
			continue
		var art:Sprite2D=row.art
		if art is FaunaArt or not Vector2(row.palm).is_finite():continue
		var body:Body=row.body
		var pin:=Sockets.art_pin(art,"carry",Vector2(.5,.94))
		var palm:Vector2=body.to_global(row.palm)
		var parent:=art.get_parent() as Node2D
		if not is_instance_valid(parent):continue
		var aligned:=art.position+parent.to_local(palm)-parent.to_local(pin)
		var t:=smoothstep(0.,1.,float(row.progress))
		art.position=Vector2(row.entry).lerp(aligned,t)-Vector2(0,sin(float(row.progress)*PI)*6.)
		art.z_index=4
		if is_instance_valid(row.contact):row.contact.hide()
