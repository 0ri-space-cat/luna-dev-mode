extends SceneTree
# Real illustrated face overlays on every source cel, and real V in the
# active F6 shell. The isolated adapter does not unlock public profiles.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Bank=preload("res://scripts/meadows/meadow_hero_pose_bank.gd")
const Hero=preload("res://scripts/meadows/meadow_hero_locomotion.gd")
const PlayerProfile=preload("res://scripts/meadows/meadow_player_profile.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.pressed=down;e.keycode=code;e.physical_keycode=code
	root.push_input(e,true)
func place(p:Vector2)->bool:return Travel._place(w,w.actor,p,0.,w._entity_location(p))
func check_cel(v:Node,cel:Dictionary,mirrored:bool,eye_doc:Dictionary):
	var key_id:=Bank._eye_key(cel)
	assert(v._render_frame(cel,mirrored,-15.,1.22,.91,-1,false))
	var tex:Texture2D=v._sprite.texture
	var rect:Rect2=v._sprite.region_rect
	var trans:Transform2D=v._sprite.transform
	var grip:Vector2=v.registered_grip()
	var anchor:Vector2=v.registered_foot()
	v.set_profile_eyes(true)
	var visible:bool=eye_doc.frames.has(key_id)
	assert(visible!=eye_doc.eye_free.has(key_id),key_id)
	assert(v._last_displayed.has("lens_patch")==visible,key_id)
	assert(v._native_material.get_shader_parameter("profile_lens_closed")==visible,key_id)
	if visible:
		var r:Dictionary=eye_doc.frames[key_id]
		var patch:=Rect2(Vector2(r.patch_rect[0],r.patch_rect[1]),Vector2(r.patch_rect[2],r.patch_rect[3]))
		assert(v._last_displayed.lens_patch==patch)
		assert(v._native_material.get_shader_parameter("profile_lens_target")==Vector4(patch.position.x/rect.size.x,patch.position.y/rect.size.y,patch.end.x/rect.size.x,patch.end.y/rect.size.y))
		assert(v._lens_texture.resource_path.ends_with("/leya/eyes/closed-lenses.webp"))
	assert(v._sprite.texture==tex and v._sprite.region_rect==rect and v._sprite.transform==trans and v._sprite.flip_h==mirrored)
	assert(v.registered_foot()==anchor and v.registered_grip()==grip)
	v.set_profile_eyes(false)
	assert(not v._native_material.get_shader_parameter("profile_lens_closed") and not v._last_displayed.has("lens_patch"))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var registry:Dictionary=Bank.read(Bank.ROOT+"manifest.json")
	var bank:Dictionary=registry.heroes.leya
	var motion:=Bank.motion_document("leya")
	var hold_doc:=Bank.read(Bank.ROOT+"leya/hold/manifest.json")
	var eye_doc:=Bank.read(Bank.ROOT+"leya/eyes/manifest.json")
	assert(eye_doc.frames.size()==108 and eye_doc.eye_free.size()==61)
	assert(Bank.eyes_complete("leya",bank,motion,hold_doc.frames))
	var missing:=Bank.missing_profile_banks("LEIA")
	assert(missing.is_empty(),str(missing))
	assert(Bank.ready_profile("LEIA") and PlayerProfile.available(true).has("LEIA") and not PlayerProfile.available(false).has("LEIA") and not PlayerProfile.available(true).has("LUNA_CHIBI"))
	host=Session.instantiate()
	host.profile_path="user://leya_eyes_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	var actor:Node=w.actor
	w.cam.position_smoothing_enabled=false
	assert(not w.restore_player_profile_key("LEIA"))
	assert(w.moon.configure_profile("LUNA_CHIBI"))
	var v:Node=w.moon._profile_visual
	assert(v.configure("leya"))
	var tested:Dictionary={}
	for view:Dictionary in bank.views.values():
		for cel:Dictionary in [view.idle]+view.walk:tested[Bank._eye_key(cel)]=cel
	for group:String in ["air","run","swim"]:
		for cel:Dictionary in Bank.motion_group("leya",motion,group,true).values():tested[Bank._eye_key(cel)]=cel
	for cel:Dictionary in hold_doc.frames.values():tested[Bank._eye_key(cel)]=cel
	for group:String in Bank.SPECIAL_COUNTS:
		for cel:Dictionary in Bank.special_frames("leya",group,true):tested[Bank._eye_key(cel)]=cel
	assert(tested.size()==169)
	for cel:Dictionary in tested.values():
		for mirrored:bool in [false,true]:check_cel(v,cel,mirrored,eye_doc)
	assert(v.configure("chibi"))
	assert(v.step(Vector2.ZERO,Vector2.DOWN,true,0.,1.,1.,1./hz,false,true,true))
	assert(v._lens_texture.resource_path.contains("/chibi/eyes/"))
	assert(v.configure("leya"))
	assert(v.step(Vector2.ZERO,Vector2.DOWN,true,0.,1.,1.,1./hz,false,true,true))
	assert(v._lens_texture.resource_path.contains("/leya/eyes/"))
	# Actual V, real observer/filter and same held tool in the player's hand.
	w.player_profile.active="LEIA" # explicit fixture, never persisted
	assert(w.hud.activate_tool("remote") and place(Vector2(540,480)))
	w.moon.direction=&"east"
	await frames(.2)
	w._present_equipped_art()
	assert(w._equipped_art.visible and w.moon.has_hand_grip())
	key(KEY_V,true)
	await frames(.3)
	assert(not w.observer.luna_eyes_open and w.moon.eyes_closed and w._eye_filter.visible)
	assert(v._last_displayed.has("lens_patch") and w.moon.has_hand_grip())
	var seen:Dictionary={}
	w.set_test_input(Vector2.RIGHT)
	for i in hz*2:
		await physics_frame
		await process_frame
		if v._last_displayed.file.contains("-walk-"):
			assert(v._last_displayed.has("lens_patch") and w.moon.has_hand_grip())
			seen[v.active_cel]=true
		if seen.size()==4:break
	assert(seen.size()==4,str(seen))
	w.set_test_input(Vector2.ZERO)
	key(KEY_V,false)
	await frames(.1)
	assert(w.observer.luna_eyes_open and not w.moon.eyes_closed and not v._last_displayed.has("lens_patch"))
	w.player_profile.active="LUNA"
	assert(w.moon.configure_profile("LUNA"))
	assert(w.actor==actor and not w.restore_player_profile_key("LEIA") and not w.restore_player_profile_key("LUNA_CHIBI"))
	print("PASS Leia eyes 108 patches, 61 intentional exceptions, all 169 cels both mirror states, actual hold V with tool and walking; ",hz," ",root.size)
	quit()
