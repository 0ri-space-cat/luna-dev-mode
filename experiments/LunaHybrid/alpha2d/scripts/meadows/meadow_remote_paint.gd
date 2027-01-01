extends RefCounted
## The actual available appearance adapters, not a second species catalog.
const Fox=preload("res://alpha2d/scripts/meadows/remote_fox_palette.gd")
const Turtle=preload("res://alpha2d/scripts/meadows/turtle_coat_profile.gd")
const Visual=preload("res://alpha2d/scripts/meadows/meadow_fox_visual.gd")
const SPRITE=preload("res://alpha2d/assets/meadows_slice/fx/remote_pigment_sprite.gdshader")
const EMOT=preload("res://alpha2d/assets/meadows_slice/world/antimemetic/emot_iridescence.gdshader")

static func kind(body:Node,art:Sprite2D)->String:
	if not is_instance_valid(body) or not is_instance_valid(art) or art.texture==null:return ""
	if art is Visual and not art.coat_masks.is_empty():
		if body.record.category=="fox" and not art.coat_mask_has_trim:return "fox"
		if body.record.category=="turtle" and art.coat_mask_has_trim:return "turtle"
	if body.record.category=="player" and art.get_parent().has_method("set_remote_pigment"):return "hero"
	var mat:=art.material as ShaderMaterial
	if body.record.category=="emot" and mat!=null and mat.shader==EMOT:return "emot"
	if body.record.category in ["food","drink","prop"] and body.has_meta(&"loose_art") and body.get_meta(&"loose_art")==art and (art.material==null or (mat!=null and mat.shader==SPRITE)):return "pigment"
	return ""

static func wheel_hue(value:float)->float:
	var step:=clampf(value,0.0,1.0)*float(Fox.SWATCHES.size())
	var i:=mini(floori(step),Fox.SWATCHES.size()-1)
	return Color(Fox.COLORS[i]).lerp(Color(Fox.COLORS[i+1]),step-float(i)).h

static func configure_pigment(mat:ShaderMaterial,value:float)->void:
	mat.set_shader_parameter(&"remote_pigment_enabled",value>=0.0)
	mat.set_shader_parameter(&"remote_pigment_hue",wheel_hue(maxf(0.0,value)))

static func prepare(body:Node,art:Sprite2D)->bool:
	var target:=kind(body,art)
	if target.is_empty():return false
	if target=="pigment" and art.material==null:
		var mat:=ShaderMaterial.new()
		mat.shader=SPRITE
		art.material=mat
	return true

static func apply(body:Node,art:Sprite2D,value:float)->bool:
	if not is_finite(value) or value< -1.0 or value>1.0 or not prepare(body,art):return false
	match kind(body,art):
		"fox":
			Fox.install(art)
			return Fox.apply(art,value)
		"turtle":
			if value<0:return art.set_coat_palette(&"original")
			var sw:=Turtle.spectrum_at(value)
			return art.set_coat_palette_mix(sw.from,sw.to,sw.t)
		"hero":
			art.get_parent().set_remote_pigment(value>=0.0,wheel_hue(maxf(0.0,value)))
			return true
		"pigment","emot":
			configure_pigment(art.material as ShaderMaterial,value)
			return true
	return false
