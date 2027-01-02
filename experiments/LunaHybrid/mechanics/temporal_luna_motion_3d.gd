extends RefCounted
## Ordinary movement only. The same native CharacterBody and skeletal rig
## are witnessed; no simulated floor, animation timers or recreated meshes.
# Godot's full-precision JSON parser can change the last binary bit of
# a decimal across another encode/decode. Normalize at far below the
# native physics tolerance; the actual pose retains full precision.
static func _normalized(v:Variant)->Variant:
 if v is int or v is float:return "@n:"+str(roundi(float(v)*1.e7)) if absf(float(v))<1.e9 else "@large:"+String.num(float(v),6)
 if v is Array:
  var items:Array=[]
  for item in v:items.append(_normalized(item))
  return items
 if v is Dictionary:
  var items:Dictionary={}
  for key in v:items[str(key)]=_normalized(v[key])
  return items
 return v
static func _canon(v:Variant)->String:return JSON.stringify(_normalized(v),"",true,true)
static func _v(v:Vector3)->Array:return [v.x,v.y,v.z]
static func _q(v:Quaternion)->Array:return [v.x,v.y,v.z,v.w]
static func _n(v:Variant,lo:float,hi:float)->bool:return (v is float or v is int) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi
static func _numbers(v:Variant,n:int,lo:float,hi:float)->bool:
 return v is Array and v.size()==n and v.all(func(x):return _n(x,lo,hi))
static func _pt(v:Array)->Vector3:return Vector3(v[0],v[1],v[2])
static func _quat(v:Array)->Quaternion:return Quaternion(v[0],v[1],v[2],v[3])
static func identity(w:Node,subject:CharacterBody3D=null)->Array:
 var actor:CharacterBody3D=w.player if subject==null else subject
 var local_state:RefCounted=w.body_state_for(actor)
 return [str(actor.get_instance_id()),str(actor.get_rid().get_id()),str(local_state.model_for(actor).get_instance_id()),str(local_state.model_for(actor).rig.get_instance_id()),str(local_state.collider_for(actor).get_instance_id()),str(local_state.collider_for(actor).shape.get_rid().get_id())]
static func permanent_floor(w:Node,p:Vector3,subject:CharacterBody3D=null)->Dictionary:
 var actor:CharacterBody3D=w.player if subject==null else subject
 var stage:Node3D=w.lake.cave if p.x>20. else w.lake.meadow
 if not stage.is_walkable(p):return {}
 var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.15,p-Vector3.UP*6.,1);q.exclude=[actor.get_rid()]
 var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
 if hit.is_empty() or not hit.collider is StaticBody3D or hit.collider.has_meta("temporary_alchemy_support") or hit.normal.y<cos(actor.floor_max_angle):return {}
 return hit
static func permitted_air(w:Node,p:Vector3,v:Vector3,subject:CharacterBody3D=null)->bool:
 var hit:=permanent_floor(w,p,subject);var stage:Node3D=w.lake.cave if p.x>20. else w.lake.meadow
 return not hit.is_empty() and not stage.in_water(hit.position) and p.y>=float(hit.position.y)-.015 and p.y-float(hit.position.y)<=4. and absf(v.y)<=20. and Vector2(v.x,v.z).length()<=25.
static func live_ordinary(w:Node,subject:CharacterBody3D=null)->bool:
 var actor:CharacterBody3D=w.player if subject==null else subject
 var local_state:RefCounted=w.body_state_for(actor)
 if local_state.history_contact_pending>=0 or local_state.jump_queued:return false
 if actor.is_on_floor():return true
 if actor.has_meta("alchemy_glide_active") or actor.has_meta("alchemy_glide_lift") or actor.has_meta("alchemy_ghost_flight") or actor.has_meta("alchemy_jet_active") or actor.has_meta("alchemy_jet_thrust"):return false
 return permitted_air(w,actor.global_position,actor.velocity,subject)
static func _motion_fields(w:Node,subject:CharacterBody3D=null)->Dictionary:
 var actor:CharacterBody3D=w.player if subject==null else subject
 var local_state:RefCounted=w.body_state_for(actor)
 return {"position":_v(actor.global_position),"velocity":_v(actor.velocity),"yaw":local_state.model_for(actor).rotation.y,"size":local_state.physical_size,"size_goal":local_state.size_goal,"size_velocity":local_state.size_velocity,"phase":local_state.phase,"amount":local_state.amount,"sprint":local_state.sprint,"air":local_state.air}
static func presentation(w:Node,subject:CharacterBody3D=null)->Dictionary:
 var actor:CharacterBody3D=w.player if subject==null else subject
 var local_state:RefCounted=w.body_state_for(actor)
 var t:Node3D=local_state.model_for(actor);var gait:RefCounted=t.gait;var secondary:RefCounted=t.secondary
 var feet:Dictionary={};var targets:Dictionary={};var springs:Dictionary={};var bones:Array=[]
 for id in gait.feet:
  var row:Dictionary=gait.feet[id].duplicate(true)
  for key in ["anchor","point","start","end"]:row[key]=_v(row[key])
  feet[str(id)]=row
 for id:String in t.last_foot_targets:
  var row:Dictionary=t.last_foot_targets[id].duplicate(true)
  for key in ["goal","world"]:row[key]=_v(row[key])
  targets[id]=row
 for id:String in secondary.states:
  var row:Dictionary=secondary.states[id];springs[id]={"angle":_v(row.angle),"speed":_v(row.speed)}
 for i in t.rig.get_bone_count():
  bones.append([_v(t.rig.get_bone_pose_position(i)),_q(t.rig.get_bone_pose_rotation(i)),_v(t.rig.get_bone_pose_scale(i))])
 return {"clock":w.clock,"grounded":actor.is_on_floor(),"identity":identity(w,subject),"fields":_motion_fields(w,subject),"bones":bones,"lids":[t.natural_lid_index,t.held_eye_amount,t.nap_eye_amount],"wand":[_v(t.wand.position),_v(t.wand.rotation),_v(t.wand.scale),t.wand.visible],"gait":{"feet":feet,"initialized":gait.initialized,"root":_v(gait.last_root) if gait.last_root.is_finite() else null,"grounded_last":gait.grounded_last,"forced_steps":gait.forced_steps,"targets":targets},"secondary":{"springs":springs,"velocity":_v(secondary.prev_velocity),"yaw":secondary.prev_yaw,"initialized":secondary.initialized,"accel":_v(secondary.last_accel),"turn":secondary.last_turn}}
static func capture(w:Node,subject:CharacterBody3D=null)->Dictionary:
 if not live_ordinary(w,subject):return {}
 return presentation(w,subject)
static func witness(w:Node,subject:CharacterBody3D=null)->Array:
 var row:=capture(w,subject)
 return [] if row.is_empty() else [row.identity,_canon(row).sha256_text()]
static func verifies(row:Variant,mark:Variant)->bool:
 return row is Dictionary and row.get("identity") is Array and mark is Array and mark.size()==2 and _canon(mark)==_canon([row.identity,_canon(row).sha256_text()])
static func _valid_pose(w:Node,r:Dictionary,subject:CharacterBody3D=null,expected_identity:Array=[])->bool:
 var actor:CharacterBody3D=w.player if subject==null else subject
 var local_state:RefCounted=w.body_state_for(actor)
 if r.size()!=9 or not r.has_all(["clock","grounded","identity","fields","bones","lids","wand","gait","secondary"]) or not r.grounded is bool or _canon(r.identity)!=_canon(identity(w,subject) if expected_identity.is_empty() else expected_identity) or not _n(r.clock,0.,1.e12):return false
 if not r.bones is Array or r.bones.size()!=local_state.model_for(actor).rig.get_bone_count():return false
 for bone in r.bones:
  if not bone is Array or bone.size()!=3 or not _numbers(bone[0],3,-10.,10.) or not _numbers(bone[1],4,-1.001,1.001) or not _numbers(bone[2],3,.001,8.) or absf(_quat(bone[1]).length_squared()-1.)>.003:return false
 if not r.lids is Array or r.lids.size()!=3 or not _n(r.lids[0],0.,5.) or int(r.lids[0])!=float(r.lids[0]) or not _n(r.lids[1],0.,1.) or not _n(r.lids[2],0.,1.):return false
 if not r.wand is Array or r.wand.size()!=4 or not _numbers(r.wand[0],3,-10.,10.) or not _numbers(r.wand[1],3,-20.,20.) or not _numbers(r.wand[2],3,.001,8.) or not r.wand[3] is bool:return false
 if not r.gait is Dictionary or r.gait.size()!=6 or not r.gait.get("initialized") is bool or not r.gait.get("grounded_last") is bool or not _n(r.gait.get("forced_steps"),0.,1.e9) or (r.gait.get("root")!=null and not _numbers(r.gait.root,3,-250.,250.)) or not r.gait.get("feet") is Dictionary or not r.gait.get("targets") is Dictionary:return false
 for key:String in r.gait.feet:
  var foot:Variant=r.gait.feet[key]
  if key not in ["-1","1"] or not foot is Dictionary or foot.size()!=11:return false
  for k in ["anchor","point","start","end"]:
   if not _numbers(foot.get(k),3,-250.,250.):return false
  for k in ["swing","forced","support"]:
   if not foot.get(k) is bool:return false
  for k in ["forced_age","duration","lift","toe"]:
   if not _n(foot.get(k),-1.,10.):return false
 for key:String in r.gait.targets:
  var foot:Variant=r.gait.targets[key]
  if key not in ["L","R"] or not foot is Dictionary or foot.size()!=4 or not _numbers(foot.get("goal"),3,-10.,10.) or not _numbers(foot.get("world"),3,-250.,250.) or not foot.get("support") is bool or not _n(foot.get("toe"),-2.,2.):return false
 if not r.secondary is Dictionary or r.secondary.size()!=6 or not r.secondary.get("initialized") is bool or not r.secondary.get("springs") is Dictionary or not _numbers(r.secondary.get("velocity"),3,-80.,80.) or not _numbers(r.secondary.get("accel"),3,-35.,35.) or not _n(r.secondary.get("yaw"),-100.,100.) or not _n(r.secondary.get("turn"),-5.01,5.01):return false
 for key:String in r.secondary.springs:
  var spring:Variant=r.secondary.springs[key]
  if not local_state.model_for(actor).joints.has(key) or not (key.begins_with("Hat") or key.begins_with("Hair")) or not spring is Dictionary or spring.size()!=2 or not _numbers(spring.get("angle"),3,-1.,1.) or not _numbers(spring.get("speed"),3,-150.,150.):return false
 return true
static func _binding(row:Dictionary,player:Dictionary)->bool:
 if not row.get("fields") is Dictionary or row.fields.size()!=10:return false
 for key:String in row.fields:
  if not player.has(key) or _canon(player[key])!=_canon(row.fields[key]):return false
 return true
static func _raw_ground(w:Node,player:Dictionary,subject:CharacterBody3D=null)->Dictionary:
 var actor:CharacterBody3D=w.player if subject==null else subject
 if not actor.is_on_floor() or not _numbers(player.get("position"),3,-250.,250.) or not _numbers(player.get("velocity"),3,-80.,80.):return {}
 var p:=_pt(player.position);var support:=permanent_floor(w,p,subject)
 if support.is_empty():
  if p.distance_to(actor.global_position)>.08:return {}
 elif absf(p.y-float(support.position.y))>.16 and p.distance_to(actor.global_position)>.08:return {}
 return {"grounded":true,"pose":{}}
static func plan(w:Node,player:Dictionary,row:Variant,historical:bool,mark:Array,subject:CharacterBody3D=null)->Dictionary:
 var actor:CharacterBody3D=w.player if subject==null else subject
 var current_ground:bool=actor.is_on_floor()
 if row==null:return _raw_ground(w,player,subject)
 if not row is Dictionary or not row.get("grounded") is bool:return {}
 if not historical or mark.is_empty():
  if current_ground and row.grounded:return _raw_ground(w,player,subject)
  # Exact live airborne rollback preflight; not modified raw motion.
  if not current_ground and not row.grounded and _binding(row,player) and _canon(row)==_canon(capture(w,subject)) and _valid_pose(w,row,subject):
   return {"grounded":false,"pose":row.duplicate(true)}
  return {}
 if not verifies(row,mark) or not _valid_pose(w,row,subject) or not _binding(row,player):return {}
 if not row.grounded and not permitted_air(w,_pt(player.position),_pt(player.velocity),subject):return {}
 if row.grounded:
  var support:=permanent_floor(w,_pt(player.position),subject)
  if not current_ground and (support.is_empty() or absf(_pt(player.position).y-float(support.position.y))>.08):return {}
 return {"grounded":row.grounded,"pose":row.duplicate(true)}
# Historical recreation has a different native body/rig/capsule. The
# immutable old visual receipt is validated against the shared authored
# skeleton, never used as the new body's process identity. CloneHistory
# separately proves provenance and actual destination geometry.
static func plan_recreated(w:Node,fields:Dictionary,row:Variant,mark:Array,old_instance:String)->Dictionary:
 if not row is Dictionary or not row.get("grounded",false) or not verifies(row,mark) or not row.get("identity") is Array or row.identity.size()!=6 or row.identity[0]!=old_instance:return {}
 if not row.identity.all(func(id):return id is String and id.is_valid_int() and id.to_int()>0):return {}
 if not _valid_pose(w,row,w.canonical_luna,mark[0]) or not _binding(row,fields):return {}
 if not _numbers(fields.get("position"),3,-250.,250.):return {}
 var at:=_pt(fields.position);var support:=permanent_floor(w,at,w.canonical_luna)
 if support.is_empty() or absf(at.y-float(support.position.y))>.16:return {}
 return {"grounded":true,"pose":row.duplicate(true),"recreated":true}
static func apply(w:Node,row:Dictionary,subject:CharacterBody3D=null):
 var actor:CharacterBody3D=w.player if subject==null else subject
 var local_state:RefCounted=w.body_state_for(actor)
 var t:Node3D=local_state.model_for(actor);var gait:RefCounted=t.gait;var secondary:RefCounted=t.secondary
 w.clock=float(row.clock)
 gait.feet.clear()
 for id:String in row.gait.feet:
  var foot:Dictionary=row.gait.feet[id].duplicate(true)
  for k in ["anchor","point","start","end"]:foot[k]=_pt(foot[k])
  gait.feet[int(id)]=foot
 gait.initialized=row.gait.initialized;gait.last_root=_pt(row.gait.root) if row.gait.root!=null else Vector3.INF;gait.grounded_last=row.gait.grounded_last;gait.forced_steps=int(row.gait.forced_steps)
 t.last_foot_targets.clear()
 for id:String in row.gait.targets:
  var foot:Dictionary=row.gait.targets[id].duplicate(true)
  for k in ["goal","world"]:foot[k]=_pt(foot[k])
  t.last_foot_targets[id]=foot
 secondary.states.clear()
 for id:String in row.secondary.springs:secondary.states[id]={"angle":_pt(row.secondary.springs[id].angle),"speed":_pt(row.secondary.springs[id].speed)}
 secondary.prev_velocity=_pt(row.secondary.velocity);secondary.prev_yaw=float(row.secondary.yaw);secondary.initialized=row.secondary.initialized;secondary.last_accel=_pt(row.secondary.accel);secondary.last_turn=float(row.secondary.turn)
 for i in row.bones.size():
  var bone:Array=row.bones[i];t.rig.set_bone_pose_position(i,_pt(bone[0]));t.rig.set_bone_pose_rotation(i,_quat(bone[1]));t.rig.set_bone_pose_scale(i,_pt(bone[2]))
 t.natural_lid_index=int(row.lids[0]);t.held_eye_amount=float(row.lids[1]);t.nap_eye_amount=float(row.lids[2]);t._update_lids()
 t.wand.position=_pt(row.wand[0]);t.wand.rotation=_pt(row.wand[1]);t.wand.scale=_pt(row.wand[2]);t.wand.visible=row.wand[3];t.rig.force_update_all_bone_transforms()
static func matches(w:Node,row:Dictionary,subject:CharacterBody3D=null)->bool:
 var actor:CharacterBody3D=w.player if subject==null else subject
 var local_state:RefCounted=w.body_state_for(actor)
 var actual:=presentation(w,subject)
 # The engine's cached contact may describe the previous transform until
 # the next actual move_and_slide. The pending reconciliation isn't a
 # manufactured contact; the validated target mode owns just that sweep.
 if local_state.history_contact_pending>=0:actual.grounded=bool(local_state.history_contact_pending)
 var bones:Array=actual.bones;actual.erase("bones");var wanted:=row.duplicate(true);wanted.erase("bones")
 if _canon(actual)!=_canon(wanted):return false
 for i in bones.size():
  var a:Array=bones[i];var b:Array=row.bones[i]
  if not _pt(a[0]).is_equal_approx(_pt(b[0])) or not _quat(a[1]).is_equal_approx(_quat(b[1])) or not _pt(a[2]).is_equal_approx(_pt(b[2])):return false
 return true
