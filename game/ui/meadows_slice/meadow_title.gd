extends Control

const Menu = preload("res://ui/meadows_slice/meadow_menu.gd")
const MEADOWS := "res://scenes/meadows/interface_demo.tscn"

func _ready() -> void:
	var menu := Menu.new()
	menu.title_mode = true
	add_child(menu)
	menu.start_requested.connect(func():get_tree().change_scene_to_file(MEADOWS))
