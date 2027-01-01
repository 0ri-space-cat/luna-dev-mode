extends Control

const Profile = preload("res://alpha2d/scripts/meadows/meadow_profile.gd")
const Menu = preload("res://alpha2d/ui/meadows_slice/meadow_menu.gd")
@export var profile_path := Profile.PATH
const MEADOWS := "res://alpha2d/scenes/meadows/meadow_session.tscn"
const Prefs = preload("res://alpha2d/scripts/meadows/meadow_display_preferences.gd")
@export var display_path := Prefs.PATH

func _ready() -> void:
	var menu := Menu.new()
	menu.title_mode = true
	menu.has_profile = Profile.has_save(profile_path)
	add_child(menu)
	menu.configure_virtual_display(func():return Prefs.read_mode(display_path),func(mode):return Prefs.write_mode(mode,display_path))
	menu.start_requested.connect(func():
		var session: Node=load(MEADOWS).instantiate()
		session.profile_path=profile_path
		session.display_path=display_path
		var tree:=get_tree()
		tree.root.add_child(session)
		tree.current_scene=session
		queue_free())

	menu.load_requested.connect(func():
		if not Profile.load_scene(self,profile_path): menu.set_status("Нет подходящего сохранения"))
