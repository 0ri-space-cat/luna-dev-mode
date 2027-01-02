extends Node
## Visual-only lease of the actual successful HACK editor and its real
## registered subject. The 2D parent design consists of a moving rainbow
## outline plus an independent .36-.40s, eight-cel pale-cyan silhouette
## glitch with magenta/cyan registration ghosts. Re-render the *same*
## mesh by its material pass; the whole model shifts as a visual-only
## camera registration. Physical transform, skin and paint are unchanged. No effect is applied to the separate system report.
const GHOST=preload("res://rendering/wand_glitch_ghost_3d.gdshader")
const CAT_GHOST=preload("res://cat/sdf_cat_ghost.gdshader")
const PAINTS:=["res://fox/paint.gdshader","res://cat/sdf_cat.gdshader","res://luna/cel.gdshader","res://tools3d/tool_paint.gdshader"]
const BURST:=.38
const CEL_COUNT:=8
const REPEAT_MIN:=2.8
const REPEAT_MAX:=4.3

# Only the already existing editor chrome gets brief shifted fragments.
# The editor controls, actual screen placement, and text all remain
# usable instantly; the effect neither fades input nor moves hitboxes.
class PanePulse extends Control:
 var time:float=0.
 func _draw():
  var cel:=clampi(floori(time/.32*8.),0,7)
  if cel in [1,4,7]:return
  var a:=clampf(1.-time/.32,0.,1.)*.65
  var w:=size.x;var h:=size.y
  var cyan:=Color(.50,.94,1.,a)
  var magenta:=Color(1.,.41,.84,a*.8)
  for i in 3:
   var y:=clampf(h*(.16+.29*float(i))+sin(float(cel*7+i*19))*7.,14.,h-14.)
   var left:=5.+sin(float(cel*3+i*8))*3.
   var right:=w-5.+sin(float(cel*5+i*7))*3.
   draw_line(Vector2(left-3.,y),Vector2(left+10.,y),magenta,1.5,true)
   draw_line(Vector2(right-10.,y+1.),Vector2(right+3.,y+1.),cyan,1.5,true)
  var shift:=sin(float(cel)*5.)*3.
  draw_line(Vector2(w*.24+shift,10.),Vector2(w*.48+shift,10.),cyan,1.5,true)
  draw_line(Vector2(w*.52-shift,h-10.),Vector2(w*.73-shift,h-10.),magenta,1.5,true)

var game:Node
var hud_glitch:Node
var cursor_feedback:Node
var target:Node3D
var target_instance:=0
var editor_id:=""
var visual_id:=""
var wand_token:=""
var stage_id:=0
var reset_id:=0
var burst_age:=-1.
var repeat_wait:=0.
var pane_age:=-1.
var pane:PanePulse
var active_cel:=-1
var bursts:=0
var paint_mats:Array[ShaderMaterial]=[]
var ghost_rows:Array[Dictionary]=[]
var rng:=RandomNumberGenerator.new()
# Artistic QA choices. Keep separate from player state/permissions.
var style_variant:=2
var shifted_model:Node3D
var shifted_parent:Node3D
var visual_registration:Node3D
# Same 8 cels and duration, three deliberately different registration rhythms.
# A: tight sharp twitch; B: bolder analogue misregistration; C: two-way held snap.
const SHIFTS:=[[-3.,0.,4.5,-3.5,1.5,-2.0,2.7,0.],[-7.,3.,9.,-7.5,4.,-4.,5.5,0.],[-6.,-6.,7.,7.,-3.,3.,1.,0.]]
# Approved rhythm/amplitude is unchanged. Thin RGB edges are distinct
# from the separate animated selection spectrum. Author chose rhythm 03;
# balanced RGB width peaks around 3.9 px, versus the previous 7.3 and 2.0.
const GHOST_WIDTHS:=[.42,.51,.90]

func setup(g:Node):
 game=g;name="WandHackFeedback"
 hud_glitch=preload("res://mechanics/hud_target_glitch_3d.gd").new();add_child(hud_glitch);hud_glitch.setup(game.hud.hud,self)
 cursor_feedback=preload("res://mechanics/cursor_hack_feedback_3d.gd").new();add_child(cursor_feedback);cursor_feedback.setup(game,self)
 rng.seed=9143

func _resolve(id:String)->Node3D:
 if id=="LUNA":return game.world.canonical_luna
 if game.foxes.has(id):return game.foxes[id]
 if game.world.maples.has(id):return game.world.maples[id]
 if is_instance_valid(game.world.lake) and game.world.lake.clones.has(id):return game.world.lake.clones[id]
 if is_instance_valid(game.pockets) and game.pockets.owns(id):return game.pockets.records[id].get("body")
 if game.door_runtime.owns(id):return game.door_runtime._row(id).get("body")
 var physical:String=""
 match id:
  "LUNA_WAND":physical="wand"
  "LUNA_WAND_DUPLICATE":physical="wand-copy"
  "GRAVITY_GUN":physical="gravity-gun"
  "GRAVITY_COMPASS":physical="compass"
  "HOURGLASS":physical="hourglass"
  "CAMERA":physical="camera"
 if not physical.is_empty():return game.inventory.records.get(physical,{}).get("body")
 return null

func model_for(body:Node3D)->Node3D:
 var state:RefCounted=game.world.hero_state_for(body)
 if state!=null:return state.model_for(body)
 if body==game.world.player:return game.world.girl
 if game.registered_hack_tree(body):return body.rig
 return body.model if "model" in body else body.girl if "girl" in body else body

# Conservative projection of the real visible meshes for editor placement.
# It keeps the whole chromatic silhouette clear of panel chrome, including
# the strongest registration's 9px shift and the original selection stroke.
func projected_body_bounds(body:Node3D)->Rect2:
 if not is_instance_valid(body):return Rect2()
 if body==game.world.player:return game.self_hack.bounds()
 if not ("entity_id" in body and game.foxes.get(body.entity_id)==body) and not game.registered_hack_clone(body) and game.world.hero_state_for(body)==null:return Rect2()
 var model:Node3D=model_for(body);var cam:Camera3D=game.world.camera
 var result:=Rect2();var first:=true
 for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if not mesh.is_visible_in_tree() or not allowed_mesh(body,mesh):continue
  var box:AABB=mesh.get_aabb()
  for i in 8:
   var p:Vector3=mesh.global_transform*box.get_endpoint(i)
   if cam.is_position_behind(p):continue
   var xy:=cam.unproject_position(p)
   if first:result=Rect2(xy,Vector2.ZERO);first=false
   else:result=result.expand(xy)
 return result
func _subject_present(body:Node3D)->bool:
 if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_visible_in_tree():return false
 if body==game.world.player:return not game.portals.player_transit.active()
 if game.world.hero_state_for(body)!=null and game.world.hero_in_transit(body):return false
 if (body.global_position.x>20.)!=(game.world.player.global_position.x>20.):return false
 if "stored" in body and bool(body.stored):return false
 if body.has_method("portal_pending") and body.portal_pending():return false
 if "portal_in_transit" in body and bool(body.portal_in_transit):return false
 return true

func allowed_mesh(body:Node3D,mesh:MeshInstance3D)->bool:
 if mesh.is_queued_for_deletion() or mesh.mesh==null:return false
 if game.registered_hack_tree(body) and mesh==body.outline:return false
 # The player's separate real held artifact is not part of Luna's
 # silhouette. If a stamp owns material_overlay, leave that layer alone.
 if body==game.world.player and is_instance_valid(game.held_mesh) and (mesh==game.held_mesh or game.held_mesh.is_ancestor_of(mesh)):return false
 return true

func _authorized(id:String)->bool:
 if game.direct_hack.slot_lease_valid(id):return true
 if game.direct_hack.owns_editor(id) and bool(game.direct_hack.lease.get("self",false)):return game.direct_hack.self_lease_valid()
 var body:Node3D=_resolve(id)
 if game.direct_hack.owns_editor(id) and is_instance_valid(body) and (game.foxes.has(id) or game.world.maples.has(id) or game.world.hero_state_for(body)!=null):
  return game.direct_hack.body_lease_valid(body)
 if game.hidden_hack.owns_editor(id) and is_instance_valid(body):return game.hidden_hack.self_lease_valid() if bool(game.hidden_hack.lease.get("self",false)) else game.hidden_hack.lease_valid(body)
 if game.pockets.owns(id):return game.pockets.food_editor_valid(id)
 return game.self_hack.authority()
func _valid()->bool:
 if editor_id.is_empty() or not is_instance_valid(game) or not _authorized(editor_id) or not game.eyes_open():return false
 if not game.hud.editor.visible or game.hud.editor.id!=editor_id:return false
 if game.wands.hack_wand_token()!=wand_token or game.world.stage.get_instance_id()!=stage_id or game.world.reset_count!=reset_id:return false
 if target_instance!=0:return _subject_present(target) and target.get_instance_id()==target_instance and _resolve(editor_id)==target
 return true

func start(id:String)->bool:
 stop()
 if not is_instance_valid(game) or not _authorized(id) or not game.eyes_open() or not game.hud.editor.visible or game.hud.editor.id!=id:return false
 editor_id=id;visual_id=game.direct_hack.lease.get("visual",id) if game.direct_hack.lease.get("id","")==id else id;wand_token=game.wands.hack_wand_token();stage_id=game.world.stage.get_instance_id();reset_id=game.world.reset_count
 target=null if visual_id=="WAND_SLOT" else _resolve(id)
 if target!=null and not _subject_present(target):target=null
 target_instance=target.get_instance_id() if is_instance_valid(target) else 0
 # The actual editor is already visible and owns the normal input.
 pane=PanePulse.new();pane.name="HackPanePulse";pane.mouse_filter=Control.MOUSE_FILTER_IGNORE
 pane.z_index=4;game.hud.editor.add_child(pane);pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);pane_age=0.
 if target!=null:_begin_burst()
 else:
  repeat_wait=REPEAT_MAX
  if id=="PLAYER_CURSOR" and is_instance_valid(cursor_feedback):cursor_feedback.begin();cursor_feedback.burst()
  elif is_instance_valid(hud_glitch):hud_glitch.begin(visual_id)
 return true

func _begin_burst():
 _end_burst()
 if not _subject_present(target):return
 var model:=model_for(target)
 var seen:Dictionary={};var tails:Dictionary={}
 for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if not allowed_mesh(target,mesh):continue
  var materials:Array[Material]=[]
  if mesh.material_override!=null:materials.append(mesh.material_override)
  else:
   for i in mesh.mesh.get_surface_count():materials.append(mesh.get_active_material(i))
  for mat in materials:
   if not mat is ShaderMaterial or not is_instance_valid(mat.shader) or str(mat.get_meta("alchemy_ghost_original",mat.shader.resource_path)) not in PAINTS or seen.has(mat.get_instance_id()):continue
   seen[mat.get_instance_id()]=true
   paint_mats.append(mat)
   # These paint resources are built for their own actual body. Preserve
   # the existing outline and any existing local pass; append only at
   # its actual tail and remove exactly our own lease later.
   var tail:Material=mat
   var guard:=0
   while is_instance_valid(tail.next_pass) and guard<16:
    tail=tail.next_pass;guard+=1
   if guard>=16 or tails.has(tail.get_instance_id()):continue
   tails[tail.get_instance_id()]=true
   var cat_skin:=str(mat.get_meta("alchemy_ghost_original",mat.shader.resource_path))=="res://cat/sdf_cat.gdshader"
   var ghost_shader:Shader=CAT_GHOST if cat_skin else GHOST
   var mag:=ShaderMaterial.new();mag.shader=ghost_shader;mag.render_priority=1
   var cyan:=ShaderMaterial.new();cyan.shader=ghost_shader;cyan.render_priority=1
   mag.set_shader_parameter("register_color",Vector3(.95,.12,.68))
   cyan.set_shader_parameter("register_color",Vector3(.07,.82,1.0))
   mag.next_pass=cyan
   ghost_rows.append({"tail":tail,"mag":mag,"cyan":cyan,"cat_pose":mat if cat_skin else null})
   tail.next_pass=mag
 if paint_mats.is_empty():repeat_wait=REPEAT_MAX;return
 # Identity wrapper is presentation only. Animators keep writing the
 # model's original local transforms while the entire silhouette moves.
 var creature:bool=target==game.world.player or ("entity_id" in target and game.foxes.get(target.entity_id)==target) or game.registered_hack_clone(target) or game.world.hero_state_for(target)!=null
 if creature and model!=target and model.get_parent()==target and model.find_children("*","CollisionObject3D",true,false).is_empty() and model.find_children("*","CollisionShape3D",true,false).is_empty():
  shifted_model=model;shifted_parent=model.get_parent()
  visual_registration=Node3D.new();visual_registration.name="VisualRGBRegistration"
  shifted_parent.add_child(visual_registration)
  var state:RefCounted=game.world.hero_state_for(target)
  if state!=null and not state.bind_visual_registration(target,shifted_model,visual_registration):
   visual_registration.queue_free();visual_registration=null;shifted_model=null;shifted_parent=null
  else:shifted_model.reparent(visual_registration,false)
 burst_age=0.;active_cel=0;bursts+=1
 _present_burst()

func _present_burst():
 var u:=clampf(burst_age/BURST,0.,1.)
 active_cel=mini(CEL_COUNT-1,floori(u*CEL_COUNT))
 # Stepped registration, same fixed chromatic visual language as 2D;
 # most of the flash preserves the original exact silhouette.
 var reg:Array[Vector2]=[Vector2(-3.2,1.2),Vector2(-2.2,0.),Vector2(4.3,-1.0),Vector2(-2.8,-1.0),Vector2(2.2,0.),Vector2(-2.4,.4),Vector2(3.8,1.5),Vector2.ZERO]
 var variant:=clampi(style_variant,0,SHIFTS.size()-1)
 if is_instance_valid(visual_registration) and is_instance_valid(shifted_parent):
  var cam:Camera3D=game.world.camera
  var unit:float=cam.size/maxf(1.,game.get_viewport().get_visible_rect().size.y)
  var horizontal:float=SHIFTS[variant][active_cel]
  var vertical:float=sin(float(active_cel)*4.1)*minf(1.3,absf(horizontal)*.22) if active_cel!=7 else 0.
  var offset:Vector3=(cam.global_basis.x*horizontal-cam.global_basis.y*vertical)*unit
  visual_registration.position=shifted_parent.global_basis.inverse()*offset
 reg[active_cel]*=GHOST_WIDTHS[variant]
 var ghost:=0. if active_cel==7 else .55 if active_cel in [1,4,5] else 1.
 var fade:=1.-smoothstep(.74,1.,u)
 var strength:float=(.79 if active_cel in [0,6] else .93)*fade
 for m in paint_mats:
  if is_instance_valid(m):m.set_shader_parameter("wand_glitch_wash",strength)
 for row:Dictionary in ghost_rows:
  if is_instance_valid(row.get("cat_pose")):
   for parameter:String in ["gait_phase","gait_amount","idle_time","blink"]:
    var current:Variant=row.cat_pose.get_shader_parameter(parameter)
    if is_instance_valid(row.mag):row.mag.set_shader_parameter(parameter,current)
    if is_instance_valid(row.cyan):row.cyan.set_shader_parameter(parameter,current)
  if is_instance_valid(row.mag):
   row.mag.set_shader_parameter("registration_px",reg[active_cel])
   row.mag.set_shader_parameter("register_opacity",.96*ghost*fade)
  if is_instance_valid(row.cyan):
   row.cyan.set_shader_parameter("registration_px",-reg[active_cel]*.85)
   row.cyan.set_shader_parameter("register_opacity",.92*ghost*fade)

func _end_burst():
 if is_instance_valid(visual_registration):
  if is_instance_valid(shifted_model) and shifted_model.get_parent()==visual_registration and is_instance_valid(shifted_parent):
   shifted_model.reparent(shifted_parent,false)
   var state:RefCounted=game.world.hero_state_for(shifted_parent)
   if state!=null:state.clear_visual_registration(visual_registration)
  visual_registration.queue_free()
 visual_registration=null;shifted_model=null;shifted_parent=null
 for m in paint_mats:
  if is_instance_valid(m):m.set_shader_parameter("wand_glitch_wash",0.)
 paint_mats.clear()
 for row:Dictionary in ghost_rows:
  if is_instance_valid(row.tail) and row.tail.next_pass==row.mag:row.tail.next_pass=null
  if is_instance_valid(row.mag):row.mag.next_pass=null
 ghost_rows.clear();burst_age=-1.;active_cel=-1

func active()->bool:return not editor_id.is_empty()
func step(dt:float):
 if is_instance_valid(cursor_feedback) and cursor_feedback.active():cursor_feedback.step(dt)
 if not active():return
 if not _valid():stop();return
 if pane_age>=0.:
  pane_age+=dt
  if not is_instance_valid(pane) or pane_age>=.32:
   if is_instance_valid(pane):pane.queue_free()
   pane=null;pane_age=-1.
  else:pane.time=pane_age;pane.queue_redraw()
 if target==null:
  if is_instance_valid(hud_glitch):hud_glitch.step(dt)
  return
 if burst_age>=0.:
  burst_age+=dt
  if burst_age>=BURST:_end_burst();repeat_wait=rng.randf_range(REPEAT_MIN,REPEAT_MAX)
  else:_present_burst()
 else:
  repeat_wait-=dt
  if repeat_wait<=0.:_begin_burst()

func stop():
 if is_instance_valid(cursor_feedback):cursor_feedback.stop()
 if is_instance_valid(hud_glitch):hud_glitch.stop()
 _end_burst()
 if is_instance_valid(pane):pane.queue_free()
 pane=null;pane_age=-1.;editor_id="";visual_id="";target=null;target_instance=0;wand_token="";repeat_wait=0.
func _exit_tree():stop()
