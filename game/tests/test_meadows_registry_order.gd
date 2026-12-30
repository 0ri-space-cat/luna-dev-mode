extends SceneTree
const Registry=preload("res://scripts/core/world_registry.gd")
func _initialize():call_deferred("_test")
func _test():
	var r:=Registry.new()
	r.cache_sorted_ids=true
	var a:=Node2D.new()
	var b:=Node2D.new()
	var c:=Node2D.new()
	root.add_child(a)
	root.add_child(b)
	root.add_child(c)
	a.position=Vector2(3,0)
	b.position=Vector2(9,0)
	c.position=Vector2(17,0)
	assert(r.register_entity("Z",a,"FOX") and r.register_entity("A",b,"LUNA") and r.register_entity("B",c,"FOX"))
	var order:=r.list_ids()
	assert(order==["A","B","Z"])
	order.clear()
	assert(r.list_ids()==["A","B","Z"] and r.live_entities_in_order()==[b,c,a])
	assert(r.candidates_2d("",Vector2.ZERO,"FOX",20.).map(func(x):return x.id)==["B","Z"])
	# Same-frame direct free even after a callback repopulates order.
	c.tree_exiting.connect(func():r.list_ids())
	c.free()
	assert(r.list_ids()==["A","Z"] and r.count_live()==2 and r.live_entities_in_order()==[b,a])
	assert(r.retire_entity("A") and r.list_ids()==["Z"] and r.was_deleted("A"))
	assert(r.register_entity("A",b,"LUNA") and r.list_ids()==["A","Z"] and not r.was_deleted("A"))
	r.unregister_entity("Z")
	assert(r.list_ids()==["A"] and r.live_entities_in_order()==[b])

	# Each cached reader independently revalidates weak references. A direct
	# free must be pruned even if list_ids() was not called first.
	var d:=Node2D.new()
	root.add_child(d)
	assert(r.register_entity("D",d,"FOX") and r.live_entities_in_order()==[b,d])
	d.free()
	assert(r.live_entities_in_order()==[b] and r.list_ids()==["A"])
	var replacement:=Node2D.new()
	root.add_child(replacement)
	assert(r.register_entity("D",replacement,"FOX") and r.live_entities_in_order()==[b,replacement])
	replacement.free()
	assert(r.count_live()==1 and r.live_entities_in_order()==[b])
	# With no cached traversal F5/Adventure keeps its established behaviour.
	r.cache_sorted_ids=false
	assert(r.list_ids()==["A"] and r.live_entities_in_order()==[b])
	r.cache_sorted_ids=true
	assert(r.list_ids()==["A"] and r.live_entities_in_order()==[b])

	print("PASS F6 REGISTRY ORDER: stable sorted lookup, copy isolation, direct free, retirement, re-registration")
	a.queue_free()
	b.queue_free()
	await process_frame
	quit()
