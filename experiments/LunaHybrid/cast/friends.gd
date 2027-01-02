extends "res://cast/city.gd"

const FRIENDS=["ori","miya","yuki","oni","toffi","leya"]
func friend_model():
	match role:
		"ori":ori()
		"miya","yuki":lab()
		"oni":oni()
		"toffi":toffi()
		"leya":leya()

func lab():
	var miya:=role=="miya"
	hair="6962ce" if miya else "ed126a"
	dark="3c307f" if miya else "861544"
	iris="458bd7" if miya else "c92661"
	var jacket:="fcf9ff"
	shoes("e9e9fc" if miya else WHITE,"5958ad" if miya else "d72062",WHITE,9.5 if miya else 7.)
	joint="Coat"
	stack(0,0,[[68,0],[68,25,20],[70,25,20],[96,20,15],[110,18,14],[134,20,14],[141,16,11],[144,0]],jacket)
	arms(jacket,"ddd9f0" if miya else "fb9dbc",7.6)
	joint="Coat"
	stroke([[0,69,20.3],[0,96,15.4],[0,111,14.4],[0,140,14.2]],dark if miya else hair,.55 if miya else 1.4)
	for i in 4:oval(-4,83+i*11,18.5 if i==0 else 15.9 if i<2 else 14.3,1.3,1.3,1.2,dark,0.)
	for s in [-1,1]:
		mirror=s
		stroke([[7,143,12],[15,137,10],[11,134,13],[15,131,11],[10,126,13],[3,119,14.6]],dark,.86)
		if miya:
			oval(13,100,12,6,6,2,"e6e2fc",.53)
			stroke([[8,105,14.2],[15,105,13],[17,105,12]],dark,.67)
			for i in 2:stroke([[10+i*4,106,14-i],[10+i*4,113-i*2,13-i]],["1ecbde","ffa151"][i],1.2)
		else:
			joint="Thigh"+side_name()
			stroke([[12,15,7],[12,37,7.3],[12,56,6.8],[12,67,7.6]],hair,1.4)
			joint="Coat"
	mirror=1
	if not miya:
		oval(0,128,15,6,6,2,hair,.45)
		oval(0,128,17,3.8,3.8,1,WHITE,0.)
	head_base()
	crown(hair)
	if miya:
		stroke([[1,205,1],[5,220,1],[18,221,1],[20,213,1],[15,214,1]],dark,1.1)
		tuft([[1,205,9,3],[0,198,23,10],[1,188,28,8],[4,178,28,.2]],hair)
		for s in [-1,1]:
			mirror=s
			for i in 3:
				tuft([[4+i*5,204-i*6,7,5],[14+i*4,197-i*6,18-i*5,9],[23+i*3,187-i*7,18-i*6,7],[34+i*2,185-i*8,12-i*5,.2]],hair)
			for i in 7:
				var x:=float(25+i*.85)
				oval(x+(-1 if i%2 else 1),158-i*7,-7+i*2,5.55,7.4,6,hair if i%2==0 else "827ce3",.62,.65,(-.64 if i%2 else .64))
			oval(30,112,6,6,3,6,"df65b2")
			tuft([[30,112,6,3],[32,106,7,6],[31,99,10,4],[27,97,9,.1]],hair)
	else:
		for i in 7:
			var x:=float((i-3)*7.5)
			var z:=-27.+x*x*.024
			tuft([[x*.69,193,z+8,6],[x,167,z,10.5],[x*1.21,132,z-4,9],[x*1.27,105+absf(x)*.68,z-5,6],[x*1.19,93+absf(x)*.61,z-4,.1]],hair,.25)
		tuft([[16,202,9,7],[4,197,23,13],[-12,190,24,11],[-26,186,16,6],[-33,190,10,.1]],hair,.68)
		tuft([[2,201,3,4],[10,214,3,5],[7,221,3,3],[0,225,2,.1]],hair)
	mirror=1
	face(false,miya)

func leya():
	hair="96442d"
	dark="572139"
	shoes(tone,"506337","473036",7.)
	for s in [-1,1]:
		mirror=s
		joint="Thigh"+side_name()
		stack(12,0,[[15,7.4],[39,7.4],[44,7.8],[45,7]],"91ae64",.6)
	mirror=1
	joint="Coat"
	stack(0,0,[[56,0],[56,34,32],[58,34,32],[77,29,25],[83,27,23],[110,18,14],[134,21,15],[141,14,10],[142,0]],"91b65f")
	stack(0,0,[[105,19,15],[111,19,14.7]],"617f3f",.32)
	for i in 14:
		var a:=TAU*i/14.
		tuft([[34*cos(a),57,32*sin(a),.5],[28*cos(a),80,24.5*sin(a),.7],[19*cos(a),103,16*sin(a),.05]],"769d50",0.)
	arms("a4c774","638546",10.7,true)
	joint="Spine"
	oval(0,143,6,12,10,9,tone)
	sweep([[2,142,16,.1],[-2,141,16,1.7],[-3,137,16,2.1],[0,135,16,1.5],[4,137,16,.1]],"ffcb55")
	head_base()
	crown(hair)
	fringe(hair)
	for i in 7:
		var x:=float((i-3)*8)
		var z:=-27.+x*x*.026
		var b:=5.*cos(i*2.7)
		tuft([[x,192,z+9,6],[x,166,z,11],[x+b,148,z-3,10],[x-b,130,z-3,11],[x+b,109,z-1,9],[x,99+absf(x)*.42,z,5],[x-b,101+absf(x)*.42,z,.1]],hair)
	for s in [-1,1]:
		mirror=s
		tuft([[25,165,5,6],[32,168,4,7],[46,180,4,.1]],tone,.76,.53)
		tuft([[29,166,9,1],[33,169,8,3],[41,176,6,.1]],"e68b73",0.,.34)
		tuft([[24,188,7,5],[27,162,9,6],[22,148,13,5],[26,136,18,4],[22,132,19,.1]],hair,.68)
	mirror=1
	face()

func oni():
	tone="ffc3a9"
	hair="1454ce"
	iris="4287e7"
	shoes(tone,tone,tone,7.,true)
	for s in [-1,1]:
		mirror=s
		joint="Thigh"+side_name()
		stack(12,0,[[72,0],[72,11.3,12],[82,11.3,12],[87,9,10],[88,0]],"60cfff")
	mirror=1
	hoodie("2382f9","0848b3")
	joint="Coat"
	oval(-1,114,17,8,4,1,"7ff4ff",.36)
	stroke([[4,113,17],[8,114,16],[10,118,15]],"7ff4ff",1.3)
	oval(-5,115,18,1,1,.6,INK,0.)
	head_base()
	crown(hair)
	for i in 11:
		var a:=TAU*i/11
		var x:=29.*cos(a)
		var z:=25.*sin(a)-4.
		tuft([[x*.49,198,z*.52,6],[x,190,z,11],[1.23*x,182,z*1.15,8],[1.4*x,186,z*1.17,.1]],"1774ee")
		if i in [0,5,6,10]:
			var sign_x:=signf(x)
			tuft([[x,179,z,6],[x+5*sign_x,171,z,8],[x+14*sign_x,169,z,5],[x+19*sign_x,176,z,.1]],"165cd0")
		if z<11:
			tuft([[x*.7,184,z,7],[x,172,z,12],[1.24*x,164,z,8],[1.51*x,168,z,.1]],hair,.71)
		oval(x*.68,202,z*.74,11,9,11,"03c8ff",.29)
	for s in [-1,1]:
		mirror=s
		tuft([[12,197,20,7],[19,190,21,8],[16,182,24,5],[11,184,26,.1]],"0d68e3")
	mirror=1
	tuft([[-9,198,19,7],[1,191,26,8],[3,183,28,5],[-3,180,28,3],[-4,184,28,.1]],hair)
	tuft([[2,205,3,7],[-4,215,4,5],[-1,221,4,3],[5,223,4,.1]],"0dd9ff")
	face()

func toffi():
	tone="fff1df"
	iris="29924a"
	shoes(tone,tone,tone,8.,true)
	var orange:="ff7b13"
	var amber:="ffb121"
	# Striping is cut into the same sleeve surface, so it cannot flicker.
	for s in [-1,1]:
		mirror=s
		joint="Shoulder"+side_name()
		oval(23.5,90,2,6,8,6,tone,.62,.34)
		oval(20,90,6,2.8,4,2.6,tone,.33,.32)
		stack(23,1,[[92,0],[92,7.4],[96,8.1],[99,10.4],[101,10.6]],amber,.74)
		stack(23,1,[[101,10.6],[108,10.5],[111,10.35]],orange,.74)
		stack(23,1,[[111,10.35],[115,10.2],[120,10.1]],amber,.74)
		stack(23,1,[[120,10.1],[125,9.85],[130,9.7]],orange,.74)
		stack(23,1,[[130,9.7],[135,9.6],[139,8.8]],amber,.74)
		stack(23,1,[[139,8.8],[142,6.8],[144,0]],orange,.74)
	mirror=1
	joint="Coat"
	stack(0,0,[[81,0],[82,24,18],[89,25,18]],amber)
	stack(0,0,[[89,25,18],[99,24.3,17.8]],orange)
	stack(0,0,[[99,24.3,17.8],[109,23.5,17.4]],amber)
	stack(0,0,[[109,23.5,17.4],[119,22,17]],orange)
	stack(0,0,[[119,22,17],[129,21,16]],amber)
	stack(0,0,[[129,21,16],[138,19,15],[142,0]],orange)
	stack(0,0,[[137,0],[137,17,16],[147,16,15],[149,0]],amber)
	oval(10,130,16,6,6,2,WHITE,.38)
	oval(10,130,17,4.7,4.7,2,amber,0.)
	head_base()
	for s in [-1,1]:
		mirror=s
		tuft([[20,192,1,6],[29,181,4,9],[34,154,3,11],[33,144,6,7],[30,141,6,.1]],"ffe8da",.78)
		tuft([[18,188,4,7],[21,197,3,4],[25,202,3,.1]],tone)
	mirror=1
	tuft([[-12,192,16,5],[1,201,14,8],[-1,208,9,5],[-10,213,8,.1]],tone)
	tuft([[-9,199,13,6],[1,195,21,7],[-5,187,25,5],[-1,183,25,.1]],tone)
	face()
	oval(0,165,26.8,2.6,1.45,1.2,INK,0.)

func ori():
	tone="fcf7ff"
	iris="32b6f4"
	shoes("f1edfd","ab8acb",WHITE,7.8)
	for s in [-1,1]:
		mirror=s
		joint="Thigh"+side_name()
		oval(12,57,7,5,6,1.8,"8ad9ff",.4)
	mirror=1
	hoodie(tone,"c4a4e7")
	joint="Pelvis"
	tuft([[0,89,-10,5],[0,81,-29,14],[0,79,-47,16],[0,82,-57,12]],tone,.8,.93)
	tuft([[0,80,-53,13],[0,86,-64,10],[0,98,-71,.2]],"7ed9ff",.65,.91)
	joint="Coat"
	oval(0,114,17,7,7,1,"48ccff",.18)
	stroke([[3,119,18],[-3,117,18],[2,112,18],[-2,110,18]],"d5fa59",1.35)
	head_base()
	for s in [-1,1]:
		mirror=s
		tuft([[16,188,0,8],[23,205,0,12],[29,224,-2,7],[32,238,-3,.1]],tone,.91)
		tuft([[20,194,7,5],[24,206,7,7],[30,229,1,.2]],"78d9ff",.33,.5)
		for j in 3:
			tuft([[26,192+j*5,-1,4],[34,193+j*6,-2,5],[41,200+j*6,-2,.1]],tone)
			tuft([[19,160+j*4,6,5],[28,155+j*6,6,6],[40,156+j*7,4,.1]],"79d8ff" if j==1 else tone)
	mirror=1
	tuft([[5,195,16,7],[-5,199,14,8],[-7,206,8,6],[0,212,7,.1]],tone)
	face()
	oval(0,165,26.6,2.6,1.55,1.25,INK,0.)
	oval(0,160,24.8,4,3.3,1.6,INK,0.)
	oval(0,159,26,2.65,1.7,.58,"fd8092",0.)
