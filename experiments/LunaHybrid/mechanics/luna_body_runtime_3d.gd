extends RefCounted
## Physical body-local state, shared by the authored original and each
## native Lake clone. No active-body reassignment is exposed by this stage.
## Existing scene and profile surfaces delegate to these exact values.
var phase:float=0.
var amount:float=0.
var sprint:float=0.
var air:float=0.
var last_floor:float=0.
var last_input:Vector2=Vector2.ZERO
var jump_queued:bool=false
var history_contact_pending:int=-1
var magic_jump_kind:int=-1
var steps:int=0
var physical_size:float=1.0
var portal_flight:float=0.
var size_goal:float=1.0
var size_velocity:float=0.0
var speed:float=1.25
var gravity_scale:float=1.
var health:float=100.
var max_health:float=100.
# Body-local passive portal routes and native history epoch.
var passive_portal_in_transit:=false
var passive_portal_layer:=0
var passive_portal_mask:=0
var body_history_epoch:=0
var window_slide:=preload("res://mechanics/window_slide_3d.gd").new()
var magnetic_slide:=preload("res://mechanics/magnetic_slide_3d.gd").new()
var _body:WeakRef
var _model:WeakRef
var _collider:WeakRef
var _visual_registration:WeakRef
var _shell_owner:WeakRef
var _shell_stage:WeakRef
func bind_shell_visual(body:CharacterBody3D,model:Node3D,owner:RefCounted,stage:Node3D)->bool:
	if not owns(body) or _model.get_ref()!=model or model.get_parent()!=body or not is_instance_valid(owner) or not is_instance_valid(stage):return false
	var host:Control=owner.get("host")
	if not is_instance_valid(host) or host.get("world")!=body.get_parent():return false
	var authorized:bool=(host.get("frame_runtime")==owner and owner.get("desktop_stage")==stage and owner.get("custody_body")==body and owner.get("custody_model")==model) or (host.get("creature_drag_overlay")==owner and owner.get("stage")==stage and owner.get("parent")==body and owner.get("visual")==model)
	if not authorized:return false
	_shell_owner=weakref(owner);_shell_stage=weakref(stage)
	return true
func clear_shell_visual(owner:RefCounted):
	if _shell_owner!=null and _shell_owner.get_ref()==owner:_shell_owner=null;_shell_stage=null
func _owns_shell_parent(body:CharacterBody3D,model:Node3D,parent:Node)->bool:
	if _shell_owner==null or _shell_stage==null or not is_instance_valid(_shell_owner.get_ref()) or _shell_stage.get_ref()!=parent:return false
	var owner:RefCounted=_shell_owner.get_ref()
	var host:Control=owner.get("host")
	if not is_instance_valid(host) or host.get("world")!=body.get_parent():return false
	return (host.get("frame_runtime")==owner and owner.get("desktop_stage")==parent and owner.get("custody_body")==body and owner.get("custody_model")==model) or (host.get("creature_drag_overlay")==owner and owner.get("stage")==parent and owner.get("parent")==body and owner.get("visual")==model)
func physical_identity(body:CharacterBody3D)->bool:
	return _body!=null and is_instance_valid(body) and _body.get_ref()==body and _collider!=null and is_instance_valid(_collider.get_ref()) and _collider.get_ref().get_parent()==body
func bind_visual_registration(body:CharacterBody3D,model:Node3D,wrapper:Node3D)->bool:
	if not owns(body) or _model.get_ref()!=model or model.get_parent()!=body or wrapper.get_parent()!=body:return false
	_visual_registration=weakref(wrapper)
	return true
func clear_visual_registration(wrapper:Node3D):
	if _visual_registration!=null and _visual_registration.get_ref()==wrapper:_visual_registration=null
func _owns_visual_parent(body:CharacterBody3D)->bool:
	if _model==null or not is_instance_valid(_model.get_ref()):return false
	var parent:Node=_model.get_ref().get_parent()
	if parent==body:return true
	return (_visual_registration!=null and is_instance_valid(parent) and _visual_registration.get_ref()==parent and parent.get_parent()==body) or _owns_shell_parent(body,_model.get_ref(),parent)
func bind_native(body:CharacterBody3D,model:Node3D,collider:CollisionShape3D)->bool:
	if _body!=null or not is_instance_valid(body) or not is_instance_valid(model) or not is_instance_valid(collider):return false
	if model.get_parent()!=body or collider.get_parent()!=body:return false
	_body=weakref(body);_model=weakref(model);_collider=weakref(collider)
	return true
func owns(body:CharacterBody3D)->bool:
	return physical_identity(body) and _owns_visual_parent(body)
func model_for(body:CharacterBody3D)->Node3D:return _model.get_ref() as Node3D if owns(body) else null
func collider_for(body:CharacterBody3D)->CollisionShape3D:return _collider.get_ref() as CollisionShape3D if owns(body) else null
