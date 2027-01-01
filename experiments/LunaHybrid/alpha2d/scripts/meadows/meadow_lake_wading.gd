extends Node2D
## Environmental occlusion for canonical animated sprites. Shallow-to-deep
## immersion is computed from the same world strip that drives copying;
## no authored cel, collision transform or persistent body state is edited.
const Geometry = preload("res://alpha2d/scripts/meadows/meadow_lake_geometry.gd")
const NamedHeroes=preload("res://alpha2d/scripts/meadows/meadow_named_heroes.gd")
const SUPPORTED := [
	"res://alpha2d/assets/meadows_slice/fx/hero_locomotion_sampling.gdshader",
	"res://alpha2d/assets/meadows_slice/characters/luna/canonical_palette.gdshader",
	"res://alpha2d/assets/meadows_slice/characters/knockdown/luna_pose_palette.gdshader",
	"res://alpha2d/assets/meadows_slice/characters/fox/secondary_motion.gdshader",
	"res://alpha2d/assets/meadows_slice/characters/fauna_coat.gdshader",
	"res://alpha2d/assets/meadows_slice/world/antimemetic/emot_iridescence.gdshader",
]
var depths: Dictionary={}
var surfaces: Array[Dictionary]=[]
var phase:=0.0
func _ready() -> void: z_index=4

static func visual_depth(body: Node) -> float:
	if not is_instance_valid(body) or body.stowed or body.motion.elevation>=3.5 or not Geometry.water_touch(body.position) or body._is_dry(body.position,body.motion.elevation):return 0.0
	return minf(Geometry.depth_at(body.position)*.92,64.0*body.body_size)

static func surface_point(body: Node) -> Vector2:
	# The ripple must meet the SAME projected waterline as the submerged cel,
	# not its invisible ground-foot anchor below the surface.
	return body.global_position-Vector2(0,body.motion.elevation+visual_depth(body))

func present(view: Node,dt: float) -> void:
	if not is_instance_valid(view):return
	# Keep the environment frozen when the editor pauses the game.
	var step:=0.0 if view.get_tree().paused or not view.pause_world.mode.is_empty() else maxf(0.0,dt)
	phase+=step
	surfaces.clear()
	for id in depths.keys():
		if not is_instance_valid(view.entities.get_entity(id)):depths.erase(id)
	for id in view.entities.list_ids():
		var b: Node=view.entities.get_entity(id)
		if not is_instance_valid(b) or (not b.record.category in ["player","fox","turtle","emot"] and not NamedHeroes.is_named(b.record.category)):continue
		var art: Sprite2D=view.duplication_lake.visual_for(id) if b.record.category=="player" else view._visual_for_target(id)
		if not is_instance_valid(art):continue
		var mat:=art.material as ShaderMaterial
		if mat==null or mat.shader==null or not SUPPORTED.has(mat.shader.resource_path):continue
		# The art is larger than the collision body; use a continuous visual
		# waterline, bounded for tiny and giant bodies alike.
		var target:=visual_depth(b)
		var depth:=move_toward(float(depths.get(id,target)),target,step*145.0)
		if not Geometry.ART.has_point(b.position) or b.stowed or b.motion.elevation>=3.5:depth=0.0
		depths[id]=depth
		if b.record.category=="player":
			var hero: Node=view.duplication_lake.hero_art.get(id)
			if is_instance_valid(hero):
				hero.lake_immersion=depth
				hero.queue_redraw()
		elif b.has_meta(&"meadow_ground_contact") or b.has_meta(&"named_hero_visual"):
			var shadow:Sprite2D
			if b.has_meta(&"named_hero_visual"):
				var named:Node=b.get_meta(&"named_hero_visual")
				if is_instance_valid(named):shadow=named._shadow
			else:shadow=b.get_meta(&"meadow_ground_contact")
			# During capture the capsule animates the only visible shadow.
			if is_instance_valid(shadow) and not shadow.has_meta(&"capsule_shadow_owner"):
				shadow.self_modulate.a=1.0-smoothstep(0.0,9.0,depth)
		var line: float=b.global_position.y-b.motion.elevation-depth
		var rise:=0.0
		var birth: Dictionary=view.duplication_lake.birth_egress.get(id,{})
		if not birth.is_empty() and float(birth.age)<view.duplication_lake.RISE_SECONDS:
			var size:float=maxf(absf(art.global_transform.y.length()),.001)
			rise=(art.get_rect().size.y+12.0/size)*(1.0-smoothstep(0.0,view.duplication_lake.RISE_SECONDS,float(birth.age)))
		mat.set_shader_parameter("lake_rise_offset",rise)
		mat.set_shader_parameter("lake_wading",depth>.2 or rise>0.0)
		mat.set_shader_parameter("lake_waterline_y",line)
		if depth>.2 and art.is_visible_in_tree() and not b.stowed:
			var width:=clampf(35.0*b.body_size,12.0,100.0)
			surfaces.append({"point":to_local(Vector2(b.global_position.x,line)),"width":width,"strength":clampf(depth/12.0,.0,1.0),"speed":b.velocity.length()})
	queue_redraw()

func _draw() -> void:
	# Two delicate moving arcs, only the front face of the contact ellipse.
	# Avoid static halos, heavy white outlines and visible rings under hidden fauna.
	for s in surfaces:
		for i in 2:
			var t:=fposmod(phase*.75+float(i)*.47,1.0)
			var radius: float=s.width*(.84+.42*t)
			var alpha: float=sin(t*PI)*.56*s.strength
			var points:=PackedVector2Array()
			for j in 35:
				var a:=PI*float(j)/34.0
				points.append(s.point+Vector2(cos(a)*radius,sin(a)*radius*.16+sin(a*3.0+phase*2.0)*.7))
			draw_polyline(points,Color(.42,.91,1.0,alpha),1.7,true)
