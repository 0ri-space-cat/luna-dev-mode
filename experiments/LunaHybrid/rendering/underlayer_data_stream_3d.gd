extends Node3D
## Approved concept 04, now a physical world-space *presentation* (no
## colliders or gameplay). A fixed authored lane lies at one XZ position in
## each region. Only world Y changes as its glyphs fall. Perspective/zoom,
## pan and actual mesh occlusion are consequently handled by the real camera.
const FONT=preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
const Stage=preload("res://world/hybrid_stage.gd")
const INK=Color("#4bc7ea")
const GLYPHS="0123456789ABCDEF<>+=:/"
const BASE_STRANDS:=17
const STRANDS:=18
const EXTRA_TRAIL:=4 # 89 vs 85 symbols (+4.7%); old lanes stay exactly put
const TRAIL:=5
const BRIGHTNESS:=.34 # previous 04 .24, gently clearer rather than dominant
const REFERENCE_PIXEL:=Stage.UNIT*.86
const STEP:=21.*REFERENCE_PIXEL/Stage.C
const SPEEDS:=[75.,87.,99.,111.]
# In authored stage pixels. Stagger the real depth, not the camera.
# Some strands thus sit behind the actors, others in the foreground;
# foreground lane endpoints follow the bottom of the scene illustration.
const DEPTH_ROWS:=[.90,.43,.98,.69,.79,.55,.95,.62,.86,.37,.99,.73,.60,.92,.50,.84,.96,.46]
var world:Node3D
var art:Node3D
var enabled:=true
var clock:=0.0
var source_stage:Node3D
var anchors:Array[Vector3]=[]
var fall_spans:PackedFloat32Array=PackedFloat32Array()
var lanes:Array[Node3D]=[]
var rows:Array[Array]=[]
func setup(w:Node3D):
 world=w;name="UnderlayerDataStream"
 art=Node3D.new();art.name="WorldDataLanes";add_child(art);art.hide()
 for i in STRANDS:
  var lane:=Node3D.new();lane.name="Strand%02d"%i;art.add_child(lane);lanes.append(lane)
  var row:Array[Label3D]=[]
  for j in trail_count(i):
   var label:=Label3D.new();label.name="Glyph%d"%j
   label.font=FONT;label.font_size=15;label.pixel_size=REFERENCE_PIXEL
   label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
   label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.fixed_size=false
   label.shaded=false;label.no_depth_test=false;label.double_sided=false
   label.alpha_cut=Label3D.ALPHA_CUT_DISABLED;label.outline_size=0
   label.modulate=Color(INK,0.0);label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   lane.add_child(label);row.append(label)
  rows.append(row)
 _build_anchors()
func toggle():
 enabled=not enabled
 _refresh_visibility()
static func trail_count(i:int)->int:
 return TRAIL if i<BASE_STRANDS else EXTRA_TRAIL
static func lane_fraction(i:int)->float:
 return (float(i)+.37)/float(BASE_STRANDS) if i<BASE_STRANDS else .521
func _build_anchors():
 if not is_instance_valid(world) or not is_instance_valid(world.stage):return
 source_stage=world.stage;anchors.clear();fall_spans.clear()
 var view:Vector2=source_stage.VIEW
 for i in STRANDS:
  var source:=Vector2(view.x*lane_fraction(i),view.y*float(DEPTH_ROWS[i]))
  # Authored source geometry -> stage world XZ. Never sampled from the live
  # camera. Decorative lanes can fall in empty air beyond walkable ground.
  var at:Vector3=source_stage.ground_point(source)
  var support:float=source_stage.height_at(Vector2(at.x,at.z),0.)
  at.y=maxf(0.,support)+.04
  anchors.append(at);lanes[i].global_position=at
  # Top of the authored view plus an offscreen margin. Fixed world span and
  # velocity preserve 04's slow sparse timing without a screen-space wrap.
  fall_spans.append((source.y+150.)*Stage.UNIT/Stage.C)
func _refresh_visibility():
 if not is_instance_valid(world) or not is_instance_valid(world.stage) or not is_instance_valid(art):return
 if world.stage!=source_stage:_build_anchors()
 art.visible=enabled and world.stage.underlayer_visible and not world.stage.projection_debug
func _process(dt:float):
 _refresh_visibility()
 if is_instance_valid(art) and art.visible:
  clock+=dt;_present()
func _present():
 for i in STRANDS:
  var velocity:float=float(SPEEDS[i%4])*REFERENCE_PIXEL/Stage.C
  var span:float=fall_spans[i]
  var phase:=fposmod(clock*velocity+float(i*97)*REFERENCE_PIXEL/Stage.C,span)
  var height:=span-phase
  # The old screen wrap was invisible offscreen. In a real 3D lane, fade
  # the body gently as it reaches the floor instead of popping at ground.
  var fade:=smoothstep(0.,.42,height)*smoothstep(0.,.28,phase)
  for j in trail_count(i):
   var label:Label3D=rows[i][j]
   label.position=Vector3(0.,height+float(j)*STEP,0.)
   var code:=glyph(i*TRAIL+j,clock)
   if label.text!=code:label.text=code
   label.modulate=Color(INK,BRIGHTNESS*(1.-float(j)/float(TRAIL))*fade)
static func glyph(i:int,age:float)->String:
 return GLYPHS.substr(posmod(i*13+int(age*2.7),GLYPHS.length()),1)
