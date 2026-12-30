extends Node3D
## Retained Astra sculpt, with individual joints, facial animation and body motion.
const Sculpt=preload("res://fox/sculpt.gd")
const DISPLAY_SCALE:=.58
const ORIGINAL_COAT:=Color("ffdba8")
var model:=Node3D.new()
var sculpt=Sculpt.new()
var head:MeshInstance3D
var tail:MeshInstance3D
var paws:Array[MeshInstance3D]=[]
var paw_rest:Array[Vector3]=[]
var torso:MeshInstance3D
var current_phase:=0.
var current_amount:=0.
var turn_speed:=0.
var prev_angle:=0.
var wave_active:=false
var last_fur:=ORIGINAL_COAT
var last_strength:=0.
var target_fur:=ORIGINAL_COAT

func _init()->void:
 add_child(model)
 model.name="Sculpt"
 model.scale=Vector3.ONE*DISPLAY_SCALE
 sculpt.fox(model)
 head=model.get_node("Head")
 tail=model.get_node("Tail")
 torso=model.get_node("Torso")
 for s in [-1,1]:
  for j in [-1,1]:
   var paw:MeshInstance3D=model.get_node("Paw%d_%d"%[s,j])
   paws.append(paw)
   paw_rest.append(paw.position)
 prev_angle=rotation.y
 pose(0.,0.,0.)

func _notification(what:int)->void:
 if what==NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree():
  _sync_wave_height()

func _ready()->void:
 set_notify_transform(true)
 _sync_wave_height()

func _sync_wave_height()->void:
 sculpt.paint.set_shader_parameter("ground_y",global_position.y)
 sculpt.paint.set_shader_parameter("height_scale",absf(global_basis.y.length())*DISPLAY_SCALE)

func set_fur_color(value:Color,strength:float=1.)->void:
 last_fur=value
 last_strength=clampf(strength,0.,1.)
 target_fur=value
 sculpt.paint.set_shader_parameter("fur_from",value)
 sculpt.paint.set_shader_parameter("fur_to",value)
 sculpt.paint.set_shader_parameter("previous_strength",last_strength)
 sculpt.paint.set_shader_parameter("recolor_strength",last_strength)
 sculpt.paint.set_shader_parameter("wave",1.)
 wave_active=false

func set_color_wave(from_color:Color,to_color:Color,progress:float)->void:
 if not wave_active or target_fur!=to_color:
  wave_active=true
  target_fur=to_color
 var from_strength:=last_strength if from_color.is_equal_approx(last_fur) else 1.
 if from_color.is_equal_approx(ORIGINAL_COAT):from_strength=0.
 var to_strength:=0. if to_color.is_equal_approx(ORIGINAL_COAT) else 1.
 sculpt.paint.set_shader_parameter("fur_from",from_color)
 sculpt.paint.set_shader_parameter("fur_to",to_color)
 sculpt.paint.set_shader_parameter("previous_strength",from_strength)
 sculpt.paint.set_shader_parameter("recolor_strength",to_strength)
 sculpt.paint.set_shader_parameter("wave",clampf(progress,0.,1.))
 if progress>=1.:set_fur_color(to_color,to_strength)

func reset_motion()->void:
 current_phase=0.;current_amount=0.;turn_speed=0.;prev_angle=rotation.y
 pose(0.,0.,0.)

func motion_pose(phase:float,amount:float,time:float,run:float,air:float,rising:float,dt:float,_real_velocity:Vector3,grounded:bool)->void:
 var delta:=wrapf(rotation.y-prev_angle,-PI,PI)
 turn_speed=lerpf(turn_speed,clampf(delta/maxf(dt,.001),-5.,5.),1.-exp(-dt*8.))
 prev_angle=rotation.y
 current_amount=lerpf(current_amount,amount,1.-exp(-dt*12.))
 if amount>.01:current_phase=phase
 pose(current_phase,current_amount,time,run,air if not grounded else 0.,rising)

func pose(phase:float,amount:float,time:float,run:float=0.,air:float=0.,rising:float=0.)->void:
 phase*=TAU
 var a:=clampf(amount,0.,1.)
 var r:=clampf(run,0.,1.)
 var airborne:=clampf(air,0.,1.)
 # Diagonal pairs alternate during trot; front/hind offsets avoid mechanical lockstep.
 var pulse:=sin(phase*2.)
 var bob:=a*(.012+pulse*.011)*lerpf(1.,1.8,r)
 var breath:=sin(time*2.35)*.010*(1.-a)
 torso.position.y=bob+breath
 torso.rotation.z=turn_speed*.012
 torso.scale=Vector3(1.+breath*.8,1.+breath,1.)
 for i in paws.size():
  var j:float=phase+([0.,PI+.16,PI, .16][i])
  var fore:bool=i%2==1
  var stride:=cos(j)*a*lerpf(.28,.50,r)
  var paw:=paws[i]
  var rest:=paw_rest[i]
  paw.position=rest+Vector3(0,bob,0.)
  var hip:=stride
  var knee:float=maxf(0.,sin(j))*a*(-.67 if fore else .83)*lerpf(1.,1.22,r)
  var ankle:float=-hip*.75-knee*.64
  if airborne>.01:
   hip=lerpf(hip,(-.56 if fore else .45)*rising+.14,airborne)
   knee=lerpf(knee,-.75 if fore else .68,airborne)
   ankle=lerpf(ankle,.32 if fore else -.45,airborne)
  var rig:Skeleton3D=paw.get_node("LegRig")
  rig.set_bone_pose_rotation(0,Quaternion(Vector3.RIGHT,hip))
  rig.set_bone_pose_rotation(1,Quaternion(Vector3.RIGHT,knee))
  rig.set_bone_pose_rotation(2,Quaternion(Vector3.RIGHT,ankle))
 # Breathing, head tracking, restrained curiosity and tail counter-swing.
 var look_cycle:=fposmod(time,6.8)
 var look:float=(smoothstep(3.84,4.54,look_cycle)-smoothstep(5.35,6.17,look_cycle))*(1.-a)
 head.rotation=Vector3(-.09+.026*sin(time*3.)+.07*a*sin(phase+PI*.5)-.08*rising*airborne,.12*look-.037*turn_speed+.028*sin(time*2.4),.026*sin(time*2.)+.07*look+.022*turn_speed)
 head.position.y=1.063+bob+breath+.012*a*cos(phase*2.)
 var blink_cycle:=fposmod(time+1.66,4.12)
 var blink_pos:=maxf(0.,1.-absf(blink_cycle-3.98)/.13)
 var blink_idx:=clampi(roundi(blink_pos*5.),0,5)
 for i in 6:head.get_child(i).visible=i==blink_idx
 tail.rotation=Vector3(.048*sin(time*4.)+.11*a*sin(phase),-.10+.14*sin(time*2.8)-turn_speed*.052,.055*sin(time*2.3)+.036*a*cos(phase))
 tail.position.y=.446+bob
 var tail_rig:Skeleton3D=tail.get_node("TailRig")
 tail_rig.set_bone_pose_rotation(1,Quaternion.from_euler(Vector3(.050*sin(time*4.-.60)+.035*a*cos(phase-.5),-.048*sin(time*2.8-.45)-turn_speed*.017,.025*sin(time*3.-.66))))
 tail_rig.set_bone_pose_rotation(2,Quaternion.from_euler(Vector3(.062*sin(time*4.-1.)+.031*a*cos(phase-.9),-.056*sin(time*2.8-.8)-turn_speed*.02,.028*sin(time*3.-1.05))))
