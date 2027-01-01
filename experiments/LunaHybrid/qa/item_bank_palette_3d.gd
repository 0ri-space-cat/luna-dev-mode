extends SceneTree
const Bank=preload("res://items3d/item_bank_3d.gd")
const Icons=preload("res://items3d/item_icon_bank.gd")
const Recipes=preload("res://mechanics/alchemy_recipes_3d.gd")
func _initialize():
 var out:=OS.get_environment("LUNA_ITEM_BANK_PALETTE");assert(not out.is_empty());DirAccess.make_dir_recursive_absolute(out)
 var rows:Array=[]
 for id in Recipes.LIVE:
  var effects:=Recipes.effects(id);var fam:=Bank.family(effects);var color:=Bank.visual_tint(effects,Color.WHITE)
  var tex:=Icons.texture(Icons.dose_key(fam,color));assert(tex!=null and tex.get_width()==256)
  assert(tex.get_image().save_png(out.path_join(id+".png"))==OK)
  rows.append({"recipe":id,"name":Recipes.NAMES[id],"family":fam,"color":color.to_html(false)})
 for fam in Bank.FAMILIES:
  var base:=Icons.texture(Icons.dose_key(fam,Color(Bank.FAMILY_TONES[fam]))).get_image()
  var source:=Image.load_from_file("res://items3d/approved-icons/"+fam+".png")
  assert(base.get_pixel(128,184).is_equal_approx(source.get_pixel(128,184)),"base texture was mutated")
 var f:=FileAccess.open(out.path_join("palette.json"),FileAccess.WRITE);f.store_string(JSON.stringify(rows," ",false));f.close()
 print("PASS 40 actual runtime potion icons exported");quit()
