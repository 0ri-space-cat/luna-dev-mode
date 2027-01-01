extends SceneTree
# Native physics fixture with the actual rest-body script, not a visual
# proxy. Isolated support angles/clearance are intentionally measurable.
const Rest=preload("res://mechanics/item_rest_body_3d.gd")
var hz:=60
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func solid(at:Vector3,size:Vector3,basis:=Basis.IDENTITY)->StaticBody3D:
 var body:=StaticBody3D.new();body.collision_layer=1;root.add_child(body)
 var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=size;c.shape=shape;body.add_child(c)
 body.global_transform=Transform3D(basis,at);return body
func loose(at:Vector3,angle:float)->RigidBody3D:
 var body:=Rest.new();body.collision_layer=4;body.collision_mask=1;body.contact_monitor=true;body.max_contacts_reported=8;body.continuous_cd=true
 var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.26,.65,.26);c.shape=shape;body.add_child(c)
 body.mass=.42;var mat:=PhysicsMaterial.new();mat.friction=.85;mat.bounce=.08;body.physics_material_override=mat
 root.add_child(body);body.global_transform=Transform3D(Basis(Vector3.FORWARD,angle),at)
 return body
func extent(body:RigidBody3D,axis:Vector3)->float:
 var b:=body.global_basis;return absf(b.x.dot(axis))*.13+absf(b.y.dot(axis))*.325+absf(b.z.dot(axis))*.13
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz
 var floor:=solid(Vector3(0,-.1,0),Vector3(4.,.2,4.))
 var slope:=solid(Vector3(30.,-.10,0),Vector3(30.,.2,12.),Basis(Vector3.FORWARD,.18))
 var roof:=solid(Vector3(0,.40,0),Vector3(4.,.16,4.))
 var b:=loose(Vector3(0,.14,0),PI*.5)
 var rid:=b.get_rid()
 await frames(hz*3)
 assert(b.get_rid()==rid)
 assert(b.global_position.y+extent(b,Vector3.UP)<=.34,str([b.global_position,extent(b,Vector3.UP)]))
 print("CEILING ",b.global_position," bottom ",b.global_position.y-extent(b,Vector3.UP)," top ",b.global_position.y+extent(b,Vector3.UP)," up ",b.global_basis.y);assert(b.global_position.y-extent(b,Vector3.UP)>=-.035)
 assert(b.global_basis.y.dot(Vector3.UP)<.8)
 roof.queue_free();await frames(hz*4)
 # Wake the real body on ceiling removal; no explicit orientation changes.
 b.sleeping=false;await frames(hz*4)
 print("AFTER ROOF ",b.global_basis.y," quiet ",b._quiet," contact ",b.get_contact_count()," sleeping ",b.sleeping," command ",b._command);assert(b.global_basis.y.dot(Vector3.UP)>.94,str(b.global_basis.y))
 var normal:=slope.global_basis.y
 var a:=loose(slope.global_position+normal*.7,1.3);var arid:=a.get_rid()
 var control:=loose(slope.global_position+normal*.7+Vector3.BACK*2.,1.3);control.rest_enabled=false
 await frames(hz*5)
 var top:=slope.global_position+normal*.10
 var gap:float=(a.global_position-top).dot(normal)-extent(a,normal)
 print("SLOPE ",gap," normal dot ",a.global_basis.y.dot(normal)," velocity ",a.linear_velocity," quiet ",a._quiet)
 var control_gap:float=(control.global_position-top).dot(normal)-extent(control,normal)
 print("CONTROL ",control_gap," velocity ",control.linear_velocity)
 assert(a.get_rid()==arid and gap>-.10 and gap<.20 and gap>=control_gap-.018)
 print("PASS real box support slope and low ceiling, no penetration, same RID ",hz)
 quit()
