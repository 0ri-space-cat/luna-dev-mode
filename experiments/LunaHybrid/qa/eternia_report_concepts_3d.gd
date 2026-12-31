extends "res://qa/supernova_3d.gd"
## Isolated native concept capture, not a production mode selector.
const MONO=preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
const PIXEL=preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
var panel:MeshInstance3D
func _test():
 hz=30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_OS_CONCEPTS")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 var fox:RigidBody3D=g.foxes["MEADOWS_FOX"];fox.record.set_parameter("ai_enabled",false)
 var s:=Vector2(315.,366.);var start:Vector3=w.camera.project_ray_origin(s)
 var q:=PhysicsRayQueryParameters3D.create(start,start+w.camera.project_ray_normal(s)*65.,1)
 var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
 assert(not hit.is_empty());fox.relocate_local(hit.position+Vector3.UP*.03);await frames(hz/2)
 var recovery:Node=g.script_recovery;var report:Node3D=recovery.report
 assert(recovery.reserve_supernova() and not recovery.reserve_supernova());await process_frame
 assert(paused and report.visible)
 await create_timer(.7,true).timeout;await process_frame;report.set_process(false)
 for i in 5:
  _concept(report,i)
  await shot("0%d-%s"%[i+1,["clean-mono","plum-log","terminal-hierarchy","pixel","quiet-panel"][i]])
 print("PASS five real depth-tested Eternia report typography concepts ",DisplayServer.get_name());quit()
func _concept(report:Node3D,style:int):
 var cam:Camera3D=w.camera;var rect:=root.get_visible_rect()
 var depth:float=report.PLATE_DEPTH
 var unit:=cam.project_position(rect.get_center()+Vector2.DOWN,depth).distance_to(cam.project_position(rect.get_center(),depth))
 var actual:PackedStringArray=report.lines.duplicate()
 if style==1:
  for i in range(1,actual.size()):actual[i]=actual[i].to_lower().capitalize()
 if style==2:
  for i in range(1,actual.size()):actual[i]="> "+actual[i]
 if is_instance_valid(panel):panel.queue_free();panel=null
 var left:=rect.size.x*.135;var top:=rect.size.y*.245
 if style==4:
  panel=MeshInstance3D.new();w.add_child(panel)
  var quad:=QuadMesh.new();quad.size=Vector2(690.,238.)*unit;panel.mesh=quad
  var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.albedo_color=Color(.085,.055,.15,.78);m.cull_mode=BaseMaterial3D.CULL_DISABLED;panel.material_override=m;panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  panel.global_basis=cam.global_basis;panel.global_position=cam.project_position(Vector2(left+345.,top+119.),depth+.22)
  left+=18.;top+=14.
 for i in report.rows.size():
  var size:=34 if i==0 else 26
  if style==1:size=32 if i==0 else 27
  if style==2:size=32 if i==0 else 24
  if style==3:size=28 if i==0 else 23
  if style==4:size=30 if i==0 else 25
  var font:Font=PIXEL if style==3 else MONO
  var width:=font.get_string_size(actual[i],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
  var y:=top+(17. if i==0 else 47.+float(i-1)*34.)
  for channel in 3:
   var label:Label3D=report.rows[i][channel]
   label.visible=channel==2 or (style==2 and i==0)
   label.text=actual[i];label.font=font;label.font_size=size;label.pixel_size=unit
   var color:=Color("#f5f3ff");var ink:=Color("#30213c");var stroke:=3
   match style:
    1: color=Color("#352343");ink=Color("#e9f1c6");stroke=2
    2:
     color=Color("#c2f7ff") if i==0 else Color("#faf5ff")
     if i==2:color=Color("#ffe4a4")
     stroke=3
     if channel!=2:color=Color("#57dfff") if channel==0 else Color("#ef77cd");stroke=0
    3:color=Color("#f6f2ff");stroke=2
    4:color=Color("#ebe8ff") if i<5 else Color("#ffd0dd");stroke=0
   label.modulate=color;label.outline_modulate=ink;label.outline_size=stroke
   var offset:float=(-1.2 if channel==0 else 1.2) if style==2 and i==0 and channel!=2 else 0.
   label.global_basis=cam.global_basis;label.global_position=cam.project_position(Vector2(left+width*.5+offset,y),depth-(.03 if channel==2 else .01*channel))
