extends Node
## F6 Remote materialization: real observed consumables, not Catalogue fauna.
## The preserved original 2D PinkRain is only a projected print stencil; the
## committed item is the existing physical 3D pocket model and its own RID.
const State=preload("res://mechanics/remote_printer_state_3d.gd")
const Rain=preload("res://alpha2d/scripts/meadows/pink_rain.gd")
const Icons=preload("res://items3d/item_icon_bank.gd")
const Bank=preload("res://items3d/item_bank_3d.gd")
const Models=preload("res://mechanics/consumable_models_3d.gd")
const Tools=preload("res://tools3d/held_tools.gd")
var game:Node
var world:Node3D
var seen:=false
var prints:Array[String]=[]
var mode:=""
var draft:=""
var ghost:Sprite2D
var layer:CanvasLayer
var preview_shape:BoxShape3D
var pointer:=Vector2.INF
var point:=Vector3.INF
var proxy:Sprite2D
var rain:Node2D
var pending:Dictionary={}
func setup(g:Node):
 game=g;world=g.world
 layer=CanvasLayer.new();layer.layer=2;add_child(layer)
 ghost=Sprite2D.new();ghost.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;layer.add_child(ghost);ghost.hide()
func snapshot()->Dictionary:
 return {} if not seen and prints.is_empty() else {"seen":seen,"prints":prints.duplicate()}
func apply_snapshot(value:Dictionary):
 seen=bool(value.get("seen",false));prints.assign(value.get("prints",[]))
func busy()->bool:return mode!="" or not pending.is_empty() or is_instance_valid(proxy)
func placing()->bool:return mode=="place"
func _ready_for_action(ignore_menu:=false)->bool:
 if not is_instance_valid(game) or world.profile_staging or world.player_outside or not game.eyes_open() or game.health<=0. or game.active_tool!="remote" or not game.tool_is_carried("remote") or get_tree().paused:return false
 if game.pockets.selected() or game.pockets.busy() or not game.inventory.dragging_id.is_empty() or not game.pockets.drag.is_empty() or game.camera_runtime.released_luna or game.portals.player_transit.active() or game.door_runtime.busy() or game.ride.busy() or game.hand_carry.busy() or game.magic_held or game.phantom_wand.active() or world.window_slide.knockdown.active() or world.player.has_meta("alchemy_ice_active") or world.player.has_meta("alchemy_sink_active"):return false
 if game.hud.hud.bag_open or game.hud.hud.map_large or game.hud.hud.wheel_open or game.hud.hud.catalog_open:return false
 return (ignore_menu and game.hud.remote.visible) or not game.hud.is_modal_open()
func discover():
 if seen or world.profile_staging or world.player_outside or not game.eyes_open() or game.modal() or game.hud.hud.map_large or game.hud.hud.catalog_open:return
 for id:String in game.pockets.records:
  var r:Dictionary=game.pockets.records[id]
  if r.kind!="food" or (id!="DONUT" and not id.begins_with("REMOTE_DONUT_")) or r.slot>=0:continue
  var b:RigidBody3D=r.body
  if not is_instance_valid(b) or not b.is_visible_in_tree() or not game.pockets._same_region(b.global_position) or world.camera.is_position_behind(b.global_position):continue
  var screen:Vector2=world.camera.unproject_position(b.global_position)
  if not get_viewport().get_visible_rect().has_point(screen):continue
  var from:Vector3=world.player.global_position+Vector3.UP*.43
  var q:=PhysicsRayQueryParameters3D.create(from,b.global_position,1|4|8);q.exclude=[world.player.get_rid(),b.get_rid()]
  if world.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
   seen=true;return
func can_print(kind:String)->bool:
 return kind==State.DONUT and seen or kind==State.VIAL and game.alchemy.recipe_brewed(State.VIAL)
func icon(kind:String)->Texture2D:
 if kind==State.DONUT:return Icons.food_texture("donut")
 var effects:Array=State.effects(kind)
 return Icons.texture(Icons.dose_key(Bank.family(effects),game.pockets._dose_color(effects)))
func entries()->Array[Dictionary]:
 var out:Array[Dictionary]=[]
 for k:String in [State.DONUT,State.VIAL]:
  if not can_print(k):continue
  var art:Texture2D=icon(k)
  var food:bool=k==State.DONUT
  out.append({"id":k,"category":"Еда" if food else "Зелья","label":"Пончик" if food else "Зелье лечения","art":art,"description":"Съедобный пончик. Одна порция." if food else "Лечит и постепенно восстанавливает здоровье."})
 return out
func open()->bool:
 if busy() or not _ready_for_action():return false
 discover()
 game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false
 mode="menu";game.hud.show_remote_spawner(entries());return true
func begin_placement(kind:String)->bool:
 if mode!="menu" or not _ready_for_action(true) or not can_print(kind):return false
 draft=kind;mode="place"
 var model:Node3D=Models.food("DONUT") if kind==State.DONUT else game.pockets.make_dose_model(State.effects(kind))
 preview_shape=BoxShape3D.new();preview_shape.size=Tools.bounds(model).size.max(Vector3(.10,.18,.10));model.free()
 ghost.texture=icon(kind)
 ghost.scale=Vector2.ONE*37./maxf(1.,maxf(ghost.texture.get_width(),ghost.texture.get_height()));ghost.show()
 pointer=game.mouse_pos if game.mouse_pos.is_finite() else get_viewport().get_mouse_position()
 update_ghost(pointer)
 return true
func _floor_at(screen:Vector2)->Vector3:
 if not screen.is_finite() or not get_viewport().get_visible_rect().has_point(screen) or not game.hud.hud.hit(screen).is_empty():return Vector3.INF
 var hit:Dictionary=game.cursor_ray(screen,1|2|4|8)
 if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<.65:return Vector3.INF
 return hit.position
func _anchor(p:Vector3)->Vector3:
 if preview_shape==null or not p.is_finite() or prints.size()>=State.MAX_CREATED:return Vector3.INF
 return game.pockets.print_floor_anchor(preview_shape,p)
func _project(sprite:Sprite2D,at:Vector3):
 if not at.is_finite() or sprite.texture==null:return
 var center:Vector3=at+Vector3.UP*preview_shape.size.y*.5
 sprite.position=world.camera.unproject_position(center)
 var edge:Vector3=center+world.camera.global_basis.x*maxf(preview_shape.size.x,preview_shape.size.z)*.5
 var width:float=maxf(8.,world.camera.unproject_position(edge).distance_to(sprite.position)*2.)
 var img:=sprite.texture.get_image();var used:Rect2i=img.get_used_rect()
 sprite.scale=Vector2.ONE*width/maxf(float(used.size.x),float(used.size.y))
func update_ghost(screen:Vector2):
 pointer=screen
 var p:=_floor_at(screen)
 var at:=_anchor(p)
 point=p if at.is_finite() else Vector3.INF
 if not screen.is_finite():ghost.hide();return
 ghost.show()
 if p.is_finite():_project(ghost,p)
 else:ghost.position=screen
 ghost.modulate=Color(1.,1.,1.,.60) if at.is_finite() else Color(1.,.50,.61,.32)
func route(e:InputEvent)->bool:
 if not placing():return false
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode==KEY_ESCAPE:cancel()
  elif e.keycode in [KEY_ENTER,KEY_KP_ENTER]:place_at(pointer)
 elif e is InputEventMouseMotion:update_ghost(e.position)
 elif e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:place_at(e.position)
 return true
func place_at(screen:Vector2)->bool:
 if not placing() or not _ready_for_action() or not can_print(draft):return false
 var p:=_floor_at(screen)
 if not _anchor(p).is_finite():update_ghost(screen);return false
 var kind:=draft
 pending={"kind":kind,"point":p,"reset":world.reset_count,"serial":prints.size()+1}
 mode="";draft="";ghost.hide()
 proxy=Sprite2D.new();proxy.texture=icon(kind);proxy.self_modulate.a=0.;proxy.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 layer.add_child(proxy);_project(proxy,p)
 rain=Rain.new();rain.bind_sprite(proxy);rain.painted.connect(_commit,CONNECT_ONE_SHOT);rain.finished.connect(_finish,CONNECT_ONE_SHOT)
 proxy.add_child(rain);rain.set_process(false)
 game.show_tool(p+Vector3.UP*.15);game.tool_show=1.5
 return true
func _commit():
 if pending.is_empty() or not _ready_for_action() or pending.reset!=world.reset_count or not can_print(pending.kind) or pending.serial!=prints.size()+1 or not _anchor(pending.point).is_finite():return
 var k:String=pending.kind
 var id:=State.id_for(k,int(pending.serial))
 if game.pockets.create_consumable(id,"food" if k==State.DONUT else "drink",State.effects(k),-1,pending.point,1):
  game.pockets.records[id]["remote_print"]=k
  prints.append(k)
func _finish():
 pending.clear()
 if is_instance_valid(proxy):proxy.queue_free()
 proxy=null;rain=null;preview_shape=null
func cancel():
 if mode=="menu" and game.hud.remote.visible:game.hud.close_remote()
 mode="";draft="";point=Vector3.INF;ghost.hide()
 # An already accepted physical print can end only once; if its real item
 # has committed, cancellation cannot undo the native entry or advance it.
 if not pending.is_empty():_finish()
 else:preview_shape=null
func tick(dt:float):
 discover()
 if mode=="menu" and not game.hud.remote.visible:cancel()
 elif mode=="place":
  if not _ready_for_action():cancel()
  else:update_ghost(pointer)
 elif not pending.is_empty():
  if not _ready_for_action() or pending.reset!=world.reset_count:cancel()
  elif is_instance_valid(proxy) and is_instance_valid(rain):
   _project(proxy,pending.point);rain.advance(maxf(0.,dt))
  else:_finish()
