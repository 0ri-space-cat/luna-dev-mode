extends "res://cast/city.gd"
## Profiles from chin to crown: height, half-width, front and rear depth.
## Front and rear are independent so the jaw can slope towards the chin.
const PROFILES={
	"yuki":[[151.8,.2,13,12],[152.8,4,15,7],[156,11,18,0],[160,16.3,19.5,-8],[166,19.2,20.5,-14],[174,20.6,20.2,-17],[182,21,19,-18],[189,18,15,-16],[196,12,10,-10],[198,0,1,1]],
	"miya":[[152,.2,12,11],[153,5,15,5],[155.4,11,17,0],[160,17.2,19,-9],[166,20.3,20,-16],[174,21,20,-19],[184,21,18,-20],[193,15,12,-14],[198,0,0,0]],
	"leya":[[153,.2,12,11],[154,5,15,6],[156.8,12,18,-2],[161.5,17.8,20,-11],[166,19.7,20.4,-15],[175,20.8,19.6,-18],[184,20,17,-18],[192,15,12,-13],[197,0,1,1]],
	"oni":[[153.8,.2,11,10],[154.6,6,14,4],[156.5,12,17,-4],[160.3,18.3,19.7,-12],[166,21.5,20.3,-17],[175,22.2,20,-20],[183,22,18,-19],[192,17,14,-16],[198,0,0,0]],
	"ori":[[149,.2,11,10],[150,6,14,5],[153,13,19,-3],[159,20,23,-12],[166,23.5,23.4,-17],[176,23.8,20.8,-20],[185,22,18,-18],[192,18,14,-14],[196,12,9,-9],[198,0,1,1]],
	"toffi":[[147.8,.2,10,9],[149,6,14,4],[152.8,13.2,18,-4],[159,19.5,21,-11],[166,21.85,22,-16],[177,22.3,20,-19],[186,21.5,17,-17],[193,18,12,-13],[198,11,8,-9],[200,0,0,0]]
}

var profile:Array[Vector4]=[]

func cheek(x:float,y:float)->float:
	var rows:Array=profile
	for i in range(1,rows.size()):
		var b:Vector4=rows[i]
		if y>b[0]:continue
		var a:Vector4=rows[i-1]
		var t:=inverse_lerp(a[0],b[0],y)
		var w:=lerpf(a[1],b[1],t)
		var front:=lerpf(a[2],b[2],t)
		var back:=lerpf(a[3],b[3],t)
		return .5*(front+back+(front-back)*sqrt(maxf(.001,1.-x*x/(w*w))))
	return 0.

func sculpt_head():
	joint="Head"
	var first:=verts.size()
	const N=48
	var controls:Array[Vector4]=[]
	for p in PROFILES[role]:
		controls.append(Vector4(p[0],p[1],p[2],p[3]))
	# Smooth the cheek into the jaw without rounding the point of the chin.
	for i in controls.size()-1:
		profile.append(controls[i])
		if i>0 and i<controls.size()-2:
			profile.append(controls[i].cubic_interpolate(controls[i+1],controls[i-1],controls[i+2],.5))
	profile.append(controls.back())
	var rows:Array=profile
	for j in rows.size():
		var p:Vector4=rows[j]
		for k in N:
			var a:=TAU*k/N
			verts.append(Vector3(p[1]*cos(a),p[0],.5*(p[2]+p[3]+(p[2]-p[3])*sin(a)))*.01)
			colors.append(Color(Color(tone),0.))
			if j:
				var u:=first+j*N+k
				var v:=first+j*N+(k+1)%N
				tri(u-N,u,v)
				tri(u-N,v,v-N)
	mark(first,.77,.24)
	if role in ["yuki","miya","oni"]:
		for s in [-1,1]:
			mirror=s
			var x:=21. if role=="oni" else 19.5
			oval(x,167,2,4.6,6.1,3.8,tone,.63,.36,-.25)
			stroke([[x+2,166,5],[x+2.6,169,4.6],[x,170,5.2]],"ca7462",.55)
		mirror=1

# Small painted surfaces follow the same cross-sections as the face.
func fit(first:int):
	for i in range(first,verts.size()):
		var v:=verts[i]
		verts[i].z+=cheek(v.x*100.,v.y*100.)*.01

func patch(x,y,w,h,c,layer,tilt=0.):
	var first:=verts.size()
	oval(x,y,layer,w,h,.14,c,0.,0.,tilt,24)
	fit(first)

func pen(path:Array,c,layer=.59):
	var knots:=[]
	for p in path:knots.append([p[0],p[1],layer,p[2]])
	var first:=verts.size()
	sweep(knots,c,-1.,0.,0.,.35,5,8)
	fit(first)

func glint(x,y,r,c):
	pen([[x,y-r,.02],[x,y,r*.35],[x,y+r,.02]],c,1.42)
	pen([[x-r,y,.02],[x,y,r*.35],[x+r,y,.02]],c,1.42)

# Toffi's round eyes have a full rim, an inward gaze and a five-point catchlight.
func toffi_expression():
	for side in [-1,1]:
		mirror=side
		joint="Eyes"
		patch(9.45,170,7.88,7.76,dark,.24)
		patch(9.45,170,7.23,7.11,"fffefa",.48)
		patch(8.65,169,5.97,6.11,"58c57c",.7)
		patch(8.28,168.8,5.35,5.56,"269757",.94)
		patch(7.44,168.48,4.76,4.94,"34282a",1.17)
		patch(7.44,168.48,1.33,1.33,WHITE,1.42)
		for j in 5:
			var a:=TAU*j/5.
			pen([[7.44,168.48,.81],[7.44+sin(a)*1.24,168.48+cos(a)*1.24,.75],
				[7.44+sin(a)*2.46,168.48+cos(a)*2.46,.06]],WHITE,1.56)
		joint="Head"
		pen([[6.4,181.85,.09],[9.1,182.5,.51],[12.35,181.7,.45],[15.4,179.6,.06]],dark)
		pen([[10.4,185.6,.04],[13.2,184.4,.34],[16.4,182.35,.04]],dark)
		pen([[3.68,160.97,.11],[3.07,160.17,.49],[2.25,159.55,.1]],dark)
		pen([[4.72,154.84,.08],[4.72,155.82,1.01],[4.72,156.61,.89]],dark,.72)
		pen([[4.72,155.46,.04],[4.72,155.93,.48],[4.72,156.45,.42]],"fffefa",.98)
	mirror=1
	pen([[-8.75,159.36,.1],[-6.74,157.52,.46],[-3.4,156.51,.49],[0,156.15,.49],
		[3.4,156.51,.49],[6.74,157.52,.46],[8.75,159.36,.1]],dark,1.13)

func expression():
	# Eye spacing, sclera, iris and upper lash differ by portrait.
	var eyes:Dictionary={
		"leya":[9.6,5.9,4.8,4.25,"44734f","a8da74"],
		"yuki":[9.35,5.25,5.75,3.64,"7c2438","ff7663"],
		"miya":[9.2,5.2,5.6,3.82,"353875","779afb"],
		"oni":[9.45,5.35,5.1,4.65,"163967","48c5ee"]}
	var e:Array=eyes[role]
	var x:float=e[0]
	var w:float=e[1]
	var h:float=e[2]
	var r:float=e[3]
	for s in [-1,1]:
		mirror=s
		joint="Eyes"
		var slant:=.17 if role=="leya" else .05
		patch(x,170,w,h,"fffdf4",.24,slant)
		patch(x-.32,170,r,h*.94,e[4],.46,slant)
		patch(x-.32,169.1,r*.97,h*.74,e[5],.69,slant)
		patch(x-.34,170.8,r*.76,h*.72,INK,.94,slant)
		if role=="oni":
			glint(x-.6*s,169.6,2.38,"ffed97")
			patch(x+1.86*s,172.6,1.,1.,WHITE,1.42)
		else:
			patch(x-1.6*s,172.55,1.21,1.32,"ffffff",1.4)
			patch(x+.85*s,167.3,.55,.55,"fff2da",1.4)
		pen([[x-w,170,.08],[x-.77*w,170+.68*h,.55],[x,170+h,.87],[x+.75*w,170+.81*h,.81],[x+w,171,.25]],INK,1.19)
		if role in ["yuki","leya","oni"]:
			pen([[x+w*.59,170+h*.84,.44],[x+w*.93,170+h*.66,.93],[x+w+2,170+h*.98,.02]],INK,1.18)
		joint="Head"
		var brow:=180. if role=="miya" else 178.4
		pen([[x-4,brow,.13],[x,brow+1.8,.66],[x+4,brow+.65,.09]],dark)
		if role in ["leya","oni"]:
			for j in 3:
				var cx:=11.8+j*1.84
				pen([[cx-.39,162.6,.12],[cx,163.8,.46],[cx+.39,165.,.16]],"ef877a")
		else:
			patch(13,163.7,2.85,1.13,"ff9b94",.31,.07)
		if role=="miya":
			var rim:=[]
			for i in 33:
				var a:=TAU*i/32
				var xx:=9.6+8.35*cos(a)
				rim.append([xx,170+8.56*sin(a),22.3-.011*xx*xx])
			stroke(rim,"343057",.71)
			stroke([[17.8,170,18.75],[20.7,170,13],[22,170,3]],"343057",.67)
	mirror=1
	if role=="miya":stroke([[-1.8,171,22.3],[0,172,22.7],[1.8,171,22.3]],"343057",.9)
	if role!="oni":
		pen([[.06,165.7,.04],[-.66,164.3,.47],[.16,163.73,.08]],"b36560")
	match role:
		"miya":pen([[-2.2,161.12,.12],[0,161.43,.5],[2.2,161.23,.06]],dark)
		"yuki":pen([[-4.6,161.5,.09],[-1,160.3,.5],[2.3,160.65,.43],[4.7,162.1,.04]],dark)
		"oni":pen([[-3.65,162.3,.06],[-.5,161.18,.52],[2,161.5,.42],[3.65,162.55,.06]],INK)
		"leya":pen([[-5.2,162.3,.06],[-2.8,160.54,.48],[0,160.18,.56],[3,160.7,.45],[5,162.55,.04]],dark)

const ORI_BLUE="bdeaff"

func ori_expression():
	for s in [-1,1]:
		mirror=s
		joint="Eyes"
		patch(10.35,170.8,7.44,8.05,dark,.24,-.12)
		patch(10.35,170.35,6.99,7.75,"f9feff",.46,-.12)
		patch(9.95,169.6,6.1,6.73,"88c9ff",.67)
		patch(9.8,168.35,5.91,5.82,"18273e",.92)
		patch(9.8-1.6*s,171.7,1.97,1.47,"ffffff",1.3,-.13*s)
		patch(9.8+2.6*s,168.4,.91,.86,"ffffff",1.3)
		# White cheek partly covers the iris.
		joint="Head"
		patch(10.5,161.7,7.6,3.8,tone,1.53,.03)
		pen([[4,163,.03],[8.7,165.2,.37],[13.2,165.25,.31],[17,163.6,.01]],dark,1.76)
		pen([[14.7,163.5,.01],[18,165.3,1.57],[21,166.7,1.92]],ORI_BLUE,.52)
		pen([[12.25,160.6,.05],[16,159.7,1.26],[19.5,159,1.74]],ORI_BLUE,.48)
		pen([[6.1,181.6,.02],[9.4,182.5,.51],[14.5,181.4,.03]],dark)
	mirror=1
	pen([[-4.5,164.6,.05],[0,163.4,2.02],[4.5,164.6,.05]],"bd607e")
	pen([[-4.1,164.4,.01],[0,163.55,1.63],[4.1,164.4,.01]],"ffa7b5",1.1)
	pen([[0,161.8,.31],[-.33,159.1,.29]],dark)
	pen([[-6.3,159.6,.04],[-3.4,158.1,.36],[0,159.1,.41],[3.4,158.1,.36],[6.3,159.6,.04]],dark)
