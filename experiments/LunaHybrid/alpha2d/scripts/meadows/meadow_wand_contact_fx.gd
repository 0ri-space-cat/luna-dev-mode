extends Node2D
## Subtle physical feedback from the aimed second wand. No progress bar,
## no text, and no effect outside a genuine hold or one successful upgrade.
var charging:=false
var charge_age:=0.0
var strength:=0.0
var burst_remaining:=0.0
const BURST:=.48
func _ready()->void:
	z_index=6
	hide()
func charge(point:Vector2,elapsed:float,duration:float)->void:
	position=point
	charging=true
	charge_age=elapsed
	strength=smoothstep(.15,maxf(.16,duration),elapsed)
	burst_remaining=0.0
	show()
	queue_redraw()
func cancel_charge()->void:
	charging=false
	charge_age=0.0
	strength=0.0
	if burst_remaining<=0.0:hide()
	queue_redraw()
func succeed(point:Vector2)->void:
	position=point
	charging=false
	charge_age=0.0
	strength=0.0
	burst_remaining=BURST
	show()
	queue_redraw()
func _process(dt:float)->void:
	if burst_remaining<=0.0:return
	burst_remaining=maxf(0.0,burst_remaining-dt)
	if burst_remaining<=0.0 and not charging:hide()
	queue_redraw()
func _spark(p:Vector2,r:float,a:float)->void:
	var tint:=Color(.88,.77,1.0,a)
	draw_line(p-Vector2(r,0),p+Vector2(r,0),tint,1.4,true)
	draw_line(p-Vector2(0,r*1.25),p+Vector2(0,r*1.25),tint,1.4,true)
	draw_circle(p,1.0,Color(1.0,.95,.86,a),true,-1.0,true)
func _draw()->void:
	if charging:
		var pulse:=.65+.35*sin(charge_age*7.0)
		for i in 4:
			var angle:=charge_age*(.8+float(i)*.08)+TAU*i/4.0
			var radius:=15.0+4.0*sin(charge_age*3.1+float(i))
			var p:=Vector2.from_angle(angle)*radius
			_spark(p,1.1+strength*2.0,(.12+strength*.52)*pulse)
		for i in 3:
			draw_circle(Vector2.ZERO,9+float(i)*5,Color(.64,.42,.98,(.02+strength*.045)*(1.0-float(i)*.22)),true,-1.0,true)
	if burst_remaining>0.0:
		var t:=1.0-burst_remaining/BURST
		var fade:=pow(1.0-t,1.65)
		for i in 8:
			var p:=Vector2.from_angle(TAU*float(i)/8.0+.19)*lerpf(8.0,32.0,t)
			_spark(p,lerpf(3.2,.7,t),fade*.88)
		for i in 3:draw_circle(Vector2.ZERO,7+float(i)*6,Color(.77,.57,1.0,fade*.11*(1.0-float(i)*.25)),true,-1.0,true)
