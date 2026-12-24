extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Scope=preload("res://scripts/meadows/yuki_target_scope.gd")
func _initialize(): call_deferred("_test")
func frames(n:int):
    for i in n: await physics_frame
func _test():
    var legacy=Entry.instantiate()
    legacy.qa_placeholder_cat=true
    root.add_child(legacy)
    await frames(10)
    var cat_id="OLD_CAT"
    assert(legacy.notebook._spawn_cat(cat_id))
    var cat=legacy.entities.get_entity(cat_id)
    assert(cat.record.set_component("ABILITY_SET",{"instances":{"OLD_GLOW":{"ability_id":"GLOW","enabled":true,"protected":false}}}))
    cat.set_stowed(true)
    legacy.utility_artifacts.capsule.body=cat
    legacy.utility_artifacts._encountered["cat"]={"label":"Кошка"}
    var data=Profile.make(legacy)
    legacy.free()
    var w=Entry.instantiate()
    root.add_child(w)
    await frames(10)
    assert(not w.species_available("cat"))
    assert(not w.notebook._spawn_cat("NO_CAT"))
    assert(w.spawn_entity({"id":"NO_CAT","category":"cat","label":"Кошка","material":"FABRIC"},Vector2(650,485),0)==null)
    assert(not Scope.catalog(w).any(func(row):return row.species=="cat"))
    assert(w.utility_artifacts.summons.forms({"cat":{"id":"cat","label":"Кошка"}}).is_empty())
    assert(w.restore_meadow_profile(data))
    assert(w.entities.get_entity(cat_id)==null)
    assert(not w.utility_artifacts.capsule.occupied())
    assert(not w.utility_artifacts._encountered.has("cat"))
    assert(w.actor.record.get_component("ABILITY_BANK").instances.has("OLD_GLOW"))
    assert(data.capsule==cat_id,"migration must not mutate old save")
    assert(is_instance_valid(w.actor) and is_instance_valid(w._fox))
    print("PASS cat retired from production spawn, notebook selectors, catalog and old capsule; module reclaimed")
    quit()
