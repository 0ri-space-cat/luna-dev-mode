extends RefCounted
const Receipt=preload("res://mechanics/lake_item_receipts_3d.gd")
const Lake=preload("res://world/lake_stage.gd")
const CopyFX=preload("res://mechanics/lake_item_copy_fx_3d.gd")
var owner:Node3D
var ledger:Dictionary={}
var pending:Dictionary={}
func setup(lake:Node3D):
 owner=lake
func snapshot()->Dictionary:return ledger.duplicate(true)
func apply_snapshot(value:Dictionary):ledger=value.duplicate(true)
func pockets()->Node:return owner.world.gameplay.pockets
func eligible(r:Dictionary)->bool:
 var p:=pockets()
 return not r.is_empty() and p.records.get(r.get("id",""),{})==r and r.get("kind") in ["food","drink"] and is_instance_valid(r.get("body")) and not p.size_busy(r) and not p.busy() and not p.gameplay.direct_hack.dragging_subject(r.body) and p.gameplay.pull_target!=r.body
func contact(screen:Vector2,r:Dictionary)->Vector3:
 var w:Node3D=owner.world;var p:=pockets()
 if not owner.inside or w.player_outside or not p.get_viewport().get_visible_rect().has_point(screen) or not p.ui.hud.hit(screen).is_empty():return Vector3.INF
 var start:Vector3=w.camera.project_ray_origin(screen)
 var direction:Vector3=w.camera.project_ray_normal(screen)
 var ray:=PhysicsRayQueryParameters3D.create(start,start+direction*70.,1|4|8)
 ray.exclude=[w.player.get_rid(),r.body.get_rid()]
 var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
 if hit.is_empty() or not hit.collider is StaticBody3D or absf(direction.y)<.0001:return Vector3.INF
 var distance:float=(.02-start.y)/direction.y
 if distance<0. or start.distance_to(hit.position)+.01<distance:return Vector3.INF
 var point:Vector3=start+direction*distance
 if not owner.cave.copy_water(point) or Vector2(point.x,point.z).distance_to(Vector2(w.player.position.x,w.player.position.z))>p.REACH:return Vector3.INF
 var reach:=PhysicsRayQueryParameters3D.create(w.player.global_position+Vector3.UP*.43,point+Vector3.UP*.03,1|4|8);reach.exclude=[w.player.get_rid(),r.body.get_rid()]
 if not w.get_world_3d().direct_space_state.intersect_ray(reach).is_empty():return Vector3.INF
 return point
func density()->float:
 var result:=0.
 if not is_instance_valid(pockets()):return result
 for r:Dictionary in pockets().records.values():
  if r.slot<0 and is_instance_valid(r.body) and r.body.global_position.x>20.:result+=cost(r)
 return result
func cost(r:Dictionary)->float:return owner._density_cost(float(r.size_current))
func live_copies()->int:
 var count:=0
 if not is_instance_valid(pockets()):return count
 for id:String in pockets().records:
  if not Receipt.receipt(id,ledger).is_empty():count+=1
 return count
func live_fauna_copies()->int:
 var count:=0
 for b:RigidBody3D in owner.world.gameplay.foxes.values():
  if is_instance_valid(b) and str(b.get_meta(&"profile_spawn_origin",""))=="lake_copy":count+=1
 return count
func clear_anchor(r:Dictionary,anchor:Vector3)->bool:
 if not anchor.is_finite() or not owner.cave.is_walkable(anchor) or owner.cave.in_water(Vector3(anchor.x,0.,anchor.z)):return false
 var shape:BoxShape3D=r.collider.shape
 var space:=owner.world.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
 var half:Vector3=shape.size*.5
 var ray:=PhysicsRayQueryParameters3D.create(anchor+Vector3.UP*.15,anchor-Vector3.UP*(half.y+.22),1)
 ray.exclude=[r.body.get_rid()]
 var floor:=space.intersect_ray(ray)
 if floor.is_empty() or not floor.collider is StaticBody3D or floor.normal.y<.65 or absf(anchor.y-float(floor.position.y)-half.y-.075)>.025:return false
 for x:float in [-half.x*.85,0.,half.x*.85]:
  for z:float in [-half.z*.85,0.,half.z*.85]:
   var pt:=Vector3(anchor.x+x,0.,anchor.z+z)
   if not owner.cave.is_walkable(pt) or owner.cave.in_water(pt):return false
   var edge:=PhysicsRayQueryParameters3D.create(Vector3(pt.x,anchor.y+.12,pt.z),Vector3(pt.x,anchor.y-half.y-.22,pt.z),1);edge.exclude=[r.body.get_rid()]
   var support:=space.intersect_ray(edge)
   if support.is_empty() or not support.collider is StaticBody3D or support.normal.y<.65 or absf(float(support.position.y)-float(floor.position.y))>.08:return false
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,anchor);q.collision_mask=1|2|4|8;q.exclude=[r.body.get_rid()]
 if not space.intersect_shape(q,1).is_empty():return false
 return pockets()._release_clear(r,anchor)
func free_shore(r:Dictionary,near:Vector3,other:=Vector3.INF)->Vector3:
 var px:=Lake.source_point(near)
 var start:=Vector2(px.x,Lake.shore_y(px.x)+12.)
 var gap:=maxf(68.,maxf(r.collider.shape.size.x,r.collider.shape.size.z)/Lake.UNIT+12.)
 for off:Vector2 in [Vector2.ZERO,Vector2(gap,0),Vector2(-gap,0),Vector2(0,gap),Vector2(gap,gap),Vector2(-gap,gap),Vector2(0,gap*2.)]:
  var pos:=Lake.ground_point(start+off);pos.y=owner.cave.height_at(Vector2(pos.x,pos.z),-99.)
  if pos.y< -4.:continue
  pos.y+=float(r.collider.shape.size.y)*.5+.075
  if r.slot<0 and Vector2(pos.x,pos.z).distance_to(Vector2(r.body.global_position.x,r.body.global_position.z))<maxf(r.collider.shape.size.x,r.collider.shape.size.z)+.04:continue
  if other.is_finite() and Vector2(pos.x,pos.z).distance_to(Vector2(other.x,other.z))<maxf(r.collider.shape.size.x,r.collider.shape.size.z)*1.5+.08:continue
  if clear_anchor(r,pos):return pos
 return Vector3.INF
func permits_factory(id:String,kind:String,effects:Array,slot:int,anchor:Vector3,value:Dictionary)->bool:
 return not pending.is_empty() and pending.id==id and pending.kind==kind and pending.effects==effects and slot==-1 and pending.anchor==anchor and pending.value==value
func copy(r:Dictionary,point:Vector3,from_dip:=false,original_anchor:=Vector3.INF)->bool:
 if not eligible(r) or not owner.cave.copy_water(point) or owner.global_cooldown>0. or float(owner.cooldowns.get(r.id,0.))>0. or live_fauna_copies()+live_copies()>=owner.MAX_FAUNA or owner._density()+cost(r)>owner.DENSITY_BUDGET+.001:return false
 if not from_dip and (r.slot>=0 or r.body.global_position.distance_to(point)>.01):return false
 var records:Array=ledger.get("copies",[])
 if records.size()>=Receipt.MAX_SERIAL:return false
 var p:=pockets();var a:Node=p.gameplay.alchemy
 var remote:Dictionary=p.gameplay.remote_printer.snapshot()
 var form:=Receipt.root_form(r.id,ledger,remote,{"serial":a.serial})
 if form.is_empty():return false
 var anchor:=free_shore(r,point,original_anchor)
 if not anchor.is_finite():return false
 var id:=Receipt.id_for(form,records.size()+1)
 var rec:Dictionary={"parent":r.id,"form":form,"edible":r.edible,"portions":r.portions,"effects":r.effects.duplicate(true)}
 var value:=rec.duplicate(true);value.size=r.size
 pending={"id":id,"kind":r.kind,"effects":r.effects.duplicate(true),"anchor":anchor,"value":value}
 var success:bool=p.create_consumable(id,r.kind,r.effects,-1,anchor,maxi(1,int(r.portions)),value)
 pending={}
 if not success:return false
 records.append(rec);ledger={"copies":records}
 p.records[id].lake_birth=id
 owner.global_cooldown=owner.GLOBAL_INTERVAL;owner.cooldowns[r.id]=owner.COPY_INTERVAL
 _copy_fx(point,p.records[id])
 return true
func _copy_fx(point:Vector3,row:Dictionary={}):
 var effect:=CopyFX.new();owner.cave.add_child(effect)
 var body:RigidBody3D=row.get("body")
 var model:Node3D=row.get("model")
 var shape:CollisionShape3D=row.get("collider")
 effect.begin(owner.cave,owner.world.gameplay.world_clock,point,body.global_position if is_instance_valid(body) else Vector3.INF,body,model,shape.shape.size.y if is_instance_valid(shape) else 1.)
func dip(r:Dictionary,screen:Vector2)->bool:
 if not eligible(r) or owner.world.gameplay.world_clock.simulation_scale()<=0.:return false
 var point:=contact(screen,r)
 if not point.is_finite():return false
 var shore:=free_shore(r,point)
 if not shore.is_finite():return false
 pockets()._place(r,shore)
 if not copy(r,point,true,shore):_copy_fx(point)
 return true
func tick():
 for r:Dictionary in pockets().records.values():
  if not eligible(r) or r.slot>=0 or not r.body.visible or r.body.freeze or float(owner.cooldowns.get(r.id,0.))>0. or pockets().drag.get("id","")==r.id:continue
  var b:RigidBody3D=r.body
  if b.global_position.x<20. or not owner.cave.copy_water(b.global_position):continue
  if copy(r,b.global_position):return
  owner.cooldowns[r.id]=maxf(float(owner.cooldowns.get(r.id,0.)),1.)
