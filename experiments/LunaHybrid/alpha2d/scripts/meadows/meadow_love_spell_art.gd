extends Node2D
## Pure presentation of the authored Love Spell. These are transient
## projectiles/particles, never registered fauna, damage or relation changes.
const HEART=preload("res://alpha2d/assets/meadows_slice/fx/love_spell/heart.png")
const CRITTERS:Array[Texture2D]=[
	preload("res://alpha2d/assets/meadows_slice/fx/love_spell/pig.webp"),
	preload("res://alpha2d/assets/meadows_slice/fx/love_spell/penguin.webp"),
	preload("res://alpha2d/assets/meadows_slice/fx/love_spell/hamster.webp"),
	preload("res://alpha2d/assets/meadows_slice/fx/love_spell/axolotl.webp"),
]
const HEART_COUNT:=12
const WIDTH:=70.
var critter:=Sprite2D.new()
var hearts:Array[Sprite2D]=[]
var variant:=-1

func _ready()->void:
	name="DrawnLoveSpell"
	critter.name="FlyingCritter"
	critter.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://alpha2d/assets/meadows_slice/fx/native_world_sampling.gdshader")
	critter.material=mat
	add_child(critter)
	for i in HEART_COUNT:
		var heart:=Sprite2D.new()
		heart.texture=HEART
		heart.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		heart.z_index=-1
		add_child(heart)
		hearts.append(heart)
	clear()

func clear()->void:
	critter.hide()
	for heart in hearts:heart.hide()
	hide()

func _heart(i:int,p:Vector2,width:float,alpha:float)->void:
	var h:=hearts[i]
	h.position=p
	h.scale=Vector2.ONE*width/float(HEART.get_width())
	h.modulate.a=clampf(alpha,0.,1.)
	h.visible=alpha>.015 and width>1.

func charge(point:Vector2,progress:float)->void:
	clear()
	show()
	var a:=clampf(progress,0.,1.)
	for i in 5:
		var t:=float(i)*TAU/5. + a*2.
		var size:=7.+5.*a
		_heart(i,point+Vector2.from_angle(t)*(7.+10.*a),size,a*.90)

func projectile(muzzle:Vector2,head:Vector2,heading:Vector2,age:float,which:int)->void:
	clear()
	var travel:=head-muzzle
	var axis:=heading.normalized() if not heading.is_zero_approx() else travel.normalized()
	if axis.is_zero_approx():axis=Vector2.RIGHT
	var forward:=travel.dot(axis)
	# The contact ray can begin behind the drawn wand tip, particularly
	# with oblique left/down aims. Do not display the creature on the
	# back side of the wand while the two presentations converge.
	if forward<=1.:return
	var growth:=smoothstep(0.,.062,age)
	var width:=WIDTH*maxf(.1,growth)
	variant=posmod(which,CRITTERS.size())
	var art:=CRITTERS[variant]
	critter.texture=art
	critter.flip_h=axis.x<-.05
	# The creature remains upright (no upside-down fox). A slight hop
	# gives a lively flying silhouette without deforming its drawn body.
	critter.rotation=clampf(axis.y*signf(axis.x)*.13,-.13,.13)+sin(age*22.)*.06
	var local_axis:=axis.rotated(-critter.rotation)
	var size:=art.get_size()
	var full_support:=absf(local_axis.x)*size.x+absf(local_axis.y)*size.y
	# The whole longitudinal silhouette must fit between muzzle and
	# true moving head. No stretched animal back through Luna's hand.
	var factor:=minf(width/maxf(size.x,size.y),forward/maxf(1.,full_support))
	critter.scale=Vector2.ONE*factor
	var extent:=full_support*factor*.5
	critter.position=head-axis*extent
	critter.modulate.a=1.
	critter.show()
	show()
	var side:=Vector2(-axis.y,axis.x)
	var span:=minf(maxf(0.,forward-extent*2.),112.)
	for i in 7:
		var u:=float(i+1)/8.
		var tail:=head-axis*(extent*2.+span*u)+side*sin(float(i)*2.1+age*7.)*(3.+8.*u)
		var size_px:=lerpf(12.,6.,u)
		if span>4.:_heart(i,tail,size_px,(1.-u)*smoothstep(0.,.04,age))

func impact(point:Vector2,seconds:float,heading:Vector2,blocked:=false)->void:
	clear()
	var p:=clampf(seconds/.55,0.,1.)
	if p>=1.:return
	show()
	var axis:=heading.normalized() if not heading.is_zero_approx() else Vector2.RIGHT
	var distance:=8.+52.*(1.-pow(1.-p,2.))
	for i in HEART_COUNT:
		var d:=Vector2.from_angle(TAU*float(i)/HEART_COUNT+.3)
		var pos:=point+d*distance*(.60+.40*float((i*3)%5)/4.)+Vector2(0.,-13.*p)
		var size:=lerpf(17.,8.,p)*(.70+.30*float(i%3)/2.)
		if blocked:
			# Hearts from a wall contact remain on its entry side.
			pos-=axis*maxf(0.,(pos-point).dot(axis)+size*.72)
		_heart(i,pos,size,(1.-smoothstep(.55,1.,p))*(.8+.2*sin(float(i)*3.2)))
