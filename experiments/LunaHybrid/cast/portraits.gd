extends "res://cast/city.gd"
## Profiles from chin to crown: height, half-width, front and rear depth.
## Front and rear are independent so the jaw can slope towards the chin.
const PROFILES={
	"yuki":[[150,.2,13,12],[151,4,15,7],[155,11,18,0],[160,16.3,19.5,-8],[166,19.2,20.5,-14],[174,20.6,20.2,-17],[182,21,19,-18],[189,18,15,-16],[196,12,10,-10],[198,0,1,1]],
	"miya":[[149,.2,12,11],[150,5,15,5],[153,11,17,0],[159,17.2,19,-9],[166,20.3,20,-16],[174,21,20,-19],[184,21,18,-20],[193,15,12,-14],[198,0,0,0]],
	"leya":[[150,.2,12,11],[151,5,15,6],[155,12,18,-2],[161,17.8,20,-11],[166,19.7,20.4,-15],[175,20.8,19.6,-18],[184,20,17,-18],[192,15,12,-13],[197,0,1,1]],
	"oni":[[149,.2,11,10],[150,6,14,4],[153,13,17,-4],[159,19,19.7,-12],[166,21.5,20.3,-17],[175,22.2,20,-20],[183,22,18,-19],[192,17,14,-16],[198,0,0,0]],
	"ori":[[149,.2,11,10],[150,7,15,5],[153,15,19,-3],[159,21.7,22,-11],[166,23.5,23,-16],[178,23.8,20.8,-20],[187,22.8,18,-18],[194,20,14,-14],[199,13,9,-9],[201,0,1,1]],
	"toffi":[[148,.2,10,9],[149,6,15,4],[153,14,19,-4],[159,19.5,21,-11],[166,21,22,-16],[177,22,20,-19],[186,21,17,-17],[193,18,12,-13],[198,11,8,-9],[200,0,0,0]]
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

func expression():
	# Eye spacing, sclera, iris and upper lash differ by portrait.
	var eyes:Dictionary={
		"leya":[9.6,5.9,4.8,4.25,"44734f","a8da74"],
		"yuki":[9.35,5.25,5.75,3.64,"7c2438","ff7663"],
		"miya":[9.2,5.2,5.6,3.82,"353875","779afb"],
		"oni":[9.3,5.4,5.45,4.84,"163967","48c5ee"],
		"toffi":[9.15,6.3,6.72,5.18,"276246","77d587"],
		"ori":[10.4,4.4,5.75,4.25,"243c69","4baede"]}
	var e:Array=eyes[role]
	var x:float=e[0]
	var w:float=e[1]
	var h:float=e[2]
	var r:float=e[3]
	var animal:=role in ["ori","toffi"]
	for s in [-1,1]:
		mirror=s
		joint="Eyes"
		var slant:=.17 if role=="leya" else .05
		if role!="ori":
			patch(x,170,w,h,"fffdf4",.24,slant)
		patch(x-.32,170,r,h*.94,e[4],.46,slant)
		patch(x-.32,169.1,r*.97,h*.74,e[5],.69,slant)
		patch(x-.34,170.8,r*.76,h*.72,INK if role!="ori" else "233455",.94,slant)
		if role in ["oni","toffi"]:
			glint(x-.6*s,169.6,2.38,"ffed97" if role=="oni" else WHITE)
			patch(x+1.86*s,172.6,1.,1.,WHITE,1.42)
		else:
			patch(x-1.6*s,172.55,1.21,1.32,"ffffff",1.4)
			patch(x+.85*s,167.3,.55,.55,"fff2da",1.4)
		if role!="ori":
			pen([[x-w,170,.08],[x-.77*w,170+.68*h,.55],[x,170+h,.87],[x+.75*w,170+.81*h,.81],[x+w,171,.25]],INK,1.19)
			if role in ["yuki","leya","oni"]:
				pen([[x+w*.59,170+h*.84,.44],[x+w*.93,170+h*.66,.93],[x+w+2,170+h*.98,.02]],INK,1.18)
		joint="Head"
		var brow:=180. if animal or role=="miya" else 178.4
		pen([[x-4,brow,.13],[x,brow+1.8,.66],[x+4,brow+.65,.09]],dark)
		if not animal:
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
	if not animal:
		pen([[.06,165.7,.04],[-.66,164.3,.47],[.16,163.73,.08]],"b36560")
	match role:
		"miya":pen([[-2.2,160,.12],[0,160.48,.5],[2.2,160.18,.06]],dark)
		"yuki":pen([[-4.3,160.7,.09],[-1,159.9,.51],[2.1,160.25,.43],[4.4,161.7,.04]],dark)
		"oni":pen([[-1.5,161.1,.14],[.5,160.7,.74],[1.5,161.5,.18]],INK)
		"leya":pen([[-3,160.3,.05],[-1.2,161.1,.51],[0,160.3,.5],[1.4,161.1,.54],[3,160.5,.07]],dark)
		"ori":
			pen([[-3,165.8,.06],[0,165.,1.66],[3,165.8,.06]],"293653")
			pen([[0,165,.58],[0,161,.42]],"293653")
			for s in [-1,1]:
				mirror=s
				pen([[0,161,.45],[2.9,160.,.58],[5.3,161.7,.06]],"293653")
			mirror=1
		"toffi":
			for s in [-1,1]:
				mirror=s
				pen([[2.7,164.3,.18],[2.4,163.3,.56],[1.5,162.6,.15]],dark)
				pen([[3.5,159.6,.88],[4.,158.0,.01]],dark)
			mirror=1
			pen([[-7.,160.7,.05],[-3,159.1,.76],[1,158.95,.75],[6,160.,.62],[8,162,.02]],dark)
