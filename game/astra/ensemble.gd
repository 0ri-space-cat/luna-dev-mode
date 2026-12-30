extends "res://astra/land.gd"
var art=preload("res://astra/actors.gd").new()
var girl=Node3D.new()
var animal=Node3D.new()
var parts={}
var wand
var held=Sprite3D.new()
var star=Marker3D.new()
var elapsed=0.
var cycle=0.
var speed=0.
var thrown=false
var gait=0.
var w
var capsule=CharacterBody3D.new()
var fox_hit=Area3D.new()
var tag_materials={}
var labels={}
var masks=SubViewport.new()
var eye=Camera3D.new()
var running=false
var lamp=Sprite3D.new()
var lamp_mask


func setup(world):
 w=world
 build()
 masks.world_3d=get_world_3d()
 masks.transparent_bg=true
 masks.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(masks)
 masks.add_child(eye)
 eye.cull_mask=2
 eye.projection=lens.projection
 eye.near=lens.near
 eye.far=lens.far
 eye.make_current()
 lens.cull_mask=1
 pen.set_shader_parameter("segments",masks.get_texture())
 add_child(girl)
 add_child(animal)
 parts=art.luna(girl)
 art.legs(girl,parts)
 art.fox(animal)
 wand=art.stick(self)
 wand.add_child(star)
 star.position=Vector3(.345,.49,.008)
 add_child(lamp)
 lamp.texture=preload("res://assets/meadows_slice/world/stamp-lamp.webp")
 lamp.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
 lamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
 lamp_mask=lamp.duplicate()
 lamp_mask.layers=2
 lamp_mask.modulate=Color.BLACK
 lamp_mask.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 lamp.add_child(lamp_mask)
 add_child(held)
 held.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
 for obj in girl.get_children():
  var key=str(obj.name)
  ink(obj,2 if key.begins_with("arm") else (3 if key in ["hat","hair","locks"] else (4 if key=="body" else 1)))
 for obj in animal.get_children():
  ink(obj,5 if obj.name=="Head" else (6 if obj.name=="Paws" else (8 if obj.name=="Tail" else 7)))
 ink(wand,4)
 capsule.collision_layer=1
 capsule.collision_mask=8
 add_child(capsule)
 var shape=CapsuleShape3D.new()
 shape.height=1.92
 shape.radius=.15
 attach(capsule,shape,Vector3.UP*.96)
 capsule.position=at(w.actor.position)
 add_child(fox_hit)
 fox_hit.collision_layer=2
 fox_hit.collision_mask=0
 var box=BoxShape3D.new()
 box.size=Vector3(1.,1.62,2.13)
 attach(fox_hit,box,Vector3(0,.82,-.18))
 girl.rotation.y=.32
 animal.rotation.y=-.89
 sync(0.)

func ink(obj,code):
 if not tag_materials.has(code):
  var mat=ShaderMaterial.new()
  mat.shader=preload("res://astra/cel.gdshader")
  labels[code]=ShaderMaterial.new()
  labels[code].shader=preload("res://astra/label.gdshader")
  labels[code].set_shader_parameter("code",float(code))
  tag_materials[code]=mat
 obj.material_override=tag_materials[code]
 for child in obj.get_children():
  if child is MeshInstance3D:ink(child,code)

 var label=MeshInstance3D.new()
 label.mesh=obj.mesh
 label.layers=2
 label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 label.material_override=labels[code]
 obj.add_child(label)

func physics():
 var p=at(w.actor.position,w.actor.motion.elevation)
 var diff=p-capsule.position
 if diff.length()>.55 or w.actor.is_riding() or w.actor.stowed or not Bank.contains(w.actor.position):
  capsule.position=p
  return
 capsule.scale=Vector3.ONE*maxf(.1,w.actor.body_size)
 var contact=capsule.move_and_collide(diff)
 if contact:
  capsule.move_and_collide(contact.get_remainder().slide(contact.get_normal()))
  w.actor.position=planar(capsule.position)

func pick(screen):
 var start=lens.project_ray_origin(screen)
 var query=PhysicsRayQueryParameters3D.create(start,start+lens.project_ray_normal(screen)*54.,10)
 query.collide_with_areas=true
 query.exclude=[shore.get_rid()]
 return get_world_3d().direct_space_state.intersect_ray(query).get("collider")==fox_hit

func fox_id():
 return w._fox.entity_id if is_instance_valid(w._fox) else "__removed"

func sync(dt):
 var actor=w.actor
 var stamp=w.utility_artifacts.reality_stamp
 lamp.visible=is_instance_valid(stamp.lamp) and not stamp.lamp.stowed
 if lamp.visible:
  var post=stamp.lamp
  var ratio=float(post.body_size)/stamp._lamp_base_size
  lamp.position=at(post.position+Vector2(18*ratio,0),post.motion.elevation+90*ratio)
  lamp.scale=Vector3.ONE*(180.*ratio/lamp.texture.get_height())
  lamp.scale.y/=cos(Tilt)
  stamp._lamp_art.self_modulate.a=0.
  stamp._lamp_emission.modulate.a=0.
  lamp.modulate=Color.WHITE if stamp._lamp_emission.visible else Color(.77,.74,.84)
 var active=w._target==fox_id() or (w._target_preview_id==fox_id() and is_instance_valid(w._target_preview) and w._target_preview.visible)
 if is_instance_valid(w._target_preview):w._target_preview.modulate.a=0. if w._target_preview_id==fox_id() else 1.
 if is_instance_valid(w._edit_size_outline):w._edit_size_outline.modulate.a=0. if w._target==fox_id() else 1.
 pen.set_shader_parameter("mark",active)
 pen.set_shader_parameter("accent",w.PinkRain.editor_ink(w._edit_size_ink_clock if w.editor.visible else w._target_preview_clock,w._wand_preview_inks))

 var fox=w._fox
 var view=w.get_viewport_rect().size
 var canvas=w.get_viewport().get_canvas_transform()
 var center=canvas.affine_inverse()*(view*.5)
 lens.size=view.y*.01/canvas.x.length()
 lens.position=at(center)+lens.basis.z*26.
 if masks.size!=Vector2i(view):masks.size=Vector2i(view)
 eye.size=lens.size
 eye.transform=lens.transform
 var next=at(actor.position,actor.motion.elevation)
 var step=next-girl.position
 step.y=0.
 var present=is_instance_valid(fox) and is_instance_valid(w._fox_cel)
 var fv=at(fox.position,fox.motion.elevation) if present else animal.position
 var walk=fv-animal.position
 walk.y=0.
 if dt>0.:
  elapsed+=dt
  var amount=1.-exp(-dt*15.)
  speed=lerpf(speed,minf(4.,step.length()/dt),amount)
  if step.length()>.0004:girl.rotation.y=lerp_angle(girl.rotation.y,atan2(step.x,step.z+absf(step.x)*.31),amount)
  elif absf(girl.rotation.y)<2. and speed<.5 and w.fire.clock<0.:girl.rotation.y=lerp_angle(girl.rotation.y,.46*signf(fv.x-next.x),1.-exp(-dt*5.))
  var target=-.92 if girl.position.x<fv.x else .92
  if walk.length()>.001:target=atan2(walk.x,walk.z)
  elif absf(girl.position.x-fv.x)>2.6:target=animal.rotation.y
  animal.rotation.y=lerp_angle(animal.rotation.y,target,1.-exp(-dt*7.))
  cycle+=minf(.54,step.length()*4.6)
  gait+=minf(.54,walk.length()*6.2)
 paint.set_shader_parameter("phase",elapsed)
 girl.position=next
 girl.visible=not actor.stowed and w.active_character_key()=="LUNA"
 girl.scale=Vector3.ONE*actor.body_size*.94
 girl.scale.y*=w.moon.body_squeeze_ratio
 animal.position=fv
 animal.visible=present and not fox.stowed and fox.is_visible_in_tree() and fox.get_world_location_id()==actor.get_world_location_id()
 fox_hit.collision_layer=2 if animal.visible else 0
 animal.scale=Vector3.ONE*maxf(.08,w._fox_cel._visual_body_size(fox))*.70 if present else Vector3.ONE
 fox_hit.transform=animal.transform
 var tones=w._fox_cel.coat_palettes.get(w._fox_cel.coat_palette,[]) if present else []
 var color=Color("ffdba8") if tones.is_empty() else Color(tones[1])
 for k in [5,6,7]:tag_materials[k].set_shader_parameter("fur",color)
 for s in [-1,1]:
  for j in [-1,1]:
   var leg=animal.get_node("Leg"+str(s)+"x"+str(j))
   var a=sin(gait)*s*j*clampf(walk.length()*22.,0.,1.)
   pivot(leg,Vector3(0,.5,j*.32),Vector3(.46*a,0,0),Vector3.UP*maxf(0.,a)*.074)
 thrown=not w.projection.carried or w.hud.active_tool()!="wand"
 wand.visible=not thrown and girl.visible
 running=actor.sprinting
 animate(dt,running)
 if w.fire.clock>=0. or w.fire.channel_active():aim(w.fire._projected_aim)
 held.visible=girl.visible and is_instance_valid(w._equipped_art) and w._equipped_art.visible and thrown
 if held.visible:
  held.texture=w._equipped_art.texture
  held.position=grip()+Vector3(0,.085,.028)
  held.rotation.x=-Tilt
  held.pixel_size=.47*actor.body_size/maxi(held.texture.get_width(),held.texture.get_height())

func grip():
 return girl.transform*(parts.armR.transform*Vector3(.257,.88,.036))

func aim(pointer):
 if not pointer.is_finite():return
 var to_target=pointer-project(girl.position)
 if to_target.length()>1.:girl.rotation.y=atan2(to_target.x,absf(to_target.x)*.46+to_target.y*.23)
 var dir=pointer-project(grip())
 wand.transform=Transform3D(Basis(Vector3.RIGHT,-Tilt)*Basis(Vector3.BACK,-dir.angle()-.958),grip())
 wand.scale=girl.scale
func pivot(obj,point,rot,extra):
 obj.rotation=rot
 obj.position=point-obj.basis*point+extra

func blink(time,first,second):
 var t=fposmod(time,6.8)
 var d=minf(absf(t-first),absf(t-second))
 return roundi(5.*(1.-smoothstep(.043,.142,d)))

func animate(_dt,fast):
 var stride=.223 if fast else .148
 var amount=clampf(speed/(3.5 if fast else 2.),0.,1.)
 var lift=(.038 if fast else .021)*amount
 var bob=Vector3.UP*(lift*pow(sin(cycle),2)+.009*sin(elapsed*3)*(1.-amount))
 for key in ["body","hair","hat","locks","face"]:
  var lag=.046*amount*sin(cycle*2-.65) if key=="locks" else 0.
  pivot(parts[key],Vector3(0,1.49,0),Vector3(-.204-.035*amount+lag,0,.018*sin(cycle)*amount),bob)
 var closed=blink(elapsed,3.39,5.97)
 for i in 6:
  var lid=parts["Blink"+str(i)]
  lid.transform=parts.face.transform
  lid.visible=i==closed
 for side in ["L","R"]:
  var s=-1 if side=="L" else 1
  var t=cycle+(PI if s==1 else 0.)
  var x=.12*s
  
  var footlift=maxf(0.,sin(t))*amount*(.184 if fast else .108)
  var offset=Vector3(0,footlift,-cos(t)*stride*amount)
  if not w.actor.motion.grounded:
   var curl=clampf(w.actor.motion.elevation/48.,0.,1.)
   offset=offset.lerp(Vector3(0,.176 if side=="L" else .082,-.147),curl)
  var ankle=Vector3(x,.41,0)+offset
  var hip=Vector3(x,.872,0)+bob
  var diff=ankle-hip
  var bend=acos(clampf(diff.length()/lerpf(.464,.517,amount),0.,1.))
  var angle=atan2(-diff.z,-diff.y)-bend
  var knee=hip+Basis(Vector3.RIGHT,angle)*Vector3(0,-lerpf(.232,.259,amount),0)
  parts["hip"+side].position=hip
  parts["hip"+side].rotation.x=angle
  parts["knee"+side].position=knee
  parts["knee"+side].rotation.x=angle+2*bend
  parts["knee"+side].scale.y=lerpf(1.,1.13,amount)
  pivot(parts["boot"+side],Vector3(x,.41,0),Vector3(-footlift*1.45,0,0),offset)
  var arm_angle=cos(t)*amount*(-.85 if fast else -.5)
  if side=="R" and (not thrown or held.visible):arm_angle=-.83+.18*arm_angle
  pivot(parts["arm"+side],Vector3(.18*s,1.39,0),Vector3(arm_angle,0,s*.075),bob)
 wand.position=grip()
 wand.rotation=Vector3(-.32,girl.rotation.y*.25,0)
 wand.scale=girl.scale
 animal.get_node("Tail").rotation=Vector3(.065*sin(elapsed*4),-.105+.14*sin(elapsed*3),.07)
 var head=animal.get_node("Head")
 var t=fposmod(elapsed,6.8)
 var look=smoothstep(3.84,4.54,t)-smoothstep(5.35,6.17,t)
 head.rotation=Vector3(-.32-.09*look+.038*sin(3.*elapsed),.28+.5*look+.057*sin(elapsed*2.4),.045*sin(elapsed*2)+.152*look)
 var blink_fox=blink(elapsed,1.66,4.12)
 for i in 6:head.get_child(i).visible=i==blink_fox
 animal.get_node("Head").position.y=1.054+.017*sin(elapsed*3.1)

