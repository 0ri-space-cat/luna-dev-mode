extends Node3D
## Love is intentionally visual-only. Geometry occupies the real wand ray and
## is bounded by the physical hit endpoint; no critter enters the entity registry.
const Ribbon=preload("res://mechanics/love_ribbon_3d.gd")
const Critters=preload("res://mechanics/love_creatures_3d.gd")
const Forms=preload("res://fox/forms.gd")
const Pigment=preload("res://mechanics/love_pigment_3d.gdshader")
const COLORS=[Color("#f46889"),Color("#ffa56f"),Color("#ffe366"),Color("#91db78"),Color("#5bcee6"),Color("#a58ce9")]
const HEART_COLORS=[Color("#ff758b"),Color("#ec4879"),Color("#ffaab0")]
const CREAM_RIM=Color("#fff0ef")
const PULSE_SPAN:=1.34
const PULSE_WIDTH:=.92
const PULSE_SPEED:=4.6
const PULSE_SPACING:=.96
static var heart_mesh:ArrayMesh
static var cloud_scene:PackedScene
static var paint:ShaderMaterial
var age:=0.
var duration:=-1.
var mode:=""
var camera:Camera3D
var launch:=Vector3.ZERO
var axis:=Vector3.RIGHT
var beam_start:=Vector3.ZERO
var beam_end:=Vector3.ZERO
var critter_variant:=0
var pulses:Array[Dictionary]=[]
var hearts:Array[MeshInstance3D]=[]
var drawn_start:=Vector3.ZERO
var drawn_end:=Vector3.ZERO
var drawable:=false
var visible_impulses:=0
var visible_variants:Array[int]=[]
var aura_strength:=0.
var former_floor:=Vector3.INF
var leap_floor:=Vector3.INF
var leap_strength:=0.
var leap_age:=0.
var leap_active:=false
var leap_previous_height:=0.
var leap_retract:=false
var was_grounded:=true
var landing_center:=Vector3.ZERO
var burst_axis:=Vector3.ZERO
var ribbon:MeshInstance3D
var short_travel_age:=0.
var short_heading:=Vector3.RIGHT
var short_travel:=0.
var short_terminal:=Vector3.ZERO
var short_terminal_hit:=false
const SHORT_SPEED:=2.25
const HOP_PERIOD:=.50
const BIRTH_DURATION:=.28
const VANISH_DURATION:=.46

func setup_art(view:Camera3D):
 camera=view
 if paint==null:paint=ShaderMaterial.new();paint.shader=Pigment
 if heart_mesh==null:_make_heart()
 if cloud_scene==null:_build_cloud()
func _ready():
 name="LoveMagic3D"
 if paint==null:setup_art(null)

func _triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,color:Color,n:Vector3):
 st.set_color(color);st.set_normal(n);st.add_vertex(a)
 st.set_color(color);st.set_normal(n);st.add_vertex(b)
 st.set_color(color);st.set_normal(n);st.add_vertex(c)
func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color):
 var n:Vector3=(c-a).cross(b-a).normalized()
 _triangle(st,a,b,c,color,n);_triangle(st,a,c,d,color,n)
func _make_heart():
 # Coral pixel-heart voxel silhouette, real depth and stepped side faces.
 var rows:Array[String]=["0110110","1111111","1111111","0111110","0011100","0001000"]
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var cell:=1./7.
 for y in rows.size():
  for x in 7:
   if rows[y][x]!="1":continue
   var x0:=(x-3.5)*cell;var x1:=x0+cell;var y1:=(3.-y)*cell;var y0:=y1-cell
   var a:=Vector3(x0,y0,.16);var b:=Vector3(x1,y0,.16);var c:=Vector3(x1,y1,.16);var d:=Vector3(x0,y1,.16)
   var e:=Vector3(x0,y0,-.16);var f:=Vector3(x1,y0,-.16);var g:=Vector3(x1,y1,-.16);var h:=Vector3(x0,y1,-.16)
   var tone:Color=HEART_COLORS[0] if x>0 and y>0 else HEART_COLORS[2]
   _quad(st,a,d,c,b,tone);_quad(st,e,f,g,h,tone)
   var rim:=cell*.26
   # Outline only exterior edges of the pixel silhouette, never grid lines.
   if x==0 or rows[y][x-1]!="1":
    _quad(st,e,h,d,a,CREAM_RIM)
    for z in [-.162,.162]:_quad(st,Vector3(x0,y0,z),Vector3(x0,y1,z),Vector3(x0+rim,y1,z),Vector3(x0+rim,y0,z),CREAM_RIM) if z>0. else _quad(st,Vector3(x0,y0,z),Vector3(x0+rim,y0,z),Vector3(x0+rim,y1,z),Vector3(x0,y1,z),CREAM_RIM)
   if x==6 or rows[y][x+1]!="1":
    _quad(st,b,c,g,f,CREAM_RIM)
    for z in [-.162,.162]:_quad(st,Vector3(x1-rim,y0,z),Vector3(x1-rim,y1,z),Vector3(x1,y1,z),Vector3(x1,y0,z),CREAM_RIM) if z>0. else _quad(st,Vector3(x1-rim,y0,z),Vector3(x1,y0,z),Vector3(x1,y1,z),Vector3(x1-rim,y1,z),CREAM_RIM)
   if y==0 or rows[y-1][x]!="1":
    _quad(st,d,h,g,c,CREAM_RIM)
    for z in [-.162,.162]:_quad(st,Vector3(x0,y1-rim,z),Vector3(x0,y1,z),Vector3(x1,y1,z),Vector3(x1,y1-rim,z),CREAM_RIM) if z>0. else _quad(st,Vector3(x0,y1-rim,z),Vector3(x1,y1-rim,z),Vector3(x1,y1,z),Vector3(x0,y1,z),CREAM_RIM)
   if y==rows.size()-1 or rows[y+1][x]!="1":
    _quad(st,a,b,f,e,CREAM_RIM)
    for z in [-.162,.162]:_quad(st,Vector3(x0,y0,z),Vector3(x0,y0+rim,z),Vector3(x1,y0+rim,z),Vector3(x1,y0,z),CREAM_RIM) if z>0. else _quad(st,Vector3(x0,y0,z),Vector3(x1,y0,z),Vector3(x1,y0+rim,z),Vector3(x0,y0+rim,z),CREAM_RIM)
 heart_mesh=st.commit()
func _build_cloud():
 var cloud:=Node3D.new();cloud.name="RoundedCloud"
 var sc=Forms.new()
 # A puffy cluster with pale lavender underside, analogous to the white clouds
 # on the approved rainbow reference. No billboard or thin flat disc.
 for row in [
  [Vector3(-.14,.015,.0),Vector3(.12,.085,.12)],[Vector3(-.045,.065,.01),Vector3(.13,.12,.12)],[Vector3(.085,.048,-.015),Vector3(.125,.095,.13)],
  [Vector3(.15,.004,.015),Vector3(.105,.072,.10)],[Vector3(.0,-.025,.075),Vector3(.12,.075,.09)],[Vector3(.10,-.018,.07),Vector3(.095,.066,.083)]]:
  sc.ball(row[0],row[1],"fff8fb",24)
 var m:MeshInstance3D=sc.finish(cloud,"CloudPuffs",Vector3.ZERO,false,true);m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;m.owner=cloud
 for i in 5:
  sc.star(Vector3.ZERO,.085 if i%2==0 else .067,"f9b2c9" if i%2==0 else "ffda84")
  var star:MeshInstance3D=sc.finish(cloud,"ComicStar_"+str(i),Vector3.ZERO,false,true)
  star.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;star.owner=cloud
 cloud_scene=PackedScene.new();cloud_scene.pack(cloud);cloud.free()
func _mesh(parent:Node3D,shape:Mesh)->MeshInstance3D:
 var v:=MeshInstance3D.new();v.mesh=shape;v.material_override=paint;v.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(v);return v
func _pulse(index:int,kind:int)->Dictionary:
 while index>=pulses.size():
  var root:=Node3D.new();root.name="LovePulse";add_child(root);root.top_level=true;root.hide()
  pulses.append({"root":root,"creature":null,"kind":-2,"arch":null,"puff":null})
 var row:Dictionary=pulses[index]
 if row.kind!=kind:
  for child:Node in row.root.get_children():row.root.remove_child(child);child.queue_free()
  row.creature=null;row.arch=null;row.puff=null;row.kind=kind
  if kind>=0:
   var animal:=Critters.new().instance(kind);row.root.add_child(animal);row.creature=animal
   var puff:Node3D=cloud_scene.instantiate();row.root.add_child(puff);row.puff=puff

 row.root.show();return row
func _heart(index:int)->MeshInstance3D:
 while index>=hearts.size():
  var node:=_mesh(self,heart_mesh);node.top_level=true;node.hide();hearts.append(node)
 return hearts[index]
func _frame(heading:Vector3)->Basis:
 var x:=heading.normalized()
 if x.is_zero_approx():x=Vector3.RIGHT
 var y:=Vector3.UP-x*x.dot(Vector3.UP)
 if y.length_squared()<.01:y=Vector3.FORWARD-x*x.dot(Vector3.FORWARD)
 y=y.normalized();var z:=x.cross(y).normalized();return Basis(x,y,z)
func _present(index:int,kind:int,center:Vector3,heading:Vector3,scale_value:float,local_age:float):
 var row:=_pulse(index,kind);var frame:=_frame(heading)
 row.root.global_transform=Transform3D(frame,center)
 var camera_front:=camera.global_basis.z if is_instance_valid(camera) else Vector3.BACK
 var sign_value:=1. if frame.z.dot(camera_front)>=0. else -1.
 var front:Vector3=heading*.86+frame.z*sign_value*.55;front.y=0.
 if front.length_squared()<.02:front=Vector3.BACK
 var phase:=fposmod(maxf(0.,local_age-BIRTH_DURATION)/HOP_PERIOD,1.)
 var lift:=sin(phase*PI)
 var squash:=pow(maxf(0.,1.-lift),3.)
 var sx:=1.0+.17*squash-.07*lift;var sy:=1.-.22*squash+.12*lift
 var rotation:=Basis(Quaternion(Vector3.BACK,front.normalized()))*Basis(Vector3.RIGHT,.075*cos(phase*TAU))*Basis(Vector3.BACK,.05*sin(phase*TAU))
 var animal_basis:=rotation.scaled_local(Vector3(sx,sy,sx)*maxf(.001,scale_value))
 # Accent the airborne pose without moving the swept collision point.
 var bounce:=Vector3.UP*.08*lift*scale_value
 row.creature.global_transform=Transform3D(animal_basis,center+bounce)
 row.creature.visible=scale_value>.025
 for limb:Node3D in row.creature.get_children():
  if limb.name.begins_with("Paw_"):limb.position.y=.027*sin(phase*TAU+(PI if str(limb.name).find("true")<0 else 0.))
 row.puff.hide()
 if scale_value>.025:visible_impulses+=1;visible_variants.append(kind)

func _comic_puff(row:Dictionary,point:Vector3,u:float,birth:bool):
 if not is_instance_valid(row.puff):return
 var p:Node3D=row.puff;p.show()
 var camera_basis:=camera.global_basis if is_instance_valid(camera) else Basis.IDENTITY
 # The cloud inflates first, then spreads away while the critter becomes
 # visible. Stars fly outwards instead of following the animal forever.
 var swell:=smoothstep(0.,.18,u)*(1.-smoothstep(.48,1.,u))
 p.global_transform=Transform3D(camera_basis,point)
 var body:Node3D=p.get_node("CloudPuffs")
 body.scale=Vector3.ONE*maxf(.001,swell*(1.55 if birth else 1.8))
 body.visible=swell>.015
 for i in 5:
  var star:Node3D=p.get_node("ComicStar_"+str(i))
  var a:=TAU*float(i)/5.+.36
  var r:=.30+.31*smoothstep(0.,.88,u)
  star.position=Vector3(cos(a)*r,sin(a)*r,.05+.08*u)
  star.rotation.z=a+u*.58
  var s:=smoothstep(.04,.22,u)*(1.-smoothstep(.58,1.,u))
  star.scale=Vector3.ONE*s;star.visible=s>.012
 if u>=1.:p.hide()
func _hide_all():
 for row:Dictionary in pulses:row.root.hide()
 for h:MeshInstance3D in hearts:h.hide()
 visible_impulses=0;visible_variants.clear();drawable=false
func _place_heart(i:int,p:Vector3,size_value:float,turn:float=0.,face:=Basis.IDENTITY):
 if size_value<.006:return
 var h:=_heart(i);h.show()
 h.global_transform=Transform3D((face*Basis(Vector3.UP,turn)*Basis(Vector3.BACK,.14*sin(turn*2.))).scaled_local(Vector3.ONE*size_value),p)
# Render this burst on the recipient's clock, in its moving local frame.
func joy_hearts(height:float,size_value:float,life:float):
 _hide_all()
 var facing:=camera.global_basis if is_instance_valid(camera) else Basis.IDENTITY
 for i in 12:
  var u:=(age-i*.078)/(life-.86)
  if u<=0. or u>=1.:continue
  var s:=1. if i%2==0 else -1.
  var x:=s*(.14+.24*u+.12*sin(2.4*i+u*4.))
  var y:=height+(.06+.64*u)*size_value
  var center:=global_position+Vector3.UP*y+facing.x*x*size_value
  var r:=(.15+.055*cos(2.7*i))*smoothstep(0.,.16,u)*(1.-smoothstep(.54,1.,u))
  _place_heart(i,center,r*size_value,.25*sin(i+u*6.),facing)

func projectile(_spell:int=12,variant:int=0):
 mode="projectile";critter_variant=posmod(variant,3);launch=global_position;axis=global_basis.z.normalized()
 short_heading=Vector3(axis.x,0.,axis.z).normalized()
 if short_heading.is_zero_approx():short_heading=Vector3.RIGHT
 short_terminal=launch;short_travel_age=0.;short_travel=0.

func short_motion(dt:float,at:Vector3,stage:Node,remaining:float)->Vector3:
 # Birth holds the little silhouette on the wand tip momentarily; then the
 # same real swept projectile follows ground-level, half-second hops.
 short_travel_age+=dt
 if short_travel_age<.09:return at
 var speed:=SHORT_SPEED
 var step:=minf(speed*dt,remaining)
 if Vector2(axis.x,axis.z).length()<.15:return at+axis*step
 short_travel+=step
 var p:=launch+short_heading*short_travel
 var floor:float=stage.height_at(Vector2(p.x,p.z),launch.y-.30) if is_instance_valid(stage) else launch.y-.30
 var descent:=smoothstep(.09,.30,short_travel_age)
 var hop:=sin(PI*fposmod(maxf(0.,short_travel_age-BIRTH_DURATION)/HOP_PERIOD,1.))
 p.y=lerpf(launch.y,floor+.24+.16*hop,descent)
 # No trajectory may exceed the original swept range, including descent.
 return at+(p-at).limit_length(remaining)

func finish_short(point:Vector3,contact:bool):
 mode="vanish";age=0.;duration=VANISH_DURATION;short_terminal=point;short_terminal_hit=contact
 global_position=point
var greeted:Node
func beam(_spell:int,a:Vector3,b:Vector3,target:Node=null):
 mode="beam";beam_start=a;beam_end=b
 if not is_instance_valid(ribbon):ribbon=Ribbon.new();add_child(ribbon)
 var game:Node=get_parent()
 if is_instance_valid(game) and "world" in game:
  var excludes:Array[RID]=[game.world.player.get_rid()]
  ribbon.configure(a,b,game.world.stage,game.world.get_world_3d().direct_space_state,excludes,target)

func wind_down():
 if is_instance_valid(ribbon):ribbon.draining=true
 else:queue_free()
func burst(_spell:int,point:Vector3,heading:=Vector3.ZERO):
 mode="burst";duration=.55;landing_center=point;burst_axis=heading.normalized()
func on_magic_landed(kind:int,point:Vector3,size_value:float):
 if kind!=12:return
 var effect:Node3D=get_script().new();get_parent().add_child(effect);effect.setup_art(camera);effect.landing(point,size_value)
func landing(point:Vector3,size_value:float):
 mode="landing";duration=.62;landing_center=point;critter_variant=0;leap_strength=size_value
func _process(dt:float):
 # STOP freezes presentation age with the native projectile/world domain.
 var owner:=get_parent()
 if is_instance_valid(owner) and "world_clock" in owner and owner.world_clock!=null:
  if owner.world_clock.simulation_scale()<=0. and (mode!="beam" or owner.world_clock.luna_scale()<=0.):dt=0.
 if mode.is_empty():return
 age+=dt
 match mode:
  "projectile":_short()
  "vanish":_vanish()
  "beam":_channel(dt)
  "burst":_impact(false)
  "landing":_impact(true)
 if duration>0. and age>duration:queue_free()
func _short():
 _hide_all()
 drawn_start=launch;drawn_end=global_position
 var birth:=clampf(short_travel_age/BIRTH_DURATION,0.,1.)
 var scale_value:=.86*smoothstep(.15,.83,birth)
 var center:=global_position-short_heading*(.28*scale_value)-Vector3.UP*.28*scale_value
 _present(0,critter_variant,center,short_heading,scale_value,short_travel_age)
 if birth<1.:_comic_puff(pulses[0],launch,clampf(birth,0.,1.),true)
 drawable=visible_impulses>0

func _vanish():
 _hide_all()
 var u:=clampf(age/VANISH_DURATION,0.,1.)
 var scale_value:=.86*(1.-smoothstep(.06,.48,u))
 var center:=short_terminal-short_heading*.24-Vector3.UP*.24
 _present(0,critter_variant,center,short_heading,scale_value,short_travel_age)
 _comic_puff(pulses[0],short_terminal-short_heading*(.10 if short_terminal_hit else 0.),u,false)
 for i in 5:
  var a:=TAU*float(i)/5.
  var p:=short_terminal+Vector3(cos(a),.12*sin(PI*u),sin(a))*(.13+.25*u)
  if short_terminal_hit:p-=short_heading*maxf(0.,(p-short_terminal).dot(short_heading)+.035)
  _place_heart(i,p,.085*smoothstep(0.,.18,u)*(1.-smoothstep(.48,1.,u)),a)
 drawable=visible_impulses>0 or u<.96

func _channel(dt:float):
 _hide_all();drawn_start=beam_start;drawn_end=beam_end
 if not is_instance_valid(ribbon):return
 var game:Node=get_parent()
 var stage:Node=game.world.stage if is_instance_valid(game) and "world" in game else null
 if not ribbon.advance(dt,stage):queue_free();return
 # A held cast reaches the target when the rainbow arrives, once per pass.
 if ribbon.front<ribbon.allowed_span:greeted=null
 elif not ribbon.draining and is_instance_valid(ribbon.contact) and ribbon.contact!=greeted:
  greeted=ribbon.contact
  game.love_arrived(greeted,ribbon.heading)
 drawable=ribbon.visible
 visible_impulses=1 if drawable else 0
func _impact(is_landing:bool):
 _hide_all();var progress:=clampf(age/duration,0.,1.)
 var reach:float=(.75 if is_landing else .62)*(1.-pow(1.-progress,2.))*(leap_strength if is_landing else 1.)
 var count:=28 if is_landing else 16
 for i in count:
  var a:=TAU*float(i)/float(count)+.2;var outward:=Vector3(cos(a),0.,sin(a))
  var radial:=reach*(.78 if is_landing and i%2==0 else 1.)
  var p:=landing_center+outward*radial+Vector3.UP*(.06+.20*sin(PI*progress)*(1. if i%2==0 else .60))
  if not burst_axis.is_zero_approx():p-=burst_axis*maxf(0.,(p-landing_center).dot(burst_axis)+.07)
  _place_heart(i,p,.12*(1.-smoothstep(.45,1.,progress))*(1.+.14*sin(i*3.1)),a+age*.8)
func _rand(key:int)->float:return fposmod(sin(float(key)*12.9898+78.233)*43758.5453,1.)
func present_aura(active:bool,t:float,feet:Vector3,size_value:float,view:Camera3D,grounded:bool):
 # Real pixel-heart volumes rise in a dense cloud behind the actor. On the
 # held magic jump the cloud becomes a tight column under the actual feet.
 if camera==null:setup_art(view)
 age+=t
 aura_strength=move_toward(aura_strength,1. if active else 0.,t*(7. if active else 4.5))
 if grounded:former_floor=feet
 if active and not grounded and was_grounded and former_floor.is_finite():
  leap_floor=former_floor;leap_age=0.;leap_strength=1.;leap_active=true;leap_previous_height=0.;leap_retract=false
 if grounded and not was_grounded and leap_active:
  leap_strength=0.;leap_active=false
 if leap_active and leap_floor.is_finite() and feet.distance_to(leap_floor)>4.*maxf(1.,size_value):leap_active=false
 was_grounded=grounded
 _hide_all()
 var frame:=view.global_basis;var size_factor:=maxf(.25,size_value)
 if aura_strength>.005:
  for i in 128:
   var seed:=_rand(i*13+1);var phase:=_rand(i*13+2);var drift:=_rand(i*13+3)
   var u:=fposmod(age*(.44+.66*seed)+phase,1.)
   var angle:=TAU*_rand(i*13+4)+age*(.34+.42*drift)
   var radius:=size_factor*(.19+.51*pow(_rand(i*13+5),.72))*(.67+.33*sin(u*PI))
   var x:=cos(angle)*radius+.10*size_factor*sin(age*(2.+seed)+phase*TAU)
   var depth:=sin(angle)*radius*.72
   # Front particles stay below face height; high particles pass beside or
   # behind the head. Nothing is arranged into rows or fixed side strips.
   if u>.47 and absf(x)<.31*size_factor:depth=-absf(depth)-.39*size_factor
   var p:=feet+frame.x*x+frame.y*size_factor*(.05+1.93*u)+frame.z*(depth-.16*size_factor)
   var fade:=smoothstep(0.,.06,u)*(1.-smoothstep(.86,1.,u))*aura_strength
   _place_heart(i,p,size_factor*(.042+.096*pow(_rand(i*13+6),1.6))*fade,.55*(drift-.5)+.18*sin(age*2.7+phase*TAU),frame)
 if leap_active and leap_floor.is_finite():
  leap_age+=t
  var height:=maxf(0.,feet.y-leap_floor.y)
  if (leap_age>.10 and height<leap_previous_height-.004) or leap_age>.70:leap_retract=true
  leap_previous_height=height
  if leap_retract:leap_strength=move_toward(leap_strength,0.,t/.23)
  if leap_strength<=.005:leap_active=false;return
  if height>.07:
   for i in 52:
    var seed:=float(posmod(i*19+3,47))/47.;var u:=fposmod(float(i)/52.+age*2.6,1.)
    var r:float=size_factor*(.05+.102*seed);var a:=float(i)*2.35+age*7.
    var center:=Vector3(feet.x,leap_floor.y+height*u,feet.z)
    _place_heart(128+i,center+Vector3(cos(a)*r,0.,sin(a)*r),size_factor*.136*(.63+.37*seed)*leap_strength,.18*sin(a),frame)
