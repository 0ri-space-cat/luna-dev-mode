extends VBoxContainer
## A separate, deliberately sparse system terminal: one typed command at a time.
## No automatic suggestions, scripting control flow, or host API access.
const Prism = preload("res://ui/meadows_slice/meadow_yuki_prism.gd")
const Mono = preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
var world: Node
var notebook: Control
var field: LineEdit
var feedback: Label
var last_command: Label
var status_icon: Label

func setup(view: Node, owner: Control) -> void:
	world=view
	notebook=owner

func _ready() -> void:
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",10)
	# One terminal sheet, not a dialogue or accumulated query log.
	var output:=PanelContainer.new()
	output.add_theme_stylebox_override("panel",Prism.plate(Color("#faf7fd"),Color("#d9c5e8"),16,14))
	output.size_flags_vertical=Control.SIZE_EXPAND_FILL
	add_child(output)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",9)
	output.add_child(stack)
	var command_row:=HBoxContainer.new()
	command_row.add_theme_constant_override("separation",9)
	stack.add_child(command_row)
	var prompt:=_label("›",Color("#a37ac5"),20)
	command_row.add_child(prompt)
	last_command=_label("",Color("#654689"),15)
	last_command.name="CurrentCommand"
	last_command.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY
	last_command.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	command_row.add_child(last_command)
	var result_row:=HBoxContainer.new()
	result_row.add_theme_constant_override("separation",7)
	stack.add_child(result_row)
	var indent:=Control.new()
	indent.custom_minimum_size.x=11
	result_row.add_child(indent)
	status_icon=_label("",Color("#518578"),15)
	status_icon.visible=false
	result_row.add_child(status_icon)
	feedback=_label("",Color("#518578"),14)
	feedback.name="CommandFeedback"
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	feedback.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	result_row.add_child(feedback)
	var input_plate:=PanelContainer.new()
	input_plate.add_theme_stylebox_override("panel",Prism.plate(Color("#fffaff"),Color("#c9b9e3"),14,6))
	add_child(input_plate)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",5)
	input_plate.add_child(row)
	var input_prompt:=_label("›",Color("#9165be"),21)
	input_prompt.custom_minimum_size.x=18
	input_prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	input_prompt.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	row.add_child(input_prompt)
	field=LineEdit.new()
	field.name="ConsoleCommand"
	field.max_length=128
	field.add_theme_font_override("font",Mono)
	field.add_theme_font_size_override("font_size",15)
	field.add_theme_color_override("font_color",Color("#654689"))
	field.add_theme_color_override("caret_color",Color("#a37ac5"))
	field.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	field.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	field.text_submitted.connect(_submit)
	row.add_child(field)
	var execute:=Button.new()
	execute.name="ExecuteCommand"
	execute.text="↵"
	execute.custom_minimum_size=Vector2(37,34)
	execute.add_theme_font_size_override("font_size",20)
	execute.pressed.connect(func(): _submit(field.text))
	Prism.button(execute,Color("#dfcef2"),Color("#c1a6e2"),10,3)
	row.add_child(execute)

func _label(value:String, color:Color, points:int) -> Label:
	var line:=Label.new()
	line.text=value
	line.add_theme_font_override("font",Mono)
	line.add_theme_font_size_override("font_size",points)
	line.add_theme_color_override("font_color",color)
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return line

# An explicit finite parser. Unknown names are intentionally not disclosed in
# errors; the known command grants only the current unique wand's mode, not
# avatar authorization, discoveries, or other protected parameters.
static func wand_level(tokens: PackedStringArray) -> String:
	if tokens.size()==3 and tokens[0]=="SET" and tokens[1] in ["WAND_LEVEL","WAND_MODE"]:
		return tokens[2]
	if tokens.size()==4 and tokens[0]=="SET" and tokens[1]=="ACCESS_LEVEL" and tokens[2]=="WAND":
		return tokens[3]
	return ""

static func time_value(tokens: PackedStringArray) -> int:
	var value := ""
	if tokens.size()==3 and tokens[0]=="SET" and tokens[1] in ["TIME","WORLD_TIME"]:
		value=tokens[2]
	elif tokens.size()==2 and tokens[0] in ["TIME","WORLD_TIME"]:
		value=tokens[1]
	else:
		return -1
	var phases := {"MORNING":360,"DAY":720,"EVENING":1080,"NIGHT":0}
	if phases.has(value):
		return phases[value]
	var parts := value.split(":",true)
	if parts.size()!=2 or parts[0].length()!=2 or parts[1].length()!=2:
		return -1
	for part: String in parts:
		for character: String in part:
			if character not in "0123456789": return -1
	var hour:=int(parts[0])
	var minute:=int(parts[1])
	return hour*60+minute if hour<24 and minute<60 else -1

func _eligible() -> bool:
	return is_instance_valid(world) and is_instance_valid(notebook) and is_visible_in_tree() and notebook.has_focus_mode() \
		and notebook._wm.active=="console" and notebook._wm.is_open("console") \
		and is_instance_valid(world.actor) and world.actor.accepts_player_input() and not world.actor.stowed \
		and not world.hud.catalog_open and world.hud.active_tool()=="laptop" and world.tool_is_carried("laptop") \
		and world.projection.carried and world._profile_quiet() and notebook._opening_t<0.0

func _submit(command: String) -> void:
	if not _eligible(): return
	if command.strip_edges().is_empty(): return
	last_command.text=command.strip_edges()
	status_icon.visible=true
	var tokens:=command.strip_edges().to_upper().replace("\t"," ").split(" ",false)
	var level:=wand_level(tokens)
	var minute:=time_value(tokens)
	if not level.is_empty() and world.access.set_wand_mode(level):
		if is_instance_valid(world.meta_host): world.meta_host.refresh_cursor_limit()
		feedback.text="OK    WAND_LEVEL = "+world.access.wand_mode
		status_icon.text="✓"
		status_icon.add_theme_color_override("font_color",Color("#518578"))
		feedback.add_theme_color_override("font_color",Color("#518578"))
	elif minute>=0 and world.world_clock.set_time_of_day(float(minute)):
		if is_instance_valid(world.daylight): world.daylight.present()
		feedback.text="OK    WORLD_TIME = %02d:%02d" % [minute/60,minute%60]
		status_icon.text="✓"
		status_icon.add_theme_color_override("font_color",Color("#518578"))
		feedback.add_theme_color_override("font_color",Color("#518578"))
	else:
		feedback.text="Команда отклонена."
		status_icon.text="×"
		status_icon.add_theme_color_override("font_color",Color("#ab5276"))
		feedback.add_theme_color_override("font_color",Color("#ab5276"))
	field.clear()
	field.grab_focus()
