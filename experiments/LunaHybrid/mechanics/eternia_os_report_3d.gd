extends Node3D
## The report is a physical camera-facing *world* text plane. Opaque
## foreground meshes depth-occlude it; the HUD remains a separate layer.
const FONT=preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const SHADOW=preload("res://mechanics/os_report_shadow.gdshader")
const PLATE_DEPTH:=47.25 # both authored meadow/lake plates are at ~49
var camera:Camera3D
var rows:Array[Array]=[]
var lines:PackedStringArray=[]
var age:=0.
var incident_id:=0
var access_id:=""
var access_remaining:=-1.
var shadow_view:SubViewport
var shadow_labels:Array[Label]=[]
var shadow_mesh:MeshInstance3D
var shadow_material:ShaderMaterial
var shadow_layout_key:=""


func setup(cam:Camera3D):
	camera=cam;name="EterniaOSReport"
	process_mode=Node.PROCESS_MODE_ALWAYS
	hide();set_process(false)
	# Six plain native white text rows (no outline or chromatic effect).
	# The genuine world depth remains. No overlay or input controls.
	for i in 6:
		var row:Array[Label3D]=[]
		for channel in 1:
			var label:=Label3D.new()
			label.name="Line%dChannel%d"%[i,channel]
			label.font=FONT;label.font_size=26 if i==0 else 20
			label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			label.shaded=false;label.no_depth_test=false;label.double_sided=false
			label.alpha_cut=Label3D.ALPHA_CUT_DISCARD
			label.alpha_scissor_threshold=.40
			label.outline_size=0
			label.modulate=Color.WHITE
			add_child(label);row.append(label)
		rows.append(row)
	# Use an actual transparent text mask and a single Gaussian-filtered
	# world quad rather than hard multi-offset text, outlines or a HUD
	# backdrop. The native foreground Label3D glyphs stay crisp.
	shadow_view=SubViewport.new();shadow_view.name="SoftTextMask";shadow_view.transparent_bg=true
	shadow_view.disable_3d=true;shadow_view.size=Vector2i(1280,720)
	shadow_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(shadow_view)
	for i in rows.size():
		var label:=Label.new();label.name="MaskRow%d"%i;label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font",FONT);label.add_theme_color_override("font_color",Color.WHITE)
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		shadow_view.add_child(label);shadow_labels.append(label)
	shadow_mesh=MeshInstance3D.new();shadow_mesh.name="DiffuseReportShadow"
	shadow_mesh.mesh=QuadMesh.new();shadow_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow_material=ShaderMaterial.new();shadow_material.shader=SHADOW;shadow_material.render_priority=-1
	shadow_material.set_shader_parameter("ink",shadow_view.get_texture())
	shadow_mesh.material_override=shadow_material;add_child(shadow_mesh)

static func local_date()->String:
	var date:=Time.get_date_dict_from_system()
	return "%02d/%02d/%04d"%[date.day,date.month,date.year]

func show_overload(row:Dictionary,limit:int,date:String):
	# Caller supplies the genuine committed technical incident; the text
	# cannot independently trigger suspension, spend resources, or recover.
	if not row.has_all(["id","cost","source","scripts"]) or int(row.cost)<=limit or row.source not in ["SUPERNOVA","SCRIPTS","POPULATION"]:return
	var nova:bool=row.source=="SUPERNOVA"
	incident_id=int(row.id);access_id="";access_remaining=-1.
	if row.source=="POPULATION":
		_begin(PackedStringArray(["ETERNIA OS REPORT "+date,"SIMULATION CAPACITY EXCEEDED","LIVE POPULATION: %d / %d"%[int(row.cost),limit],"UNCOMMITTED SPAWN DISCARDED","WORLD STATE RETAINED","SIMULATION SUSPENDED"]))
		return
	_begin(PackedStringArray([
		"ETERNIA OS REPORT "+date,
		"SIMULATION CAPACITY EXCEEDED" if nova else "SCRIPT QUEUE CAPACITY EXCEEDED",
		"WORK QUEUE: %d / %d"%[int(row.cost),limit],
		"UNCOMMITTED CAST DISCARDED" if nova else "UNCOMMITTED BATCH DISCARDED",
		"WORLD STATE RETAINED",
		"SIMULATION SUSPENDED"
	]))

# Actual, successfully opened authorized editors, never hover or an
# imaginary failed event. Non-overload access does not pause the world.
func show_access(id:String):
	if id not in ["LUNA","CLOCK","PLAYER_CURSOR","HEALTH","MANA","STAMINA","MINIMAP","BACKPACK","PORTRAIT","GAME_FRAME"] and not id.begins_with("ITEM_"):return
	access_id=id;access_remaining=-1.
	var subject:Dictionary={"LUNA":"LUNA: SELF EDITOR ACCESSED","CLOCK":"CLOCK: EDITOR ACCESSED","PLAYER_CURSOR":"CURSOR: EDITOR ACCESSED","HEALTH":"HEALTH: EDITOR ACCESSED","MANA":"MANA: EDITOR ACCESSED","STAMINA":"STAMINA: EDITOR ACCESSED","MINIMAP":"MAP: EDITOR ACCESSED","BACKPACK":"INVENTORY: EDITOR ACCESSED","PORTRAIT":"PORTRAIT: EDITOR ACCESSED","GAME_FRAME":"FRAME: EDITOR ACCESSED"}
	_begin(PackedStringArray(["ETERNIA OS REPORT "+local_date(),"PLAYER INTEGRITY COMPROMISED" if id=="LUNA" else "INTERFACE INTEGRITY COMPROMISED",subject.get(id,"INVENTORY ITEM: EDITOR ACCESSED"),"DEVELOPER ACCESS GRANTED","LOCAL EDITOR OPEN"]))
func access_closed():
	if not access_id.is_empty() and visible:access_remaining=2.2
func _begin(value:PackedStringArray):
	lines=value;age=0.;shadow_layout_key=""
	for i in rows.size():
		for label:Label3D in rows[i]:
			label.text=lines[i] if i<lines.size() else ""
			label.modulate=_status_color(label.text)
	show();set_process(true);_layout()

func _status_color(line:String)->Color:
	if "DISCARDED" in line or "COMPROMISED" in line or "SUSPENDED" in line:return Color("#ffc17a")
	if "RETAINED" in line or "RESTORED" in line or "RETURNED" in line or "GRANTED" in line:return Color("#b8f6d8")
	return Color.WHITE
func dismiss():
	hide();set_process(false);access_id="";access_remaining=-1.
	if is_instance_valid(shadow_view):shadow_view.render_target_update_mode=SubViewport.UPDATE_DISABLED

func _process(dt:float):
	age+=maxf(dt,0.)
	if access_remaining>=0.:
		access_remaining-=dt
		if access_remaining<=0.:dismiss();return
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
	var update_mask:bool=shadow_layout_key!=str(rect.size)+str(lines)
	if update_mask:
		shadow_layout_key=str(rect.size)+str(lines)
		shadow_view.size=Vector2i(rect.size)
		shadow_material.set_shader_parameter("pixel",Vector2.ONE/rect.size)
		shadow_material.set_shader_parameter("softness",scale_factor)
	var shadow_depth:=PLATE_DEPTH+.025
	var shadow_unit:=camera.project_position(rect.get_center()+Vector2.DOWN,shadow_depth).distance_to(camera.project_position(rect.get_center(),shadow_depth))
	shadow_mesh.mesh.size=rect.size*shadow_unit
	shadow_mesh.global_basis=camera.global_basis.orthonormalized()
	shadow_mesh.global_position=camera.project_position(rect.get_center(),shadow_depth)
	for i in rows.size():
		var font_size:=maxi(12,roundi((26. if i==0 else 20.)*scale_factor))
		var width:=FONT.get_string_size(lines[i] if i<lines.size() else "",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
		var y:=top+(18.*scale_factor if i==0 else header_space+float(i-1)*line_space+12.*scale_factor)
		if update_mask:
			var m:Label=shadow_labels[i]
			m.visible=i<lines.size();m.text=lines[i] if i<lines.size() else ""
			m.add_theme_font_size_override("font_size",font_size)
			m.position=Vector2(left-rect.position.x,y-rect.position.y-font_size*1.5)
			m.size=Vector2(width+20.,font_size*3.)
		for channel in 1:
			var label:Label3D=rows[i][channel]
			label.visible=i<lines.size()
			if label.font_size!=font_size:label.font_size=font_size
			label.pixel_size=unit
			var screen:=Vector2(left+width*.5,y)
			label.global_basis=camera.global_basis.orthonormalized()
			label.global_position=camera.project_position(screen,PLATE_DEPTH)

	if update_mask:shadow_view.render_target_update_mode=SubViewport.UPDATE_ONCE
