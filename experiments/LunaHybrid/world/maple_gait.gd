extends Node3D
## Articulated deformation of the approved sculpt, not a substitute model.
## The rest pose is the exact original mesh; each root has a hip and ankle,
## while independently weighted crown puffs follow the trunk with a delay.
var skeleton:Skeleton3D
var skin:Skin
var source:ArrayMesh
var mesh:ArrayMesh
var legs:Array[Dictionary]=[]
var crown_bones:Array[int]=[]
var variant:=0
var blend:=0.0
var phase:=0.0
var walking:=false
var lift:=0.0
var root_bone:=0
var trunk_bone:=1
var foot_targets:Array[Vector3]=[]
var feet:Array[Vector3]=[]
var direction:=Vector3.RIGHT
var eyes:Node3D
var eye_pivot:Array[Node3D]=[]
var crown_centers:Array[Vector3]=[]
var blink_clock:=0.0

func build(sculpt:ArrayMesh,form:int):
 source=sculpt;variant=form
 skeleton=Skeleton3D.new();skeleton.name="WalkingRoots";add_child(skeleton)
 _bone("Lift",-1,Vector3.ZERO)
 _bone("Trunk",0,Vector3(0.,.20,0.))
 if variant==0:
  _leg("LeftFore",Vector3(-.06,.14,.05),Vector3(-.28,.11,.21),Vector3(-.58,.04,.39),0.)
  _leg("RightFore",Vector3(.09,.14,.04),Vector3(.32,.08,.08),Vector3(.56,.03,.20),.50)
  _leg("LeftHind",Vector3(-.05,.14,-.04),Vector3(-.16,.08,-.28),Vector3(-.28,.04,-.42),.50)
  _leg("RightHind",Vector3(.09,.14,-.05),Vector3(.24,.08,-.26),Vector3(.40,.04,-.47),0.)
 else:
  _leg("LeftRoot",Vector3(-.02,.08,.02),Vector3(-.12,.035,.06),Vector3(-.22,.015,.11),0.)
  _leg("RightRoot",Vector3(.01,.08,-.01),Vector3(.13,.035,-.04),Vector3(.22,.012,-.08),.5)
 var centers:Array=[Vector3(-.12,2.79,-.17),Vector3(-.82,2.23,.03),Vector3(.79,2.24,.04),Vector3(.31,2.55,-.49),Vector3(-.28,2.57,.34)] if variant==0 else [Vector3(.02,1.74,.01),Vector3(-.03,2.22,-.015),Vector3(-.09,2.66,-.02),Vector3(-.12,2.96,-.01)]
 for centre:Vector3 in centers:crown_centers.append(centre)
 for i in centers.size():crown_bones.append(_bone("Crown"+str(i),trunk_bone,centers[i]-Vector3(0.,.20,0.)))
 skeleton.reset_bone_poses()
 skin=skeleton.create_skin_from_rest_transforms()
 mesh=ArrayMesh.new()
 for surface in sculpt.get_surface_count():
  var arr:=sculpt.surface_get_arrays(surface)
  var pts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var bone_ids:=PackedInt32Array();var weights:=PackedFloat32Array()
  bone_ids.resize(pts.size()*4);weights.resize(pts.size()*4)
  for i in pts.size():
   if surface>0:
    bone_ids[i*4]=crown_bones[surface-1];weights[i*4]=1.
   else:
    var result:=_wood_weights(pts[i]);var ids:Array=result[0];var w:Array=result[1]
    for k in 4:bone_ids[i*4+k]=ids[k];weights[i*4+k]=w[k]
  # Godot skins VERTEX before invoking vertex() in a spatial shader.
  # Preserve original coordinates in an uninterpreted custom attribute;
  # they follow each vertex through the bone deformation without being
  # themselves transformed. The rest pigment never swims over the mesh.
  var rest_xyz:=PackedFloat32Array();rest_xyz.resize(pts.size()*4)
  for i in pts.size():
   rest_xyz[i*4]=pts[i].x;rest_xyz[i*4+1]=pts[i].y;rest_xyz[i*4+2]=pts[i].z;rest_xyz[i*4+3]=1.
  arr[Mesh.ARRAY_CUSTOM0]=rest_xyz
  arr[Mesh.ARRAY_BONES]=bone_ids;arr[Mesh.ARRAY_WEIGHTS]=weights
  arr[Mesh.ARRAY_TANGENT]=null
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
 _build_eyes()

func _build_eyes():
 # The eyes nest into the front leaf crown, exactly like the user's reference.
 # They are actual inset cream ellipsoids, with a thin dark rim and pupils.
 var attachment:=BoneAttachment3D.new();attachment.name="LivingEyes";attachment.bone_name=skeleton.get_bone_name(crown_bones[4] if variant==0 else crown_bones[0]);skeleton.add_child(attachment)
 eyes=Node3D.new();attachment.add_child(eyes);eyes.hide()
 var dark:=StandardMaterial3D.new();dark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;dark.albedo_color=Color("353044")
 var cream:=StandardMaterial3D.new();cream.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;cream.albedo_color=Color("fff2ca")
 var glint:=StandardMaterial3D.new();glint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;glint.albedo_color=Color("ffffff")
 var width:=.195 if variant==0 else .165
 var height:=.190 if variant==0 else .160
 var depth:=.132 if variant==0 else .116
 var y:=.15 if variant==0 else .10
 var gap:=.202 if variant==0 else .173
 var crown_index:=4 if variant==0 else 0
 var center:Vector3=crown_centers[crown_index]
 for sign_value:float in [-1.,1.]:
  var pivot:=Node3D.new()
  var x:=sign_value*gap
  # Sample the exact 3D sculpt surface at the eye centers, not a guessed
  # common depth. This prevents a lobe swallowing one of the eyes.
  var front:=_front_at(crown_index+1,Vector2(center.x+x,center.y+y))
  for offset:Vector2 in [Vector2(-width*.55,0.),Vector2(width*.55,0.),Vector2(0.,height*.55),Vector2(0.,-height*.55)]:
   front=maxf(front,_front_at(crown_index+1,Vector2(center.x+x,center.y+y)+offset))
  pivot.position=Vector3(x,y,front-center.z+depth*.14);pivot.rotation.x=-.19;eyes.add_child(pivot);eye_pivot.append(pivot)
  var oval:=SphereMesh.new();oval.radius=1.;oval.height=2.;oval.radial_segments=32;oval.rings=18
  var rim:=MeshInstance3D.new();rim.mesh=oval;rim.scale=Vector3(width*1.018,height*1.018,depth*.91);rim.position.z=-.016;rim.material_override=dark;rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;pivot.add_child(rim)
  var point:=MeshInstance3D.new();point.mesh=oval;point.scale=Vector3(width,height,depth);point.material_override=cream;point.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;pivot.add_child(point)
  var pupil:=MeshInstance3D.new();pupil.mesh=oval;pupil.scale=Vector3(width*.32,height*.34,depth*.25);pupil.position=Vector3(width*.12,height*.015,depth*.94);pupil.material_override=dark;pupil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;pivot.add_child(pupil)
  var shine:=MeshInstance3D.new();shine.mesh=oval;shine.scale=Vector3(width*.11,height*.11,depth*.08);shine.position=Vector3(width*.04,height*.16,depth*1.16);shine.material_override=glint;shine.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;pivot.add_child(shine)

func _front_at(surface:int,p:Vector2)->float:
 var arr:=source.surface_get_arrays(surface)
 var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
 var depth:= -INF
 for i in range(0,indices.size(),3):
  var a:Vector3=verts[indices[i]];var b:Vector3=verts[indices[i+1]];var c:Vector3=verts[indices[i+2]]
  var v0:=Vector2(b.x-a.x,b.y-a.y);var v1:=Vector2(c.x-a.x,c.y-a.y);var v2:=p-Vector2(a.x,a.y)
  var det:=v0.cross(v1)
  if absf(det)<.000001:continue
  var u:=v2.cross(v1)/det;var v:=v0.cross(v2)/det
  if u>=-.00001 and v>=-.00001 and u+v<=1.00001:depth=maxf(depth,a.z+u*(b.z-a.z)+v*(c.z-a.z))
 return depth if is_finite(depth) else 0.

func _update_eyes(dt:float):
 if not is_instance_valid(eyes):return
 var amount:=smoothstep(.30,.82,blend)
 eyes.visible=amount>.01;eyes.scale=Vector3.ONE*maxf(amount,.001)
 # Individual centers remain fixed while the pupils emerge. A quick blink
 # changes only each eye height, never pops the face away from the bark.
 eyes.scale=Vector3.ONE
 blink_clock=fposmod(blink_clock+dt,3.8)
 var blink:=1.-.90*(1.-smoothstep(.02,.13,absf(blink_clock-3.57)))
 for pivot:Node3D in eye_pivot:pivot.scale=Vector3(amount,amount*blink,amount)

func _bone(label:String,parent:int,p:Vector3)->int:
 var i:=skeleton.get_bone_count();skeleton.add_bone(label)
 if parent>=0:skeleton.set_bone_parent(i,parent)
 skeleton.set_bone_rest(i,Transform3D(Basis.IDENTITY,p))
 return i

func _leg(label:String,hip:Vector3,knee:Vector3,tip:Vector3,offset:float):
 var thigh:=_bone(label+"Hip",root_bone,hip)
 var shin:=_bone(label+"Foot",thigh,knee-hip)
 var radial:=Vector3(tip.x-hip.x,0.,tip.z-hip.z).normalized()
 legs.append({"hip":hip,"knee":knee,"tip":tip,"thigh":thigh,"shin":shin,"offset":offset,"radial":radial})
 feet.append(tip);foot_targets.append(tip)

func _wood_weights(v:Vector3)->Array:
 var trunk_weight:=smoothstep(.15,.43,v.y)
 if variant==1:trunk_weight=smoothstep(.06,.22,v.y)
 var selected:Dictionary=legs[0];var best:= -INF
 for leg:Dictionary in legs:
  var planar:=Vector3(v.x-leg.hip.x,0.,v.z-leg.hip.z)
  var score:=planar.dot(leg.radial)
  if score>best:best=score;selected=leg
 var radial:=Vector3(v.x-selected.hip.x,0.,v.z-selected.hip.z).dot(selected.radial)
 var length:float=(selected.tip-selected.hip).length()
 var leg_mix:=smoothstep(.025 if variant==1 else .06,.10 if variant==1 else .20,radial)*(1.-trunk_weight)
 var ankle_mix:=smoothstep(.36,.79,radial/length)
 var root_mix:=maxf(0.,1.-trunk_weight-leg_mix)
 return [[root_bone,trunk_bone,selected.thigh,selected.shin],[root_mix,trunk_weight,leg_mix*(1.-ankle_mix),leg_mix*ankle_mix]]

func _set_rest_pattern(instance:MeshInstance3D,value:bool):
 for i in instance.mesh.get_surface_count():
  var mat:=instance.get_surface_override_material(i) as ShaderMaterial
  if is_instance_valid(mat) and mat.shader.resource_path=="res://world/maple_organic.gdshader":
   mat.set_shader_parameter("frozen_rest_pattern",value)

func attach_to(instance:MeshInstance3D):
 instance.mesh=mesh;instance.skin=skin;instance.skeleton=instance.get_path_to(skeleton)
 _set_rest_pattern(instance,true)

func restore(instance:MeshInstance3D):
 instance.skin=null;instance.mesh=source
 _set_rest_pattern(instance,false)

func update_gait(dt:float,alive:bool,speed:float,move_direction:Vector3):
 blend=move_toward(blend,1. if alive else 0.,dt*(1.85 if alive else 2.4))
 if blend<=0.:
  skeleton.reset_bone_poses();lift=0.;walking=false;_update_eyes(dt);return
 if move_direction.length_squared()>.01:direction=direction.lerp(move_direction.normalized(),1.-exp(-dt*9.)).normalized()
 walking=alive and speed>.025 and blend>.86
 _update_eyes(dt)
 var stride:=.34 if variant==0 else .145
 var cadence:=clampf(speed/stride, .75, 2.8)
 var hurry:=smoothstep(.35 if variant==0 else .16,.84 if variant==0 else .46,speed)
 if walking:phase=fposmod(phase+dt*cadence,1.)
 var phase_wave:=sin(phase*TAU*2.) if walking else 0.
 var lift_goal:=.36 if variant==0 else .17
 var bob:float=(.023 if variant==0 else .012)*phase_wave*(1.+hurry*.7)
 lift=(lift_goal+bob)*blend
 skeleton.set_bone_pose_position(root_bone,Vector3.UP*lift)
 # The trunk's own center leans, while each rooted hip is independently posed.
 var lean:=(-direction.x*.030+phase_wave*.021)*blend if walking else 0.
 skeleton.set_bone_pose_rotation(trunk_bone,Quaternion(Vector3.BACK,lean))
 stride*=1.+hurry*.12
 var raise:=(.16 if variant==0 else .083)*(1.+hurry*.22)
 for i in legs.size():
  var leg:Dictionary=legs[i]
  var p:=fposmod(phase+float(leg.offset),1.)
  var travel:=0.;var step_height:=0.
  const STANCE:=.65
  if walking:
   if p<STANCE:travel=lerpf(stride*.5,-stride*.5,p/STANCE)
   else:
    var t:=(p-STANCE)/(1.-STANCE);travel=lerpf(-stride*.5,stride*.5,smoothstep(0.,1.,t));step_height=raise*sin(PI*t)
  var hip:Vector3=leg.hip;var knee:Vector3=leg.knee;var tip:Vector3=leg.tip
  var contact_radius:=.34 if variant==0 else .153
  # Stance foot world velocity is cancelled by traveling backward relative to
  # the body; during swing it lifts in an actual arc, not a translate-only gait.
  var target:Vector3=hip+leg.radial*contact_radius+direction*travel
  target.y=.035-lift+step_height
  var limb_length:float=(knee-hip).length()+(tip-knee).length()
  # Roots gently extend while awakening, then retract to their original
  # sculpt when sleeping. This gives the short rear roots real ground reach.
  var extension:=lerpf(1.,clampf((target-hip).length()/limb_length*1.10,1.10,1.62),blend)
  var solved:=_two_bone(hip,knee,tip,hip+(target-hip)/extension,leg.radial)
  skeleton.set_bone_pose_scale(leg.thigh,Vector3.ONE*extension)
  var q1:Quaternion=solved[0];var q2:Quaternion=solved[1]
  skeleton.set_bone_pose_rotation(leg.thigh,Quaternion.IDENTITY.slerp(q1,blend))
  skeleton.set_bone_pose_rotation(leg.shin,Quaternion.IDENTITY.slerp(q2,blend))
  foot_targets[i]=target+Vector3.UP*lift
  var pose1:=Quaternion.IDENTITY.slerp(q1,blend);var pose2:=Quaternion.IDENTITY.slerp(q2,blend)
  feet[i]=hip+Vector3.UP*lift+extension*(pose1*(knee-hip)+pose1*(pose2*(tip-knee)))
 # Each real crown pivots about its center, delayed by a fraction of a step.
 # No root pose changes the approved static mesh when the tree is asleep.
 for i in crown_bones.size():
  var delay:=.12+float(i)*.055
  var sway:=(sin((phase-delay)*TAU)*.045*(1.+hurry*.4)+lean*.65)*blend if walking else 0.
  var pitch:=cos((phase-delay)*TAU)*.023*blend if walking else 0.
  skeleton.set_bone_pose_rotation(crown_bones[i],Quaternion(Vector3.BACK,sway)*Quaternion(Vector3.RIGHT,pitch))

func _two_bone(hip:Vector3,knee:Vector3,tip:Vector3,goal:Vector3,outward:Vector3)->Array:
 var a:=(knee-hip).length();var b:=(tip-knee).length()
 var delta:=goal-hip;var distance:=clampf(delta.length(),absf(a-b)+.002,a+b-.002)
 var axis:=delta.normalized()
 var normal:=outward-axis*outward.dot(axis)
 if normal.length_squared()<.001:normal=Vector3.UP-axis*Vector3.UP.dot(axis)
 normal=normal.normalized()
 var along:=(a*a-b*b+distance*distance)/(2.*distance)
 var spread:=sqrt(maxf(0.,a*a-along*along))
 var bend:=hip+axis*along+normal*spread
 var end:=hip+axis*distance
 var q1:=Quaternion((knee-hip).normalized(),(bend-hip).normalized())
 var q2:=Quaternion((tip-knee).normalized(),(q1.inverse()*(end-bend)).normalized())
 return [q1,q2]
