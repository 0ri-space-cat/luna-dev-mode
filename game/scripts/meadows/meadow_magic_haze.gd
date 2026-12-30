extends Node2D
## Local soft, continuously rising elemental light, not stacked smoke cels.
## The whole effect remains behind the unchanged authored character.
const AURA = preload("res://assets/meadows_slice/fx/wand_stance_aura.gdshader")
const FLOW_SECONDS:=1.65
var field:=ColorRect.new()
var aura_material:=ShaderMaterial.new()
var phase:=0.0
var strength:=0.0
var current_tint:=Color.WHITE

func _ready()->void:
	name="MagicStanceHaze"
	z_index=-1
	field.name="RisingElementLight"
	field.mouse_filter=Control.MOUSE_FILTER_IGNORE
	aura_material.shader=AURA
	field.material=aura_material
	add_child(field)
	hide()

func present(active:bool,tint:Color,dt:float,body_height:float,feet:Vector2,sprite_z:int,body_visible:bool)->void:
	var time:=maxf(0.,dt)
	strength=move_toward(strength,1. if active and body_visible else 0.,time*(7. if active else 4.5))
	visible=strength>.005 and body_visible
	if not visible:
		phase=0.
		return
	current_tint=tint
	z_index=sprite_z-1
	# 64 complete phase cycles are a period for the flow and mote grid.
	phase=fposmod(phase+time/FLOW_SECONDS,64.)
	var height:=maxf(8.,body_height)
	field.size=Vector2(height*1.04,height*1.30)
	field.position=feet-Vector2(field.size.x*.5,field.size.y)
	aura_material.set_shader_parameter(&"element_color",tint)
	aura_material.set_shader_parameter(&"flow_phase",phase)
	aura_material.set_shader_parameter(&"charge_strength",strength)
