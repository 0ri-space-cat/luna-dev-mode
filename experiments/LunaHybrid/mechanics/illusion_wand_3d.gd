extends Node3D
## A temporary perception stimulus, not a physical clone. No entity ID,
## collision layer, inventory or observer. Only the ordinary fauna steering
## law may consult this local stimulus.
const Model=preload("res://luna/luna.gd")
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
const UNIT:=7.65/720.
const RANGE:=150.*UNIT
const ID:=8
var game:Node
var remaining:=0.
var point:=Vector3.INF
var region:=0
var reset_id:=0
var visual:Node3D
var elapsed:=0.
var affected:Dictionary={}
func setup(g:Node):game=g
func authorized()->bool:
	return game.wands.can_cast_profile_spell(ID) and game.wands.magic.selected==ID and not game.wands.legacy_preview
func same_region(p:Vector3)->bool:return (p.x>20.)==(game.world.player.global_position.x>20.)
func clear_line(a:Vector3,b:Vector3)->bool:
	var q:=PhysicsRayQueryParameters3D.create(a,b,1|8)
	q.exclude=[game.world.player.get_rid()]
	return game.world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func cast(screen:Vector2)->bool:
	if not authorized() or not game.eyes_open() or game.modal() or game.portals.player_transit.active() or game.mana<10. or game.cooldowns.get(ID,0.)>0. or not screen.is_finite():return false
	if not get_viewport().get_visible_rect().has_point(screen) or game.hud.is_pointer_over_ui(screen):return false
	var hit:Dictionary=game.cursor_ray(screen)
	if hit.is_empty() or not hit.collider is StaticBody3D or (hit.normal as Vector3).y<.65:return false
	var p:Vector3=hit.position
	var w:Node=game.world
	if not same_region(p) or p.distance_to(w.player.global_position)>RANGE or not w.stage.is_walkable(p) or w.stage.in_water(p) or not clear_line(w.player.global_position+Vector3.UP*.43,p+Vector3.UP*.43):return false
	var support:float=w.stage.height_at(Vector2(p.x,p.z),-4.)
	if absf(support-p.y)>.07:return false
	var shape:Shape3D=w.collider.shape
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*(w.collider.position.y+.04));q.collision_mask=1|2|4|8
	if not w.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return false
	_clear()
	point=p;remaining=clampf(float(game.wands.magic.power(ID)),1.,8.);elapsed=0.;region=w.stage.get_instance_id();reset_id=w.reset_count
	visual=Model.new();add_child(visual);visual.global_position=point;visual.scale=w.girl.scale;visual.rotation.y=w.girl.rotation.y
	var paint:=ShaderMaterial.new();paint.shader=preload("res://mechanics/illusion_paint_3d.gdshader")
	var ink:=ShaderMaterial.new();ink.shader=preload("res://mechanics/illusion_ink_3d.gdshader");paint.next_pass=ink
	for mesh:MeshInstance3D in visual.rig.find_children("*","MeshInstance3D",true,false):mesh.material_override=paint
	game.mana-=10.;game.cooldowns[ID]=8.;game.releases+=1;game.click_goal=Vector3.INF;game.click_run=false;game.show_tool(point+Vector3.UP*.4)
	return true
func _clear():
	for body in affected.values():
		if is_instance_valid(body):body.illusion_goal=Vector3.INF
	affected.clear();remaining=0.;point=Vector3.INF
	if is_instance_valid(visual):visual.hide();visual.queue_free()
	visual=null
func tick(sim_dt:float):
	if remaining<=0.:return
	if game.world.stage.get_instance_id()!=region or game.world.reset_count!=reset_id:
		_clear();return
	remaining=maxf(0.,remaining-sim_dt);elapsed+=sim_dt
	if remaining<=0.:
		_clear();return
	if is_instance_valid(visual):
		visual.pose(0.,0.,elapsed)
		var paint:ShaderMaterial=visual.rig.get_node("body").material_override
		paint.set_shader_parameter("opacity",minf(1.,elapsed*6.)*minf(1.,remaining*4.))
		paint.next_pass.set_shader_parameter("opacity",minf(1.,elapsed*6.)*minf(1.,remaining*4.))
	for body in affected.values():
		if is_instance_valid(body):body.illusion_goal=Vector3.INF
	affected.clear()
	for body in game.foxes.values():
		if not is_instance_valid(body) or body.stored or body.held or body.portal_pending() or body.hp<=0 or body.frozen>0. or body.in_stasis() or not body.get_parameter("alive") or not body.get_parameter("ai_enabled") or body.get_parameter("asleep"):continue
		if body.get_parameter("luna_relation") in ["FRIEND","LOVE"]:continue
		if not same_region(body.global_position) or body.global_position.distance_to(point)>RANGE or absf(body.global_position.y-point.y)>.45 or not clear_line(body.global_position+Vector3.UP*.23,point+Vector3.UP*.38):continue
		body.illusion_goal=point;affected[body.get_instance_id()]=body
