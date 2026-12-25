extends RefCounted
## One temporary material lease for the real wand target. The normal palette,
## texture, size and animation remain in place. Never used by Remote or Yuki.
const Plain=preload("res://assets/meadows_slice/fx/native_world_sampling.gdshader")
var art:Sprite2D
var material:ShaderMaterial
var fallback:ShaderMaterial
var phase:=0.0
func present(target:Sprite2D,dt:float) -> void:
	if not is_instance_valid(target) or not target.is_visible_in_tree() or target.texture==null:
		clear()
		return
	if art!=target or material!=target.material:
		clear()
		art=target
		if target.material==null:
			fallback=ShaderMaterial.new()
			fallback.shader=Plain
			target.material=fallback
		material=target.material as ShaderMaterial
		if material==null or not _supports(material):
			clear()
			return
		phase=0.08
	phase=fposmod(phase+dt,100.0)
	material.set_shader_parameter("hack_distortion",1.0)
	material.set_shader_parameter("hack_glitch_phase",phase)
func _supports(value:ShaderMaterial) -> bool:
	if value.shader==null:return false
	# All registered materials include the same uniform. The text check also
	# works during headless integration tests, before GPU compilation.
	return value.shader.code.contains("hack_distortion_uv.gdshaderinc")
func clear() -> void:
	if is_instance_valid(material) and _supports(material):
		material.set_shader_parameter("hack_distortion",0.0)
		material.set_shader_parameter("hack_glitch_phase",0.0)
	if is_instance_valid(art) and is_instance_valid(fallback) and art.material==fallback:
		art.material=null
	art=null
	material=null
	fallback=null
	phase=0.0
