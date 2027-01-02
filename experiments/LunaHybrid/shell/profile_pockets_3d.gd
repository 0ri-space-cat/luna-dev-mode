extends RefCounted
## Disk-only recipe and finite physical pocket identity contract. Use the
## actual native consumable factory for a temporary staged roster, then the
## strict WorldRestore geometry/custody transaction installs its real poses.
## Never spend, brew, heal or create an item in the live world while loading.
const Recipe=preload("res://mechanics/alchemy_recipes_3d.gd")
const Dose=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const LakeBirth=preload("res://mechanics/lake_item_receipts_3d.gd")
const Remote=preload("res://mechanics/remote_printer_state_3d.gd")
const AUTHORED_FOOD_IDS:=["DONUT","PIZZA","SUSHI","CUPCAKE","CAKE","BURGER"]
const MAX_PORTABLE_ITEMS:=60
const MAX_SERIAL:=2147483647

static func _same(a:Variant,b:Variant)->bool:
 var first:=Store._canonical(a)
 return not first.is_empty() and first==Store._canonical(b)
static func _brew_number(id:String)->int:
 const PREFIX="BREWED_VIAL_"
 if not id.begins_with(PREFIX):return -1
 var suffix:=id.trim_prefix(PREFIX)
 if not suffix.is_valid_int():return -1
 var n:=suffix.to_int()
 return n if n>0 and n<=MAX_SERIAL and str(n)==suffix else -1
static func _valid_id(id:String,serial:int,remote:Dictionary,lake:Dictionary)->bool:return id in AUTHORED_FOOD_IDS or id=="HEALTH_POTION" or (_brew_number(id)>0 and _brew_number(id)<=serial) or not Remote.kind_for(id,remote).is_empty() or not LakeBirth.receipt(id,lake).is_empty()

static func plan(game:Node,raw:Dictionary)->Dictionary:
 var snapshot:Variant=raw.get("pockets");var alchemy:Variant=raw.get("extensions",{}).get("alchemy")
 if not snapshot is Dictionary or not snapshot.get("slots") is Array or not snapshot.get("items") is Array or snapshot.get("busy")!=false or snapshot.slots.size()<6 or snapshot.slots.size()>60 or snapshot.items.size()>MAX_PORTABLE_ITEMS:return {}
 if not Dose.whole_in_range(snapshot.get("capacity",6),0,snapshot.slots.size()):return {}
 if not alchemy is Dictionary or alchemy.size()!=4 or alchemy.get("initial_bound")!=true or not alchemy.get("learned") is Dictionary or not Dose.whole_in_range(alchemy.get("serial"),0,MAX_SERIAL) or not alchemy.get("rng") is String or not alchemy.rng.is_valid_int() or str(alchemy.rng.to_int())!=alchemy.rng:return {}
 var serial:=int(alchemy.serial);var learned:Dictionary=alchemy.learned
 var remote:Variant=raw.get("extensions",{}).get("remote_printer",{})
 if not Remote.valid(remote,learned):return {}
 var lake:Variant=raw.get("extensions",{}).get("lake_items",{})
 if not LakeBirth.valid(lake,remote,alchemy):return {}
 if learned.size()>serial or not learned.keys().all(func(k):return k is String and k in Recipe.LIVE and learned[k] is bool and learned[k]):return {}
 var p:Node=game.pockets;var rows:Dictionary={};var order:Array[String]=[];var copies:=0
 var fauna_copies:=0
 if raw.get("fauna") is Dictionary:
  for body:Variant in raw.fauna.values():
   if body is Dictionary and body.get("spawn_origin","")=="lake_copy":fauna_copies+=1
 for row in snapshot.items:
  if not row is Dictionary or not row.get("id") is String or rows.has(row.id) or not _valid_id(row.id,serial,remote,lake) or not row.get("kind") is String or not row.get("effects") is Array or not row.get("edible") is bool or not Dose.whole_in_range(row.get("portions"),0,16) or not Dose.whole_in_range(row.get("slot"),-1,snapshot.slots.size()-1):return {}
  var id:String=row.id;var kind:String=row.kind;var effects:Array=row.effects
  if not p._supports(kind,effects):return {}
  var size:Variant=row.get("size",1.)
  if not p.valid_food_size(size) or kind!="food" and float(size)!=1.:return {}
  var printed:=Remote.kind_for(id,remote)
  var copied:=LakeBirth.receipt(id,lake)
  if not copied.is_empty():
   copies+=1
   if copies+fauna_copies>game.world.lake.MAX_FAUNA or not LakeBirth.row_valid(id,row,lake):return {}
  elif id in AUTHORED_FOOD_IDS or printed==Remote.DONUT:
   if kind!="food":return {}
  else:
   if kind!="drink" or row.edible!=true:return {}
   if id=="HEALTH_POTION" or printed==Remote.VIAL:
    if not _same(effects,Recipe.effects("ALC-R12")):return {}
   elif not learned.keys().any(func(recipe):return _same(effects,Recipe.effects(recipe))):return {}
  var slot:=int(row.slot)
  if slot>=0 and snapshot.slots[slot]!=id:return {}
  # Native labels/physics are generated from these normalized finite doses.
  var normalized:Array=[]
  for effect:Dictionary in effects:
   var copy:=effect.duplicate(true)
   if copy.has("value"):copy.value=int(copy.value)
   normalized.append(copy)
  rows[id]={"size":float(size),"kind":kind,"effects":normalized,"edible":row.edible,"portions":int(row.portions),"row":row,"remote_print":printed,"lake_birth":id if not copied.is_empty() else ""};order.append(id)
 for i in snapshot.slots.size():
  var id:Variant=snapshot.slots[i]
  if not id is String or (id!="" and (not rows.has(id) or int(rows[id].row.slot)!=i)):return {}
 var progress:Variant=snapshot.get("progress",{"consumed":0,"last_consumed":""})
 if not progress is Dictionary or progress.size()!=2 or not Dose.whole_in_range(progress.get("consumed"),0,MAX_SERIAL) or not progress.get("last_consumed") is String:return {}
 if (int(progress.consumed)==0 and not progress.last_consumed.is_empty()) or (int(progress.consumed)>0 and not _valid_id(progress.last_consumed,serial,remote,lake)):return {}
 return {"rows":rows,"order":order,"learned":learned.duplicate(true),"serial":serial,"rng":alchemy.rng.to_int(),"remote":remote.duplicate(true),"lake":lake.duplicate(true),"progress":{"consumed":int(progress.consumed),"last_consumed":progress.last_consumed}}

static func rebuild_staging(game:Node,prepared:Dictionary)->bool:
 if not game.get_meta(&"profile_import_staging",false) or prepared.is_empty():return false
 var p:Node=game.pockets;var a:Node=game.alchemy
 if p.busy() or p.snapshot().busy or p.selected() or not a.initial_bound:return false
 # The fresh scene's initial objects are only temporary placeholders for
 # its own authored startup; neither consuming nor dropping them is part
 # of loading. Reconstruct exclusively in this isolated staged scene.
 for id:String in p.records:
  var b:RigidBody3D=p.records[id].body
  if not is_instance_valid(b) or b.get_parent()!=p:return false
 for id:String in p.records.keys():
  var b:RigidBody3D=p.records[id].body
  p.remove_child(b);b.queue_free();p.ui.hud.instance_item_art.erase(id)
 p.records.clear();p.deselect()
 p.slots.clear();p.capacity=maxi(6,prepared.order.size())
 for i in p.capacity:p.slots.append("")
 # Even a grounded saved dose is initially a real, hidden, frozen body in
 # a temporary available slot. The existing core validates and installs
 # the saved ground position and exact custody atomically afterwards.
 for i in prepared.order.size():
  var id:String=prepared.order[i];var data:Dictionary=prepared.rows[id]
  if not p.create_consumable(id,data.kind,data.effects,i,Vector3.INF,maxi(1,data.portions)):return false
  var actual:Dictionary=p.records[id];actual.edible=data.edible;actual.portions=data.portions
  if not str(data.remote_print).is_empty():actual.remote_print=data.remote_print
  if not str(data.lake_birth).is_empty():actual.lake_birth=data.lake_birth
  if data.kind=="food" and not p.install_food_size(actual,float(data.size)):return false
  data.row.instance=str(actual.body.get_instance_id());data.row.model=str(actual.model.get_instance_id())
 a.learned=prepared.learned.duplicate(true);a.serial=prepared.serial;a.rng.state=prepared.rng
 game.remote_printer.apply_snapshot(prepared.remote)
 game.world.lake.item_birth.apply_snapshot(prepared.lake)
 p._sync()
 return true

static func finish_staging(game:Node,prepared:Dictionary)->bool:
 if not game.get_meta(&"profile_import_staging",false) or prepared.is_empty():return false
 var p:Node=game.pockets;var a:Node=game.alchemy
 p.consumed=prepared.progress.consumed;p.last_consumed=prepared.progress.last_consumed
 return p.records.keys()==prepared.order and a.serial==prepared.serial and a.rng.state==prepared.rng and _same(a.learned,prepared.learned) and _same(game.remote_printer.snapshot(),prepared.remote) and _same(game.world.lake.item_birth.snapshot(),prepared.lake) and p.consumed==prepared.progress.consumed and p.last_consumed==prepared.progress.last_consumed
