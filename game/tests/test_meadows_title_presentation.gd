extends "res://tests/test_meadows_cursor_drag.gd"
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
# Existing image is a test texture only; no placeholder is assigned to the real catalog.
const FIXTURE_ART="res://assets/meadows_slice/ui/tools/palette.svg"

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	var label=w.hud.location_banner
	var route=w.route
	var a=w.actor
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/meadows/stroll_catalog.json"))
	var land:Dictionary=data.locations[0]
	var lake:Dictionary=data.locations[1]
	# The exact same registered doors and access survive changes to titles.
	land.title={"mode":"NAMED","art":FIXTURE_ART}
	lake.title={"mode":"UNKNOWN","palette":"LILAC"}
	assert(route.import_catalog(data))
	assert(route.title_for(Lake.ID)=={"mode":"UNKNOWN","palette":"LILAC","art":"","caption":"???","id":""})
	assert(route.resolve_address(Lake.ID).ok and not route.locations[Lake.ID].reveal_address)
	assert(route.title_for("META_WHITE_VOID")=={"mode":"NONE"})
	await frames(4)
	assert(label.visible and label._art.visible and label._art.texture!=null and label.self_modulate.a==0)
	assert(label._art.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR)
	await seconds(3.15)
	place(a,Lake.MEADOW_GATE)
	press(KEY_E)
	await frames(12)
	assert(a.location_id==Lake.ID and label.visible and label.text=="???")
	assert(label._unknown and label._public_id.is_empty() and not label.flash_id)
	assert(label._overlay.visible and label._captures.size()==1 and not label._captures.has(true))
	assert(label.get_theme_color("font_color")==Color("#d9afff"))
	await seconds(1.0)
	assert(label.visible and label.text=="???" and not label._overlay.visible)
	await seconds(2.25)
	assert(not label.visible and label._captures.is_empty())
	place(a,Lake.CAVE_GATE)
	press(KEY_E)
	await frames(8)
	assert(a.location_id==w.LevelID and label._art.visible)
	# Reentry proves both glitch transitions use art for the name and font for the ID.
	assert(label.flash_id and label.visits[w.LevelID]==2)
	while label.age<.9:await frames(1)
	assert(label._overlay.visible and label._captures.size()==2)
	assert(label._captures[false].get_child(0) is TextureRect)
	assert(label._captures[true].get_child(0) is Label)
	while label.age<1.36:await frames(1)
	assert(label.text==w.LevelID and not label._art.visible and label.self_modulate.a==0 and label._overlay.material.shader==label.ID_CHROMATIC)
	# Malformed art, palette and mode fail without mutating the live catalog.
	var broken:Dictionary=data.duplicate(true)
	broken.locations[0].title={"mode":"NAMED","art":"res://missing_title.png"}
	assert(not route.import_catalog(broken) and route.title_for(w.LevelID).art==FIXTURE_ART)
	broken.locations[0].title={"mode":"WRONG"}
	assert(not route.import_catalog(broken))
	broken.locations[0].title={"mode":"UNKNOWN","palette":"WRONG"}
	assert(not route.import_catalog(broken))
	# Silent entry is a real routed location; no previous title, text or capture leaks.
	lake.title={"mode":"NONE"}
	assert(route.import_catalog(data))
	place(a,Lake.MEADOW_GATE)
	press(KEY_E)
	await frames(10)
	assert(a.location_id==Lake.ID and route.resolve_address(Lake.ID).ok)
	assert(not label.visible and label.text.is_empty() and label.address.is_empty() and label._captures.is_empty())
	# Every return to UNKNOWN glitches without advertising the ID, even if the
	# author retained a private display name and old reveal flag in the source.
	for palette in ["VOID","WHITE"]:
		lake.title={"mode":"UNKNOWN","palette":palette}
		assert(route.import_catalog(data))
		await frames(12)
		assert(label.text=="???" and label._overlay.visible and label._captures.size()==1)
		assert(label.get_theme_color("font_color")== (Color("#140c22") if palette=="VOID" else Color("#fff6ff")))
		await seconds(3.1)
		assert(not label.visible and label._captures.is_empty())
		place(a,Lake.CAVE_GATE)
		press(KEY_E)
		await frames(8)
		place(a,Lake.MEADOW_GATE)
		press(KEY_E)
		await frames(12)
		assert(a.location_id==Lake.ID and label.text=="???" and label._overlay.visible and not label.flash_id)
		await seconds(3.1)
	print("MEADOWS TITLE PRESENTATION OK: native art/ID, repeated anomalous glitch, silent title, transactional catalog")
	quit()
