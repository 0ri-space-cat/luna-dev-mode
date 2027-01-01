extends RefCounted
## Pure, local presentation. No world Entity, profile, ability, or care state.
const SHADER=preload("res://alpha2d/assets/meadows_slice/fx/rift_ui_portrait.gdshader")
const GLYPHS:="01!?#%&@/[]<>+=*"
var rng:=RandomNumberGenerator.new()
var age:=0.
var delay:=0.
var index:=-1
var cel:=-1
var material:ShaderMaterial

func _init()->void:
	rng.randomize()
	material=ShaderMaterial.new()
	material.shader=SHADER

func reset()->void:
	age=0.
	delay=0.
	index=-1
	cel=-1

func tick(dt:float,count:int)->bool:
	age+=maxf(0.,dt)
	var step:=floori(age*15.)%12
	if step!=cel:
		cel=step
		material.set_shader_parameter("cel",cel)
	delay-=maxf(0.,dt)
	if delay>0.:return false
	delay=rng.randf_range(.19,.31)
	if count>1:index=(maxi(0,index)+rng.randi_range(1,count-1))%count
	elif count==1:index=0
	else:index=-1
	return true

func scrub(value:String)->String:
	var result:=""
	for letter:String in value:
		if letter in [" ","\n","\t"]:result+=letter
		else:result+=GLYPHS[rng.randi_range(0,GLYPHS.length()-1)] if rng.randf()<.76 else letter
	return result

func jitter()->Vector2:
	var jumps:Array[Vector2]=[Vector2.ZERO,Vector2(-4,1),Vector2(3,-2),Vector2(-2,3),Vector2.ZERO,Vector2(4,0),Vector2(-3,-2),Vector2.ZERO,Vector2(2,2),Vector2(-4,0),Vector2(3,1),Vector2.ZERO]
	return jumps[clampi(cel,0,jumps.size()-1)]
