extends Node2D
## Visual-only. The caller supplies phases, actual flight/contact and optional
## world-space target contour. Nothing here changes mana, thermal state or bodies.
enum Element { FIRE, ICE, BOLT, WIND }
const INK := Color("#4c2456")
const MAGENTA := Color("#d33f8c")
const ORANGE := Color("#ff8449")
const HONEY := Color("#ffd15f")
const WHITE_HOT := Color("#fff9d2")
const MINT := Color("#75ddbd")
const MILK := Color("#e8ffe9")
const ICE_DARK := Color("#5766ae")
const ICE_A := Color("#7ae8f0")
const ICE_B := Color("#8499f7")
const ICE_C := Color("#d4afff")
const BOLT_EDGE := Color("#8d52c9")
const BOLT_GOLD := Color("#ffdf51")
const SAMPLES := 28

var element: int
var start := Vector2.ZERO
var contact := Vector2.ZERO
var lane := Vector2.RIGHT
var charge := 0.0
var flight := 0.0
var impact := -1.0 # seconds since confirmed contact; negative during flight
var drawable := false
var hit := true
var target_outline := PackedVector2Array() # optional and already projected
var target_ground := Vector2.ZERO
var grass := PackedVector2Array() # prepared in scenes that have grass

func present(kind: int, from: Vector2, to: Vector2, windup: float,
		progress: float, impact_time: float, landed: bool = true) -> void:
	element = kind
	start = from
	contact = to
	lane = from.direction_to(to) if from.distance_to(to)>0.01 else Vector2.RIGHT
	charge = clampf(windup,0.,1.)
	flight = clampf(progress,0.,1.)
	impact = impact_time
	hit = landed
	drawable = true
	queue_redraw()

func clear() -> void:
	drawable = false
	queue_redraw()

func _draw() -> void:
	if not drawable:return
	var head := start.lerp(contact,flight)
	match element:
		Element.FIRE:_fire(head)
		Element.ICE:_ice(head)
		Element.BOLT:_electric(head)
		Element.WIND:_wind(head)

func _basis() -> Vector2:
	return Vector2(-lane.y,lane.x)

func _stroke(a: PackedVector2Array, col: Color, width: float) -> void:
	if a.size()>=2:draw_polyline(a,col,width,true)

func _poly(a: PackedVector2Array,col: Color) -> void:
	if a.size()>=3:draw_colored_polygon(a,col)

func _spark(p: Vector2, radius: float, col: Color, angle: float = 0.) -> void:
	if radius<0.7:return
	var a := PackedVector2Array()
	for i in 8:
		a.append(p + Vector2.from_angle(angle+PI*i/4.)*radius*(1. if i%2==0 else .30))
	_poly(a,col)

func _disc(p: Vector2,r: float,c: Color) -> void:
	if r>=0.5:draw_circle(p,r,c,true,-1,true)

func _ribbon(a: PackedVector2Array, sizes: PackedFloat32Array, col: Color) -> void:
	if a.size()<2:return
	var p := PackedVector2Array()
	var q := PackedVector2Array()
	for i in a.size():
		var tangent := a[maxi(0,i-1)].direction_to(a[mini(a.size()-1,i+1)])
		var normal := Vector2(-tangent.y,tangent.x)
		p.append(a[i]+normal*sizes[i])
		q.append(a[i]-normal*sizes[i])
	# Use a triangle strip rather than trying to triangulate a twisting outline.
	var tint := PackedColorArray([col])
	for i in range(1,p.size()):
		draw_primitive(PackedVector2Array([p[i-1],q[i-1],p[i]]),tint,PackedVector2Array())
		draw_primitive(PackedVector2Array([q[i-1],q[i],p[i]]),tint,PackedVector2Array())

func _fire(head: Vector2) -> void:
	if impact >= 0.0:
		if not hit:return
		var decay := maxf(0.,1.-impact/.48)
		if decay<=0.:return
		var pop := (1.-pow(1.-clampf(impact/.19,0.,1.),3.))*decay
		_disc(contact,20.*pop,Color(MAGENTA,.28*decay))
		_disc(contact,12.*pop,Color(ORANGE,.85*decay))
		_spark(contact,19.*pop,Color(WHITE_HOT,decay),.28)
		for j in 6:
			var d := Vector2.from_angle(-PI+float(j)*.58)
			var p := contact+d*(14.+float(j%3)*13.)*impact*5.
			_spark(p,(3.+float(j%3))*decay,Color(HONEY,decay),float(j))
		return
	if flight<=0.0:
		var points := PackedVector2Array()
		var thick := PackedFloat32Array()
		for i in 20:
			var u := float(i)/19.
			if u>charge:break
			points.append(start+lane*(40.*u-30.)+_basis()*(-34.*sin(PI*u)))
			thick.append(maxf(.5,11.*sin(u*PI)*charge))
		_ribbon(points,thick,Color(MAGENTA,.9))
		for i in thick.size():thick[i]*=.64
		_ribbon(points,thick,ORANGE)
		_spark(start,10.*charge,HONEY)
		return
	var reach := minf(194.,55.+156.*flight)
	for l in 3:
		var path := PackedVector2Array()
		var widths := PackedFloat32Array()
		for i in SAMPLES:
			var u := float(i)/float(SAMPLES-1)
			var k := float(l)-1.
			path.append(head-lane*(u*(reach-18.*absf(k)))+_basis()*(sin(u*TAU*(.86+.17*k)-flight*9.+k )*22.*u + k*u*24.))
			var thickness := 19. + 5.*sin(u*9.+flight*13.+k)
			widths.append(maxf(.6,pow(1.-u,.85)*thickness*(1. if l==1 else .58)))
		_ribbon(path,widths,[MAGENTA,ORANGE,MAGENTA.lightened(.13)][l])
		if l==1:
			for i in widths.size():widths[i]*=.55
			_ribbon(path,widths,HONEY)
	_disc(head,21.,Color(ORANGE,.20))
	_disc(head,14.4,ORANGE)
	_disc(head+lane*2.,13.5,HONEY)
	_disc(head+lane*4.,9.0,WHITE_HOT)
	_spark(head-lane*58.+_basis()*12.,4.,ORANGE,flight*7.)

func _diamond(p: Vector2, direction: Vector2, size: float) -> void:
	var n := Vector2(-direction.y,direction.x)
	var a := p+direction*size
	var b := p+n*size*.43
	var c := p-direction*size
	var d := p-n*size*.43
	_poly(PackedVector2Array([a,b,c,d]),ICE_DARK)
	_poly(PackedVector2Array([a.lerp(p,.12), b.lerp(p,.18),c.lerp(p,.12),d.lerp(p,.18)]),ICE_A)
	_poly(PackedVector2Array([a.lerp(p,.12),p,c.lerp(p,.12),d.lerp(p,.18)]),ICE_B)
	_stroke(PackedVector2Array([c.lerp(p,.30),p,a.lerp(p,.21)]),Color.WHITE,1.3)

func _crystal(p: Vector2, height: float, radius: float, angle: float, hue: int, alpha: float) -> void:
	if height<3.:return
	var axis := Vector2.UP.rotated(angle)
	var n := Vector2(-axis.y,axis.x)
	var tip := p+axis*height
	var crown := p+axis*height*.70
	var a := p-n*radius*.75
	var b := crown-n*radius
	var c := crown+n*radius
	var d := p+n*radius*.72
	var ridge := crown+n*radius*.13
	var bottom := p+n*radius*.10
	var glass: Color = [ICE_A,ICE_B,ICE_C][hue%3]
	var silhouette := PackedVector2Array([a,b,tip,c,d])
	_poly(silhouette,Color(glass,alpha))
	_poly(PackedVector2Array([a,b,tip,ridge,bottom]),Color(glass.lightened(.34),alpha))
	_poly(PackedVector2Array([bottom,ridge,tip,c,d]),Color(glass.darkened(.17),alpha))
	_poly(PackedVector2Array([b,tip,ridge]),Color("#eafaff",.86*alpha))
	var outlined := silhouette.duplicate()
	outlined.append(a)
	_stroke(outlined,Color(ICE_DARK,.93*alpha),2.6)
	_stroke(PackedVector2Array([bottom,ridge,tip]),Color("#e3ffff",.88*alpha),1.6)
	_stroke(PackedVector2Array([a.lerp(b,.40),a.lerp(b,.78)]),Color("#f8ffff",.85*alpha),2.0)

func _ice(head: Vector2) -> void:
	if flight<=0.0 and impact<0.0:
		_spark(start,11.*charge,ICE_A,PI*.25)
		return
	if impact<0.0:
		var trail := PackedVector2Array([head-lane*minf(65.,280.*flight),head-lane*18.,head])
		_stroke(trail,Color(ICE_A,.47),7.)
		_stroke(trail,Color("#e7ffff",.88),2.)
		_diamond(head,lane,13.)
		return
	if not hit:return
	var living := not target_outline.is_empty()
	var base := target_ground if living else contact
	var fade := 1.-smoothstep(.88,1.33,impact)
	if fade<=0.:return
	var growth := 1.-pow(1.-clampf(impact/.32,0.,1.),3.)
	var width := (64. if living else 53.)*growth
	draw_set_transform(base,0.,Vector2(1.,.34))
	draw_circle(Vector2.ZERO,width,Color(ICE_A,.43*fade),true,-1,true)
	draw_arc(Vector2.ZERO,width,0.,TAU,36,Color("#e4faff",.9*fade),3.0,true)
	draw_set_transform(Vector2.ZERO)
	if living and growth>.14:
		_poly(target_outline,Color(ICE_A,.25*fade*growth))
		var outline := target_outline.duplicate()
		outline.append(outline[0])
		_stroke(outline,Color("#c5f8ff",.85*fade*growth),3.)
	for j in [0,4,1,3,2,5,6]:
		var data: Array = [[-46.,-7.,46.,10.,-.54],[-34.,-4.,89.,15.,-.34],[0.,-13.,123.,20.,.11],[27.,-8.,91.,16.,.48],[47.,-2.,56.,10.,.79],[-22.,12.,44.,11.,-.56],[17.,13.,38.,9.,.48]][j]
		var phase := clampf((impact-.033*float(j%4))/.37,0.,1.)
		var g := 1.-pow(1.-phase,3.)
		var glaze := .62 if living and j in [2,3] else .95
		var sizing := .59 if living and j in [2,5,6] else 1.
		_crystal(base+Vector2(data[0],data[1])*growth,data[2]*g*sizing,data[3]*g,data[4],j,fade*glaze)
	for i in 4:
		var point := base+Vector2(-67.+i*43.,-96.+i%2*28.)*growth
		_spark(point,8.*sin(clampf((impact-.05*i)/.52,0.,1.)*PI)*fade,Color("#f1ffff",fade))

func _electric(head: Vector2) -> void:
	if impact<0.0 and flight<=0.0:
		_spark(start,11.*charge,BOLT_GOLD)
		return
	var tail := head - lane*minf(120.,start.distance_to(head))
	var fade := 1.-smoothstep(.0,.13,impact) if impact>=0.0 else 1.
	if fade>0.:
		var path := PackedVector2Array()
		for i in 9:
			var u := float(i)/8.
			var off := (1. if i%2==0 else -1.)*(7.+float((i*5)%4)*3.)
			path.append(tail.lerp(head,u)+_basis()*off*sin(PI*u)*minf(.95,start.distance_to(head)/88.))
		_stroke(path,Color(BOLT_EDGE,.17*fade),25.)
		_stroke(path,Color(BOLT_EDGE,fade),14.)
		_stroke(path,Color(BOLT_GOLD,fade),9.)
		_stroke(path,Color(WHITE_HOT,fade),4.4)
	if impact<0.0 or not hit:return
	var life := 1.-smoothstep(.20,.64,impact)
	if life<=0.:return
	_spark(contact,25.*pow(life,2.)*(1.-smoothstep(.0,.27,impact)),Color(BOLT_GOLD,life),.42)
	if target_outline.size()<3:return
	var outline := target_outline.duplicate()
	outline.append(outline[0])
	_stroke(outline,Color(BOLT_GOLD,.20*life),13.)
	_stroke(outline,Color(BOLT_GOLD,.90*life),4.)
	var along := fposmod(impact*2.7+.26,1.)*float(target_outline.size())
	var segment := floori(along)
	var point := outline[segment].lerp(outline[segment+1],fposmod(along,1.))
	_spark(point,6.*life,Color(WHITE_HOT,life),.31)

func _wind(head: Vector2) -> void:
	if flight<=0.0 and impact<0.0:
		_spark(start,8.*charge,MILK)
		draw_grass(contact,1.)
		return
	var life := 1.-smoothstep(.0,.40,impact) if impact>=0.0 else 1.
	if life>0.:
		var span := minf(192.,22.+start.distance_to(head))
		for strand in 2:
			var path := PackedVector2Array()
			var sizes := PackedFloat32Array()
			for i in SAMPLES:
				var u := float(i)/float(SAMPLES-1)
				var wave := sin(u*TAU*1.28 + flight*8.+strand*PI)
				path.append(head-lane*(u*span)+_basis()*wave*27.*sin(PI*u))
				sizes.append(maxf(.5,11.*pow(maxf(0.,sin(PI*u)),.85)*life))
			_ribbon(path,sizes,Color(MINT,.58*life))
			for i in sizes.size():sizes[i]*=.50
			_ribbon(path,sizes,Color(MILK,.88*life))
		for id in 3:
			var u := float(id)/3.
			var p := head-lane*(22.+u*120.)+_basis()*sin(flight*12.+u*7.)*19.
			var r := Vector2.from_angle(flight*5.+u*5.)
			var n := Vector2(-r.y,r.x)
			_poly(PackedVector2Array([p-r*8.,p-n*4.,p+r*10.,p+n*5.]),Color("#98c956",.91*life))
	draw_grass(head,impact)

func draw_grass(head: Vector2, elapsed: float) -> void:
	for i in grass.size():
		var p := grass[i]
		var falloff := exp(-pow((p-head).dot(lane)/79.,2.)) if elapsed<0. else exp(-pow((p-contact).dot(lane)/79.,2.))*(1.-smoothstep(.0,.48,elapsed))
		var scale_x := 1.+.35*sin(i*3.4)
		for j in 3:
			var s := float(j)-1.
			var root_pos := p+Vector2(s*5.,0.)
			var tip := root_pos+lane*24.*falloff+Vector2(s*7.,-23.*scale_x+9.*falloff)
			var mid := root_pos.lerp(tip,.57)+Vector2(2.,0.)
			_poly(PackedVector2Array([root_pos+Vector2(-3,0),mid+Vector2(-3,0),tip,mid+Vector2(3,1),root_pos+Vector2(3,0)]),
				[Color("#78a83a"),Color("#c0da55"),Color("#9ebb44")][j])
