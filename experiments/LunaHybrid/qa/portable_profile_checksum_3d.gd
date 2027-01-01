extends SceneTree
const Store=preload("res://shell/profile_store_3d.gd")
func _initialize():
 # Actual engine decimal drift: old single-roundtrip output changes even
 # though the original valid JSON payload was simply read from disk.
 var original:Dictionary={"x":1.7946733539124037e-10}
 var rng:=RandomNumberGenerator.new();rng.seed=33756
 var saw_old_drift:=false
 for i in 10000:
  var value:=rng.randf_range(-1.,1.)*pow(10.,rng.randf_range(-12.,10.))
  var payload:Dictionary={"x":value,"n":i}
  var parsed:Dictionary=JSON.parse_string(JSON.stringify(payload,"",true,true))
  if Store._legacy_canonical(payload)!=Store._legacy_canonical(parsed):saw_old_drift=true;original=payload.duplicate(true)
  var first:=Store._canonical(payload);assert(not first.is_empty() and first==Store._canonical(parsed))
 assert(saw_old_drift)
 # Actual temporary/primary/backup disk path with authentic staged
 # authorization; old checksum on a stable record remains readable.
 var path:="user://luna_hybrid_profile_qa_checksum.json"
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 var store:=Store.new();var validator=func(row:Dictionary):return row.has("x")
 store.confirm_verified(original);assert(store.write(original,validator,path),store.last_error)
 var loaded:=store.read(validator,path);assert(not loaded.is_empty() and Store._canonical(loaded)==Store._canonical(original))
 var newer:Dictionary={"x":2.75};store.confirm_verified(newer);assert(store.write(newer,validator,path),store.last_error)
 var corrupt:=FileAccess.open(path,FileAccess.WRITE);corrupt.store_string("{broken");corrupt.close()
 loaded=store.read(validator,path);assert(store.recovered_backup and Store._canonical(loaded)==Store._canonical(original))
 var stable:Dictionary={"x":1.25};var legacy:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":stable,"sha256":Store._legacy_canonical(stable).sha256_text()}
 var f:=FileAccess.open(path,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(legacy,"",true,true));f.close()
 loaded=store.read(validator,path);assert(loaded==stable)
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 print("PASS actual Godot full precision decimal drift, deterministic canonical digest of 10000 seeded values, real disk verification, legacy checksum")
 quit()
