extends "res://garden.gd"
var coat="ffbf79"
var cream="fff0da"
var grape="462044"

func fox(root):
 # All pieces point along +Z and share one recolourable coat.
 ball(Vector3(0,.52,-.08),Vector3(.337,.335,.586),coat,22)
 ball(Vector3(0,.52,.245),Vector3(.31,.336,.275),cream,18)
 for i in [-1,0,1]:
  rod(Vector3(i*.14,.55,.44),Vector3(i*.21,.19+abs(i)*.08,.46),.125,cream,.014)
 for s in [-1,1]:
  for j in [-1,1]:
   var p=Vector3(.202*s,.138,.294*j-.056)
   ball(p+Vector3(0,.13,0),Vector3(.115,.238,.115),coat,12)
   ball(p+Vector3(0,-.045,.04),Vector3(.131,.098,.165),"ffe5df",12)
 finish(root,"Paws")
 ball(Vector3.ZERO,Vector3(.489,.433,.413),coat,26)
 for s in [-1,1]:
  var b=Basis(Vector3.BACK,-.39*s)
  rings(Vector3(.318*s,.195,-.06),[Vector3(.215,0,.151),Vector3(.182,.225,.141),Vector3(.095,.46,.085),Vector3(0,.555,0)],coat,16,b)
  rings(Vector3(.318*s,.24,.051),[Vector3(.14,0,.077),Vector3(.097,.21,.062),Vector3(0,.421,0)],"bc80b5",14,b)
  for j in 2:
   rod(Vector3(.28*s,-.073-j*.1,.057),Vector3((.614-j*.078)*s,-.09-j*.169,.12),.173-j*.035,coat,.006)
  ball(Vector3(.138*s,-.167,.227),Vector3(.254,.161,.162),cream,18)
  ball(Vector3(.18*s,.064,.369),Vector3(.106,.141,.058),"fff9ef",16)
  ball(Vector3(.175*s,.068,.406),Vector3(.061,.108,.028),grape,18)
  ball(Vector3(.168*s,.123,.435),Vector3.ONE*.023,"fffcee",10)
  ball(Vector3(.224*s,.223,.32),Vector3(.053,.018,.02),grape,10,Basis(Vector3.BACK,-s*.2))
  rod(Vector3(0,-.155,.413),Vector3(.051*s,-.193,.398),.011,grape)
  rod(Vector3(.05*s,-.193,.398),Vector3(.096*s,-.16,.4),.011,grape)
 ball(Vector3(0,-.109,.415),Vector3(.061,.038,.045),grape,16)
 finish(root,"Head",Vector3(0,1.036,.355))
 var tailbase=Vector3(0,.48,-.41)
 var rot=Basis(Vector3.RIGHT,-.72)
 rings(Vector3.ZERO,[Vector3(0,0,0),Vector3(.158,.19,.152),Vector3(.372,.51,.34),Vector3(.385,.76,.345),Vector3(.27,.949,.23),Vector3(0,1,0)],coat,22,rot)
 rings(Vector3.ZERO,[Vector3(.25,.79,.216),Vector3(.371,.818,.336),Vector3(.31,1.036,.28),Vector3(.182,1.212,.163),Vector3(0,1.345,0)],cream,22,rot)
 finish(root,"Tail",tailbase)
func stick(parent):
 rod(Vector3(0,-.17,0),Vector3(.185,.6,.12),.033,"60314f",.046)
 rod(Vector3(.17,.53,.112),Vector3(.208,.68,.13),.054,"ffc453")
 ball(Vector3(.22,.73,.14),Vector3.ONE*.124,"583583",16)
 star(Vector3(.22,.73,.266),.124,"ffdf73")
 return finish(parent,"Wand")
func legs(parent,parts):
 for side in ["L","R"]:
  var sign_x=-1 if side=="L" else 1
  var x=.12*sign_x
  var pigment="ffcfb4"
  for key in ["hip","knee"]:
   var len_y=.258 if key=="hip" else .231
   rod(Vector3.ZERO,Vector3(0,-len_y,0),.076 if key=="hip" else .064,pigment,.064 if key=="hip" else .055,14)
   ball(Vector3(0,-len_y,0),Vector3.ONE*.064,pigment,12)
   parts[key+side]=finish(parent,key+side,Vector3(x,.86,0))
