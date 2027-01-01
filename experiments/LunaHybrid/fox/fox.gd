extends Node3D
## Retained Astra sculpt, with individual joints, facial animation and body motion.
const Sculpt=preload("res://fox/sculpt.gd")
const MeadowSculpt=preload("res://fox/meadow_fox.gd")
const StorybookSculpt=preload("res://fox/storybook_fox.gd")
const PlushSculpt=preload("res://fox/plush_fox.gd")
const FluffySculpt=preload("res://fox/fluffy_fox.gd")
const BODY_VARIANTS:=["Original Astra","Meadow peach","Storybook meadow fox","Plush concept 2","Fluffy concept 4"]
const DISPLAY_SCALE:=.58
const ORIGINAL_COAT:=Color("ffdba8")
var model:=Node3D.new()
var sculpt:RefCounted
var body_variant:=3
var head_rest:=Vector3.ZERO
var tail_rest:=Vector3.ZERO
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
const FACE_VARIANTS:=["Original","Ласковая","Пуговки","Довольная","Любопытная","Озорная"]
var face_variant:=0
var face_bank:Node3D
var angry_brows:Node3D
# Timestamp-driven, independently staggered lid animation, not dependent on
# render FPS. Every mesh of a face is constructed once, then shown/hidden.
var joy_face:MeshInstance3D
var blink_stage:=0
var blink_start:=0.
var blink_end:=0.
var blink_last_time:=-1.
var blink_next_time:=0.
var blink_close_time:=.10
var blink_dwell_time:=.055
var blink_open_time:=.115
var blink_rng:=RandomNumberGenerator.new()
var down_floor:=preload("res://fauna/pose_floor_3d.gd").new()
var down_offset:=0.
var down_rotated:=false


func _init(variant:int=3)->void:
 body_variant=clampi(variant,0,BODY_VARIANTS.size()-1)
 match body_variant:
  0:sculpt=Sculpt.new()
  1:sculpt=MeadowSculpt.new()
  2:sculpt=StorybookSculpt.new()
  3:sculpt=PlushSculpt.new()
  4:sculpt=FluffySculpt.new()
 add_child(model)
 model.name="Sculpt"
 model.scale=Vector3.ONE*DISPLAY_SCALE
 sculpt.fox(model)
 head=model.get_node("Head")
 _make_angry_brows()
 face_bank=head.get_node("Face0")
 tail=model.get_node("Tail")
 torso=model.get_node("Torso")
 head_rest=head.position
 tail_rest=tail.position
 for s in [-1,1]:
  for j in [-1,1]:
   var paw:MeshInstance3D=model.get_node("Paw%d_%d"%[s,j])
   paws.append(paw)
   paw_rest.append(paw.position)
 prev_angle=rotation.y
 blink_rng.seed=abs(get_instance_id()*991+101)
 set_face_variant(2)
 pose(0.,0.,0.)

func _notification(what:int)->void:
 if what==NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree():
  _sync_wave_height()

func _ready()->void:
 set_notify_transform(true)
 _sync_wave_height()
 down_floor.setup(self,"fox_%d"%body_variant)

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

func set_face_variant(value:int)->void:
 var index:=clampi(value,0,FACE_VARIANTS.size()-1)
 if is_instance_valid(face_bank):face_bank.visible=false
 var name_key:="Face%d"%index
 if not head.has_node(name_key):sculpt.create_face(head,index)
 face_bank=head.get_node(name_key)
 face_bank.visible=true
 face_variant=index
 _show_blink_stage(blink_stage)

func _show_blink_stage(value:int)->void:
 for i in 6:
  face_bank.get_node("Gaze%d"%i).visible=i==value

func _schedule_blink(time:float)->void:
 blink_next_time=time+blink_rng.randf_range(2.8,5.25)
 blink_close_time=blink_rng.randf_range(.085,.108)
 blink_dwell_time=blink_rng.randf_range(.052,.073)
 blink_open_time=blink_rng.randf_range(.105,.135)
 blink_start=blink_next_time
 blink_end=blink_start+blink_close_time+blink_dwell_time+blink_open_time

func _advance_blink(time:float)->void:
 if blink_last_time<0. or time<blink_last_time-.01:
  _schedule_blink(time)
 blink_last_time=time
 if time>=blink_end:
  _schedule_blink(time)
 var closure:=0.
 var elapsed:=time-blink_start
 if elapsed>=0.:
  if elapsed<blink_close_time:
   closure=smoothstep(0.,blink_close_time,elapsed)
  elif elapsed<blink_close_time+blink_dwell_time:
   closure=1.
  else:
   closure=1.-smoothstep(0.,blink_open_time,elapsed-blink_close_time-blink_dwell_time)
 var stage:=clampi(roundi(closure*5.),0,5)
 if stage!=blink_stage:
  blink_stage=stage
  _show_blink_stage(blink_stage)

func _make_angry_brows():
 angry_brows=Node3D.new();angry_brows.name="AngryBrows";head.add_child(angry_brows)
 for side in [-1,1]:
  var path:Array[Vector2]=[]
  for j in 12:
   var u:=j/11.
   path.append(Vector2(side*lerpf(.27,.75,u),lerpf(.39,.60,u)+sin(PI*u)*.025))
  sculpt.face_stroke(path,.025,"421532",.026)
 sculpt.finish(angry_brows,"Furrow",Vector3.ZERO,false,false)
 angry_brows.hide()
func present_aggression(value:bool,attack_phase:String):
 angry_brows.visible=value
 if value:
  head.rotation.x+=.12 if attack_phase=="WINDUP" else -.06 if attack_phase=="LUNGE" else .04
  head.rotation.y*=.35

func present_joy(t:float,strength:float):
 if not is_instance_valid(joy_face):
  # Follow the same curved cheek and muzzle surfaces as the selected sculpt.
  for side in [-1,1]:
   sculpt.eye_patch(side*.50,.18,.23,.27,.008,"fff0dc")
   sculpt.face_arc(Vector2(side*.50,.09),.173,.14,.023,"421532")
   sculpt.eye_patch(side*.59,-.116,.165,.085,.023,"ff8e9d")
  sculpt.eye_patch(0.,-.071,.091,.058,.027,"421532")
  sculpt.eye_patch(-.024,-.052,.029,.015,.031,"c89caf")
  sculpt.eye_patch(0.,-.225,.21,.122,.025,"56203c",-.055)
  sculpt.eye_patch(0.,-.327,.132,.052,.034,"ff8198")
  joy_face=sculpt.finish(head,"Delighted",Vector3.ZERO,false,false)
 angry_brows.hide()
 face_bank.hide()
 joy_face.show()
 head.rotation.x-=.16*strength
 head.rotation.z+=.16*sin(t*9.)*strength
 tail.rotation.y+=.62*sin(t*21.)*strength

func present_sleep()->void:
 blink_stage=5
 _show_blink_stage(5)
 head.rotation.x=.12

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
 if down_rotated:
  model.position.y-=down_offset;down_offset=0.;model.quaternion=Quaternion.IDENTITY;down_rotated=false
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
 head.position.y=head_rest.y+bob+breath+.012*a*cos(phase*2.)
 if is_instance_valid(joy_face) and joy_face.visible:
  joy_face.hide()
  face_bank.show()
 _advance_blink(time)
 tail.rotation=Vector3(.036*sin(time*4.)+.075*a*sin(phase),-.06+.19*sin(time*2.8)-turn_speed*.052,.042*sin(time*2.3)+.036*a*cos(phase)) if body_variant==1 else Vector3(.048*sin(time*4.)+.11*a*sin(phase),-.10+.14*sin(time*2.8)-turn_speed*.052,.055*sin(time*2.3)+.036*a*cos(phase))
 tail.position.y=tail_rest.y+bob
 var tail_rig:Skeleton3D=tail.get_node("TailRig")
 tail_rig.set_bone_pose_rotation(1,Quaternion.from_euler(Vector3(.050*sin(time*4.-.60)+.035*a*cos(phase-.5),-.048*sin(time*2.8-.45)-turn_speed*.017,.025*sin(time*3.-.66))))
 tail_rig.set_bone_pose_rotation(2,Quaternion.from_euler(Vector3(.062*sin(time*4.-1.)+.031*a*cos(phase-.9),-.056*sin(time*2.8-.8)-turn_speed*.02,.028*sin(time*3.-1.05))))

# Actual head and leg joint bracing on a physical window impulse.
func present_window_brace(impulse:Vector3):
 var local:Vector3=global_basis.orthonormalized().inverse()*impulse
 var amount:=clampf(impulse.length()/2.2,0.,1.)
 head.rotation.x+=clampf(local.z*.075,-.15,.15)
 head.rotation.z+=clampf(-local.x*.085,-.18,.18)
 for i in paws.size():
  var leg:Skeleton3D=paws[i].get_node("LegRig")
  var side:float=-1. if i<2 else 1.
  var hip:Quaternion=leg.get_bone_pose_rotation(0)
  leg.set_bone_pose_rotation(0,hip*Quaternion.from_euler(Vector3(0.,0.,side*.12*amount)))

# Roll the actual sculpt volume on its side, while hip/knee/ankle chains,
# neck and tail independently articulate. The sampled posed mesh sets
# ground contact; no sprite or flat card rotates.
func present_knockdown(state:RefCounted,foot_y:float):
 var weights:Vector2=state.pose_weights();var lie:=weights.x;var catch_pose:=weights.y
 var side:float=state.side;var mix_value:=clampf(maxf(lie,catch_pose*.8),0.,1.)
 if mix_value<=.001:return
 down_rotated=true
 var axis:=Vector3.UP.cross(Vector3(state.local_direction)).normalized()
 if axis.is_zero_approx():axis=Vector3.FORWARD
 model.quaternion=Quaternion(axis,lie*1.48+catch_pose*.24)*Quaternion(Vector3.RIGHT,.10*catch_pose)
 head.rotation.x=lerpf(head.rotation.x,.16,mix_value)
 head.rotation.z=lerpf(head.rotation.z,side*.24,mix_value)
 tail.rotation.y=lerpf(tail.rotation.y,-side*.38,mix_value)
 for i in paws.size():
  var leg:Skeleton3D=paws[i].get_node("LegRig")
  var s:float=-1. if i<2 else 1.
  var low:bool=s*side>0.
  var hip:=Quaternion.from_euler(Vector3(-.44 if low else -.62,0.,s*.18))
  var knee:=Quaternion(Vector3.RIGHT,.72 if low else .98)
  var ankle:=Quaternion(Vector3.RIGHT,-.32)
  for j in 3:
   var q:Quaternion=[hip,knee,ankle][j]
   leg.set_bone_pose_rotation(j,leg.get_bone_pose_rotation(j).slerp(q,mix_value))
 var minimum:=down_floor.minimum_y()
 if is_finite(minimum):
  down_offset=clampf((foot_y+.015-minimum)/maxf(.001,global_basis.y.length()),-.55,.75)*smoothstep(0.,.35,mix_value)
  model.position.y+=down_offset
