extends RefCounted
## Canonical color balance for the shared Meadows Luna atlas manifest.
## Banks with props use the same material; caller supplies the original bank and cel index.
const ROOT := "res://alpha2d/assets/meadows_slice/characters/luna/"
const UNIFORMS := [&"crown_delta",&"fabric_delta",&"trim_delta",&"hair_delta",&"shorts_delta",&"skin_delta",&"ink_delta"]
const SHADER = preload("res://alpha2d/assets/meadows_slice/characters/luna/canonical_palette.gdshader")
var pose_rows: Dictionary = {}
var pose_material := ShaderMaterial.new()
var _last := ""

func _init() -> void:
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "luna_palette.json"))
	if not doc is Dictionary:
		push_error("Missing Meadows Luna palette catalog")
		return
	pose_rows = doc.get("poses", {})
	# Recoil drawings come from the corresponding approved idle masters at
	# twice the original density. Keep their family grade, with the actual
	# registered 560-pixel drawn span (not the idle atlas pixel coordinates).
	for heading in ["east","south","west"]:
		var idle:Dictionary=pose_rows.get("empty/idle/"+heading,{}).get("0",{})
		if not idle.is_empty():
			pose_rows["interactions/hack_recoil/"+heading]={"0":{"y":[7.0,567.0],"rgb":idle.rgb.duplicate(true)}}
	# Full drawn airborne cels use the same display palette and ambient
	# as the approved standing/walking atlas, with measured RGB deltas.
	var air:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"air_pose_palette.json"))
	if not air is Dictionary or not air.get("poses",{}) is Dictionary:
		push_error("Missing Meadows airborne palette catalog")
	else:
		pose_rows.merge(air.poses,false)
	# Same calibrated family palette across the eight whole-cel swat banks.
	var nudge:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"nudge_pose_palette.json"))
	if not nudge is Dictionary or not nudge.get("poses",{}) is Dictionary:
		push_error("Missing Meadows comic nudge palette catalog")
	else:
		pose_rows.merge(nudge.poses,false)
	var low:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"nudge_low_pose_palette.json"))
	if not low is Dictionary or not low.get("poses",{}) is Dictionary:
		push_error("Missing Meadows low-contact nudge palette catalog")
	else:pose_rows.merge(low.poses,false)
	pose_material.shader = SHADER

func has_pose(bank: String, slot: int) -> bool:
	return pose_rows.get(bank, {}).has(str(slot))

static func ink_finish_for(bank: String) -> float:
	if bank in ["empty/walk/east", "empty/walk/west"]:
		return 1.0
	if bank == "wand/cast/east":
		return 0.32
	return 0.0


func select(bank: String, slot: int) -> void:
	var token := "%s#%d" % [bank, slot]
	if token == _last:
		return
	_last = token
	pose_material.set_shader_parameter(&"special_eye_active",false)
	var row: Dictionary = pose_rows.get(bank, {}).get(str(slot), {})
	pose_material.set_shader_parameter(&"ink_finish", float(row.get("ink_finish", ink_finish_for(bank))))
	pose_material.set_shader_parameter(&"ground_cleanup", float(row.get("ground_cleanup",0.0)))
	var fit: Array = row.get("head_fit", [[0.0,0.0],[0.0,0.0],[1.0,1.0]])
	pose_material.set_shader_parameter(&"head_source", Vector2(fit[0][0],fit[0][1]))
	pose_material.set_shader_parameter(&"head_target", Vector2(fit[1][0],fit[1][1]))
	pose_material.set_shader_parameter(&"head_scale", Vector2(fit[2][0],fit[2][1]))
	# Blend the registered head back into its own torso in source pixels.
	var fade: Array = row.get("head_fade",[97.0,117.0])
	pose_material.set_shader_parameter(&"head_fade",Vector2(fade[0],fade[1]))
	var y: Array = row.get("y", [0.0, 620.0])
	var colors: Array = row.get("rgb", [])
	pose_material.set_shader_parameter(&"cel_y", Vector2(y[0], y[1]))
	for i in UNIFORMS.size():
		var delta: Array = colors[i] if i < colors.size() else [0.0, 0.0, 0.0]
		pose_material.set_shader_parameter(UNIFORMS[i], Vector3(delta[0], delta[1], delta[2]))
