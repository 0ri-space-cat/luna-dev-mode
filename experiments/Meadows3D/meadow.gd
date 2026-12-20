extends Node3D
const Forms=preload("res://actors.gd")
const RADIUS=2.65
const TILT=.45559867
const TINT=["ffdba8","ff7999","83dbea","b593fa","96de8c"]
var art=Forms.new()
var girl=Node3D.new()
var animal=Node3D.new()
var cam=Camera3D.new()
var parts={}
var secret
var wand
var shadow
var fox_shadow
var post=ShaderMaterial.new()
var tip=Label.new()
var stats=Label.new()
var stats_on=false
var focus=false
var thrown=false
var flight=0.0
var landing=Vector3.ZERO
var release=Vector3.ZERO
var below=false
var elapsed=0.0
var cycle=0.0
var spring_velocity=0.0
var last_bank=Vector3.ZERO
var framing=0.0
var speed=0.0
var size_index=2
var tint=0
var sizes=[.4,.7,1.,1.5,2.,2.8]
var pace=Vector3.ZERO

var original={}
var zoom=8.00

var autopilot=false
var test_mode=false
var view_center=Vector3.ZERO

func _ready():
 secret=art.garden(self)
 secret.visible=false
 add_child(girl)
 add_child(animal)
 girl.name="Luna"
 animal.name="Fox"
 parts=art.luna(girl)
 art.legs(girl,parts)
 art.fox(animal)
 for piece in animal.get_children():
  original[piece]=piece.mesh
 wand=art.stick(self)
 for i in 2:
  art.disc(0,0,.43+i*.19,.28+i*.15,"93b34e",.041)
  var puddle=art.finish(self,"Contact"+str(i))
  if i==0:shadow=puddle
  else:fox_shadow=puddle
 add_child(cam)
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.current=true
 cam.rotation.x=-TILT
 cam.near=.1
 cam.far=90
 var overlay=CanvasLayer.new()
 add_child(overlay)
 var panel=ColorRect.new()
 overlay.add_child(panel)
 panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 post.shader=preload("res://ink.gdshader")
 panel.material=post
 overlay.add_child(tip)
 overlay.add_child(stats)
 stats.position=Vector2(18,44)
 stats.add_theme_font_size_override("font_size",16)
 stats.add_theme_constant_override("outline_size",6)
 stats.add_theme_color_override("font_outline_color",Color("342047"))
 tip.position=Vector2(18,16)
 tip.add_theme_font_size_override("font_size",17)
 tip.add_theme_constant_override("outline_size",6)
 tip.add_theme_color_override("font_outline_color",Color("342047"))
 reset()
 test_mode="--test" in OS.get_cmdline_user_args()
 autopilot="--capture" in OS.get_cmdline_user_args()
 if test_mode or autopilot:
  set_process(false)
  call_deferred("exercise")

func reset():
 girl.position=Vector3(-4.,0,1.81818)
 last_bank=girl.position
 girl.rotation.y=.35
 art.fridge_mesh.visible=false
 animal.position=Vector3(.46,0,2.34091)
 animal.rotation.y=-.885
 focus=false
 thrown=false
 below=false
 flight=0.
 tint=0
 size_index=2
 animal.scale=Vector3.ONE
 speed=0.
 spring_velocity=0.0
 framing=0.0
 elapsed=0.
 cycle=0.
 zoom=8.0
 pace=Vector3.ZERO
 recolor()
 simulate(0.,Vector3.ZERO,false)

func recolor():
 for obj in original:
  var arrays=original[obj].surface_get_arrays(0)
  var colors=arrays[Mesh.ARRAY_COLOR]
  for i in colors.size():
   if colors[i].is_equal_approx(Color(TINT[0])) or colors[i].to_html(false)==TINT[0]:
    colors[i]=Color(TINT[tint])
  arrays[Mesh.ARRAY_COLOR]=colors
  var next=ArrayMesh.new()
  next.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  obj.mesh=next

func edit(key):
 if not focus or below or thrown:return
 if key==KEY_C:
  tint=(tint+1)%TINT.size()
  recolor()
 else:
  var candidate=clampi(size_index+key,0,sizes.size()-1)
  if planar(animal.position-girl.position)>.30+.46*sizes[candidate]:
   size_index=candidate

func planar(v):
 return Vector2(v.x,v.z).length()

func cast():
 if thrown:
  thrown=false
  flight=0.
  below=false
  if in_water(girl.position):
   girl.position=last_bank
  return
 focus=false
 thrown=true
 flight=.32
 release=wand.position
 landing=girl.position+girl.basis.z*1.32
 landing.y=.18

func _unhandled_input(e):
 if e is InputEventMouseButton and e.pressed:
  if e.button_index==MOUSE_BUTTON_LEFT and not thrown:
   var p=cam.unproject_position(animal.position+Vector3.UP*.8*animal.scale.x)
   focus=p.distance_to(e.position)<1.02*animal.scale.x*get_viewport().get_visible_rect().size.y/zoom
  if e.button_index==MOUSE_BUTTON_WHEEL_UP:zoom=maxf(5.,zoom-.55)
  if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom=minf(8.,zoom+.55)
 if e is InputEventKey and e.pressed and not e.echo:
  match e.physical_keycode:
   KEY_F3:stats_on=not stats_on
   KEY_ESCAPE:get_tree().quit()
   KEY_F:focus=not focus and not thrown
   KEY_C:edit(KEY_C)
   KEY_EQUAL,KEY_KP_ADD:edit(1)
   KEY_MINUS,KEY_KP_SUBTRACT:edit(-1)
   KEY_G:cast()
   KEY_H:
    if planar(girl.position-Vector3(3.55,0,-1.88))>.82:art.fridge_mesh.visible=not art.fridge_mesh.visible
   KEY_R:reset()

func _process(dt):
 var direction=Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
 simulate(minf(dt,.06),direction.normalized(),Input.is_key_pressed(KEY_SHIFT))

func in_water(p):
 return not art.on_bank(p)
func clear_at(p):
 if in_water(p) and (not below or absf(p.x-art.BRIDGE_X)>.46 or p.z< -6.48 or p.z> -4.):return false
 if art.fridge_mesh.visible and planar(p-Vector3(3.55,0,-1.88))<.79:return false
 return planar(p-animal.position)>.28+maxf(animal.scale.x,sizes[size_index])*.46

func pivot(obj,point,rot,extra):
 obj.rotation=rot
 obj.position=point-obj.basis*point+extra

func blink(time,first,second):
 var t=fposmod(time,6.8)
 var d=minf(absf(t-first),absf(t-second))
 return roundi(5.*(1.-smoothstep(.043,.142,d)))

func animate(dt,running):
 var stride=.223 if running else .148
 var amount=clampf(speed/(3.5 if running else 2.),0.,1.)
 var lift=(.038 if running else .021)*amount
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
  
  var footlift=maxf(0.,sin(t))*amount*(.184 if running else .108)
  var offset=Vector3(0,footlift,-cos(t)*stride*amount)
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
  var arm_angle=cos(t)*amount*(-.85 if running else -.5)
  if side=="R" and not thrown:arm_angle=-.83+.18*arm_angle
  pivot(parts["arm"+side],Vector3(.18*s,1.39,0),Vector3(arm_angle,0,s*.075),bob)
 if not thrown:
  wand.position=girl.transform*(parts.armR.transform*Vector3(.257,.88,.036))
  wand.rotation=Vector3(-.32,girl.rotation.y*.25,0)
 else:
  flight=maxf(0.,flight-dt)
  var t=1.-flight/.32
  wand.position=release.lerp(landing,t)+Vector3.UP*sin(PI*t)*.58
  wand.rotation=Vector3(0,0,-1.23*t)
 shadow.position=girl.position
 fox_shadow.position=animal.position
 fox_shadow.scale=animal.scale
 animal.get_node("Tail").rotation=Vector3(.065*sin(elapsed*4),-.105+.14*sin(elapsed*3),.07)
 var head=animal.get_node("Head")
 var t=fposmod(elapsed,6.8)
 var look=smoothstep(3.84,4.54,t)-smoothstep(5.35,6.17,t)
 head.rotation=Vector3(-.32-.09*look+.038*sin(3.*elapsed),.28+.5*look+.057*sin(elapsed*2.4),.045*sin(elapsed*2)+.152*look)
 var blink_fox=blink(elapsed,1.66,4.12)
 for i in 6:head.get_child(i).visible=i==blink_fox
 animal.get_node("Head").position.y=1.054+.017*sin(elapsed*3.1)

func simulate(dt,dir,running):
 var target_speed=(3.55 if running else 1.98)*dir.length()
 speed=move_toward(speed,target_speed,dt*17)
 if dir.length()>.1:
  pace=dir
  girl.rotation.y=lerp_angle(girl.rotation.y,atan2(dir.x,dir.z),minf(1,dt*15.))
 elapsed+=dt
 var before=girl.position
 for axis in [Vector3.RIGHT,Vector3.BACK]:
  var next=girl.position+axis*pace*speed*dt
  if clear_at(next) and not (in_water(next) and planar(next-landing)<=RADIUS):girl.position=next
 if art.on_bank(girl.position):last_bank=girl.position
 var distance=planar(girl.position-before)
 cycle+=distance*PI/(.446 if running else .296)
 # Damped, reversible resize. The origin remains at the pads.
 var current=animal.scale.x
 var goal=float(sizes[size_index])
 var delta_size=current-goal
 var w=sqrt(189.)
 var k=exp(-11.*dt)
 var a=cos(w*dt)
 var b=sin(w*dt)/w
 current=goal+k*(delta_size*a+(spring_velocity+11.*delta_size)*b)
 spring_velocity=k*(spring_velocity*a-(310.*delta_size+11.*spring_velocity)*b)
 if current<.29:
  current=.29
  spring_velocity=maxf(0.,spring_velocity)
 if absf(current-goal)<.0005 and absf(spring_velocity)<.01:
  current=goal
  spring_velocity=0.
 animal.scale=Vector3.ONE*current
 animate(dt,running)
 below=thrown and flight==0 and planar(girl.position-landing)>RADIUS
 secret.visible=below
 art.ripples.position.y=sin(elapsed*3.)*.063
 art.pollen.position=Vector3(.18*sin(.8*elapsed),.07*cos(elapsed*1.54),.08*sin(elapsed))
 if focus and speed<.02:
  girl.rotation.y=lerp_angle(girl.rotation.y,.39*signf(animal.position.x-girl.position.x),minf(dt*5.,1.))
 var follow=clampf((8.-zoom)/3.,0.,1.)
 framing=move_toward(framing,1. if focus else 0.,dt*3.)
 var framed=girl.position.lerp(animal.position,lerpf(.2,.569,framing))
 var aim=Vector3(framed.x,.0,framed.z-3.85)
 var wide=Vector3(0,.485,minf(0.,girl.position.z+3.77))
 view_center=wide.lerp(aim,follow)
 cam.size=zoom
 cam.position=view_center+cam.basis.z*32.
 update_ink()

func update_ink():
 var dims=Vector2(get_viewport().get_visible_rect().size)
 var unit=dims.y/zoom
 var center=Vector2(view_center.x,view_center.z-view_center.y/tan(TILT))
 var orb=cam.unproject_position(Vector3(landing.x,0,landing.z))
 var mark=cam.unproject_position(animal.position+Vector3.UP*.77*animal.scale.x)
 var uniforms={"frame_size":dims,"height":zoom,"center":center,"pitch":sin(TILT),"phase":elapsed,"radius":RADIUS,"mode":float(below),"casting":float(thrown and flight<=0.),"orb":orb,"focus":float(focus),"mark":mark,"extent":Vector2(1.44,1.15)*unit*animal.scale.x}
 for key in uniforms:post.set_shader_parameter(key,uniforms[key])
 stats.visible=stats_on and not below
 if stats.visible:
  stats.text="%d FPS  ·  %d draw calls  ·  %d tris"%[Engine.get_frames_per_second(),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
 tip.visible=not below
 tip.text="G   Вернуть палочку" if thrown else ("Лиса  ×%.1f     C   Цвет     − / +   Размер     F   Закрыть"%sizes[size_index] if focus else "WASD   Идти     Shift   Бежать     F   Лиса     G   Бросить палочку")
 return uniforms

func exercise():
 var qa=load("res://check.gd").new()
 qa.run(self,autopilot)
