extends "res://scripts/meadows/stroll_interface.gd"
var film=preload("res://astra/film.gd").new()
var stage=preload("res://astra/ensemble.gd").new()
var zoom_goal=1.17
var zoom_now=1.17
var roots=[]
func _ready():
 qa_maple_enabled=true
 # The inherited cast allocates these five FX nodes before entering the tree.
 for orphan in [fire.fx,fire.channel_fx,fire.electric,fire.gust,fire.supernova_gust]:orphan.free()
 fire.free()
 fire=preload("res://astra/cast.gd").new()
 super._ready()
 add_child(stage)
 stage.setup(self)
 for child in layer.get_children():
  if child is Node2D and child.position.distance_to(TREE_FOOT)<50:roots.append(child)
 _sync_view(0.)
 if "--film" in OS.get_cmdline_user_args():film.run(self)

func _update_camera():
 if stage.is_inside_tree() and stage.visible and is_instance_valid(actor) and actor.get_world_location_id()==LevelID and not utility_artifacts.camera_locked and not wand_projection.phantom_active() and not bag_traveler.active():return
 super._update_camera()

func _physics_process(dt):
 super._physics_process(dt)
 if stage.is_inside_tree() and stage.visible:stage.physics()

func _input(e):
 if e is InputEventMouseButton and e.pressed and e.button_index in [4,5] and is_instance_valid(actor) and _can_use_scene_controls() and hud.active_tool()!="prism" and hud.hit(e.position).is_empty():
  zoom_goal=clampf(zoom_goal*(1.1 if e.button_index==4 else .9091),1.13,2.36)
  get_viewport().set_input_as_handled()
  return
 super._input(e)

func _process(dt):
 super._process(dt)
 if stage.is_inside_tree():_sync_view(dt)

func _sync_view(dt):
 var enabled=actor.get_world_location_id()==LevelID and not _underside_figure_active and not bag_traveler.active() and not utility_artifacts.camera_locked and not wand_projection.phantom_active()
 if stage.visible!=enabled:
  stage.masks.render_target_update_mode=SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
  if not enabled:
   cam.position_smoothing_enabled=true
   cam.zoom=Vector2.ONE*MEADOW_ZOOM
 stage.visible=enabled
 for item in _daylight_backgrounds+_fall_frames+roots:
  if is_instance_valid(item):item.self_modulate.a=0. if enabled else 1.
 moon.modulate.a=0. if enabled and active_character_key()=="LUNA" else 1.
 if is_instance_valid(_fox_cel):_fox_cel.self_modulate.a=0. if enabled else 1.
 if is_instance_valid(_fox_contact):_fox_contact.modulate.a=0. if enabled else 1.
 if not enabled:
  if is_instance_valid(utility_artifacts.reality_stamp._lamp_art):
   utility_artifacts.reality_stamp._lamp_art.self_modulate.a=1.
   utility_artifacts.reality_stamp._lamp_emission.modulate.a=1.
  return
 zoom_now=lerpf(zoom_now,zoom_goal,1.-exp(-dt*9.))
 cam.zoom=Vector2.ONE*maxf(zoom_now,maxf(get_viewport_rect().size.x/1280.,get_viewport_rect().size.y/720.))
 var half=get_viewport_rect().size*.5/cam.zoom
 cam.position_smoothing_enabled=false
 var goal=Vector2(640,360).lerp(actor.position-Vector2(0,75+minf(actor.motion.elevation*.4,48.)),smoothstep(1.17,1.92,zoom_now))
 # Follow the feet before an edge would hide the player.
 var margin=Vector2(minf(half.x,112.),minf(half.y,80.))
 goal=goal.clamp(actor.position-half+margin,actor.position+half-margin)
 goal.y=minf(goal.y,actor.position.y+half.y-245.*actor.body_size-actor.motion.elevation)
 goal=goal.clamp(half,Vector2(1280,720)-half)
 cam.position=goal
 cam.force_update_scroll()
 stage.sync(0. if editor.visible else dt)

func _hack_pick_rect(body:EntityBody)->Rect2:
 if body==_fox and stage.is_inside_tree() and stage.visible:
  var r=Rect2()
  for mesh in stage.animal.get_children():
   var box=mesh.get_aabb()
   for i in 8:
    var p=stage.lens.unproject_position(mesh.global_transform*box.get_endpoint(i))
    r=Rect2(p,Vector2.ONE) if not r.has_area() else r.expand(p)
  return r.grow(4.)
 return super._hack_pick_rect(body)

func _pick_ordinary_item(pointer:Vector2)->EntityBody:
 var result=super._pick_ordinary_item(pointer)
 if is_instance_valid(result) and result==_fox and stage.visible and not stage.pick(pointer):return null
 return result
