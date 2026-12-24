extends VBoxContainer
## A separate, deliberately sparse system terminal: one typed command at a time.
## No automatic suggestions, scripting control flow, or host API access.
const Prism = preload("res://ui/meadows_slice/meadow_yuki_prism.gd")
const Mono = preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
var world: Node
var notebook: Control
var field: LineEdit
var feedback: Label

func setup(view: Node, owner: Control) -> void:
	world=view
	notebook=owner

func _ready() -> void:
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",10)
	var output:=PanelContainer.new()
	output.add_theme_stylebox_override("panel",Prism.plate(Color("#302342"),Color("#674f86"),16,15))
	output.size_flags_vertical=Control.SIZE_EXPAND_FILL
	add_child(output)
	feedback=Label.new()
	feedback.name="CommandFeedback"
	feedback.text="›"
	feedback.add_theme_color_override("font_color",Color("#e9dcff"))
	feedback.add_theme_font_override("font",Mono)
	feedback.add_theme_font_size_override("font_size",15)
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	output.add_child(feedback)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	add_child(row)
	field=LineEdit.new()
	field.name="ConsoleCommand"
	field.max_length=128
	field.placeholder_text="Введите команду"
	field.add_theme_font_override("font",Mono)
	field.add_theme_font_size_override("font_size",16)
	field.add_theme_color_override("font_color",Prism.INK)
	field.add_theme_color_override("font_placeholder_color",Prism.MUTED)
	field.add_theme_color_override("caret_color",Prism.INK)
	field.add_theme_stylebox_override("normal",Prism.plate(Prism.PAPER,Prism.EDGE,12,10))
	field.add_theme_stylebox_override("focus",Prism.plate(Prism.PAPER,Prism.VIOLET,12,10))
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	field.text_submitted.connect(_submit)
	row.add_child(field)
	var execute:=Button.new()
	execute.text="Ввод"
	execute.pressed.connect(func(): _submit(field.text))
	Prism.button(execute,Prism.SELECTED)
	row.add_child(execute)

# An explicit finite parser. Unknown names are intentionally not disclosed in
# errors; the known command grants only the current unique wand's mode, not
# avatar authorization, discoveries, or other protected parameters.
static func wand_level(tokens: PackedStringArray) -> String:
	if tokens.size()==3 and tokens[0]=="SET" and tokens[1] in ["WAND_LEVEL","WAND_MODE"]:
		return tokens[2]
	if tokens.size()==4 and tokens[0]=="SET" and tokens[1]=="ACCESS_LEVEL" and tokens[2]=="WAND":
		return tokens[3]
	return ""

func _eligible() -> bool:
	return is_instance_valid(world) and is_instance_valid(notebook) and is_visible_in_tree() and notebook.has_focus_mode() \
		and notebook._wm.active=="console" and notebook._wm.is_open("console") \
		and is_instance_valid(world.actor) and world.actor.accepts_player_input() and not world.actor.stowed \
		and not world.hud.catalog_open and world.hud.active_tool()=="laptop" and world.tool_is_carried("laptop") \
		and world.projection.carried and world._profile_quiet() and notebook._opening_t<0.0

func _submit(command: String) -> void:
	if not _eligible(): return
	var tokens:=command.strip_edges().to_upper().replace("\t"," ").split(" ",false)
	var level:=wand_level(tokens)
	if not level.is_empty() and world.access.set_wand_mode(level):
		if is_instance_valid(world.meta_host): world.meta_host.refresh_cursor_limit()
		feedback.text="OK    WAND_LEVEL = "+world.access.wand_mode
		field.clear()
	else:
		feedback.text="Команда отклонена."
	field.grab_focus()
