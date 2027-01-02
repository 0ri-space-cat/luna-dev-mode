extends Node
## The actual handheld cares for the one already captured physical body.
## Original F6 UI, actions and preferences; no substitute pet or decay clock.
const Shell=preload("res://ui/meadows_slice/meadow_tamagotchi_shell.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const CARE_META:=&"handheld_care"
const CARED_META:=&"handheld_cared_pet"
const BALL:="tamagotchi"
const HANDHELD:="tamagotchi-care"
const CARE_ACTIONS:=["treat","wash","sleep","play"]
var game:Node
var shell:Control
var colors:RefCounted
var owns_pause:=false
var former_hud:=true
var lease_pet:WeakRef
var stage_id:=0
var preview_viewport:SubViewport
var preview_mesh_count:=0
var preview_source_id:=""

func setup(owner:Node):
 game=owner;process_mode=Node.PROCESS_MODE_ALWAYS;name="LinkedTamagotchi"
 colors=game.hud.utility_artifacts.tool_colors
 colors.load_preferences()
 shell=Shell.new();shell.name="TamagotchiPanel";game.hud.add_child(shell)
 game.hud.tamagotchi_panel=shell
 shell.dismissed.connect(close);shell.care_requested.connect(_on_care);shell.color_chosen.connect(_on_theme)

func linked()->bool:return game.tool_is_carried(BALL)
func busy()->bool:return not game.capsule_flight.is_empty()
func pet()->RigidBody3D:
 if not linked() or busy():return null
 var b:RigidBody3D=game.capsule
 if not is_instance_valid(b) or b.is_queued_for_deletion() or not b.stored or b.portal_in_transit or game.foxes.get(b.entity_id)!=b:return null
 return b
func meters(body:RigidBody3D)->Vector2:return body.get_meta(CARE_META,Vector2(.55,.66))
func health(body:RigidBody3D)->float:return float(body.get_parameter("health"))/maxf(1.,float(body.get_parameter("max_health")))
func _custody()->bool:
 return game.active_tool==HANDHELD and game.tool_is_carried(HANDHELD) and game.eyes_open() and not game.portals.player_transit.active() and not busy() and (not is_instance_valid(game.door_runtime) or not game.door_runtime.busy()) and (not is_instance_valid(game.slap) or not game.slap.busy()) and (not is_instance_valid(game.camera_runtime) or not game.camera_runtime.released_luna) and (not is_instance_valid(game.phantom_wand) or not game.phantom_wand.active())

func open()->bool:
 if owns_pause or game.modal() or game.get_tree().paused or not _custody():return false
 game.cancel_pointer();game.magic_held=false;game.click_goal=Vector3.INF;game.click_run=false
 game.inventory.cancel_drag()
 game.world.jump_queued=false
 game.world.window_slide.clear(game.world.player,true)
 game.world.player.velocity.x=0.;game.world.player.velocity.z=0.
 former_hud=game.hud.hud.visible
 stage_id=game.world.stage.get_instance_id()
 var b:=pet()
 lease_pet=weakref(b) if is_instance_valid(b) else null
 _present(b)
 if not shell.visible:return false
 game.hud.hud.hide();owns_pause=true;game.get_tree().paused=true
 return true

func _present(body:RigidBody3D):
 _clear_preview()
 if not is_instance_valid(body):
  shell.present_linked_pet("",null,0.,0.,0.,linked())
 else:
  var native:Dictionary=game.hud._hybrid_portrait(body.portrait_key())
  var care:=meters(body)
  var display_health:=health(body)
  if not bool(body.get_parameter("alive")):display_health=0.
  shell.present_linked_pet(body.species_label,native.get("art"),display_health,care.x,care.y,true)
  var installed:Dictionary=body.record.get_component("ABILITY_SET")
  shell.set_pet_properties(installed,body.size_current)
  _build_preview(body)
 shell.set_tool_colors(colors)

func _leased_body()->RigidBody3D:
 var current:=pet()
 if lease_pet==null or not is_instance_valid(current) or lease_pet.get_ref()!=current:return null
 return current

func _valid_modal()->bool:
 return owns_pause and shell.visible and game.get_tree().paused and _custody() and stage_id==game.world.stage.get_instance_id() and ((lease_pet==null and not is_instance_valid(pet())) or is_instance_valid(_leased_body()))

func apply_care(action:String)->bool:
 if not _valid_modal() or shell.palette_open() or action not in CARE_ACTIONS:return false
 var body:=_leased_body()
 if not is_instance_valid(body) or not bool(body.get_parameter("alive")) or int(body.get_parameter("health"))<=0:return false
 var care:=meters(body);var before:=care
 var hp:int=body.get_parameter("health")
 match action:
  "treat":body.heal_body(10)
  "wash":care.x=minf(1.,care.x+.15)
  "sleep":care.x=minf(1.,care.x+.55)
  "play":care.y=minf(1.,care.y+.30)
 body.set_meta(CARE_META,care)
 body.set_meta(CARED_META,true)
 shell.update_meters(health(body),care.x,care.y)
 shell.react_to_care(action)
 return before!=care or hp!=int(body.get_parameter("health"))

func _on_care(action:String):apply_care(action)

func _on_theme(part:String,palette:String):
 if not _valid_modal() or not shell.palette_open():return
 if colors.choose(part,palette):refresh_appearance()
 shell.set_tool_colors(colors)

func close():
 if not owns_pause:return
 owns_pause=false;lease_pet=null
 shell.close_palette();shell.hide();_clear_preview()
 game.hud.hud.visible=former_hud
 game.get_tree().paused=false

func _exit_tree():
 if owns_pause and is_inside_tree():get_tree().paused=false

func _input(e:InputEvent):
 if not owns_pause:return
 if e is InputEventKey and e.pressed and not e.echo:
  var key:Key=e.physical_keycode if e.physical_keycode!=KEY_NONE else e.keycode
  if key in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
   if key!=KEY_ESCAPE or not shell.close_palette():close()
   get_viewport().set_input_as_handled()

func _process(_dt:float):
 if owns_pause and not _valid_modal():close()

func apply_model(id:String,model:Node3D):
 if id not in [BALL,HANDHELD] or not is_instance_valid(model):return
 var occupied:bool=is_instance_valid(game.capsule) and game.capsule.stored
 Tools.apply_tama_theme(model,"ball" if id==BALL else "handheld",colors.selected("ball" if id==BALL else "handheld"),occupied)

func refresh_appearance():
 for id in [BALL,HANDHELD]:
  if game.inventory.records.has(id):apply_model(id,game.inventory.records[id].model)
  var preview:Variant=game.hud._preview_nodes.get(id)
  if preview is Node and is_instance_valid(preview) and is_instance_valid(preview.model):
   apply_model(id,preview.model)
   preview.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
 if is_instance_valid(game.capsule_node):apply_model(BALL,game.capsule_node)
 game.hud.hud.queue_redraw()

func _clear_preview():
 if is_instance_valid(preview_viewport):
  preview_viewport.queue_free();preview_viewport=null
 preview_source_id="";preview_mesh_count=0

func _build_preview(body:RigidBody3D):
 # Snapshot the current, already existing actor's actual surfaces and
 # material uniforms. Only MeshInstances in a private rendering viewport;
 # no body/record/AI/collision/second gameplay entity is ever created.
 if not is_instance_valid(body.model):return
 preview_viewport=SubViewport.new();preview_viewport.name="CapturedPetVisual"
 preview_viewport.size=Vector2i(320,270);preview_viewport.transparent_bg=true
 preview_viewport.own_world_3d=true;preview_viewport.msaa_3d=Viewport.MSAA_4X
 preview_viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
 add_child(preview_viewport)
 var model:=Node3D.new();preview_viewport.add_child(model)
 var inverse:Transform3D=body.model.global_transform.affine_inverse()
 var material_cache:Dictionary={}
 var bounds:=AABB();var first:=true
 var stack:Array[Node3D]=[body.model]
 while not stack.is_empty():
  var node:Node3D=stack.pop_back()
  if not node.visible:continue
  for c in node.get_children():
   if c is Node3D:stack.append(c)
  if not node is MeshInstance3D or node.mesh==null:continue
  var art:=MeshInstance3D.new();art.mesh=node.mesh
  art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  art.transform=inverse*node.global_transform
  if node.material_override!=null:
   art.material_override=_preview_material(node.material_override,material_cache,body.model)
  for surface in art.mesh.get_surface_count():
   var override:Material=node.get_surface_override_material(surface)
   if override!=null:art.set_surface_override_material(surface,_preview_material(override,material_cache,body.model))
  model.add_child(art)
  var extent: AABB=art.transform*art.mesh.get_aabb()
  bounds=extent if first else bounds.merge(extent);first=false
  preview_mesh_count+=1
 if first:_clear_preview();return
 model.rotation.y=.62
 var oriented: AABB=model.transform*bounds
 var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;preview_viewport.add_child(camera)
 var center:=oriented.get_center()
 camera.look_at_from_position(center+Vector3(0.,1.05,2.8),center);camera.current=true
 var low:=Vector2(INF,INF);var high:=Vector2(-INF,-INF)
 var view:Basis=camera.global_basis.inverse()
 for child in model.get_children():
  var mesh:Mesh=child.mesh
  for surface in mesh.get_surface_count():
   var vertices:PackedVector3Array=mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
   for vertex:Vector3 in vertices:
    var p:Vector3=view*(child.global_transform*vertex-center)
    low=low.min(Vector2(p.x,p.y));high=high.max(Vector2(p.x,p.y))
 var half:Vector2=(low+high)*.5
 camera.position+=camera.global_basis*Vector3(half.x,half.y,0.)
 camera.size=maxf(high.y-low.y,(high.x-low.x)*270./320.)*1.12
 # All proportions share the same platform contact line; a short turtle
 # must not hover simply because its shell is wider than its height.
 camera.position+=camera.global_basis.y*(low.y-half.y+.43*camera.size)
 preview_source_id=body.entity_id
 if DisplayServer.get_name()!="headless":
  shell._portrait.texture=preview_viewport.get_texture()
  shell._portrait.material=null
  shell._portrait.self_modulate=Color.WHITE

func _preview_material(original:Material,cache:Dictionary,source:Node3D)->Material:
 if cache.has(original):return cache[original]
 var result:Material=original.duplicate()
 cache[original]=result
 if result is ShaderMaterial and result.shader!=null:
  for uniform:Dictionary in result.shader.get_shader_uniform_list():
   if uniform.name=="ground_y":result.set_shader_parameter("ground_y",0.)
   elif uniform.name=="height_scale":
    result.set_shader_parameter("height_scale",float(original.get_shader_parameter("height_scale"))/maxf(.001,source.global_basis.y.length()))
   elif uniform.name=="daylight_ambient":result.set_shader_parameter("daylight_ambient",Vector3.ONE)
 if is_instance_valid(original.next_pass):result.next_pass=_preview_material(original.next_pass,cache,source)
 return result
