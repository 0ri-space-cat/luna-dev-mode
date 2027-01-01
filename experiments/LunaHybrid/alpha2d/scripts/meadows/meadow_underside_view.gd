extends CanvasLayer
const InclineMotion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
## Approved 03: the same camera and true collision outline, generated decorative
## background, wire silhouettes and one circular window into normal rendering.
const BACKDROP=preload("res://alpha2d/assets/meadows_slice/world/meadows-underside-03.webp")
const FLOOR=preload("res://alpha2d/assets/meadows_slice/fx/underside_grid_2d.gdshader")
const PROJECTION=preload("res://alpha2d/assets/meadows_slice/fx/underside_circle.gdshader")
const FIGURE=preload("res://alpha2d/assets/meadows_slice/fx/underside_wire_sprite.gdshader")
const EXTENT:=Rect2(Vector2.ZERO,Vector2(1280,720))
var _volume:=SubViewport.new()
var _world:=Node2D.new()
var _terrain:=Node2D.new()
var _contours:=Node2D.new()
var _figures_layer:=Node2D.new()
var _polygons:Array[PackedVector2Array]=[]
var _edge_polygons:Array[PackedVector2Array]=[]
var _side_polygons:Array[PackedVector2Array]=[]
var _basin_sides:Array[Dictionary]=[]
var _floor_nodes:Array[Polygon2D]=[]
var _composite:=ColorRect.new()
var _screen_copy:=BackBufferCopy.new()
var _material:=ShaderMaterial.new()
var _grid_material:=ShaderMaterial.new()
var phase:=0.0
var island_radius:=0.0
var first_circle:=Vector3.ZERO
var second_circle:=Vector3.ZERO
var _figures:Dictionary={}
var _hidden_footprints:Dictionary={}

func _ready() -> void:
	layer=3
	_volume.world_2d=World2D.new()
	_volume.transparent_bg=false
	_volume.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(_volume)
	_volume.add_child(_world)
	_world.add_child(_terrain)
	_terrain.draw.connect(_draw_background)
	_world.add_child(_contours)
	_contours.z_index=1
	_contours.draw.connect(_draw_contours)
	_world.add_child(_figures_layer)
	_figures_layer.z_index=2
	_grid_material.shader=FLOOR
	_screen_copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_screen_copy)
	_material.shader=PROJECTION
	_composite.material=_material
	_composite.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_composite)
	_disable()

func suspend() -> void:
	phase=0.0
	_disable()

func _disable() -> void:
	_composite.hide()
	_screen_copy.hide()
	_volume.render_target_update_mode=SubViewport.UPDATE_DISABLED
	island_radius=0.0
	first_circle=Vector3.ZERO
	second_circle=Vector3.ZERO

func _project_floor(surface:Dictionary,outline:PackedVector2Array)->PackedVector2Array:
	var projected:=PackedVector2Array()
	for p in outline:projected.append(p-Vector2(0,InclineMotion.surface_height(surface,p)))
	return projected

func _sync_surfaces(surfaces:Array) -> void:
	var polys:Array[PackedVector2Array]=[]
	var edges:Array[PackedVector2Array]=[]
	var sides:Array[PackedVector2Array]=[]
	var bank_sides:Array[Dictionary]=[]
	for surface: Dictionary in surfaces:
		if not surface.has("outline") and not surface.has("ramp_axis"):continue
		var outline:PackedVector2Array=surface.get("outline",InclineMotion.ramp_outline(surface))
		var outer:=_project_floor(surface,outline)
		edges.append(outer)
		if not surface.get("basin_bed",false):sides.append(outer)
		if surface.has("holes"):
			var pieces:Array=surface.render_pieces if surface.has("render_pieces") else InclineMotion.render_pieces(surface)
			for piece:PackedVector2Array in pieces:
				polys.append(_project_floor(surface,piece))
			for i in surface.holes.size():
				var ring:=_project_floor(surface,InclineMotion.ramp_outline({"bounds":surface.holes[i]}))
				edges.append(ring)
				bank_sides.append({"ring":ring,"depth":float(surface.height)-float(surface.basin_depths[i])})
		else:polys.append(outer)
	if polys==_polygons and edges==_edge_polygons and sides==_side_polygons and bank_sides==_basin_sides:return
	_polygons=polys
	_edge_polygons=edges
	_side_polygons=sides
	_basin_sides=bank_sides
	# Moving physical supports update their vertices without rebuilding all
	# floor draw nodes every video frame.
	while _floor_nodes.size()>_polygons.size():
		var retired:Polygon2D=_floor_nodes.pop_back()
		_world.remove_child(retired)
		retired.queue_free()
	while _floor_nodes.size()<_polygons.size():
		var node:=Polygon2D.new()
		node.material=_grid_material
		node.antialiased=true
		_world.add_child(node)
		_floor_nodes.append(node)
	for i in _polygons.size():
		if _floor_nodes[i].polygon!=_polygons[i]:_floor_nodes[i].polygon=_polygons[i]
	_terrain.queue_redraw()
	_contours.queue_redraw()

func _draw_background() -> void:
	_terrain.draw_rect(EXTENT.grow(1800),Color("#031020"))
	_terrain.draw_texture_rect(BACKDROP,EXTENT,false)
	# Front-facing side of actual support outlines, not a second walkable land.
	for outline in _side_polygons:
		for i in outline.size():
			var a:=outline[i]
			var b:=outline[(i+1)%outline.size()]
			if b.x>=a.x: continue
			var down:=Vector2(0,94)
			_terrain.draw_colored_polygon(PackedVector2Array([a,b,b+down,a+down]),Color("#031123"))
			for j in range(1,5):
				var offset:=Vector2(0,19*j)
				_terrain.draw_line(a+offset,b+offset,Color("#103651"),1.0,true)
			_terrain.draw_line(a,a+down,Color("#10334a"),.85,true)

	# The inner near-facing bank is a real finite side to the bed.
	# No faces on artificial clipping seams of the render pieces.
	for bank in _basin_sides:
		var ring:PackedVector2Array=bank.ring
		var down:=Vector2(0,float(bank.depth))
		for i in ring.size():
			var a:=ring[i]
			var b:=ring[(i+1)%ring.size()]
			if b.x<=a.x:continue
			_terrain.draw_colored_polygon(PackedVector2Array([a,b,b+down,a+down]),Color("#031123"))
			_terrain.draw_line(a,a+down,Color("#10334a"),.85,true)

func _draw_contours() -> void:
	for outline in _edge_polygons:
		var closed:=outline.duplicate()
		closed.append(outline[0])
		_contours.draw_polyline(closed,Color("#67e1f3"),2.0,true)

func _circle(field,canvas:Transform2D,raster:Vector2) -> Vector3:
	if field==null or field.carried: return Vector3.ZERO
	var center:Vector2=canvas*field.ground_position
	var far:=maxf(maxf(center.distance_to(Vector2.ZERO),center.distance_to(Vector2(raster.x,0))),maxf(center.distance_to(raster),center.distance_to(Vector2(0,raster.y))))+6.0
	var final_radius:float=field.radius*.29*canvas.get_scale().x
	return Vector3(center.x,center.y,lerpf(far,final_radius,smoothstep(0.,.86,phase)))

func _field_ratio(field,point:Vector2)->float:
	return INF if field==null else (0.0 if field.carried else point.distance_to(field.ground_position)/field.radius)

func present(scene,viewport:Viewport,dt:float)->void:
	var original=scene.wand_pair.original
	var replica=scene.wand_pair.duplicate
	if original.carried or (replica!=null and replica.carried):
		suspend()
		return
	var ratio:=minf(_field_ratio(original,scene.actor.position),_field_ratio(replica,scene.actor.position))
	var goal:=smoothstep(.59,1.14,ratio)
	phase=move_toward(phase,goal,dt*3.4)
	if phase<=0.0:
		_disable()
		return
	var canvas:=viewport.get_canvas_transform()
	var raster:=viewport.get_visible_rect().size
	if raster.x<2.0 or raster.y<2.0:return
	if _volume.size!=Vector2i(raster):
		_volume.size=Vector2i(raster)
		_composite.size=raster
	_world.transform=canvas
	_sync_surfaces(scene._surfaces.filter(func(surface):return scene._entity_location(surface.bounds.get_center())==scene._entity_location(scene.actor.position)))
	first_circle=_circle(original,canvas,raster)
	second_circle=_circle(replica,canvas,raster)
	island_radius=first_circle.z/canvas.get_scale().x
	_material.set_shader_parameter("underside_view",_volume.get_texture())
	_material.set_shader_parameter("first_circle",first_circle)
	_material.set_shader_parameter("second_circle",second_circle)
	_volume.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	_composite.show()
	_screen_copy.show()
	var active:Dictionary={}
	var hidden:Dictionary={}
	for id:String in scene.entities.list_ids():
		var body=scene.entities.get_entity(id)
		if is_instance_valid(body) and not body.stowed and body.has_meta(&"antimemetic_physical"):
			# The topological layer exposes only a real contact footprint, never
			# the hidden creature sprite, monolith surface, runes or data.
			hidden[id] = true
			_put_hidden_footprint(id,body)
			continue
		var art:Sprite2D=scene.moon._sprite if body==scene.actor else scene._visual_for_target(id)
		if not is_instance_valid(body) or body.stowed or not body.is_visible_in_tree() or not is_instance_valid(art) or not art.visible or art.texture==null:continue
		var key:String="luna" if body==scene.actor else ("fox" if id==scene.FOX_ID else id)
		active[key]=true
		_put_figure(key,art,body.position.y)
	for key in _figures.keys():
		_figures[key].visible=active.has(key)
	for key in _hidden_footprints.keys():
		_hidden_footprints[key].visible=hidden.has(key)

func _put_hidden_footprint(id:String,body:Node2D)->void:
	if not _hidden_footprints.has(id):
		var outline := Line2D.new()
		outline.width=1.6
		outline.default_color=Color("#67e1f3")
		outline.antialiased=true
		_figures_layer.add_child(outline)
		_hidden_footprints[id]=outline
	var line: Line2D=_hidden_footprints[id]
	line.position=body.position-Vector2(0,body.motion.elevation)
	line.z_index=clampi(int(body.position.y),-1000,1000)
	var points:=PackedVector2Array()
	for i in range(33):
		points.append(Vector2.from_angle(TAU*float(i)/32.0)*body.foot_radius())
	line.points=points

func contains_screen(point:Vector2)->bool:
	if phase<=0.0:return true
	for f in [first_circle,second_circle]:
		if f.z>0.0 and point.distance_to(Vector2(f.x,f.y))<=f.z:return true
	return false

func apply_hud(material:ShaderMaterial)->void:
	material.set_shader_parameter("active",phase>0.0)
	material.set_shader_parameter("first_circle",first_circle)
	material.set_shader_parameter("second_circle",second_circle)

func _put_figure(key:String,art:Sprite2D,depth:float)->void:
	if not _figures.has(key):
		var proxy:=Sprite2D.new()
		var tint:=ShaderMaterial.new()
		tint.shader=FIGURE
		proxy.material=tint
		_figures_layer.add_child(proxy)
		_figures[key]=proxy
	var sprite:Sprite2D=_figures[key]
	sprite.texture=art.texture
	sprite.centered=art.centered
	sprite.offset=art.offset
	sprite.flip_h=art.flip_h
	sprite.flip_v=art.flip_v
	sprite.region_enabled=art.region_enabled
	sprite.region_rect=art.region_rect
	sprite.hframes=art.hframes
	sprite.vframes=art.vframes
	sprite.frame=art.frame
	sprite.transform=art.global_transform
	sprite.z_index=clampi(int(depth),-1000,1000)
	var region:=Vector4(0,0,1,1)
	if art.texture is AtlasTexture:
		var bounds:Rect2=art.texture.region
		var extent:Vector2=art.texture.atlas.get_size()
		region=Vector4(bounds.position.x/extent.x,bounds.position.y/extent.y,bounds.size.x/extent.x,bounds.size.y/extent.y)
	sprite.material.set_shader_parameter("sheet_region",region)
	sprite.material.set_shader_parameter("source_sheet",art.texture.atlas if art.texture is AtlasTexture else art.texture)
