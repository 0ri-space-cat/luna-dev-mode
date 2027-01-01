extends Node
## F6 observation camera: observation and physical authority are separate.
## The two authored modes own the existing orthographic Camera3D transform.
## No screen overlay or observer-body possession is substituted for FOLLOW.
const FOLLOW:="FOLLOW"
const LOCKED:="LOCKED"
const Lake=preload("res://world/lake_stage.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const EDITOR_ID:="CAMERA"
var world:Node3D
var gameplay:Node
var mode:=FOLLOW
var target_id:=""
var released_luna:=false
var lock_transform:=Transform3D.IDENTITY
var lock_size:=0.
var mode_flash:=0.
var previous_region:=""
var camera_editor_body:WeakRef
var roam_anchor:=Vector3.ZERO
var roam_goal:=Vector3.INF
var roam_wait:=0.
var roam_attempt:=0.
var rng:=RandomNumberGenerator.new()

func setup(g:Node):
 gameplay=g;world=g.world;name="WorldObservationCamera"
 previous_region="MEADOWS"
 rng.seed=3017

func region()->String:
 if is_instance_valid(world.temporal_realm) and is_instance_valid(world.temporal_realm.realm) and world.temporal_realm.realm.active:return world.temporal_realm.realm.ID
 return "DUPLICATION_LAKE" if is_instance_valid(world.lake) and world.lake.inside else "MEADOWS"

func allows_phantom_focus()->bool:
 return mode==FOLLOW and target_id.is_empty() and not released_luna

func _candidate(id:String)->Node3D:
 if region()=="META_WHITE_VOID":return null
 var body:Node3D=gameplay.foxes.get(id)
 if not is_instance_valid(body) and is_instance_valid(world.lake):body=world.lake.clones.get(id)
 if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_visible_in_tree():return null
 if (body.global_position.x>20.)!=(region()=="DUPLICATION_LAKE"):return null
 if "stored" in body and body.stored:return null
 if "portal_in_transit" in body and body.portal_in_transit:return null
 if body.has_method("portal_pending") and body.portal_pending():return null
 if body.has_method("get_parameter") and not bool(body.get_parameter("alive")):return null
 if "action" in body and body.action=="BIRTH":return null
 return body

func subject()->Node3D:
 if target_id.is_empty():return world.player
 var body:=_candidate(target_id)
 if not is_instance_valid(body):
  target_id=""
  _restore_luna()
  return world.player
 return body

func size_of(body:Node3D)->float:
 if body==world.player:return world.physical_size
 if "size_current" in body:return float(body.size_current)
 if "body_size" in body:return float(body.body_size)
 return 1.

func observes_point(point:Vector3)->bool:
 if not point.is_finite() or not is_instance_valid(world.camera) or not world.camera.is_inside_tree() or world.camera.is_position_behind(point):return false
 return world.camera.is_position_in_frustum(point) and world.get_viewport().get_visible_rect().has_point(world.camera.unproject_position(point))

func observes_bounds(box:AABB)->bool:
 # Actual orthographic projected box against the viewport, independent of
 # Luna's eyelids or sight powers. Not a line-of-sight test.
 if not box.position.is_finite() or not box.size.is_finite():return false
 var rect:=Rect2()
 var exists:=false
 for i in 8:
  var p:=box.get_endpoint(i)
  var depth:float=-(world.camera.to_local(p)).z
  if depth<world.camera.near or depth>world.camera.far:continue
  var screen:Vector2=world.camera.unproject_position(p)
  if not exists:rect=Rect2(screen,Vector2.ZERO);exists=true
  else:rect=rect.expand(screen)
 return exists and world.get_viewport().get_visible_rect().intersects(rect.grow(.5),true)

func _body_bounds(body:Node3D)->AABB:
 var at:=body.global_position
 var size:=size_of(body)
 return AABB(at-Vector3(.34*size,0.,.34*size),Vector3(.68*size,1.05*size,.68*size))

func choices()->Array[Dictionary]:
 var result:Array[Dictionary]=[{"name":"Луна","value":""}]
 var ids:Array=gameplay.foxes.keys()
 if is_instance_valid(world.lake):ids.append_array(world.lake.clones.keys())
 for id:String in ids:
  var body:=_candidate(id)
  if not is_instance_valid(body):continue
  if id!=target_id and not observes_bounds(_body_bounds(body)):continue
  var title:String=body.species_label if "species_label" in body else "Луна"
  result.append({"name":title+" · "+id,"value":id})
 return result

func spec()->Dictionary:
 var portrait:Texture2D=gameplay.hud.tool_preview_texture("camera")
 if portrait==null:portrait=preload("res://assets/meadows_slice/ui/tools/showcase/camera.webp")
 var fields:Array[Dictionary]=[
  {"id":"CAMERA_MODE","label":"CAMERA_MODE","caption_ru":"Режим камеры","kind":"enum","value":mode,"choices":[{"name":"FOLLOW","value":FOLLOW},{"name":"LOCKED","value":LOCKED}]},
  {"id":"FOLLOW_TARGET","label":"FOLLOW_TARGET","caption_ru":"Цель наблюдения","kind":"enum","value":target_id,"choices":choices()}]
 return {"title":"Камера наблюдения","portrait":portrait,"tabs":{"Камера":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true}

func _can_edit()->bool:
 if gameplay.active_tool!="wand" or not gameplay.eyes_open() or not gameplay.wands.hack_wand_developer() or gameplay.portals.player_transit.active():return false
 return gameplay.wands._near_ground("camera",gameplay.inventory.REACH)

func try_open(screen:Vector2)->bool:
 if gameplay.inventory.pointed_tool(screen)!="camera":return false
 # The physical object consumes an attempted hack even if the current
 # authority cannot edit it. It is never a click-to-walk fallthrough.
 if not _can_edit():return true
 camera_editor_body=weakref(gameplay.inventory.records["camera"].body)
 gameplay.cancel_pointer();gameplay.click_goal=Vector3.INF;gameplay.click_run=false
 gameplay.show_tool(gameplay.inventory.records["camera"].body.global_position)
 gameplay.hud.show_hack(EDITOR_ID,spec(),screen)
 return true

func commit(values:Dictionary)->bool:
 if not gameplay.hud.editor.visible or gameplay.hud.editor.id!=EDITOR_ID:return false
 if not gameplay.direct_hack.slot_lease_valid(EDITOR_ID) and (camera_editor_body==null or not _can_edit() or camera_editor_body.get_ref()!=gameplay.inventory.records["camera"].body):return false
 for key:String in values:
  if key not in ["CAMERA_MODE","FOLLOW_TARGET"]:return false
 var next_mode:Variant=values.get("CAMERA_MODE",mode)
 var next_subject:Variant=values.get("FOLLOW_TARGET",target_id)
 if not configure(next_mode,next_subject):
  gameplay.hud.editor.validation_error="Недопустимая цель наблюдения."
  return false
 camera_editor_body=null
 gameplay.hud.close_hack()
 return true

func configure(new_mode:Variant,new_target:Variant)->bool:
 if not new_mode is String or new_mode not in [FOLLOW,LOCKED] or not new_target is String:return false
 if not choices().any(func(row):return row.value==new_target):return false
 if new_mode==LOCKED and mode!=LOCKED:
  lock_transform=world.camera.global_transform;lock_size=world.camera.size
 if new_mode!=mode:mode_flash=.36
 mode=new_mode;target_id=new_target
 _reconcile()
 return true

func toggle()->bool:
 if gameplay.active_tool!="camera" or not gameplay.tool_is_carried("camera") or gameplay.modal() or not gameplay.eyes_open() or released_luna or gameplay.portals.player_transit.active():return false
 var next:=LOCKED if mode==FOLLOW else FOLLOW
 if not configure(next,target_id):return false
 gameplay.show_tool(world.player.global_position+world.girl.global_basis.z)
 gameplay.tool_show=.62
 return true

func _reconcile():
 if mode==LOCKED or target_id.is_empty():
  _restore_luna();return
 if released_luna:return
 # No PLAYER-controlled fauna source exists in this F5 build. The camera
 # releases only Luna and never modifies a creature's record/AI/control.
 released_luna=true;roam_anchor=world.player.global_position;roam_goal=Vector3.INF
 roam_wait=.0;roam_attempt=0.
 gameplay.cancel_pointer();gameplay.click_goal=Vector3.INF;gameplay.click_run=false
 gameplay.magic_held=false;gameplay.tool_show=0.;world.jump_queued=false
 if is_instance_valid(gameplay.eyes):gameplay.eyes.release(true)

func _restore_luna():
 if not released_luna:return
 released_luna=false;roam_goal=Vector3.INF;roam_wait=0.
 gameplay.cancel_pointer();gameplay.click_goal=Vector3.INF;gameplay.click_run=false
 gameplay.magic_held=false;world.jump_queued=false

func return_to_luna():
 target_id="";mode=FOLLOW;camera_editor_body=null;mode_flash=0.
 _restore_luna()

func region_reset():
 previous_region=region()
 return_to_luna()
 # The cave's authored opening shot is static. Unlock through the same
 # physical camera, not an automatic crop outside the existing artwork.
 if previous_region=="DUPLICATION_LAKE":
  mode=LOCKED;lock_transform=world.camera.global_transform;lock_size=world.camera.size

func update_region():
 if previous_region!=region():region_reset()
 subject()

func present(dt:float):
 mode_flash=maxf(0.,mode_flash-dt)
 if is_instance_valid(gameplay.hud):
  gameplay.hud.utility_artifacts.camera_locked=mode==LOCKED
  gameplay.hud.utility_artifacts.camera_change=mode_flash

func apply_lock()->bool:
 update_region()
 if mode!=LOCKED:return false
 world.camera.global_transform=lock_transform;world.camera.size=lock_size
 return true

func lake_follow(dt:float,body:Node3D,observed:Vector3):
 # The existing lake plate is 1280×800. At native viewport proportions
 # the fixed orthographic camera sees a central 720 px first; clamp follow
 # by the real viewport footprint so no blank margins are invented.
 world.camera_ratio=move_toward(world.camera.size/Stage.HEIGHT,world.view_ratio,dt*.72)
 var ratio:float=world.camera_ratio
 var size:float=Stage.HEIGHT*ratio
 var viewport:Vector2=world.get_viewport().get_visible_rect().size
 var half:=Vector2(size*viewport.x/maxf(1.,viewport.y),size)*.5/Stage.UNIT
 var limit:Vector2=(Lake.VIEW*.5-half).max(Vector2.ZERO)
 var ref:Vector2=Lake.source_point(observed+Vector3.UP*.43*size_of(body))-Lake.VIEW*.5
 var wanted:=ref.clamp(-limit,limit)
 world.camera_pan=world.camera_pan.lerp(wanted,1.-exp(-dt*9.)).clamp(-limit,limit)
 world.camera.size=size
 world.camera.position=Lake.FOCUS+world.camera.basis.z*Stage.DISTANCE+(Vector3.RIGHT*world.camera_pan.x-Vector3(0,Stage.C,-Stage.S)*world.camera_pan.y)*Stage.UNIT

func autonomous_direction(dt:float)->Vector2:
 if not released_luna:return Vector2.ZERO
 # Collision-bound, modest autonomous wander at ordinary walking speed.
 # A released Luna is not a disabled body; no teleport or puzzle action.
 if gameplay.modal():return Vector2.ZERO
 var at:Vector3=world.player.global_position
 roam_wait=maxf(0.,roam_wait-dt);roam_attempt-=dt
 if roam_goal.is_finite() and (at.distance_to(roam_goal)<.14 or roam_attempt<=0.):
  roam_goal=Vector3.INF;roam_wait=rng.randf_range(.24,.62)
 if roam_wait>0.:return Vector2.ZERO
 if not roam_goal.is_finite():
  for i in 14:
   var a:=rng.randf_range(-PI,PI)
   var point:=roam_anchor+Vector3(cos(a),0.,sin(a))*rng.randf_range(.65,1.55)
   point=gameplay.floor_point(point)
   if not point.is_finite() or world.stage.in_water(point) or at.distance_to(point)<.35:continue
   var query:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.28,point+Vector3.UP*.28,1|4|8)
   query.exclude=[world.player.get_rid()]
   if not world.get_world_3d().direct_space_state.intersect_ray(query).is_empty():continue
   roam_goal=point;roam_attempt=2.7;break
 if not roam_goal.is_finite():return Vector2.ZERO
 return Vector2(roam_goal.x-at.x,roam_goal.z-at.z).normalized()*.66

func route_released_input(e:InputEvent)->bool:
 if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_HOME and not gameplay.modal():
  return_to_luna();return true
 if not released_luna:return false
 if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_ESCAPE:
  if gameplay.modal():return false # close the actual modal first
  return_to_luna();return true
 return e is InputEventKey or e is InputEventMouseButton
