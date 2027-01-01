extends CharacterBody3D
## True sculpted woody trunk, tapered roots and independently rounded crowns.
## Pigment is generated from real 3D normals; the original art is thumbnail only.
const Gait=preload("res://world/maple_gait.gd")
const Shape=preload("res://art/organic-maple.res")
const TieredShape=preload("res://art/tiered-maple.res")
var variant:=0
var stem_radius:=.24
const Pigment=preload("res://art/meadow-maple-relief.webp")
const Paint=preload("res://world/maple_organic.gdshader")
const Ink=preload("res://world/maple_organic_ink.gdshader")
const BASE_SCALE:=.82
var collider:CollisionShape3D
var model:MeshInstance3D
var outline:MeshInstance3D
var leaf_materials:Array[ShaderMaterial]=[]
var requested_size:=1.0
var current_size:=1.0
var spring_speed:=0.0
var hue:=0.0
var pick:Area3D
var pick_shape:CollisionShape3D
var rig:Node3D
var gait:Node3D
var alive:=false
var rig_active:=false
var anchor:=Vector3.ZERO
var heading:=1.0
var alive_time:=0.0
var reorient_timer:=0.0
var gait_speed:=0.0
var authored_position:=Vector3.INF
var entity_id:="ITEM_MAPLE"
var clock_source:Node
var has_world_clock:=false
var underlayer_material:ShaderMaterial
var underlayer_ink:ShaderMaterial
func set_underlayer_style(enabled:bool):
 if not is_instance_valid(model) or not is_instance_valid(outline):return
 if enabled:
  if underlayer_material==null:
   underlayer_material=ShaderMaterial.new();underlayer_material.shader=preload("res://world/underlayer_surface_3d.gdshader")
   underlayer_material.set_shader_parameter("base_color",Color("#061d30"));underlayer_material.set_shader_parameter("grid_strength",.18)
   underlayer_ink=ShaderMaterial.new();underlayer_ink.shader=Ink;underlayer_ink.set_shader_parameter("outline_scale",.75);underlayer_ink.set_shader_parameter("ink",Color("#43dbe9"))
  model.material_override=underlayer_material;outline.material_override=underlayer_ink
 else:
  model.material_override=null;outline.material_override=null

func _ready():
 name="SculptedMeadowMaple"
 collision_layer=4;collision_mask=1|2|4|8
 floor_snap_length=.12;safe_margin=.015
 rig=Node3D.new();rig.name="MapleRig";rig.scale=Vector3.ONE*BASE_SCALE;add_child(rig)
 var sculpt:ArrayMesh=Shape if variant==0 else TieredShape
 stem_radius=.24 if variant==0 else .13
 model=MeshInstance3D.new();model.mesh=sculpt;model.scale=Vector3.ONE
 # Crown puffs are ordered so their local hues resemble the original teal/green
 # foliage, but are volumetric with controlled broad soft-cell lighting.
 var palette:Array=[
  ["9e4672","de6976","f68c81"],
  ["247567","83b940","d0e23d"],
  ["195d69","469659","8fbf43"],
  ["1b6670","579e4e","b2d23e"],
  ["1b5864","368973","86b84a"],
  ["287c60","8cbd42","c8dd39"],
 ]
 var centers:Array[Vector3]=[Vector3(-.12,2.79,-.17),Vector3(-.82,2.23,.03),Vector3(.79,2.24,.04),Vector3(.31,2.55,-.49),Vector3(-.28,2.57,.34)]
 var radii:Array[Vector3]=[Vector3(.61,.55,.60),Vector3(.51,.46,.51),Vector3(.54,.46,.54),Vector3(.51,.49,.50),Vector3(.60,.51,.57)]
 if variant==1:
  palette=[["944b75","de7480","f5867f"],["1d6567","6aa64b","a5ca46"],["256e62","82b943","c2da42"],["3c8260","97c34c","d2df46"],["5d9a51","aece47","dbe749"]]
 outline=MeshInstance3D.new();outline.mesh=sculpt;outline.scale=model.scale
 for i in sculpt.get_surface_count():
  var mat:=ShaderMaterial.new();mat.shader=Paint
  mat.set_shader_parameter("wood",i==0);mat.set_shader_parameter("leaf_layers",variant==0)
  for j in 3:mat.set_shader_parameter(["pigment_dark","pigment_mid","pigment_light"][j],Color(palette[i][j]))
  model.set_surface_override_material(i,mat)
  if i!=0:
   leaf_materials.append(mat)
   mat.set_shader_parameter("crown_center",centers[i-1]);mat.set_shader_parameter("crown_radii",radii[i-1]);mat.set_shader_parameter("crown_phase",float(i)*1.3)
  var ink:=ShaderMaterial.new();ink.shader=Ink;ink.set_shader_parameter("outline_scale",.75);ink.set_shader_parameter("ink",Color("512c55") if i==0 else Color("154653"))
  outline.set_surface_override_material(i,ink)
 model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;rig.add_child(model)
 outline.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;rig.add_child(outline)
 collider=CollisionShape3D.new();var shape:=CapsuleShape3D.new();shape.radius=stem_radius*BASE_SCALE;shape.height=1.48*BASE_SCALE
 collider.shape=shape;collider.position=Vector3(.06,.74,0.)*BASE_SCALE;add_child(collider)
 pick=Area3D.new();pick.collision_layer=16;pick.collision_mask=0;add_child(pick)
 pick_shape=CollisionShape3D.new();pick_shape.shape=sculpt.create_convex_shape(true);pick_shape.scale=Vector3.ONE*BASE_SCALE;pick.add_child(pick_shape)
func set_clock_source(source:Node):
 clock_source=source
 for p:Dictionary in source.get_property_list():
  if p.name=="world_clock":has_world_clock=true;break
func _simulation_scale()->float:
 if has_world_clock and is_instance_valid(clock_source):
  var clock:Variant=clock_source.get("world_clock")
  if is_instance_valid(clock) and clock.has_method("simulation_scale"):return maxf(0.,float(clock.simulation_scale()))
 return 1.
func set_alive(value:bool):
 if value==alive:return
 alive=value
 if alive:
  anchor=global_position;heading=-1.;alive_time=0.;reorient_timer=0.
  if not is_instance_valid(gait):
   gait=Gait.new();gait.name="RootArticulation";rig.add_child(gait);gait.build(Shape if variant==0 else TieredShape,variant)
  if not rig_active:
   gait.phase=0.;gait.blend=0.
   gait.attach_to(model);gait.attach_to(outline);rig_active=true
func set_tree_size(value:float)->bool:
 if value<.7 or value>1.3 or not is_finite(value):return false
 requested_size=value;return true
func set_tree_hue(amount:float):
 hue=clampf(amount,0.,1.)
 for mat:ShaderMaterial in leaf_materials:mat.set_shader_parameter("hue_shift",hue)
func _physics_process(dt:float):
 var sim:=_simulation_scale()
 if sim<=0.:return
 dt*=sim
 spring_speed+=(requested_size-current_size)*165.*dt;spring_speed*=exp(-dt*15.0)
 current_size=clampf(current_size+spring_speed*dt,.68,1.32)
 _apply_size()
 if rig_active:
  var target_speed:=0.0
  if alive:
   alive_time+=dt;reorient_timer=maxf(0.,reorient_timer-dt)
   if absf(global_position.x-anchor.x)>1.05 and heading==signf(global_position.x-anchor.x):
    heading=-heading;reorient_timer=.5
   # An alarmed scurry follows the first awakening, then settles into a brisk walk.
   var surprise:=1.-smoothstep(2.4,4.2,alive_time)
   if alive_time>.63:target_speed=lerpf(.43 if variant==0 else .24,.90 if variant==0 else .48,surprise)*heading*sim
  velocity.x=move_toward(velocity.x,target_speed,dt*2.7)
  velocity.z=move_toward(velocity.z,0.,dt*1.)
  velocity.y=0. if is_on_floor() else maxf(velocity.y-dt*19.,-2.)
  var before:=global_position
  move_and_slide()
  var actual:float=absf(global_position.x-before.x)/maxf(dt,.001)
  if alive and target_speed!=0. and actual<.02 and absf(velocity.x)<.035 and reorient_timer<=0.:
   heading=-heading;reorient_timer=.5
  gait_speed=actual
  gait.update_gait(dt,alive,actual,Vector3(signf(target_speed) if target_speed!=0. else heading,0.,0.))
  if not alive and gait.blend<=0.:
   velocity=Vector3.ZERO;gait.restore(model);gait.restore(outline);rig_active=false
 else:velocity=Vector3.ZERO

func _apply_size():
 var scale_factor:=current_size*BASE_SCALE
 rig.scale=Vector3.ONE*scale_factor
 pick.scale=Vector3.ONE*current_size
 var shape:=collider.shape as CapsuleShape3D
 shape.radius=stem_radius*scale_factor;shape.height=1.48*scale_factor
 collider.position=Vector3(.06,.74,0.)*scale_factor
func target_schema()->Dictionary:
 var fields:Array[Dictionary]=[
  {"id":"size","label":"SCALE","kind":"float","value":requested_size,"min":.7,"max":1.3,"step":.05,"caption_ru":"Размер"},
  {"id":"color","label":"COLOR","kind":"float","value":hue,"min":0.,"max":1.,"step":.02,"caption_ru":"Оттенок листвы"},
  {"id":"is_alive","label":"IS_ALIVE","kind":"bool","value":alive,"caption_ru":"Живой"}]
 return {"title":"Клён","portrait":Pigment,"tabs":{"Облик":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true}
func _scale_clear(value:float)->bool:
 var factor:=BASE_SCALE*value;var shape:=CapsuleShape3D.new();shape.radius=stem_radius*factor;shape.height=1.48*factor
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,global_position+Vector3(.06,.74,0.)*factor+Vector3.UP*.025);q.collision_mask=1|2|4|8;q.exclude=[get_rid()]
 return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func apply_changes(values:Dictionary)->bool:
 for key:String in values:
  var v:Variant=values[key]
  if key=="is_alive":
   if not v is bool:return false
  elif key in ["size","color"]:
   if not (v is float or v is int) or not is_finite(float(v)):return false
   if key=="size" and (float(v)<.7 or float(v)>1.3 or (float(v)>current_size and not _scale_clear(float(v)))):return false
   if key=="color" and (float(v)<0. or float(v)>1.):return false
  else:return false
 if values.has("size"):set_tree_size(float(values.size))
 if values.has("color"):set_tree_hue(float(values.color))
 if values.has("is_alive"):set_alive(values.is_alive)
 return true
func quiet_root()->bool:return not alive and not rig_active and velocity.is_zero_approx() and absf(requested_size-current_size)<.0001 and absf(spring_speed)<.001
func unchanged_root()->bool:return quiet_root() and global_position.distance_to(authored_position)<.002 and is_equal_approx(requested_size,1.) and is_zero_approx(hue)

func portable_motion()->bool:
 return rig_active and is_instance_valid(gait) and is_on_floor() and velocity.is_finite() and anchor.is_finite()
func restore_motion_staging(row:Dictionary):
 set_alive(true)
 alive=row.alive;anchor=Vector3(row.anchor[0],row.anchor[1],row.anchor[2]);heading=float(row.heading);alive_time=float(row.age);reorient_timer=float(row.reorient)
 gait_speed=float(row.speed);gait.blend=float(row.blend);gait.phase=float(row.phase);gait.direction=Vector3(row.direction[0],row.direction[1],row.direction[2]);var face:RefCounted=gait.living_face
 face.gaze=Vector2(row.face.gaze[0],row.face.gaze[1]);face.clock=float(row.face.clock);face.awake_clock=float(row.face.awake);face.next_blink=float(row.face.next);face.blink_start=float(row.face.start);face.alive_before=row.face.was_alive
 gait.update_gait(0.,alive,gait_speed,Vector3(heading,0.,0.))
 velocity=Vector3(row.velocity[0],row.velocity[1],row.velocity[2]);reset_physics_interpolation()
