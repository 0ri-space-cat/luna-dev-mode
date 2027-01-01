extends CanvasLayer
## Approved concept 04. Sparse, long vertical streams live in screen space,
## independent of the painted lake/meadow or real collision geometry.
## Rendered above the 3D world, below the existing HUD.
const FONT=preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
const INK=Color("#4bc7ea")
const GLYPHS="0123456789ABCDEF<>+=:/"
var world:Node3D
var art:Node2D
var enabled:=true
var clock:=0.0
func setup(w:Node3D):
 world=w;name="UnderlayerDataStream";layer=1
 art=Node2D.new();add_child(art);art.hide();art.draw.connect(_draw_stream)
func toggle():
 enabled=not enabled
 _refresh_visibility()
func _refresh_visibility():
 if not is_instance_valid(world) or not is_instance_valid(world.stage) or not is_instance_valid(art):return
 art.visible=enabled and world.stage.underlayer_visible and not world.stage.projection_debug
func _process(dt:float):
 _refresh_visibility()
 if is_instance_valid(art) and art.visible:
  clock+=dt;art.queue_redraw()
func _draw_stream():
 if not is_instance_valid(world):return
 draw_strands(art,world.get_viewport().get_visible_rect().size,clock)
static func glyph(i:int,age:float)->String:
 return GLYPHS.substr(posmod(i*13+int(age*2.7),GLYPHS.length()),1)
static func draw_strands(target:Node2D,size:Vector2,time:float):
 # Exact motion, density and palette of the selected 04 native comparison.
 for i in 17:
  var x:=size.x*(float(i)+.37)/17.0
  var y:=fposmod(time*(75.+float(i%4)*12.)+float(i*97),size.y+210.)-100.
  for j in 5:
   var c:=INK;c.a=.24*(1.-float(j)/5.0)
   target.draw_string(FONT,Vector2(x,y-float(j)*21.),glyph(i*5+j,time),HORIZONTAL_ALIGNMENT_LEFT,-1,15,c)
