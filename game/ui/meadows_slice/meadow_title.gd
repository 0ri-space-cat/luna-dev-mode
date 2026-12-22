extends Control

const Profile = preload("res://scripts/meadows/meadow_profile.gd")
const Menu = preload("res://ui/meadows_slice/meadow_menu.gd")
@export var profile_path := Profile.PATH
const MEADOWS := "res://scenes/meadows/interface_demo.tscn"

func _ready() -> void:
	var menu := Menu.new()
	menu.title_mode = true
	menu.has_profile = Profile.has_save(profile_path)
	add_child(menu)
	menu.start_requested.connect(func():get_tree().change_scene_to_file(MEADOWS))

	menu.load_requested.connect(func():
		if not Profile.load_scene(self,profile_path): menu.set_status("Нет подходящего сохранения"))
