extends RefCounted
## Adapter for the review panel. No new tools or donors in the playable route.
const Bank = preload("res://scripts/meadows/meadow_ability_bank.gd")
const PanelUI = preload("res://ui/meadows_slice/meadow_scanner_panel.gd")
const NAMES := {"FLY":"Парение", "GLOW":"Свечение"}
const DESCRIPTIONS := {
	"FLY":"Можно парить над землёй и пересекать разрывы.",
	"GLOW":"Освещает пространство вокруг носителя.",
}
var bank: Bank
var panel: PanelUI
var holder: String
var target: Node
var label: String
var portrait: Texture2D
var _offered := [{},{}]


func _init(service: Bank, ui: PanelUI, owner_id: String) -> void:
	bank = service
	panel = ui
	holder = owner_id
	panel.extract_requested.connect(_move.bind(0))
	panel.embed_requested.connect(_move.bind(1))
	panel.canceled.connect(clear)


func clear() -> void:
	target = null
	portrait = null
	_offered = [{},{}]


func present(body: Node, title: String, art: Texture2D) -> void:
	clear()
	target = body
	label = title
	portrait = art
	var left := _rows(body.record.get_component("ABILITY_SET"),0)
	var right := _rows(bank.world.get_entity(holder).record.get_component("ABILITY_BANK"),1)
	panel.present(body.entity_id,title,art,left,right)


func _rows(data: Dictionary, side: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var counts := {}
	var modules: Dictionary = data.get("instances",{})
	for token: String in modules:
		var module: Dictionary = modules[token]
		var id: String = module.ability_id
		counts[id] = counts.get(id,0) + 1
		if not module.protected and not _offered[side].has(id):
			_offered[side][id] = token
	for id: String in counts:
		var available: bool = _offered[side].has(id) and (side == 0 or bank.accepts(target.entity_id,id))
		var caption: String = NAMES.get(id,id)
		if counts[id] > 1:
			caption += " × %d" % counts[id]
		rows.append({"id":id,"label":caption,"available":available,"description":DESCRIPTIONS.get(id,"")})
	return rows


func _move(target_id: String, id: String, side: int) -> void:
	if not panel.visible or not is_instance_valid(target) or target.entity_id != target_id \
			or bank.world.get_entity(target_id) != target or not _offered[side].has(id):
		return
	var token: String = _offered[side][id]
	var source: Node = target if side == 0 else bank.world.get_entity(holder)
	if not is_instance_valid(source):
		return
	var data: Dictionary = source.record.get_component("ABILITY_SET" if side == 0 else "ABILITY_BANK")
	if data.get("instances",{}).get(token,{}).get("ability_id") != id:
		return
	bank.move_instance(holder,target_id,token,side == 0)
	# Rebuild even after a rejected request. The old selection must not be reusable.
	present(target,label,portrait)
