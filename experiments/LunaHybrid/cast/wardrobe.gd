extends "res://cast/portraits.gd"
## Sleeve rings trace the centre of a relaxed arm. At the top the centre
## moves inwards, so that the shoulder flows into the neck on both sides.
func sleeve_band(rows:Array,c:String,line:=.76):
	var start:=verts.size()
	var sections:=[]
	for row in rows:
		sections.append([row[0],row[2],row[2]*1.035])
	stack(0,0,sections,c,line,.62)
	for i in rows.size():
		var p:Array=rows[i]
		var offset:=point(Vector3(p[1],0,p[3]))
		for j in 24:
			verts[start+i*24+j]+=offset

func tailored_arms(c:String,trim:String):
	var knit:=role=="toffi"
	var puff:=role=="leya"
	var narrow:=role=="ori"
	var lab_coat:=role in ["miya","yuki"]
	var wrist:=21.4 if narrow else 24.7 if knit else 23.2
	var w:=7.4 if lab_coat else 8.25 if narrow else 10.4 if knit else 9.55
	var elbow:=wrist+1.35
	var shoulder:=wrist-2.8
	var end:=120. if puff else 94.
	for side in [-1,1]:
		mirror=side
		joint="Shoulder"+side_name()
		oval(wrist,89,4,5.25,7.65,5.45,tone,.62,.34,-.13)
		oval(wrist-3.55,89,7.65,2.4,4,2.25,tone,.33,.32,-.24)
		if puff:
			sleeve_band([[90,wrist,4.4,3.8],[101,wrist+.8,5.35,1.7],[112,elbow,4.86,0],[125,22,5.85,0]],tone)
			sleeve_band([[120,23,7,0],[123,23,9.3,0],[127,22.7,10.4,0],[131,22.3,10.55,0],[135,21.3,10,0],[138,20,8.75,0],[140.5,18.75,6.1,0],[142.2,17,3.5,0],[143,15,0,0]],c)
		else:
			var first:=[[94,wrist,.01,3],[94,wrist,w*.7,3],[97,wrist+.4,w*.85,2.7],[101,wrist+.9,w*1.03,1.9]]
			var middle:=[[101,wrist+.9,w*1.03,1.9],[106,elbow,w*1.065,.8],[111,elbow,w*.994,0]]
			var upper:=[[111,elbow,w*.994,0],[115,elbow-.25,w*.96,-.3],[120,elbow-.9,w*.95,-.2]]
			var cap:=[[120,elbow-.9,w*.95,-.2],[125,wrist-.4,w*.97,0],[130,shoulder+1.65,w*.97,.1]]
			var slope:=[[130,shoulder+1.65,w*.97,.1],[133,shoulder+.94,w*.93,.1],[136,shoulder-.28,w*.86,0],[138.5,shoulder-1.6,w*.73,0],[140.5,shoulder-3.4,w*.61,0],[142.4,shoulder-5,w*.38,0],[143.5,shoulder-7,0,0]]
			for section in [first,middle,upper,cap,slope]:
				sleeve_band(section,trim if knit and section in [middle,cap] else c)
		var cuff_x:=23. if puff else wrist
		var z:=0. if puff else 3.
		var r:=7.5 if puff else w*.76
		stack(cuff_x,z,[[end-2,0],[end-2,r*.89],[end-1,r],[end+2,r*1.045],[end+3,r*.93],[end+3,0]],c if knit else trim,.56)
	mirror=1

# Separate from the chibi residents' outfit. Leave room for the large print.
const CHEST=[[81,0],[82,20.5,15],[87,21,16],[91,22.8,17],[104,22.6,17],[128,20.5,15],[134,19,14.4],[139,16,13],[143,10,10],[143,0]]
func pullover(c:String,trim:String):
	joint="Coat"
	stack(0,0,CHEST,c,.78,.62,40)
	stack(0,0,[[81,0],[81,20.5,15],[82,21,15.3],[86,21.5,16.3],[87,21,16]],trim,.48)
	oval(0,134,-12,19,12,14,c,.76)
	oval(0,141,1,14,6.6,13,c,.35)
	for s in [-1,1]:
		mirror=s
		oval(7,139,3,12,5.6,12.5,c,.62,.7,-.31)
		stroke([[6,140,15],[7,135,15.8],[8,129,15.7]],trim,.7)
		oval(8,129,15.8,1.25,1.6,1.2,WHITE,0.)
		stroke([[15,91,13],[12,94,15],[10,98,16.2],[0,98,17.2]],trim,.56)
	mirror=1
	tailored_arms(c,trim)

func striped_knit():
	var orange:="ffa12e"
	var amber:="ffd177"
	tailored_arms(amber,orange)
	joint="Coat"
	stack(0,0,[[68,0],[68,23.5,19.5],[69,23.6,19.6],[75,23.7,19.8],[78,24,20.4],[79,24.5,20.55]],amber)
	stack(0,0,[[79,24.5,20.55],[82,25,20.45],[89,25,19.7]],orange)
	stack(0,0,[[89,25,19.7],[99,24.3,18.4]],amber)
	stack(0,0,[[99,24.3,18.4],[111,23,17.2]],orange)
	stack(0,0,[[111,23,17.2],[120,22,16.7]],amber)
	stack(0,0,[[120,22,16.7],[130,21,16]],orange)
	stack(0,0,[[130,21,16],[136,21,15],[140,19,14],[143,12,11],[143,0]],amber)
	stack(0,0,[[140,0],[140,13.8,13],[148,14.4,14],[149,0]],amber)
	for j in range(-3,4):
		var x:=float(j)*3.2
		var z:=13.6*sqrt(1.-x*x/196.)
		stroke([[x*.98,141,z],[x,147,z+.6]],"e79e48",.27)
	oval(8,126,15.6,5.4,5.4,1.8,WHITE,.38)
	oval(8,126,16.5,4.15,4.15,1.8,amber,0.)

func miya_plait():
	joint="Plait"
	# Route the braid from behind the ears, above the shoulder cap, then
	# in front of the lapel, clear of the arm's arc on forward strides.
	var path:=[[23,162,-6],[24,157,-1],[23,153,5],[21,149,10],[19,144.5,13],[17.7,139,14.4],[16,133,15],[15.4,127,15.4],[16.6,122,15.6],[18,117.7,15.8],[18.4,113.5,16]]
	var d:=1.
	for i in range(1,path.size()-1):
		var a:Array=path[i-1]
		var b:Array=path[i]
		var c:Array=path[i+1]
		var w:=4.42-i*.093
		tuft([[a[0]-d,a[1],a[2],w*.68],[b[0]+d,b[1],b[2],w],[c[0]-d,c[1],c[2],w*.64]],hair if d>0 else "6079ce",.48,.91)
		d=-d
	oval(18.4,114,16,3.8,1.65,3.8,"ef84bb",.56)
	tuft([[18.4,114,16,2],[18.6,110,16,3.24],[18,107,16,2.38],[16,105,16,.06]],hair)
	joint="Head"

func potion_pocket(side:int):
	# A round flask on one side and a tall reagent vial on the other.
	var flask:=side<0
	var liquid:="26bce3" if flask else "f58860"
	var ink:="433e79"
	var x:=10.35
	var y:=111. if flask else 114.
	# Glass lip, neck, stopper and its tiny highlight.
	stack(x,14,[[102,2.4],[y+2,2.4],[y+2.6,2.9],[y+4,2.9],[y+4,0]],"d5f8ff",.6)
	stack(x,14,[[y+4,1.74],[y+6.15,2.1],[y+6.45,0]],"b56b58",.5)
	stroke([[x-1,y+4.4,15.7],[x-1,y+5.9,15.7]],"ffd69a",.35)
	if flask:
		oval(x,105.5,14,5.05,5.45,3.8,"c1e6ff",.67)
		oval(x,104,15.6,4.48,3.8,2.88,liquid,0.,.32)
		oval(x,107,17,3.85,.85,1.46,"7eefff",0.)
	else:
		stack(x,14,[[102,2.65],[108,2.65],[111,2.6]],"baddef",.43)
		oval(x,106.7,16,2.1,4.15,1.22,liquid,0.,.25)
		oval(x,110,16.3,2,.61,1,"ffd073",0.)
		for i in 3:stroke([[x+.85,105+i*2,17.2],[x+1.94,105+i*2,17]],ink,.23)
	stroke([[x-1.29,108,17.3],[x-1.3,110,17],[x-1.2,y+2,16.2]],"ffffff",.39)
	oval(x+1.2,106.6,18.48,.57,.57,.3,WHITE,0.)
	# Curved patch pocket obscures the bottom of the flask.
	oval(x,98,15,6.84,7.36,4.15,"e3e3ff",.63,.32)
	stroke([[4.6,103.3,17.6],[10.8,102.2,19.05],[16.4,103.7,16.45]],ink,.56)
	stroke([[5.1,101.9,17.7],[10.8,100.8,19.2],[16.1,102.2,16.9]],"b5b3e4",.45)
	stroke([[5.5,102,17.15],[5.9,96,17.85],[10.5,92,17.2],[15.4,95,17.4],[16.36,102,16.5]],"7976b5",.37)
	oval(x,98,19.2,1.15,1.17,.44,"8871cb",.25)

# Rigid knee and ankle pivots share the existing walking skeleton. A thin
# unshaded ice-blue core, cyan rim and dark housing read even at game scale.
func android_legs():
	for side in [-1,1]:
		mirror=side
		var knee:=KNEE*100.
		var ankle:=ANKLE*100.
		joint="Thigh"+side_name()
		stack(12,0,[[60,0],[60,5.65],[61,6.38],[67,7.1],[76,8.3],[89,7],[92,0]],tone,.7,.42)
		joint="Shin"+side_name()
		stack(12,0,[[22,0],[22,4.9],[24,5.2],[36,6.78],[42,7],[48,6.54],[52.7,5.84],[53.7,5.25],[53.7,0]],tone,.7,.42)
		for y in [knee,ankle]:
			var r:=6.56 if y==knee else 5.36
			oval(12,y,0,r,r,r,"436a9e",.56,.34)
			for k in [-1,1]:
				var h:float=y+2.85*k
				var w:=r*.941
				stack(12,0,[[h-1,w-.28],[h-.51,w+.21],[h+.51,w+.21],[h+1,w-.28]],"49d6ff",0.,.03)
				stack(12,0,[[h-.37,w+.29],[h+.37,w+.29]],"d2ffff",0.,0.)
			oval(12+r*.86,y,0,1.36,r*.74,r*.74,"294e80",.37)
			oval(12+r*.86+1.,y,0,.81,r*.57,r*.57,"7befff",0.,0.)
			oval(12+r*.86+1.53,y,0,.44,r*.38,r*.38,"4a80bb",0.,.13)
			oval(12+r*.86+1.94,y,0,.18,r*.16,r*.16,"c8ffff",0.,0.)
	mirror=1
