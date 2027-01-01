extends CanvasLayer
## Art direction comparison: five opt-in visual experiments, independent of
## painted foreground. No player controls or progression are changed.
const FONT=preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
const INK=Color("#4bc7ea")
const GLYPHS="0123456789ABCDEF<>+=:/"
const Stream=preload("res://rendering/underlayer_data_stream_3d.gd")
var selected_stream:Node3D
var world:Node3D
var art:Node2D
var mode:=0
var clock:=0.0
var source_stage:Node3D
var anchors:Array[Vector3]=[]
var rng:=RandomNumberGenerator.new()
func setup(w:Node3D):
 world=w;name="UnderlayerCodeConcepts";layer=1
 art=Node2D.new();add_child(art);art.draw.connect(_draw_code)
 selected_stream=Stream.new();add_child(selected_stream);selected_stream.setup(w);selected_stream.enabled=false
func choose(value:int):
 mode=clampi(value,0,5);clock=0.;art.queue_redraw()
 selected_stream.enabled=mode==4;selected_stream.clock=0.;selected_stream._refresh_visibility()
func _process(dt:float):
 if not is_instance_valid(world) or not is_instance_valid(world.stage):return
 if world.stage!=source_stage:_build_anchors()
 clock+=dt;art.visible=mode>0 and world.stage.underlayer_visible and not world.stage.projection_debug
 if art.visible:art.queue_redraw()
func _build_anchors():
 source_stage=world.stage;anchors.clear();rng.seed=90701
 var poly:PackedVector2Array=source_stage.walk_poly
 var bounds:Rect2=Rect2(poly[0],Vector2.ZERO)
 for p in poly:bounds=bounds.expand(p)
 for i in 220:
  var p:=Vector2(rng.randf_range(bounds.position.x,bounds.end.x),rng.randf_range(bounds.position.y,bounds.end.y))
  if not Geometry2D.is_point_in_polygon(p,poly):continue
  var v:Vector3=source_stage.ground_point(p)
  var y:float=source_stage.height_at(Vector2(v.x,v.z),-4.)
  if y<-.8:continue
  v.y=maxf(0.,y)+.035;anchors.append(v)
  if anchors.size()>=48:break
func project(point:Vector3)->Vector2:return world.camera.unproject_position(point)
func glyph(i:int,age:float)->String:return GLYPHS.substr(posmod(i*13+int(age*2.7),GLYPHS.length()),1)
func symbol(p:Vector2,s:String,alpha:float,sz:=15):
 if alpha<.012:return
 var c:=INK;c.a=clampf(alpha,0.,.85)
 art.draw_string(FONT,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)
func ring(p:Vector2,age:float,alpha:float):
 var c:=INK;c.a=alpha
 var points:=PackedVector2Array();var r:=4.+age*15.
 for j in 17:
  var a:=TAU*float(j)/16.;points.append(p+Vector2(cos(a)*r,sin(a)*r*.38))
 art.draw_polyline(points,c,1.,true)
func _draw_code():
 if mode==0 or not is_instance_valid(world) or not is_instance_valid(source_stage):return
 var size:=world.get_viewport().get_visible_rect().size
 match mode:
  1: # Actual airborne glyphs: one physical landing point per symbol.
   for i in mini(32,anchors.size()):
    var a:Vector3=anchors[i];var period:=2.8+float(i%5)*.11
    var phase:=fposmod(clock+float(i)*.397,period)
    var flight:=period-.35;var f:=phase/flight
    if f<1.:
     var height:float=(2.7+float(i%4)*.36)*(1.-f)
     var pos:=project(a+Vector3.UP*height)
     var alpha:=smoothstep(0.,.18,f)*(1.-smoothstep(.88,1.,f))*.44
     symbol(pos,glyph(i,clock),alpha,16)
     symbol(pos-Vector2(0.,17.),glyph(i+7,clock),alpha*.30,12)
    else:
     var fade:=1.-clampf((phase-flight)/.35,0.,1.);ring(project(a),1.-fade,fade*.33)
  2: # Small, localized reading bursts on real world reference points.
   for i in mini(24,anchors.size()):
    var phase:=fposmod(clock+float(i)*.47,3.8)
    if phase>1.3:continue
    var pulse:=sin(PI*phase/1.3)*.42;var pos:=project(anchors[i]+Vector3.UP*(.20+phase*.12))
    var s:=glyph(i,clock)+glyph(i+4,clock)+glyph(i+8,clock)
    symbol(pos-Vector2(11.,0.),s,pulse,12)
    art.draw_line(pos+Vector2(-12,4),pos+Vector2(22,4),Color(.25,.68,.85,pulse*.4),1.,true)
  3: # A shallow scanner wave only on the ground, no perpetual rain.
   var sweep:=fposmod(clock*.55,1.0)*size.y
   for i in anchors.size():
    var pos:=project(anchors[i]);var d:=absf(pos.y-sweep)
    var pulse:=1.-smoothstep(8.,95.,d)
    symbol(pos-Vector2(5.,4.),glyph(i,clock),pulse*.6,14)
   var c:=INK;c.a=.12
   art.draw_line(Vector2(0.,sweep),Vector2(size.x,sweep),c,1.0,true)
   art.draw_line(Vector2(0.,sweep+2.),Vector2(size.x,sweep+2.),Color(.12,.53,.73,.045),3.,true)
  4: # The production renderer is the same true 3D stream instance.
   pass
  5: # The living simulation broadcasts tiny state signals near real actors.
   var actors:Array[Node3D]=[world.player]
   for body in world.gameplay.foxes.values():
    if is_instance_valid(body) and body.visible:actors.append(body)
   for tree in world.maples.values():
    if is_instance_valid(tree) and tree.visible:actors.append(tree)
   for copy in world.lake.clones.values():
    if is_instance_valid(copy) and copy.visible:actors.append(copy)
   for i in actors.size():
    var body:=actors[i]
    if absf(body.global_position.x-world.player.global_position.x)>12.:continue
    var phase:=fposmod(clock+float(i)*.43,2.4)
    if phase>1.3:continue
    var p:=project(body.global_position+Vector3.UP*(.62+phase*.52));var alpha:=sin(phase/1.3*PI)*.5
    symbol(p+Vector2(20.+phase*7.,-7.),glyph(i,clock)+glyph(i+6,clock),alpha,12)
    symbol(p-Vector2(25.+phase*5.,20.),glyph(i+3,clock),alpha*.65,12)
