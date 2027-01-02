extends RefCounted
## Physical Lake birth provenance is independent of the lab and printer.
## Existing native identity is required to cross an in-memory birth.
const MAX_SERIAL:=1000000
const FOODS:=["DONUT","PIZZA","SUSHI","CUPCAKE","CAKE","BURGER"]
const Stable=preload("res://mechanics/temporal_luna_motion_3d.gd")
const Remote=preload("res://mechanics/remote_printer_state_3d.gd")
const Dose=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const Recipes=preload("res://mechanics/alchemy_recipes_3d.gd")
static func id_for(form:String,n:int)->String:return "%s_LAKE_COPY_%d"%[form,n]
static func receipt(id:String,ledger:Dictionary)->Dictionary:
 var rows:Array=ledger.get("copies",[])
 var digits:=id.get_slice("_LAKE_COPY_",1)
 if not digits.is_valid_int():return {}
 var n:=digits.to_int()
 if n<=0 or n>rows.size() or str(n)!=digits:return {}
 var row:Variant=rows[n-1]
 return row if row is Dictionary and id==id_for(str(row.get("form","")),n) else {}
static func root_form(id:String,ledger:Dictionary,remote:Dictionary,alchemy:Dictionary)->String:
 if id in FOODS:return id
 if id=="HEALTH_POTION":return "VIAL"
 if id.begins_with("BREWED_VIAL_"):
  var suffix:=id.trim_prefix("BREWED_VIAL_")
  if suffix.is_valid_int() and suffix.to_int()>0 and suffix.to_int()<=int(alchemy.get("serial",0)) and suffix==str(suffix.to_int()):return "VIAL"
 var printed:=Remote.kind_for(id,remote)
 if not printed.is_empty():return "DONUT" if printed==Remote.DONUT else "VIAL"
 return str(receipt(id,ledger).get("form",""))
static func valid(ledger:Variant,remote:Dictionary,alchemy:Dictionary)->bool:
 if not ledger is Dictionary:return false
 if ledger.is_empty():return true
 if ledger.size()!=1 or not ledger.get("copies") is Array or ledger.copies.is_empty() or ledger.copies.size()>MAX_SERIAL:return false
 var previous:Dictionary={"copies":[]}
 for row:Variant in ledger.copies:
  if not row is Dictionary or row.size()!=5 or not row.get("parent") is String or not row.get("form") is String or row.form!=root_form(row.parent,previous,remote,alchemy) or not row.form in FOODS+["VIAL"] or not row.get("edible") is bool or not Dose.whole_in_range(row.get("portions"),0,16) or not row.get("effects") is Array:return false
  if row.form=="VIAL":
   if not row.edible or not Dose.valid_effects(row.effects,false):return false
   var parent_receipt:=receipt(row.parent,previous)
   var expected:Array=[]
   if not parent_receipt.is_empty():expected=parent_receipt.effects
   elif row.parent=="HEALTH_POTION" or Remote.kind_for(row.parent,remote)==Remote.VIAL:expected=Recipes.effects("ALC-R12")
   if not expected.is_empty():
    if Stable._canon(row.effects)!=Stable._canon(expected):return false
   elif not alchemy.get("learned",{}).keys().any(func(k):return Stable._canon(row.effects)==Stable._canon(Recipes.effects(k))):return false
  elif not Dose.valid_effects(row.effects,true) or not row.effects.all(func(e):return e.id=="HEAL"):return false
  previous.copies.append(row)
 return true
static func ancestor(before:Dictionary,after:Dictionary)->bool:
 var a:Array=before.get("copies",[]);var b:Array=after.get("copies",[])
 return a.size()<=b.size() and Stable._canon(a)==Stable._canon(b.slice(0,a.size()))
static func row_valid(id:String,row:Dictionary,ledger:Dictionary)->bool:
 var mark:=receipt(id,ledger)
 if mark.is_empty():return false
 if row.get("kind")!=("drink" if mark.form=="VIAL" else "food"):return false
 return row.kind!="drink" or (row.get("edible")==true and Stable._canon(row.get("effects"))==Stable._canon(mark.effects))
static func origin_valid(id:String,row:Dictionary,ledger:Dictionary)->bool:
 var mark:=receipt(id,ledger)
 return not mark.is_empty() and row_valid(id,row,ledger) and row.get("edible")==mark.edible and Stable._canon(row.get("effects"))==Stable._canon(mark.effects) and int(row.get("portion_revision",-1))==0 and int(row.get("spent_count",-1))+int(row.get("portions",-1))==int(mark.portions)
