extends "res://cast/friends.gd"

const SILK="fff3fa"
const LILAC="c5b4db"
const PLUM="61526f"
const GOLD="f5bd55"
const JADE="99e6d3"

func spark(x,y,z,size,c):
	tuft([[x,y-size,z,.01],[x,y,z,size*.27],[x,y+size,z,.01]],c,0.)
	tuft([[x-size*.8,y,z,.01],[x,y,z,size*.25],[x+size*.8,y,z,.01]],c,0.)

# A pleated, pointed tabard with a curved cross section, on both sides.
func panel(front:int,y0:float,y1:float,w0:float,w1:float,c,trim):
	var first:=verts.size()
	const N=24
	for i in 17:
		var t:=i/16.
		for j in N+1:
			var u:=float(2*j)/N-1.
			var y:=lerpf(y0+absf(u)*11.,y1,t)
			var z:=lerpf(36.,17.6,t)-u*u*2.5+cos(PI*u*2.)*.55*(1.-t)
			verts.append(Vector3(lerpf(w0,w1,t)*u,y,front*z)*.01)
			colors.append(Color(Color(trim if i==0 or j in [0,N] else c),0.))
			if i and j:
				var k:=verts.size()-1
				var a:=k-N-2
				if front>0:
					tri(a,a+1,k)
					tri(a,k,k-1)
				else:
					tri(a,k,a+1)
					tri(a,k-1,k)
	mark(first,0.,.22)

func arc(y,r,a,b,c,width):
	var path:=[]
	for i in 10:
		var angle:=lerpf(a,b,float(i)/9)
		path.append([r*sin(angle),y-(8. if y>200 else 0.)*cos(angle),r*cos(angle)])
	sweep(path,c,width,.47,.35,1.,2)

func administrator():
	tone="ffe3dc"
	hair="f4e7fc"
	dark=PLUM
	joint="Coat"
	stack(0,0,[[3,0],[4,43,32],[8,43,32],[28,37,29],[75,26,21],[114,16,13],[135,19,14],[145,10,9],[145,0]],"a598be")
	stack(0,0,[[27,0],[28,42,32],[32,41,31],[70,32,25],[112,18,14],[120,17,14],[142,18,13],[142,0]],SILK)
	stack(0,0,[[103,20,16],[112,19,16],[130,18,15],[142,16,12],[144,0]],PLUM)
	panel(1,20,111,20,8,SILK,PLUM)
	panel(-1,15,111,21,9,"f9edff",LILAC)
	for s in [-1,1]:
		mirror=s
		stack(6,30,[[2,0],[3,4,8],[6,5.5,9],[17,5.4,8],[28,5,7],[30,0]],SILK,.65)
		tuft([[7,110,15,1],[9,91,21,2.1],[12,73,25,1.3],[13,62,29,.7]],PLUM,.2)
		stack(13,30,[[48,0],[48,3,1.6],[64,3,1.6],[64,0]],"d1bdd7",.72)
		for j in 3:stroke([[11,51+4*j,31.8],[15,51+4*j,31.8]],SILK,.65)
		stroke([[3,38,34],[6,38,34],[6,44,33],[3,44,33]],LILAC,.8)
		# Open palms and long hanging sleeves follow the shoulder.
		joint="Shoulder"+side_name()
		tuft([[12,140,1,6],[22,136,3,10],[28,117,6,9],[37,112,11,7]],"e3d3ee",.75,1.)
		tuft([[37,115,10,6],[33,109,9,12],[32,93,9,12],[36,78,10,8],[39,70,10,.1]],SILK,.85,.85)
		oval(46,114,12,10,3.0,5,tone,.62,.3,.11)
		oval(44,116,15,4.8,1.7,1.8,tone,.39,.2,.58)
		for i in 3:oval(53,115+i*.6,10+i*2,4.1-i*.4,1.26,1.46,tone,.24,.25,.25)
		stroke([[35,83,19],[35,92,20]],PLUM,.74)
		stroke([[32,89,20],[38,89,20]],PLUM,.74)
		joint="Spine"
		tuft([[6,140,9,3],[16,134,13,6],[21,127,13,5],[30,122,10,.1]],SILK,.79)
		stroke([[0,109,17],[12,107,13],[17,105,7]],LILAC,1.)
	mirror=1
	oval(0,109,17,3.8,3.8,1.8,SILK)
	oval(0,109,19,2,2,.8,PLUM,0.)
	stroke([[0,113,17],[0,143,14]],LILAC,.85)
	oval(0,130,16,9,9,3,"edd0e0",.64)
	spark(0,130,20,11,"ffffff")
	head_base()
	crown(hair)
	for i in 9:
		var x:float=(i-4)*8.
		var z:float=-31.+x*x*.024
		var b:float=8.*cos(i*2.5)
		var c:String=[hair,"dbceee","ecdff8"][i%3]
		tuft([[x*.65,196,z+9,5],[x,173,z,9],[x+b,146,z-4,10],[x-b,120,z-7,10],[x+b,95,z-6,9],[x-b,76+absf(x)*.5,z-8,6],[x,58+absf(x)*.6,z-6,.1]],c,.6,.77)
	for s in [-1,1]:
		mirror=s
		tuft([[6,205,15,7],[11,195,22,10],[17,184,22,8],[25,175,18,5],[36,172,10,.1]],hair,.53)
		tuft([[24,183,6,5],[26,163,9,6],[22,150,13,6],[30,137,14,4],[33,125,14,.1]],hair,.53)
		oval(31,174,1,4,8,7,PLUM,.65)
		sweep([[35,165,1],[35,184,1]],SILK,1.8,.47)
		sweep([[35,176,-8],[35,176,10]],SILK,1.8,.47)
	mirror=1
	face(false,false,true)
	finish("Vestments",skin)
	joint="Head"
	for i in range(1,11):
		var a:=i*TAU/12
		arc(227,38,a+.03,a+TAU/12-.03,PLUM if i%2 else LILAC,2.0)
	oval(0,235,-38,2.3,7,1.7,SILK)
	spark(0,217,10,7,"ffe4aa")
	for s in [-1,1]:
		mirror=s
		stroke([[39,179,3],[42,179,3],[42,166,3],[39,166,3]],"9987b1",.9)
	mirror=1
	finish("Halo",skin)
	joint="Spine"
	for i in 19:
		var a:=i*TAU/19
		if cos(a)<.77:arc(119,59,a+.024,a+.237,LILAC,1.25)
	for s in [-1,1]:
		mirror=s
		var y:float=147.+s*4.
		stack(53,-6,[[y-7,0],[y-7,12,1.6],[y+7,12,1.6],[y+7,0]],"b7a4d5",.22,.28)
		if s==1:
			for i in 3:stroke([[48,y+i*3-3,-4.2],[59,y+i*3-3,-4.2]],SILK,.48)
		else:stroke([[45,y-4,-4.2],[50,y+1,-4.2],[53,y-1,-4.2],[56,y+3,-4.2],[61,y-4,-4.2]],SILK,.6)
		spark(65,y-11,0,3,LILAC)
	mirror=1

func oracle():
	tone="aa5d3b"
	dark="372338"
	joint="Coat"
	stack(0,0,[[2,0],[3,36,32],[5,36,32],[62,29,25],[106,19,15],[133,21,16],[142,0]],"70b8b8")
	stack(0,0,[[9,36,32],[12,35,31.8]],GOLD,.2)
	panel(1,10,114,14,7,"ed8b2f",GOLD)
	stack(0,0,[[94,23,20],[108,22,18],[135,23,17],[141,19,15],[145,14,12],[145,0]],"a74126")
	stack(0,0,[[91,24,21],[97,24,21]],GOLD)
	for s in [-1,1]:
		mirror=s
		joint="Shoulder"+side_name()
		tuft([[18,139,1,7],[23,131,1,13],[24,111,3,12],[24,92,3,14],[24,86,3,.1]],"e87825",.8,1.)
		stack(24,3,[[87,13],[89,15.2],[94,15.6],[95,14.7]],"ffcb56")
		oval(24,85,5,5,7,5,tone)
		joint="Spine"
		for i in 8:oval(2.7*i,116+i*i*.39,25-i*.72,1.95,2.2,2.3,GOLD if i%3==0 else "632e30",.3)
	mirror=1
	tuft([[-24,138,4,6],[-18,133,15,10],[-5,126,17,9],[12,118,16,8],[22,109,7,5]],"ffa638",.62,.45)
	oval(0,114,26,5.7,6,2,GOLD,.5)
	oval(0,114,28,3,3,1,"23beb1",.1)
	head_base()
	oval(0,181,-9,35,35,30,"82d2c7",.8)
	stack(0,-12,[[114,0],[116,27,17],[128,33,18],[170,34,23],[183,32,22],[187,0]],"82d2c7",.67)
	for s in [-1,1]:
		mirror=s
		tuft([[0,205,-4,7],[20,196,1,11],[29,181,8,9],[30,156,3,10],[32,126,-4,12],[35,100,-9,.1]],JADE,.7)
		loop(29,158,12,4,8,GOLD,1.7)
		stroke([[19,181,23],[12,182,24],[7,180,25]],dark,1.2)
	mirror=1
	face(false,false,true)
	for j in 3:
		oval(0,192+8*j,-3,38-2*j,10+j,40-j*2,"ffca68" if j==0 else "f59933",.52,.62,.13 if j%2 else -.13,36)
	oval(0,203,36,9,9,4,GOLD,.73)
	oval(0,203,40,5,5,1.4,JADE,0.)
	spark(0,203,42,4,WHITE)
	tuft([[0,195,38,2],[0,186,32,3],[0,182,27,.1]],GOLD)
	stroke([[-5,174,27],[0,177,27],[5,174,27]],GOLD,.82)
	oval(0,172,27,1.7,2.5,1.4,GOLD,0.)
