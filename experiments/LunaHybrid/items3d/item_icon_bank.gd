extends RefCounted
## Exact author-approved painted atlas, isolated color masks for actual dose effects.
const Bank=preload("res://items3d/item_bank_3d.gd")
static var cached:Dictionary={}
static var masks:Dictionary={}
static func food_texture(id:String)->Texture2D:
 if not cached.has(id):cached[id]=load("res://items3d/approved-icons/"+id+".png")
 return cached[id]
static func dose_key(fam:String,tint:Color)->String:return "@dose/"+fam+"/"+tint.to_html(false)
static func texture(key:String)->Texture2D:
 if key in Bank.FOODS or key=="pollen":return food_texture(key)
 if key=="potion":key=dose_key("vital",Color(Bank.FAMILY_TONES.vital))
 if not key.begins_with("@dose/"):return null
 if cached.has(key):return cached[key]
 var p:=key.split("/");if p.size()!=3 or p[1] not in Bank.FAMILIES:return null
 var fam:=p[1];var tint:=Color(p[2]);var base:=Color(Bank.FAMILY_TONES[fam])
 var ref:=food_texture(fam)
 if tint.to_html(false)==base.to_html(false):return ref
 var im:Image=ref.get_image().duplicate()
 if im.is_compressed():im.decompress()
 im.convert(Image.FORMAT_RGBA8)
 if not masks.has(fam):
  var tex:Texture2D=load("res://items3d/approved-icons/"+fam+"-liquid.png");var mask:=tex.get_image()
  if mask.is_compressed():mask.decompress()
  var positions:=PackedInt32Array()
  for y in mask.get_height():
   for x in mask.get_width():
    if mask.get_pixel(x,y).r>.05:positions.append(y*mask.get_width()+x)
  masks[fam]=[mask,positions]
 var m:Image=masks[fam][0]
 for n in masks[fam][1]:
  var x:int=n%im.get_width();var y:int=n/im.get_width()
  var a:=im.get_pixel(x,y);var amount:=m.get_pixel(x,y).r
  var b:=Color.from_hsv(fposmod(tint.h+wrapf(a.h-base.h,-.5,.5),1.),clampf(tint.s*a.s/maxf(.05,base.s),0.,1.),clampf(tint.v*a.v/maxf(.05,base.v),0.,1.),a.a)
  im.set_pixel(x,y,a.lerp(b,amount))
 var result:=ImageTexture.create_from_image(im);cached[key]=result;return result
