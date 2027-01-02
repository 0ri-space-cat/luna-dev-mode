extends "res://cast/sculpt.gd"
# Skin, hair, coat, trim, trousers, shoes.
const CITY={
	"headphones":["ffd3b4","6791d9","b18af6","7148c0","524597","68bedf"],
	"ponytail":["be7955","8b3c70","ff86bc","c23e7d","604488","ff649a"],
	"courier":["f5bc94","384778","7dcafa","5064ad","344481","548bdf"],
	"beanie":["894e38","392445","ff796d","c33953","68435b","e66555"],
	"reader":["f4c4a4","c26050","ffb18e","b45689","8466ba","82518e"]
}

func citizen():
	var p:Array=CITY[role]
	tone=p[0]
	hair=p[1]
	shoes(p[4],p[5],WHITE,10.)
	hoodie(p[2],p[3])
	joint="Coat"
	if role in ["reader","courier"]:
		stroke([[0,86,16.9],[0,105,17.4],[0,125,16],[0,138,15]],p[3],1.)
		oval(0,128,17,1.3,2.4,1,WHITE if role=="courier" else "f6bd63",.2)
	if role in ["headphones","ponytail","courier"]:
		var bag:String="39467a" if role=="courier" else p[4]
		var accent:String="86cffa" if role=="courier" else p[2]
		stack(0,-21,[[87,0],[89,13,7],[94,18,11],[120,18,11],[128,14,9],[130,0]],bag,.8)
		oval(0,100,-31,13,8,3,accent,.65)
		stroke([[-11,104,-33],[0,105,-34],[11,104,-33]],bag,.8)
		for s in [-1,1]:
			mirror=s
			sweep([[11,113,-22],[16,142,0],[14,132,13],[15,114,13],[20,96,7],[17,93,-16]],bag,2.3,.28)
		mirror=1
	head_base()
	crown(hair)
	match role:
		"ponytail":
			fringe(hair)
			oval(0,191,-31,12,11,8,p[3])
			tuft([[1,191,-31,8],[-1,190,-44,16],[-6,174,-49,17],[-1,161,-50,13],[6,154,-49,.2]],hair,.8,.93)
		"beanie":
			for i in 7:oval(7*(i-3),182,21-abs(i-3)*2,7.3,8.2,6,hair,.34)
			stack(0,-2,[[183,35,34],[191,36,35],[202,34,33],[208,31,30],[214,25,24],[218,18,17],[220,11,10],[221,0]],"ffae83")
			stack(0,-1,[[182,35,35],[183,37,36],[191,37,36],[193,35,34]],"ffd1aa",.73)
			oval(17,188,31,5,4,2,"fff2da",.3)
		"reader":
			fringe(hair)
			for s in [-1,1]:
				mirror=s
				tuft([[21,193,-4,9],[26,177,-8,12],[26,159,-9,10],[22,148,-6,3]],hair)
			mirror=1
			joint="Coat"
			for i in 3:oval(0,141-i*3,0,26,6,20,"b06cdb",.36)
			oval(11,121,15,5,17,3,"b06cdb",.61,.62,.18)
		_:
			for i in 4:
				var x:=float(i*11-18)
				var z:=(21. if role=="courier" else 27.)-x*x*.012
				tuft([[x+7,200,12,6],[x+5,192,z,10],[x,184,z,7],[x-8,177+i%2*4,z-1,.2]],hair)
			if role=="courier":
				stack(0,0,[[186,34,35],[190,35,36],[197,34,35],[202,32,33],[207,29,30],[212,24,25],[216,17,18],[218,12,12],[219,0]],p[3])
				oval(0,187,30,31,3,20,p[3],.65)
				oval(0,200,34,5,5,1.5,p[2],.24)
	if role in ["headphones","ponytail"]:
		var shell:String="d6f8ff" if role=="headphones" else "fff4e3"
		sweep([[-32,172,1],[-32,193,1],[-21,208,1],[0,214,1],[21,208,1],[32,193,1],[32,172,1]],p[3],3.7,.67)
		for s in [-1,1]:
			mirror=s
			oval(32,170,1,7,13,12,p[3],.8)
			oval(36,170,1,6,11,10,shell,.61)
			oval(41,170,1,2,6,6,p[2],.36)
		mirror=1
	face(true,role=="reader")
