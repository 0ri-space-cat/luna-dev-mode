extends RefCounted
## Finite use and genuine laboratory birth. History never creates a body.
## The last portion parks its own native body/model for the history window.
const Stable=preload("res://mechanics/temporal_luna_motion_3d.gd")
const Recipes=preload("res://mechanics/alchemy_recipes_3d.gd")
const Dose=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const LakeBirth=preload("res://mechanics/lake_item_receipts_3d.gd")
const Remote=preload("res://mechanics/remote_printer_state_3d.gd")
static func _canon(v:Variant)->String:return Stable._canon(v)
static func identity(p:Node,r:Dictionary)->Array:
 var b:RigidBody3D=r.get("body");var m:Node3D=r.get("model");var c:CollisionShape3D=r.get("collider")
 if not is_instance_valid(b) or not is_instance_valid(m) or not is_instance_valid(c) or b.is_queued_for_deletion() or m.is_queued_for_deletion() or b.get_parent()!=p or m.get_parent()!=b or c.get_parent()!=b or b.get_meta("pocket_id","")!=r.id:return []
 return [str(b.get_instance_id()),str(b.get_rid().get_id()),str(m.get_instance_id()),str(c.get_instance_id()),str(r.kind)]
static func _mark(p:Node,r:Dictionary)->Dictionary:
 var ids:=identity(p,r)
 if ids.is_empty():return {}
 var mark:Dictionary={"native":ids,"spent":int(r.spent_count),"revision":int(r.portion_revision),"brew":str(r.get("brew_recipe",""))}
 var printed:String=r.get("remote_print","")
 if not printed.is_empty():mark.remote=printed
 if not str(r.get("lake_birth","")).is_empty():mark.lake=str(r.lake_birth)
 return mark
static func _retired_ok(r:Dictionary)->bool:
 var b:RigidBody3D=r.body
 return r.portions==0 and r.slot==-1 and b.freeze and not b.visible and not r.model.visible and r.model.transform.is_equal_approx(r.ground_transform) and b.collision_layer==0 and b.collision_mask==0 and b.linear_velocity.is_zero_approx() and b.angular_velocity.is_zero_approx()
static func alchemy(p:Node)->Dictionary:
 var a:Node=p.gameplay.alchemy
 return {"learned":a.learned.duplicate(true),"serial":a.serial,"initial_bound":a.initial_bound,"rng":str(a.rng.state)}
static func _valid_alchemy(a:Variant)->bool:
 if not a is Dictionary or a.size()!=4 or not a.get("learned") is Dictionary or not Dose.whole_in_range(a.get("serial"),0,2147483647) or not a.get("initial_bound") is bool or not a.get("rng") is String or not a.rng.is_valid_int():return false
 if a.learned.size()>int(a.serial) or str(a.rng.to_int())!=a.rng:return false
 for recipe in a.learned:
  if not recipe is String or not recipe in Recipes.LIVE or not a.learned[recipe] is bool or not a.learned[recipe]:return false
 return true
static func capture(p:Node)->Dictionary:
 var live:Dictionary={};var dead:Dictionary={}
 for id:String in p.records:
  var r:Dictionary=p.records[id];var mark:=_mark(p,r)
  if mark.is_empty():return {}
  live[id]=mark
 for id:String in p.retired:
  var r:Dictionary=p.retired[id].row;var mark:=_mark(p,r)
  if mark.is_empty() or not _retired_ok(r) or live.has(id):return {}
  dead[id]={"mark":mark,"state":p.snapshot_row(r),"stamp":p.retired[id].stamp}
 var data:Dictionary={"live":live,"retired":dead,"progress":{"consumed":p.consumed,"last_consumed":p.last_consumed},"alchemy":alchemy(p)}
 var remote:Dictionary=p.gameplay.remote_printer.snapshot()
 if not Remote.valid(remote,data.alchemy.learned):return {}
 if not remote.is_empty():data.remote=remote
 var lake:Dictionary=p.gameplay.world.lake.item_birth.snapshot()
 if not LakeBirth.valid(lake,remote,data.alchemy):return {}
 if not lake.is_empty():data.lake_items=lake
 return data
static func witness(p:Node)->Array:
 var data:=capture(p);var snapshot:Dictionary=p.snapshot()
 if data.is_empty() or snapshot.busy:return []
 return [_canon({"pockets":snapshot,"lifetime":data}).sha256_text()]
static func verifies(snapshot:Variant,data:Variant,mark:Variant)->bool:
 return snapshot is Dictionary and data is Dictionary and mark is Array and mark.size()==1 and mark[0]==_canon({"pockets":snapshot,"lifetime":data}).sha256_text()
static func _valid_mark(mark:Variant)->bool:
 if not mark is Dictionary:return false
 var extra:=int(mark.has("remote"))+int(mark.has("lake"))
 return extra<=1 and mark.size()==4+extra and (not mark.has("remote") or mark.remote in [Remote.DONUT,Remote.VIAL]) and (not mark.has("lake") or mark.lake is String and not mark.lake.is_empty()) and mark.get("brew") is String and mark.get("native") is Array and mark.native.size()==5 and Dose.whole_in_range(mark.get("spent"),0,1000000000) and Dose.whole_in_range(mark.get("revision"),0,1000000000)
static func _progress(r:Variant)->bool:
 return r is Dictionary and r.size()==2 and Dose.whole_in_range(r.get("consumed"),0,1000000000) and r.get("last_consumed") is String and (int(r.consumed)==0)==r.last_consumed.is_empty()
static func plan(p:Node,snapshot:Dictionary,data:Variant,historical:bool,witness_value:Array)->Dictionary:
 var live:=capture(p)
 if live.is_empty():return {}
 var trusted:bool=historical and not witness_value.is_empty()
 if trusted:
  if not verifies(snapshot,data,witness_value):return {}
 else:
  # Raw custody/size restore retains existing consumption and identities;
  # never grant a changed portion or resurrect from a mutable dictionary.
  data=live
 if not data is Dictionary or data.size()!=4+int(data.has("remote"))+int(data.has("lake_items")) or not _valid_alchemy(data.get("alchemy")) or not data.get("live") is Dictionary or not data.get("retired") is Dictionary or not _progress(data.get("progress")) or not snapshot.get("items") is Array:return {}
 if snapshot.items.size()!=data.live.size():return {}
 var target_remote:Dictionary=data.get("remote",{});var current_remote:Dictionary=live.get("remote",{})
 if not Remote.valid(target_remote,data.alchemy.learned) or not Remote.valid(current_remote,live.alchemy.learned) or not Remote.ancestor(target_remote,current_remote):return {}
 var target_lake:Dictionary=data.get("lake_items",{});var current_lake:Dictionary=live.get("lake_items",{})
 if not LakeBirth.valid(target_lake,target_remote,data.alchemy) or not LakeBirth.valid(current_lake,current_remote,live.alchemy) or not LakeBirth.ancestor(target_lake,current_lake):return {}
 var rows:Dictionary={};var dead:Dictionary={};var current:Dictionary=p.records.duplicate()
 for id:String in p.retired:
  if current.has(id):return {}
  current[id]=p.retired[id].row
 var delta:=0;var expired:Array[String]=[]
 for item:Variant in snapshot.items:
  if not item is Dictionary or not item.get("id") is String:return {}
  var id:String=item.id
  if rows.has(id) or not current.has(id) or not data.live.has(id) or data.retired.has(id):return {}
  var r:Dictionary=current[id];var mark:Variant=data.live[id]
  if not _valid_mark(mark) or _canon(mark.native)!=_canon(identity(p,r)) or int(mark.revision)!=int(r.portion_revision) or mark.brew!=str(r.get("brew_recipe","")) or str(mark.get("remote",""))!=str(r.get("remote_print","")) or Remote.kind_for(id,target_remote)!=str(r.get("remote_print","")) or str(mark.get("lake",""))!=str(r.get("lake_birth","")) or (not LakeBirth.receipt(id,target_lake).is_empty())!=(str(r.get("lake_birth",""))==id) or (mark.has("lake") and (mark.lake!=id or not LakeBirth.row_valid(id,r,target_lake))) or not Dose.whole_in_range(item.get("portions"),0,16):return {}
  if int(item.portions)+int(mark.spent)!=int(r.portions)+int(r.spent_count):return {}
  if not trusted and (not p.records.has(id) or int(item.portions)!=int(r.portions)):return {}
  delta+=int(r.spent_count)-int(mark.spent);rows[id]=r
 for id:String in data.retired:
  var retired:Variant=data.retired[id]
  if rows.has(id) or not retired is Dictionary or retired.size()!=3 or not _valid_mark(retired.get("mark")) or not retired.get("state") is Dictionary or not (retired.get("stamp") is float or retired.get("stamp") is int) or not is_finite(float(retired.stamp)) or retired.stamp<0.:return {}
  var row:Dictionary=retired.state;var mark:Dictionary=retired.mark
  # The target already says this identity was consumed. If its native
  # tombstone aged out there is nothing to reconstruct; retain absence,
  # never permit a missing target LIVE identity.
  if not current.has(id):
   if not trusted or row.get("id")!=id or row.get("portions")!=0 or row.get("slot")!=-1 or Remote.kind_for(id,target_remote)!=str(mark.get("remote","")) or (not LakeBirth.receipt(id,target_lake).is_empty())!=(str(mark.get("lake",""))==id):return {}
   expired.append(id);continue
  var r:Dictionary=current[id]
  if _canon(mark.native)!=_canon(identity(p,r)) or int(mark.revision)!=int(r.portion_revision) or mark.brew!=str(r.get("brew_recipe","")) or str(mark.get("remote",""))!=str(r.get("remote_print","")) or Remote.kind_for(id,target_remote)!=str(r.get("remote_print","")) or str(mark.get("lake",""))!=str(r.get("lake_birth","")) or (not LakeBirth.receipt(id,target_lake).is_empty())!=(str(r.get("lake_birth",""))==id) or (mark.has("lake") and (mark.lake!=id or not LakeBirth.row_valid(id,r,target_lake))) or row.get("id")!=id or row.get("kind")!=r.kind or row.get("instance")!=str(r.body.get_instance_id()) or row.get("model")!=str(r.model.get_instance_id()) or row.get("slot")!=-1 or row.get("portions")!=0 or row.get("edible")!=r.edible or _canon(row.get("effects"))!=_canon(r.effects) or not p.valid_food_size(row.get("size")) or (r.kind!="food" and float(row.size)!=1.):return {}
  for k in ["position","rotation","velocity","angular_velocity"]:
   if not Stable._numbers(row.get(k),3,-250.,250.):return {}
  if not Stable._pt(row.velocity).is_zero_approx() or not Stable._pt(row.angular_velocity).is_zero_approx() or (row.get("last_support")!=null and not Stable._numbers(row.last_support,3,-250.,250.)):return {}
  if int(mark.spent)!=int(r.portions)+int(r.spent_count):return {}
  if not trusted and not p.retired.has(id):return {}
  delta+=int(r.spent_count)-int(mark.spent);dead[id]={"row":r,"stamp":float(retired.stamp),"state":row.duplicate(true)}
 # A genuine later lab birth is removed only by immutable history. The
 # serial interval must be complete, and each actual native record must
 # still prove its original one-dose recipe. Raw arbitrary pocket creation
 # or edited recipes/portions cannot masquerade as a lab birth.
 var discarded:Dictionary={};var births:Dictionary={};var remote_births:Dictionary={};var lake_births:Dictionary={};var learned:Dictionary=data.alchemy.learned.duplicate(true)
 var a:Dictionary=live.alchemy
 if not _valid_alchemy(a) or data.alchemy.initial_bound!=a.initial_bound or int(data.alchemy.serial)>int(a.serial):return {}
 for id:String in current:
  if rows.has(id) or dead.has(id):continue
  var r:Dictionary=current[id];var recipe:String=r.get("brew_recipe","")
  if not str(r.get("lake_birth","")).is_empty():
   if not trusted or r.lake_birth!=id or not LakeBirth.receipt(id,target_lake).is_empty() or not LakeBirth.origin_valid(id,r,current_lake) or not str(r.get("brew_recipe","")).is_empty() or not str(r.get("remote_print","")).is_empty() or identity(p,r).is_empty():return {}
   lake_births[id]=true;discarded[id]=r;delta+=int(r.spent_count);continue
  var printed:String=r.get("remote_print","")
  if not printed.is_empty():
   if not trusted or Remote.kind_for(id,current_remote)!=printed or not Remote.kind_for(id,target_remote).is_empty() or not Remote.row_valid(printed,r) or not recipe.is_empty() or int(r.portion_revision)!=0 or int(r.spent_count)+int(r.portions)!=1 or identity(p,r).is_empty():return {}
   remote_births[id]=true;discarded[id]=r;delta+=int(r.spent_count);continue
  var suffix:=id.trim_prefix("BREWED_VIAL_")
  if not trusted or not id.begins_with("BREWED_VIAL_") or not suffix.is_valid_int() or not Dose.RECIPES.has(recipe) or r.kind!="drink" or not r.edible or r.portion_revision!=0 or int(r.spent_count)+int(r.portions)!=1 or _canon(r.effects)!=_canon(Recipes.effects(recipe)) or identity(p,r).is_empty():return {}
  var n:=int(suffix)
  if id!="BREWED_VIAL_%d"%n or n<=int(data.alchemy.serial) or n>int(a.serial) or births.has(n):return {}
  births[n]=true;discarded[id]=r;learned[recipe]=true;delta+=int(r.spent_count)
 var old_lake:Array=target_lake.get("copies",[]);var new_lake:Array=current_lake.get("copies",[])
 if lake_births.size()!=new_lake.size()-old_lake.size():return {}
 for i:int in range(old_lake.size(),new_lake.size()):
  if not lake_births.has(LakeBirth.id_for(str(new_lake[i].form),i+1)):return {}
 var previous_prints:Array=target_remote.get("prints",[]);var current_prints:Array=current_remote.get("prints",[])
 if remote_births.size()!=current_prints.size()-previous_prints.size():return {}
 for i:int in range(previous_prints.size(),current_prints.size()):
  if not remote_births.has(Remote.id_for(str(current_prints[i]),i+1)):return {}
 if births.size()!=int(a.serial)-int(data.alchemy.serial) or _canon(learned)!=_canon(a.learned) or int(p.consumed)-int(data.progress.consumed)!=delta:return {}
 var effective:Dictionary=data.duplicate(true)
 for id:String in expired:effective.retired.erase(id)
 return {"live":rows,"retired":dead,"discarded":discarded,"data":effective}
static func install(p:Node,plan:Dictionary):
 # Existing record dictionaries are the actual native objects; move those
 # references between registries before any ordinary pocket positioning.
 for id:String in p.records:
  if not plan.live.has(id):p.ui.hud.instance_item_art.erase(id)
 for r:Dictionary in plan.discarded.values():
  p._park(r);var b:RigidBody3D=r.body
  b.freeze=true;b.collision_layer=0;b.collision_mask=0;b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO;b.hide();r.model.hide()
 p.records=plan.live.duplicate();p.retired.clear()
 for id:String in plan.live:
  var r:Dictionary=p.records[id];var mark:Dictionary=plan.data.live[id]
  r.spent_count=int(mark.spent);r.portion_revision=int(mark.revision)
 for id:String in plan.retired:
  var dead:Dictionary=plan.retired[id];var r:Dictionary=dead.row
  r.spent_count=int(plan.data.retired[id].mark.spent);r.portion_revision=int(plan.data.retired[id].mark.revision)
  p.retire_native(r,dead.stamp)
 p.consumed=int(plan.data.progress.consumed);p.last_consumed=plan.data.progress.last_consumed
 var a:Node=p.gameplay.alchemy;var brew:Dictionary=plan.data.alchemy
 a.learned=brew.learned.duplicate(true);a.serial=int(brew.serial);a.rng.state=str(brew.rng).to_int()
 p.gameplay.remote_printer.apply_snapshot(plan.data.get("remote",{}))
 p.gameplay.world.lake.item_birth.apply_snapshot(plan.data.get("lake_items",{}))
static func finish(plan:Dictionary):
 # Only a successfully committed branch has no future samples referring
 # to these native objects. Never free them while rollback is possible.
 for r:Dictionary in plan.get("discarded",{}).values():
  if is_instance_valid(r.body):r.body.queue_free()
static func matches(p:Node,plan:Dictionary)->bool:
 var current:=capture(p);var wanted:Dictionary=plan.data.duplicate(true)
 if current.is_empty() or current.retired.size()!=wanted.retired.size():return false
 for id:String in current.retired:
  if not wanted.retired.has(id):return false
  var a:Dictionary=current.retired[id].state;var b:Dictionary=wanted.retired[id].state
  if Stable._pt(a.position).distance_to(Stable._pt(b.position))>.003 or Basis.from_euler(Stable._pt(a.rotation)).get_rotation_quaternion().angle_to(Basis.from_euler(Stable._pt(b.rotation)).get_rotation_quaternion())>.02:return false
  a.erase("position");a.erase("rotation");b.erase("position");b.erase("rotation")
 return _canon(current)==_canon(wanted)
