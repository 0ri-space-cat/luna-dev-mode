extends Node
## Encounter-indexed F6 folio. New physical bodies and selected bank tokens
## are committed together; no form grants a free module.
const PanelUI=preload("res://ui/meadows_slice/meadow_ori_catalog_panel.gd")
const Props=preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
const ModuleHistory=preload("res://mechanics/temporal_modules_3d.gd")
const CatalogHistory=preload("res://mechanics/temporal_catalog_3d.gd")
const Fox=preload("res://mechanics/fox_body.gd")
const FORMS={"fox":{"label":"Лиса","speed":1.25,"size":1.,"original":Color("#ffdba8")},"turtle":{"label":"Черепаха","speed":.62,"size":.8,"original":Color("#acc17a")},"axolotl":{"label":"Аксолотль","speed":.86,"size":1.,"original":Color("#f8b4ce"),"description":"Водяное существо с мягкими жабрами и хвостом."},"cat":{"label":"Котик","speed":.95,"size":1.,"original":Color("#f18130"),"description":"Луговой кот. Маленькие котята подрастают и становятся самостоятельнее."}}
const LIMIT=32
var game:Node
var bank:RefCounted
var panel:Control
var known:Dictionary={}
var discovery_receipts:Dictionary={}
var owns_pause=false
var old_hud=true
var stage_id=0
var pending:Dictionary={}
var last_id=""
var printing_fx:Array[Node3D]=[]
var _install_body:Node
var _install_selected:Dictionary={}
func install_authorized(body:Node,selected:Dictionary)->bool:
	return body==_install_body and is_instance_valid(body) and selected==_install_selected and _custody() and _same_stage()
func setup(owner:Node,service:RefCounted):
	game=owner;bank=service;process_mode=Node.PROCESS_MODE_ALWAYS
	panel=PanelUI.new();panel.name="OriCatalog";game.hud.add_child(panel);game.hud.ori_catalog=panel
	panel.dismissed.connect(_closed);panel.summon_requested.connect(request)
func _custody()->bool:
	return game.active_tool=="catalog" and game.tool_is_carried("catalog") and game.eyes_open() and not game.portals.player_transit.active()
func _same_stage()->bool:return stage_id==game.world.stage.get_instance_id()
func observe():
	if not game.eyes_open():return
	for b in game.foxes.values():
		if not is_instance_valid(b) or b.is_queued_for_deletion() or not FORMS.has(b.species) or known.has(b.species) or not b.is_visible_in_tree() or not game._near(b):continue
		if game.world.camera.is_position_behind(b.global_position):continue
		var point:Vector2=game.world.camera.unproject_position(b.global_position+Vector3.UP*.3)
		if game.world.get_viewport().get_visible_rect().has_point(point):
			known[b.species]=true
			discovery_receipts[b.species]=[b.entity_id,str(b.get_instance_id()),str(b.get_rid().get_id()),game.world_clock.world_seconds]
func forms()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for id:String in FORMS:
		if not known.has(id):continue
		var art:Dictionary=game.hud._hybrid_portrait(id)
		if art.is_empty():continue
		var f:Dictionary=FORMS[id]
		var colors:Array=[{"id":"original","label":"Исходный","tint":f.original,"hue":-1.}]
		if id=="cat":
			colors[0].label=Fox.Cat.COATS[0].label
			for i in range(1,Fox.Cat.COATS.size()):
				var base:Dictionary=Fox.Cat.COATS[i]
				colors.append({"id":"coat_%d"%i,"label":base.label,"tint":base.tint,"hue":-1.,"pattern":i})
		var names=["Коралловый","Персиковый","Золотой","Мятный","Бирюзовый","Небесный","Синий","Лиловый","Розовый"]
		for i in names.size():
			var hue:=float(i)/names.size()
			colors.append({"id":"hue_%d"%i,"label":names[i],"tint":Color.from_hsv(hue,.56,.94),"hue":hue})
		if id=="cat":
			for value:Dictionary in colors:
				var pattern:int=value.get("pattern",0)
				var large:Dictionary=game.hud._hybrid_portrait(Fox.Cat.portrait_id(1.,pattern))
				var small:Dictionary=game.hud._hybrid_portrait(Fox.Cat.portrait_id(Fox.Cat.BIRTH_SIZE,pattern))
				value["portrait"]=large.art
				value["small_portrait"]=small.art
				value["small_mask"]=small.mask
		result.append({"id":id,"label":f.label,"group":"Луговая фауна","studied":true,"available":true,"slots":4,"default_size":f.size,"default_speed":f.speed,"portrait":art.art,"coat_mask":art.mask,"colors":colors,"description":f.get("description","")})
	return result
func _bank_rows()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for token:String in bank.stock():
		var m:Dictionary=bank.stock()[token]
		var ability:String=m.get("ability_id","")
		if not bank.catalog_selection([token]).has(token):continue
		var words:Array=Props.ROWS.get(ability,[ability,""])
		result.append({"id":token,"ability_id":ability,"label":words[0],"description":words[1],"available":true,"icon":Props.icon(ability)})
	return result
func open()->bool:
	if not _custody() or game.modal() or game.get_tree().paused or not pending.is_empty():return false
	observe();game.cancel_pointer();game.magic_held=false;game.click_goal=Vector3.INF;game.show_tool(game.world.player.global_position+game.world.girl.global_basis.z)
	stage_id=game.world.stage.get_instance_id();old_hud=game.hud.hud.visible
	panel.present(forms(),_bank_rows(),game.foxes.size()<LIMIT)
	game.hud.hud.hide();owns_pause=true;game.get_tree().paused=true
	return true
func _closed():
	panel.hide()
	if owns_pause:
		owns_pause=false;game.hud.hud.visible=old_hud;game.get_tree().paused=false
func _process(_dt:float):
	if owns_pause and (not _custody() or not _same_stage()):_closed()
func _input(e:InputEvent):
	if not owns_pause:return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
		if not panel.return_to_deck():_closed()
		get_viewport().set_input_as_handled()
func _safe(at:Vector3,kind:String,size:float)->bool:
	var p:Vector3=game.floor_point(at)
	if not p.is_finite() or game.world.stage.in_water(p) or (p.x>20.)!=(game.world.player.global_position.x>20.):return false
	var radius:float=Fox.radius_for(kind)*size
	var height:float=Fox.height_for(kind)*size
	for i in 8:
		var theta:=i*TAU/8.
		var edge:Vector3=game.floor_point(p+Vector3(cos(theta),0,sin(theta))*radius)
		if not edge.is_finite() or absf(edge.y-p.y)>.16 or game.world.stage.in_water(edge):return false
	var shape:=CapsuleShape3D.new();shape.radius=radius;shape.height=height
	var query:=PhysicsShapeQueryParameters3D.new();query.shape=shape;query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*(height*.5+.135));query.collision_mask=1|2|4|8;query.margin=.012
	var space:PhysicsDirectSpaceState3D=game.world.get_world_3d().direct_space_state
	if not space.intersect_shape(query,1).is_empty():return false
	var ray:=PhysicsRayQueryParameters3D.create(game.world.player.global_position+Vector3.UP*.43,p+Vector3.UP*.35,1|8)
	ray.exclude=[game.world.player.get_rid()]
	return space.intersect_ray(ray).is_empty() and game.world.get_viewport().get_visible_rect().grow(-46).has_point(game.world.camera.unproject_position(p+Vector3.UP*height*.5))
func support(kind:String,size:float)->Vector3:
	var anchor:Vector3=game.world.player.global_position
	var facing:Vector3=game.aim_point(game.mouse_pos)-anchor
	var direction:=atan2(facing.z,facing.x)
	for radius:float in [1.65,1.35,2.1,2.45]:
		for i in 12:
			var bias:float=(float((i+1)>>1) if i%2 else -float(i>>1))
			var angle:=direction+bias*TAU/12.
			var point:Vector3=game.floor_point(anchor+Vector3(cos(angle),0,sin(angle))*radius)
			if _safe(point,kind,size):return point
	return Vector3.INF
func request(id:String,color_id:String,tokens:Array[String],settings:Dictionary):
	if not owns_pause or not panel.visible or not _custody() or not _same_stage() or not pending.is_empty() or game.foxes.size()>=LIMIT:return
	var form:Dictionary={}
	for f in forms():
		if f.id==id:form=f
	if form.is_empty():return
	var size:=float(settings.get("size",NAN));var speed:=float(settings.get("speed",NAN))
	if not is_finite(size) or not is_finite(speed) or size<.5 or size>2. or speed<0. or speed>5.:return
	var coat:Dictionary={}
	for c in form.colors:
		if c.id==color_id:coat=c
	if coat.is_empty():return
	var selected:Dictionary=bank.catalog_selection(tokens)
	if selected.size()!=tokens.size():return
	var point:=support(id,size)
	if not point.is_finite():panel.set_hint("Здесь мало свободного места.");return
	pending={"id":id,"point":point,"size":size,"speed":speed,"coat":coat,"selected":selected,"time":.45}
	_closed()
func tick(dt:float):
	for old:Node3D in printing_fx.duplicate():
		if not is_instance_valid(old) or old.is_queued_for_deletion():printing_fx.erase(old)
	observe()
	if pending.is_empty():return
	if not _custody() or not _same_stage() or game.foxes.size()>=LIMIT:pending.clear();return
	pending.time-=dt
	if pending.time>0.:return
	var data:=pending;pending={}
	var tokens:Array[String]=[];tokens.assign(data.selected.keys())
	if not _safe(data.point,data.id,data.size) or bank.catalog_selection(tokens)!=data.selected:return
	var body:RigidBody3D=game.spawn_fox(data.point,{"size":data.size,"speed":data.speed},data.coat.tint,data.coat.hue,data.id)
	if not is_instance_valid(body):return
	if data.id=="cat":body.set_cat_coat(data.coat.get("pattern",0))
	_install_body=body;_install_selected=data.selected
	var installed:bool=bank.catalog_install(body,data.selected)
	_install_body=null;_install_selected={}
	if not installed:
		game.foxes.erase(body.entity_id);body.queue_free();return
	# Provenance is committed only after the actual Catalog creation
	# and its finite module transaction succeeded. Ordinary forms with
	# no extra components are eligible for the scoped structural history.
	body.set_meta(&"catalog_printed",true)
	CatalogHistory.note_print(game,body,game.serial)
	ModuleHistory.note_catalog_birth(game,body,data.selected)
	last_id=body.entity_id
	# Compact native summoning halo; actual printed body participates in physics.
	_print_effect(body.global_position,body.size_current)
func _print_effect(at:Vector3,size:float):
	var mark:=MeshInstance3D.new();var mesh:=TorusMesh.new();mesh.inner_radius=.46*size;mesh.outer_radius=.49*size;mark.mesh=mesh
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("#b7f4ff");mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mark.material_override=mat
	game.add_child(mark);mark.global_position=at+Vector3.UP*.06;printing_fx.append(mark)
	var tween:=mark.create_tween().set_parallel();tween.tween_property(mark,"scale",Vector3.ONE*1.65,.42);tween.tween_property(mat,"albedo_color:a",0.,.42);tween.chain().tween_callback(_finish_print_art.bind(mark))

func _finish_print_art(mark:Node3D):
	printing_fx.erase(mark)
	if is_instance_valid(mark):mark.queue_free()
