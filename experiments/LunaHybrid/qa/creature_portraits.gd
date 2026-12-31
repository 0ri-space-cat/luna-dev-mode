extends SceneTree
# Bake icons from the exact game-model resources, not separate illustrations.
const Fox=preload("res://fox/fox.gd")
const Creature=preload("res://fauna/creature.gd")
func _initialize():call_deferred("_test")
func _test():
 var only:=OS.get_environment("LUNA_PORTRAIT_SPECIES")
 for species in ["turtle","axolotl","fox"]:
  if not only.is_empty() and species!=only:continue
  var vp:=SubViewport.new()
  vp.size=Vector2i(320,320);vp.transparent_bg=true;vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
  root.add_child(vp)
  var subject:Node3D=Fox.new(3) if species=="fox" else Creature.new(species);vp.add_child(subject)
  if species=="fox":subject.scale=Vector3.ONE*.82
  subject.rotation.y=.62
  var cam:=Camera3D.new();vp.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=1.50 if species=="fox" else 1.30
  cam.look_at_from_position(Vector3(.0,1.35,2.4),Vector3(0,.40 if species=="fox" else .27,0.));cam.current=true
  await process_frame;await RenderingServer.frame_post_draw;await process_frame;await RenderingServer.frame_post_draw
  assert(vp.get_texture().get_image().save_png("res://fauna/"+species+"-portrait.png")==OK)
  var mask_material:=ShaderMaterial.new()
  var shader:=Shader.new()
  shader.code="shader_type spatial;render_mode unshaded,cull_disabled;void fragment(){ALBEDO=vec3(UV.y,0.,0.);}"
  mask_material.shader=shader
  # The pigmented silhouette excludes the actual dark geometry outlines.
  # Preserve matching depth/edge expansion from the game's outline pass.
  if species=="axolotl":
   var outline:=ShaderMaterial.new()
   var outline_shader:=Shader.new()
   outline_shader.code=preload("res://fox/line.gdshader").code.replace("vec3(.17,.088,.207)","vec3(0.)")
   outline.shader=outline_shader
   mask_material.next_pass=outline
  for mesh in subject.find_children("*","MeshInstance3D",true,false):mesh.material_override=mask_material
  await process_frame;await RenderingServer.frame_post_draw;await process_frame;await RenderingServer.frame_post_draw
  assert(vp.get_texture().get_image().save_png("res://fauna/"+species+"-mask.png")==OK)
  vp.queue_free();await process_frame
 quit()
