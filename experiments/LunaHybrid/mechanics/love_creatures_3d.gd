extends RefCounted
## Three original rounded transient spell creatures. Built with the same closed
## volumes and soft ink/paint as the approved meadow fox, never registered fauna.
const Forms=preload("res://fox/forms.gd")
const INK="46283f"
static var templates:Dictionary={}
var sculpt:RefCounted
var parent:Node3D
func instance(which:int)->Node3D:
 var kind:=posmod(which,3)
 if not templates.has(kind):
  var fresh:=Node3D.new();fresh.name=["Piglet","Penguin","FoxCub"][kind];parent=fresh;sculpt=Forms.new()
  match kind:
   0:_pig()
   1:_penguin()
   2:_fox()
  for n in fresh.get_children():n.owner=fresh
  var scene:=PackedScene.new();scene.pack(fresh);templates[kind]=scene;fresh.free()
 return (templates[kind] as PackedScene).instantiate()
func b(p:Vector3,r:Vector3,c,basis:=Basis.IDENTITY):sculpt.ball(p,r,c,24,basis)
func line(a:Vector3,bp:Vector3,r:float,c):sculpt.rod(a,bp,r,c,r,16)
func finish(label:String,ink:bool=true):
 var mi:MeshInstance3D=sculpt.finish(parent,label,Vector3.ZERO,false,ink)
 mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func eye(x:float,y:float,z:float,width:=.064,height:=.085):
 var tilt:=Basis(Vector3.UP,x*.70)
 b(Vector3(x,y,z),Vector3(width,height,.023),"fff6e8",tilt)
 b(Vector3(x+.012,y,z+.016),Vector3(width*.59,height*.70,.016),INK,tilt)
 b(Vector3(x+.004,y+.027,z+.030),Vector3(.013,.019,.005),"ffffff",tilt)
func grin(p:Vector3,width:=.057,height:=.058):
 b(p,Vector3(width,height,.019),INK)
 b(p+Vector3(0.,-.024,.016),Vector3(width*.65,height*.38,.009),"ff8f9e")
func cheek(x:float,y:float,z:float,c:String="ee8798"):
 b(Vector3(x,y,z),Vector3(.055,.032,.012),c,Basis(Vector3.UP,x*1.6))
func _pig():
 b(Vector3(0,.27,-.06),Vector3(.32,.255,.34),"f39bab")
 b(Vector3(0,.41,.16),Vector3(.30,.265,.255),"ffb4bc")
 for s in [-1.,1.]:
  b(Vector3(s*.23,.66,.10),Vector3(.135,.175,.064),"f49ba9",Basis(Vector3.BACK,-s*.55))
  b(Vector3(s*.16,.10,.15),Vector3(.085,.087,.10),"ec849b")
  b(Vector3(s*.18,.105,-.23),Vector3(.088,.09,.11),"e9829a")
 b(Vector3(0,.345,.405),Vector3(.133,.087,.064),"f18d9f")
 var prior:=Vector3(-.06,.36,-.37)
 for i in 16:
  var a:=float(i+1)*TAU*1.22/16.;var r:=.07*(1.-float(i)*.45/16.)
  var p:=Vector3(-.11+r*cos(a),.40+r*sin(a),-.40-.018*sin(a))
  line(prior,p,.022,"e77d99");prior=p
 finish("PigletBody")
 for s in [-1.,1.]:
  b(Vector3(s*.235,.68,.155),Vector3(.075,.106,.017),"eb718d",Basis(Vector3.BACK,-s*.55))
  eye(s*.128,.47,.370);cheek(s*.232,.365,.325)
  b(Vector3(s*.048,.352,.463),Vector3(.022,.032,.011),"a94769")
 grin(Vector3(0.,.236,.362),.049,.055)
 for s in [-1.,1.]:
  b(Vector3(s*.19,.28,-.35),Vector3(.045,.044,.008),"f38198")
 finish("PigletFace",false)
func _penguin():
 b(Vector3(0,.35,-.025),Vector3(.288,.325,.245),"3f4b77")
 b(Vector3(0,.56,.035),Vector3(.265,.238,.233),"414b78")
 b(Vector3(-.062,.80,-.027),Vector3(.085,.093,.055),"454d7b",Basis(Vector3.BACK,.46))
 b(Vector3(.015,.82,-.03),Vector3(.07,.105,.05),"454d7b",Basis(Vector3.BACK,-.25))
 for s in [-1.,1.]:
  b(Vector3(s*.29,.37,.025),Vector3(.080,.195,.11),"4c557f",Basis(Vector3.BACK,-s*.67))
  b(Vector3(s*.118,.073,.15),Vector3(.105,.058,.108),"f4a354")
 b(Vector3(0,.36,.176),Vector3(.224,.238,.099),"fff1ce")
 b(Vector3(0,.56,.214),Vector3(.207,.142,.065),"fff1d2")
 b(Vector3(0,.456,.291),Vector3(.081,.046,.069),"ffc35a")
 finish("PenguinBody")
 for s in [-1.,1.]:eye(s*.104,.578,.270,.055,.077)
 grin(Vector3(0.,.396,.278),.050,.047)
 for s in [-1.,1.]:cheek(s*.152,.478,.264,"f4a3aa")
 finish("PenguinFace",false)
func _fox():
 # Tiny four-legged fox: the same apricot, cream and plum palette as the
 # meadow cub, but articulated enough for a springy transient hop.
 b(Vector3(0.,.26,-.085),Vector3(.257,.235,.28),"eba87d")
 b(Vector3(0.,.43,.17),Vector3(.293,.255,.24),"ffc696")
 for side in [-1.,1.]:
  sculpt.rings(Vector3(side*.163,.58,.10),[Vector3.ZERO,Vector3(.133,.025,.083),Vector3(.114,.10,.079),Vector3(.077,.19,.055),Vector3(.030,.27,.030),Vector3(.001,.30,.001)],"efa67c",24,Basis(Vector3.BACK,-side*.36))
  b(Vector3(side*.139,.35,.32),Vector3(.158,.122,.115),"fff1ce",Basis(Vector3.BACK,side*.17))
 b(Vector3(0.,.26,.19),Vector3(.137,.174,.095),"fff1ce")
 b(Vector3(.095,.33,-.37),Vector3(.155,.156,.23),"eca77c",Basis(Vector3.UP,-.37)*Basis(Vector3.RIGHT,-.21))
 b(Vector3(.19,.40,-.52),Vector3(.125,.127,.16),"fff1ce",Basis(Vector3.UP,-.57)*Basis(Vector3.RIGHT,-.38))
 finish("FoxCubBody")
 for side in [-1.,1.]:
  for front in [true,false]:
   var center:=Vector3(side*.136,.118,.15 if front else -.25)
   b(center,Vector3(.075,.118,.083),"f39c79")
   b(center+Vector3(0.,-.075,.020),Vector3(.081,.061,.092),"6a4650")
   finish("Paw_%s_%s"%[str(side),str(front)])
  sculpt.rings(Vector3(side*.174,.62,.173),[Vector3.ZERO,Vector3(.081,.022,.021),Vector3(.066,.081,.017),Vector3(.042,.142,.012),Vector3(.001,.21,.001)],"eb9899",20,Basis(Vector3.BACK,-side*.36))
  eye(side*.12,.481,.364,.058,.081);cheek(side*.213,.385,.354,"ef987f")
 b(Vector3(0.,.383,.435),Vector3(.048,.030,.023),INK)
 grin(Vector3(0.,.317,.415),.046,.043)
 finish("FoxCubFace",false)
