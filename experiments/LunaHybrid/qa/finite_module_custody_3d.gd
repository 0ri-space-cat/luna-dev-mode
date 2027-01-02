extends SceneTree
const Registry=preload("res://mechanics/finite_module_custody_3d.gd")
const AXO:=Registry.LEGACY_REGEN
const CAT:="MEADOWS_CAT_4_NINE_LIVES"
const CAT2:="MEADOWS_CAT_5_NINE_LIVES"
const R:={"ability_id":"REGENERATION","enabled":true,"protected":false}
const C:={"ability_id":"NINE_LIVES","enabled":true,"protected":false}
var checks:=0
func _initialize():call_deferred("_test")
func expect(value:bool,label:String):
 checks+=1
 if not value:
  push_error("FAIL "+label);quit(1);assert(value,label)
func _owners(m:Dictionary,s:Dictionary)->Dictionary:return Registry.partition(m,s.stock,s.stamp,s.hosts,s.destroyed)
func _test():
 var m:={AXO:{"donor":"MEADOWS_AXOLOTL_3","module":R},CAT:{"donor":"MEADOWS_CAT_4","module":C},CAT2:{"donor":"MEADOWS_CAT_5","module":C}}
 var s:={"stock":{},"stamp":{},"hosts":{"MEADOWS_AXOLOTL_3":{AXO:R},"MEADOWS_CAT_4":{CAT:C},"MEADOWS_CAT_5":{CAT2:C},"FOX":{},"CATALOG_COPY":{}},"destroyed":{}}
 expect(_owners(m,s)=={AXO:"MEADOWS_AXOLOTL_3",CAT:"MEADOWS_CAT_4",CAT2:"MEADOWS_CAT_5"},"entire partition")
 var handles:={"MEADOWS_AXOLOTL_3":["100","200","300","400"],"MEADOWS_CAT_4":["101","201","301","401"],"MEADOWS_CAT_5":["102","202","302","402"]}
 var receipt:=Registry.native_receipt(m,s,handles,"503",{},1)
 expect(not receipt.is_empty() and Registry.native_receipt_valid(receipt,m,s,handles,"503",{}),"all authored physical identity receipts")
 var bad_receipt:=receipt.duplicate(true);bad_receipt.tokens[CAT].witness=handles.MEADOWS_CAT_5
 expect(not Registry.native_receipt_valid(bad_receipt,m,s,handles,"503",{}),"other physical body witness refused")
 var duplicate_handles:=handles.duplicate(true);duplicate_handles.MEADOWS_CAT_5=handles.MEADOWS_CAT_4
 expect(Registry.native_receipt(m,s,duplicate_handles,"503",{},1).is_empty(),"body identity cannot be reused")
 expect(Registry.history_fingerprint(receipt,s,{})!=Registry.history_fingerprint(receipt,s,{"MEADOWS_AXOLOTL_3":1.}),"fractional runtime phase bound to immutable witness")
 var before:=Registry.fingerprint(s)
 var p:=Registry.plan_move(m,s,CAT,"MEADOWS_CAT_4","BANK")
 expect(not p.is_empty() and Registry.still_current(s,p),"valid extraction plan")
 expect(Registry.fingerprint(s)==before,"pure planning")
 s=p.state
 expect(not Registry.still_current(s,p),"stale receipt")
 p=Registry.plan_move(m,s,CAT,"BANK","FOX");expect(not p.is_empty(),"recipient plan");s=p.state
 p=Registry.plan_move(m,s,AXO,"MEADOWS_AXOLOTL_3","BANK");expect(not p.is_empty(),"legacy extraction");s=p.state
 p=Registry.plan_move(m,s,AXO,"BANK","FOX");expect(not p.is_empty(),"two distinct abilities on one host");s=p.state
 p=Registry.plan_move(m,s,CAT2,"MEADOWS_CAT_5","BANK");expect(not p.is_empty(),"second extraction");s=p.state
 expect(Registry.plan_move(m,s,CAT2,"BANK","FOX").is_empty(),"duplicate ability type denied")
 p=Registry.plan_move(m,s,CAT2,"BANK","STAMP");expect(not p.is_empty(),"single stamp");s=p.state
 expect(Registry.plan_move(m,s,AXO,"FOX","STAMP").is_empty(),"stamp capacity")
 expect(Registry.plan_move(m,s,"MISSING","BANK","FOX").is_empty(),"unknown token")
 expect(Registry.plan_move(m,s,CAT,"FOX","DESTROYED").is_empty(),"destruction needs separate native authority")
 expect(Registry.plan_move(m,s,CAT,"FOX","NO_SUCH_BODY").is_empty(),"no synthetic recipients")
 expect(Registry.plan_move(m,s,CAT,"FOX","CATALOG_COPY").is_empty(),"no direct bypass of bank")
 var catalog_state:=s.duplicate(true);catalog_state.stock={AXO:R,CAT:C,CAT2:C};catalog_state.stamp={};catalog_state.hosts.FOX={}
 expect(not Registry.plan_catalog_install(m,catalog_state,[AXO,CAT],"CATALOG_COPY").is_empty(),"combined selected-token catalog transaction")
 expect(Registry.plan_catalog_install(m,catalog_state,[CAT,CAT2],"CATALOG_COPY").is_empty(),"catalog duplicate type rejected atomically")
 expect(Registry.plan_catalog_install(m,catalog_state,[CAT,CAT],"CATALOG_COPY").is_empty(),"catalog duplicate identity rejected atomically")
 var forged:=s.duplicate(true);forged.hosts.CATALOG_COPY[CAT]=C
 expect(_owners(m,forged).is_empty(),"duplicate across bodies rejected")
 forged=s.duplicate(true);forged.stock["FORGED"]=C
 expect(_owners(m,forged).is_empty(),"unknown extra token rejected")
 forged=s.duplicate(true);forged.hosts.FOX[CAT]={"ability_id":"REGENERATION","enabled":true,"protected":false}
 expect(_owners(m,forged).is_empty(),"descriptor tampering rejected")
 forged=s.duplicate(true);forged.hosts.FOX.erase(CAT)
 expect(_owners(m,forged).is_empty(),"missing token rejected")
 forged=s.duplicate(true);forged.destroyed[CAT]=C
 expect(_owners(m,forged).is_empty(),"forged duplicate destruction rejected")
 expect(Registry.plan_destroy(m,s,"FOX",{AXO:R}).is_empty(),"partial native death receipt rejected")
 p=Registry.plan_destroy(m,s,"FOX",{AXO:R,CAT:C});expect(not p.is_empty(),"multi-token native deletion plan");s=p.state
 expect(_owners(m,s)=={AXO:"DESTROYED",CAT:"DESTROYED",CAT2:"STAMP"},"destruction partitions each token")
 var dead_receipts:={AXO:["verified-native-death-witness","FOX"],CAT:["verified-native-death-witness","FOX"]}
 receipt=Registry.native_receipt(m,s,{},"503",dead_receipts,2)
 expect(not receipt.is_empty() and Registry.native_receipt_valid(receipt,m,s,{},"503",dead_receipts),"two tokens can be tombstoned by same native body receipt")
 dead_receipts.erase(CAT)
 expect(Registry.native_receipt(m,s,{},"503",dead_receipts,2).is_empty(),"each destroyed token requires corroborated witness")
 expect(Registry.plan_move(m,s,AXO,"DESTROYED","BANK").is_empty(),"no ordinary resurrection of token")
 var return_bank:=Registry.plan_move(m,s,CAT2,"STAMP","BANK");expect(not return_bank.is_empty(),"stamp unload")
 expect(Registry.plan_move(m,return_bank.state,CAT2,"BANK","CATALOG_COPY").size()>0,"existing token may be installed, no free mint")
 var legacy:={AXO:{"donor":"MEADOWS_AXOLOTL_3","module":R}}
 var l:={"stock":{AXO:R},"stamp":{},"hosts":{"MEADOWS_AXOLOTL_3":{}},"destroyed":{}}
 expect(_owners(legacy,l)=={AXO:"BANK"},"legacy exact token")
 expect(Registry.plan_move(legacy,l,AXO,"BANK","MEADOWS_AXOLOTL_3").size()>0,"legacy transfer path")
 var legacy_expanded:=l.duplicate(true)
 legacy_expanded.hosts["MEADOWS_CAT_4"]={};legacy_expanded.hosts["MEADOWS_CAT_5"]={}
 var migrated:=Registry.plan_expand_manifest(legacy,m,legacy_expanded,["MEADOWS_CAT_4","MEADOWS_CAT_5"])
 expect(not migrated.is_empty() and migrated.after=={AXO:"BANK",CAT:"MEADOWS_CAT_4",CAT2:"MEADOWS_CAT_5"},"validated migration preserves current AXO and adds authored cat tokens")
 expect(Registry.plan_expand_manifest(legacy,m,legacy_expanded,["MEADOWS_CAT_4"]).is_empty(),"migration cannot grant token to unverified donor")
 expect(Registry.plan_expand_manifest(m,legacy,migrated.state,[]).is_empty(),"migration cannot shrink manifest")
 expect(Registry.plan_expand_manifest(legacy,m,l,["MEADOWS_CAT_4","MEADOWS_CAT_5"]).is_empty(),"migration cannot synthesize missing donor")
 var invalid:=m.duplicate(true);invalid[AXO].donor="MEADOWS_CAT_4"
 expect(Registry.plan_expand_manifest(legacy,invalid,legacy_expanded,["MEADOWS_CAT_4","MEADOWS_CAT_5"]).is_empty(),"migration cannot rewrite legacy identity")
 var protected:=m.duplicate(true);protected[CAT2].module.protected=true
 var ps:=s.duplicate(true);ps.stamp[CAT2].protected=true
 expect(not _owners(protected,ps).is_empty() and Registry.plan_move(protected,ps,CAT2,"STAMP","BANK").is_empty(),"protected token cannot move")
 var stale:=s.duplicate(true);stale.stock[CAT2]=stale.stamp[CAT2];stale.stamp.clear()
 expect(not Registry.still_current(stale,p),"stale after other custody change")
 print("FINITE_MODULE_CUSTODY PASS ",checks," assertions")
 quit()
