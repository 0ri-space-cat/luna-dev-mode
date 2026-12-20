extends "res://forms.gd"
const PI2 = PI*.5
var rng=RandomNumberGenerator.new()
var blockers=[]
func roll(a,b):
 return rng.randf_range(a,b)
func choose(items):
 return items[rng.randi_range(0,items.size()-1)]
func disc(x,z,w,h,color,y=.012):
 ball(Vector3(x,y,z),Vector3(w,.005,h),color,20)

func tree(p,s,kind):
 var bark="8a5260"
 var leaf=[["419982","64bd78","a4db70"],["367e81","42a78a","76ce91"],["ba7949","efac4b","ffdb69"]][kind]
 rod(p,p+Vector3(.08,2.4,0)*s,.24*s,bark,.13*s)
 for a in [-1,1]:
  rod(p+Vector3(0,1.15,0)*s,p+Vector3(.75*a,2.2,.06)*s,.12*s,bark,.075*s)
  rod(p+Vector3(0,.41,0)*s,p+Vector3(.5*a,0,.19)*s,.14*s,bark,.05*s)
 for j in 3:
  var c=p+Vector3(.06*j,2.22+j*.62,0)*s
  var r=(1.34-j*.26)*s
  ball(c,Vector3(r,.93*s,r*.83),leaf[j],20)
  for k in 6:
   var a=TAU*k/6
   ball(c+Vector3(cos(a)*r*.69,roll(-.16,.11)*s,sin(a)*r*.62),Vector3(r*.54,.64*s,r*.51),leaf[j],14)
 for j in 9:
  var q=p+Vector3(roll(-.88,.88),roll(2.12,3.0),1.01)*s
  ball(q,Vector3(.066,.14,.044)*s,leaf[2],8,Basis(Vector3.BACK,roll(-1.1,1.1)))
 blockers.append(Vector3(p.x,p.z,.33*s))

func bush(p,r):
 ball(p,Vector3(r,.61*r,.66*r),"389879")
 for i in 7:
  var v=Vector3(roll(-.8,.8),roll(.15,.55),roll(-.35,.35))*r
  ball(p+v,Vector3(.45,.43,.45)*r,"60bb70" if i<4 else "8ccd67",10)
 for i in 6:
  ball(p+Vector3(roll(-.62,.62),roll(.3,.6),.54)*r,Vector3.ONE*.069*r,"ff8690",8)

func window(c):
 ball(c,Vector3(.495,.495,.054),"774d58",24)
 ball(c+Vector3(0,0,.04),Vector3(.408,.408,.06),"ffdf87",24)
 for a in [0,PI2]:
  box(c+Vector3(0,0,.108),Vector3(.064,.84,.05),"ab5e47",Basis(Vector3.BACK,a))

func house(p):
 var wood="9e5251"
 box(p+Vector3(0,1.17,0),Vector3(4,2.34,2.74),"ffdfaa")
 box(p+Vector3(0,.17,0),Vector3(4.09,.34,2.83),"c47760")
 box(p+Vector3(0,2.25,0),Vector3(4.4,.2,3.16),wood)
 for s in [-1,1]:
  var a=p+Vector3(0,3.99,1.39)
  var b=p+Vector3(2.09*s,2.33,1.39)
  quad(a,b,b-Vector3(2.09*s,0,0),a,"ffcc8f")
  box(p+Vector3(1.95*s,1.23,1.39),Vector3(.16,2.3,.14),wood)
  var roof=Basis(Vector3.BACK,-s*.672)
  box(p+Vector3(s*1.17,3.16,0),Vector3(3.14,.23,3.7),"395077",roof)
  for j in 5:
   var off=(j+.55)*.48
   box(p+Vector3(s*off,4.27-off*.8,0),Vector3(.69,.17,3.78),"42798b" if j%2 else "488899",roof)
   for k in 10:
    ball(p+Vector3(s*(off+.22),4.08-off*.8,k*.38-1.71),Vector3(.163,.112,.187),"4d99a2",10,roof)
  box(p+Vector3(s*1.19,3.19,1.94),Vector3(3.24,.2,.16),"673e58",roof)
  window(p+Vector3(s*1.29,1.34,1.43))
  box(p+Vector3(s*1.29,.87,1.52),Vector3(1.15,.12,.26),wood)
 box(p+Vector3(-1.29,3.42,-.57),Vector3(.57,1.85,.56),"cf7360")
 box(p+Vector3(-1.29,4.37,-.57),Vector3(.72,.19,.74),wood)
 for i in 2:
  var c=p+Vector3(0,1.19,1.45+i*.08)
  var col=wood if i==0 else "388f89"
  var r=.62-i*.1
  box(c-Vector3(0,.54,0),Vector3(2*r,1.14,.11),col)
  ball(c,Vector3(r,r,.055),col,26)
 ball(p+Vector3(.32,.86,1.68),Vector3.ONE*.079,"ffcd54")
 star(p+Vector3(0,1.38,1.66),.22,"ffdf88")
 window(p+Vector3(0,2.92,1.53))
 for j in 2:
  box(p+Vector3(0,.06+j*.12,1.99-j*.26),Vector3(1.88-.18*j,.12,.47),"e0a378")
 for i in 7:
  var c=p+Vector3(.1*i-1.27,4.66+i*.28,-.57)
  ball(c,Vector3.ONE*(.14+i*.022),"fff4d9",12)

func fridge(p):
 box(p+Vector3(0,.84,0),Vector3(.96,1.64,.77),"397b82")
 for s in [-1,1]:
  box(p+Vector3(.32*s,.07,0),Vector3(.14,.14,.51),"604463")
 for h in [.6,1.36]:
  box(p+Vector3(0,h,.411),Vector3(.935,.962 if h<1 else .482,.1),"9be6d6")
  box(p+Vector3(-.32,h,.497),Vector3(.067,.29,.085),"ffffcc")
 star(p+Vector3(.19,1.4,.47),.13,"ff856b")
 box(p+Vector3(.08,.84,.475),Vector3(.32,.34,.016),"fff3bc",Basis(Vector3.BACK,-.15))
 ball(p+Vector3(.07,.985,.5),Vector3.ONE*.045,"ee5366",10)
 blockers.append(Vector3(p.x,p.z,.58))

func garden(root):
 rng.seed=491
 # Open valley with a narrow stream at the east edge.
 box(Vector3(-6.60,-.18,2),Vector3(23,.36,29),"b7db76")
 box(Vector3(12.4,-.18,2),Vector3(12,.36,29),"a7d575")
 box(Vector3(5.65,-.19,0),Vector3(1.56,.19,30),"59ced3")
 for i in 49:
  disc(roll(5.05,6.28),roll(-9,9),roll(.05,.17),.025,"c1fff1",-.081)
 for side in [-1,1]:
  for j in 46:
   var edge=Vector3(5.65+side*(.81+.053*sin(j*4.)),.0,j*.36-8)
   ball(edge,Vector3(.128,.067,.213),"81c980",8)
   if j%5==1:
    for m in [-1,1]:
     rod(edge,edge+Vector3(m*.11,.31,.015),.042,"459e7e",.004,5)
 for j in 17:
  var z=-4.5+j*.87
  var x=-3.48+smoothstep(-5,3,z)*5
  disc(x,z,1.28+sin(j)*.16,1.12,"f4d28a",.012+j*.0006)
 for i in 16:
  disc(-2.6+i*.44,1.38+.35*sin(.25*i),.76,.81,"f4d28a",.025+.0003*i)
 for i in 110:
  var x=roll(-10,10)
  disc(x-1.6 if abs(x-5.65)<1.5 else x,roll(-7,9),roll(.13,.74),roll(.1,.38),choose(["c7e37c","a7d571","d3e67e"]),.007)
 for j in 24:
  var x=roll(-26,26)
  ball(Vector3(x,roll(-1.6,.25),roll(-15,-12)),Vector3(roll(3,8),roll(.79,1.88),3),choose(["71c5ae","92d9b0","65b7ae"]),22)
 for x in [-8.7,1.13,8.5]:
  var c=Vector3(x,roll(3.21,3.34),-8.72)
  rings(c,[Vector3(0,-1.23,0),Vector3(.64,-.32,.56),Vector3(.84,0,.82),Vector3.ZERO],"897291")
  ball(c,Vector3(.88,.19,.81),"a7de72")
  for i in 3:
   ball(c+Vector3(i*.52-.55,.29,0),Vector3(.31,.38,.31),"54ac82")
 for j in 12:
  var c=Vector3(roll(-17,17),roll(2.57,3.93),-12.5)
  for k in 4:
   ball(c+Vector3(.62*k,roll(-.12,.12),0),Vector3(.86,roll(.16,.29),.43),"fff8e4")
 for i in 36:
  var c=Vector3(-13.0+i*.76,.1,-10.0+.45*sin(i*2.7))
  ball(c,Vector3(.89,.71+.34*sin(i*4.3),.73),"78c997" if i%2 else "91d192",10)
 house(Vector3(-3.65,0,-5.4))
 fridge(Vector3(3.55,0,-1.88))
 for a in [[-6.9,-3.3,1.16,1],[-9.5,1.7,.96,0],[-.48,-6.8,.74,1],[3.25,-6.2,.96,0],[6.88,-4,1.15,2],[10.45,-1.7,1.07,1],[-9.9,6.3,.97,2],[10.78,7.95,.89,0],[-8,-7,1,2],[-1.85,-8,.9,0]]:
  tree(Vector3(a[0],0,a[1]),a[2],a[3])
 for i in 12:
  var z=-3.12+i*.32
  var c=Vector3(-3.48+smoothstep(-5,3,z)*5,.036,z)
  disc(c.x+.18*cos(i*3),c.z,.195,.106,"ffdf99",c.y)
 for j in 12:
  var x=-1.2+j*.53
  box(Vector3(x,.39,-3.92),Vector3(.17,.79,.15),"cf8656")
  ball(Vector3(x,.79,-3.92),Vector3(.106,.09,.1),"ffcf81",8)
 for y in [.24,.58]:
  box(Vector3(1.68,y,-3.96),Vector3(6,.12,.11),"bc7854")
 for p in [Vector3(-5.72,0,-3.22),Vector3(-1.03,0,-3.66),Vector3(2.31,0,-3.19),Vector3(4.39,0,-3.45),Vector3(-6.62,0,.18),Vector3(-5.95,0,6.05),Vector3(4.09,0,6.92),Vector3(7.05,0,4.51)]:
  bush(p,roll(.69,1.17))
 for j in 44:
  var p=Vector3(roll(-9,9),0,roll(-6,8))
  if absf(p.x-5.65)<.9 or absf(p.z-1.5)<1.2 or absf(p.x+3.48-smoothstep(-5,3,p.z)*5)<1.65:continue
  var r=roll(.11,.38)
  ball(p,Vector3(r,r*.64,r*.8),choose(["a79998","b9b2aa","878e96"]),9)
  if r>.26:blockers.append(Vector3(p.x,p.z,r*.82))
 for j in 490:
  var p=Vector3(roll(-10,10),.018,roll(-6,9))
  if absf(p.x-5.65)<.8 or (p.x>-3.5 and p.x<4.8 and absf(p.z-1.58)<1.23) or absf(p.x+3.48-smoothstep(-5,3,p.z)*5)<1.35:continue
  for i in [-1,1]:
   var u=p+Vector3(i*.065,roll(.065,.19),.01)
   quad(p-Vector3(.033,0,0),u,p+Vector3(.033,0,0),p,choose(["79bd62","9bca5a","eff29c"]))
  if j%3:continue
  var c=p+Vector3(0,roll(.15,.33),0)
  rod(p,c,.016,"59975d",.012,5)
  var col=choose(["fff7d9","ff9e86","fff5cf","ffca47","f6acdf"])
  for i in 5:
   ball(c+Vector3(.062*cos(i*TAU/5),.059*sin(i*TAU/5),.01),Vector3(.047,.05,.04),col,6)
  ball(c+Vector3(0,0,.036),Vector3.ONE*.044,"ffba39",6)
 # Painted clusters along the shore, with clear ground around the actors.
 for i in 32:
  var x=4.46+.16*sin(i*3)
  var z=-4.+i*.36
  if absf(z-1.53)<.95:continue
  var c=Vector3(x,.24,z)
  rod(c-Vector3.UP*.22,c,.016,"31897b",.012,5)
  for j in 4:
   ball(c+Vector3(cos(j*PI2)*.049,sin(j*PI2)*.053,0),Vector3(.046,.048,.045),"fff6da",6)
  ball(c+Vector3(0,0,.04),Vector3.ONE*.037,"ffac4a",6)
 finish(root,"Meadows")
 for i in 6:
  box(Vector3(4.96+.28*i,.045,1.53),Vector3(.25,.085,1.6),"f9da8c")
 return finish(root,"Secret")
