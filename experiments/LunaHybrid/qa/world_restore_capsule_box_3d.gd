extends SceneTree
const Narrow=preload("res://mechanics/restore_geometry_narrow_3d.gd")
const Meadow=preload("res://meadow.tscn")
func _initialize():call_deferred("test")
func test():
 # Mathematical exactness on canonical, intersecting, endpoint, tangency and
 # rotated local coordinate cases. The guard preserves a 2 mm margin.
 assert(is_equal_approx(Narrow.segment_box_distance_sq(Vector3(.5,-1.,.6),Vector3(.5,1.,.6),Vector3(.2,.2,.2)),.25))
 assert(is_zero_approx(Narrow.segment_box_distance_sq(Vector3(-2,0,0),Vector3(2,0,0),Vector3.ONE)))
 assert(is_equal_approx(Narrow.segment_box_distance_sq(Vector3(0,.5,0),Vector3(0,.8,0),Vector3(.2,.2,.2)),.09))
 assert(is_equal_approx(Narrow.segment_box_distance_sq(Vector3(.5,.4,.7),Vector3(.5,.4,.7),Vector3(.2,.2,.2)),.38))
 var b:=BoxShape3D.new();b.size=Vector3(.164789,.164,.422614)
 var c:=CapsuleShape3D.new();c.radius=.233;c.height=.746
 var ba:=Transform3D(Basis.IDENTITY,Vector3(.999142,5.081981,1.312268))
 var ca:=Transform3D(Basis.IDENTITY,Vector3(1.3,5.381889,.88723))
 var bb:=ba*AABB(-b.size*.5,b.size)
 var cb:=AABB(ca.origin-Vector3(.245,.385,.245),Vector3(.49,.77,.49))
 assert(bb.grow(-.01).intersects(cb.grow(-.01)),"witness must exercise false-positive broad envelope")
 assert(Narrow.disjoint(c,ca,b,ba) and Narrow.disjoint(b,ba,c,ca))
 var overlapping:=Transform3D(Basis.IDENTITY,Vector3(1.17,5.081981,1.07))
 assert(not Narrow.disjoint(c,ca,b,overlapping))
 # Rotation into box space leaves the exact distance invariant.
 var rotated:=Transform3D(Basis(Vector3(1.,2.,3.).normalized(),.83),Vector3(2.,3.,1.))
 assert(Narrow.disjoint(c,rotated*ca,b,rotated*ba))
 assert(not Narrow.disjoint(c,rotated*ca,b,rotated*overlapping))
 var invalid:=Transform3D(Basis.from_scale(Vector3(2.,1.,1.)),ba.origin)
 assert(not Narrow.disjoint(c,ca,b,invalid))
 # Near contact is conservative, not bypassed as a rounding artifact.
 var near:=Transform3D(Basis.IDENTITY,ca.origin+Vector3(c.radius+b.size.x*.5+.0009,0.,0.))
 assert(not Narrow.disjoint(c,ca,b,near))
 # Exercise real restoration guard with these exact planned shapes,
 # high enough to exclude terrain. Both orders and real overlap refusal.
 var w:=Meadow.instantiate();root.add_child(w);current_scene=w
 for i in 12:await physics_frame
 var core:RefCounted=w.gameplay.world_history.restore_core
 var plans:Array[Dictionary]=[];var excluded:Array[RID]=[]
 assert(core._add_geometry(plans,c,ca,cb,excluded))
 assert(core._add_geometry(plans,b,ba,bb,excluded) and plans.size()==2)
 plans.clear()
 assert(core._add_geometry(plans,b,ba,bb,excluded))
 assert(core._add_geometry(plans,c,ca,cb,excluded) and plans.size()==2)
 plans.clear()
 assert(core._add_geometry(plans,c,ca,cb,excluded))
 assert(not core._add_geometry(plans,b,overlapping,overlapping*AABB(-b.size*.5,b.size),excluded) and plans.size()==1)
 print("PASS exact capsule/box separation: captured false AABB corner accepted, true overlap and near-contact rejected, rotations and invalid transforms guarded, real restore planning both orders")
 quit()
