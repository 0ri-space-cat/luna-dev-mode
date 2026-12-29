extends Node2D
## Painted neutral mist in a steady upward flow. Entirely behind Luna's
## existing art, not another copy of or a shader overlay on her silhouette.
const ART:Array[Texture2D]=[
	preload("res://assets/meadows_slice/fx/wand_stance_mist/mist-0.webp"),
	preload("res://assets/meadows_slice/fx/wand_stance_mist/mist-1.webp"),
	preload("res://assets/meadows_slice/fx/wand_stance_mist/mist-2.webp"),
	preload("res://assets/meadows_slice/fx/wand_stance_mist/mist-3.webp"),
]
const COUNT:=14
const FLOW_SECONDS:=1.65
var particles:Array[Sprite2D]=[]
var phase:=0.0
var strength:=0.0
var current_tint:=Color.WHITE

func _ready()->void:
	name="MagicStanceHaze"
	z_index=-1
	for i in COUNT:
		var cel:=Sprite2D.new()
		cel.name="PaintedRisingMist%d"%i
		cel.texture=ART[i%ART.size()]
		cel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		cel.hide()
		add_child(cel)
		particles.append(cel)
	hide()

func present(active:bool,tint:Color,dt:float,body_height:float,feet:Vector2,sprite_z:int,body_visible:bool)->void:
	var time:=maxf(0.,dt)
	strength=move_toward(strength,1. if active and body_visible else 0.,time*(7. if active else 4.5))
	visible=strength>.005 and body_visible
	if not visible:
		phase=0.
		for cel in particles:cel.hide()
		return
	current_tint=tint
	# All puffs are siblings behind the current body sprite. The body
	# never changes color, material, z-index, or authored cel.
	z_index=sprite_z-1
	phase=fposmod(phase+time/FLOW_SECONDS,1.)
	var height:=maxf(8.,body_height)
	for i in particles.size():
		var p:=particles[i]
		var u:=fposmod(phase+float(i)/float(COUNT),1.)
		var lane:float=(-1. if i%2==0 else 1.)
		var curl:=sin(u*TAU*1.1+float(i)*2.39996)
		var drift:=lane*height*(.18+.10*u)+curl*height*.045
		# Average center advances linearly from feet to above hat. The
		# transparent ribbon's edge feathers away; opacity doesn't pulse.
		p.position=feet+Vector2(drift,-height*(.06+1.06*u))
		var length:=height*lerpf(.43,.64,u)
		var width:=length/float(p.texture.get_height())
		p.scale=Vector2(width*(.86+.25*u),width)
		p.rotation=curl*.12
		p.flip_h=i%2==1
		var fade:=smoothstep(0.,.12,u)*(1.-smoothstep(.72,1.,u))
		var color:=tint.lerp(Color.WHITE,.11 if i%3==0 else .03)
		p.modulate=Color(color.r,color.g,color.b,fade*strength*.39)
		p.visible=fade>.004
