extends RefCounted
## Four original rounded transient spell creatures. Built with the same closed
## volumes and soft ink/paint as the approved meadow fox, never registered fauna.
const Forms=preload("res://fox/forms.gd")
const INK="46283f"
static var templates:Dictionary={}
var sculpt:RefCounted
var parent:Node3D
func instance(which:int)->Node3D:
 var kind:=posmod(which,4)
 if not templates.has(kind):
  var fresh:=Node3D.new();fresh.name=["Piglet","Penguin","Hamster","Axolotl"][kind];parent=fresh;sculpt=Forms.new()
  match kind:
   0:_pig()
   1:_penguin()
   2:_hamster()
   3:_axo()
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
func _hamster():
 b(Vector3(0,.30,-.025),Vector3(.315,.30,.286),"f4ae6e")
 b(Vector3(0,.49,.108),Vector3(.30,.265,.245),"ffc483")
 for s in [-1.,1.]:
  b(Vector3(s*.220,.715,.06),Vector3(.112,.118,.074),"f5a46f",Basis(Vector3.BACK,s*.20))
  b(Vector3(s*.175,.11,.13),Vector3(.092,.066,.094),"e98d68")
  b(Vector3(s*.105,.25,.27),Vector3(.078,.12,.08),"ffcc92",Basis(Vector3.BACK,-s*.25))
  b(Vector3(s*.151,.36,.288),Vector3(.157,.118,.072),"fff0ce")
 b(Vector3(0,.25,.18),Vector3(.216,.171,.09),"ffe7c0")
 b(Vector3(0,.48,.344),Vector3(.046,.032,.025),"a65b60")
 finish("HamsterBody")
 for s in [-1.,1.]:
  b(Vector3(s*.22,.725,.124),Vector3(.067,.080,.016),"f08d91")
  eye(s*.130,.545,.316,.058,.088);cheek(s*.214,.393,.354,"f2949e")
  for j in 2:line(Vector3(s*.204,.375-j*.026,.348),Vector3(s*.276,.390-j*.035,.331),.007,INK)
 grin(Vector3(0,.367,.348),.055,.052)
 b(Vector3(0,.394,.364),Vector3(.025,.022,.008),"fff9e8")
 finish("HamsterFace",false)
func _axo():
 b(Vector3(0,.26,-.10),Vector3(.29,.215,.34),"dca3e6")
 b(Vector3(0,.38,.16),Vector3(.295,.234,.255),"ebbbea")
 for s in [-1.,1.]:
  b(Vector3(s*.18,.095,.15),Vector3(.086,.08,.105),"d49cdd")
  b(Vector3(s*.16,.10,-.25),Vector3(.095,.064,.11),"d49cdd")
  for j in 3:
   var angle:=lerpf(.18,1.05,float(j)/2.)
   var origin:=Vector3(s*.22,.40-.035*j,.0)
   var end:=origin+Vector3(s*.23*cos(angle),.23*sin(angle),-.10)
   var d:=end-origin
   b(origin+d*.48,Vector3(.065,d.length()*.58,.044),"ed8aba",Basis(Quaternion(Vector3.UP,d.normalized())))
   for k in 2:
    var f:=.43+k*.24;var at:=origin+d*f
    b(at+Vector3(s*.042,.027,-.005),Vector3(.057,.039,.037),"f6accd",Basis(Vector3.BACK,-s*.42))
 b(Vector3(-.01,.26,-.37),Vector3(.14,.125,.23),"d49cdd",Basis(Vector3.RIGHT,-.21))
 b(Vector3(.09,.33,-.54),Vector3(.17,.17,.074),"d49cdd",Basis(Vector3.BACK,-.40))
 finish("AxolotlBody")
 for s in [-1.,1.]:eye(s*.124,.438,.375,.061,.084);cheek(s*.210,.335,.346,"e995c0")
 grin(Vector3(0,.284,.385),.057,.059)
 finish("AxolotlFace",false)
