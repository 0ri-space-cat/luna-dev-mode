extends Node3D
## The report is a physical camera-facing *world* text plane. Opaque
## foreground meshes depth-occlude it; the HUD remains a separate layer.
const FONT=preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
const PLATE_DEPTH:=47.25 # both authored meadow/lake plates are at ~49
const COLORS:=[Color("#53e5ff"),Color("#ff72d5"),Color("#f5f1ff")]
const INK:=Color("#301943")
const INTRO:=.43
var camera:Camera3D
var rows:Array[Array]=[]
var lines:PackedStringArray=[]
var age:=0.
var incident_id:=0

func setup(cam:Camera3D):
	camera=cam;name="EterniaOSReport"
	process_mode=Node.PROCESS_MODE_ALWAYS
	hide();set_process(false)
	# Six immutable layout rows, each with a cyan, magenta and main channel.
	# No overlay, no input controls and no system-window behavior.
	for i in 6:
		var row:Array[Label3D]=[]
		for channel in 3:
			var label:=Label3D.new()
			label.name="Line%dChannel%d"%[i,channel]
			label.font=FONT;label.font_size=34 if i==0 else 27
			label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			label.shaded=false;label.no_depth_test=false;label.double_sided=false
			label.alpha_cut=Label3D.ALPHA_CUT_DISCARD
			label.alpha_scissor_threshold=.40
			label.outline_size=4 if channel==2 else 1
			label.outline_modulate=INK if channel==2 else COLORS[channel]
			label.modulate=COLORS[channel]
			add_child(label);row.append(label)
		rows.append(row)

static func local_date()->String:
	var date:=Time.get_date_dict_from_system()
	return "%02d/%02d/%04d"%[date.day,date.month,date.year]

func show_overload(row:Dictionary,limit:int,date:String):
	# Caller supplies the genuine committed technical incident; the text
	# cannot independently trigger suspension, spend resources, or recover.
	if not row.has_all(["id","cost","source","scripts"]) or int(row.cost)<=limit or row.source not in ["SUPERNOVA","SCRIPTS"]:return
	var nova:bool=row.source=="SUPERNOVA"
	incident_id=int(row.id)
	_begin(PackedStringArray([
		"ETERNIA OS REPORT "+date,
		"SIMULATION CAPACITY EXCEEDED" if nova else "SCRIPT QUEUE CAPACITY EXCEEDED",
		"WORK QUEUE: %d / %d"%[int(row.cost),limit],
		"UNCOMMITTED CAST DISCARDED" if nova else "UNCOMMITTED BATCH DISCARDED",
		"WORLD STATE RETAINED",
		"SIMULATION SUSPENDED"
	]))

func _begin(value:PackedStringArray):
	lines=value;age=0.
	for i in rows.size():
		for label:Label3D in rows[i]:
			label.text=lines[i] if i<lines.size() else ""
	show();set_process(true);_layout()

func dismiss():
	hide();set_process(false)

func _process(dt:float):
	age+=maxf(dt,0.)
	_layout()

func _layout():
	if not is_instance_valid(camera) or not camera.is_inside_tree():return
	var rect:=get_viewport().get_visible_rect()
	if rect.size.x<2. or rect.size.y<2.:return
	var unit:=camera.project_position(rect.get_center()+Vector2.DOWN,PLATE_DEPTH).distance_to(camera.project_position(rect.get_center(),PLATE_DEPTH))
	var scale_factor:=minf(rect.size.x/1280.,rect.size.y/720.)
	var left:=rect.position.x+rect.size.x*.135
	var top:=rect.position.y+rect.size.y*.246
	var line_space:=35.*scale_factor
	var header_space:=47.*scale_factor
	var intro_strength:=1.-smoothstep(0.,INTRO,age)
	var frame:=floori(age*19.)
	for i in rows.size():
		var font_size:=maxi(13,roundi((34. if i==0 else 27.)*scale_factor))
		var width:=FONT.get_string_size(lines[i] if i<lines.size() else "",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
		var y:=top+(18.*scale_factor if i==0 else header_space+float(i-1)*line_space+12.*scale_factor)
		var reveal:=age>=float(i)*.035
		for channel in 3:
			var label:Label3D=rows[i][channel]
			label.visible=reveal and i<lines.size()
			if label.font_size!=font_size:label.font_size=font_size
			label.pixel_size=unit
			var split:float=0. if channel==2 else (-1. if channel==0 else 1.)*(1.8+5.*intro_strength)*scale_factor
			var burst:float=0. if channel==2 else intro_strength*float((frame+i*7+channel*3)%5-2)*2.4*scale_factor
			var jump:=intro_strength*float((frame+i*3)%3-1)*1.7*scale_factor
			var screen:=Vector2(left+width*.5+split+burst+jump,y+(0. if channel==2 else (.65 if channel==0 else -.65)*scale_factor))
			label.global_basis=camera.global_basis.orthonormalized()
			label.global_position=camera.project_position(screen,PLATE_DEPTH-(.03 if channel==2 else .01*channel))
