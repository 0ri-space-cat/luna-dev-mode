extends RefCounted
const Stage=preload("res://world/hybrid_stage.gd")
# Test-only scene setup: put the actual inventory body on checked ground
# so the following assertions exercise the real developer E editor (and F
# pickup). No direct editor invocation or mutation of the parameter under test.
static func open(test:SceneTree,id:String,editor_id:String)->Vector2:
 var w:Node=test.w;var g:Node=test.g;var ui:Node=test.ui
 g.cancel_pointer();g.click_goal=Vector3.INF;g.click_run=false
 w.player.global_position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 g.select_tool("wand")
 await test.frames(8)
 var inv:Node=g.inventory
 var at:=Vector3.INF
 for radius:float in [.85,1.05,1.25,1.4]:
  for i:int in range(16):
   var base:Vector3=w.player.global_position+Vector3(cos(i*TAU/16.),0.,sin(i*TAU/16.))*radius
   base.y=w.stage.height_at(Vector2(base.x,base.z),-4.)
   # Other genuinely reachable creatures would correctly get priority
   # over the intended farther tool; avoid competing fixture geometry.
   var heading:Vector3=base-w.player.global_position;heading.y=0.
   var competing:=false
   for other:Node3D in g.foxes.values():
    if not g.direct_hack._valid_body(other):continue
    var delta:Vector3=other.global_position-w.player.global_position;delta.y=0.
    if delta.length()<2. and delta.normalized().dot(heading.normalized())>=.38:competing=true;break
   if competing:continue
   at=inv.floor_anchor(id,base,inv.REACH)
   if at.is_finite():break
  if at.is_finite():break
 assert(at.is_finite())
 inv.commit_ground(id,at)
 var body:RigidBody3D=inv.records[id].body
 var limit:float=g.physics_clock+5.
 while not g._utility_hack_allowed(id) and g.physics_clock<limit:await test.physics_frame
 assert(g._utility_hack_allowed(id))
 var delta:Vector3=body.global_position-w.player.global_position
 w.girl.rotation.y=atan2(delta.x,delta.z)
 var pin:Vector2=g.direct_hack._artifact_at(body)
 assert(pin.is_finite())
 test.motion(Vector2(1100,300),false)
 await test.frames(3)
 assert(g.direct_hack._choose().get("id","")==id,str([id,g.direct_hack._choose(),g.direct_hack._artifact_candidates()]))
 test.tap(KEY_E)
 # Delays are real time, independent of the hourglass's physics gear.
 limit=g.physics_clock+3.1
 while not ui.editor.visible and g.physics_clock<limit:await test.physics_frame
 assert(ui.editor.visible and ui.editor.id==editor_id and g.direct_hack.utility_lease_valid(editor_id),str([id,g.direct_hack.pending,g.direct_hack.lease]))
 return pin

static func pickup(test:SceneTree,id:String):
 var g:Node=test.g
 var body:RigidBody3D=g.inventory.records[id].body
 var pin:Vector2=g.direct_hack._artifact_at(body)
 assert(pin.is_finite())
 test.motion(pin,false);test.tap(KEY_F);await test.frames(4)
 assert(g.inventory.carried(id) and g.active_tool==id)
