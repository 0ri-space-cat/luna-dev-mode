extends SceneTree
# Bake a project for artists with editable, indexed surfaces and a bound
# Skeleton3D. Use an empty target so a previous manual edit is never replaced.
func _initialize():
	call_deferred("run")

func save_scene(node,dir):
	for part in node.get_children(): part.owner=node
	var scene=PackedScene.new()
	var result=scene.pack(node)
	assert(result==OK)
	result=ResourceSaver.save(scene,dir.path_join(node.name+".scn"),ResourceSaver.FLAG_COMPRESS)
	assert(result==OK)

func run():
	var dir=OS.get_environment("BAKE_DIR")
	if not dir.is_absolute_path() or DirAccess.dir_exists_absolute(dir):
		printerr("Set BAKE_DIR to a new absolute directory.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(dir)
	var scene=preload("res://brook.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_process(false)
	scene.clock=0.
	scene.reset()
	save_scene(scene.world,dir)
	save_scene(scene.girl.rig,dir)
	for sub in ["luna","grove"]:
		DirAccess.make_dir_recursive_absolute(dir.path_join(sub))
		for f in DirAccess.get_files_at("res://"+sub):
			if f.ends_with(".gd") or f.ends_with(".gdshader"):
				copy_source(dir,sub+"/"+f)
	for file in ["brook.gd","studio.gd","studio.tscn"]:
		copy_source(dir,file)
	var config=FileAccess.get_file_as_string("res://project.godot").replace("res://brook.tscn","res://LunaMeadow.tscn")
	FileAccess.open(dir.path_join("project.godot"),FileAccess.WRITE).store_string(config)
	FileAccess.open(dir.path_join("LunaMeadow.tscn"),FileAccess.WRITE).store_string("""[gd_scene format=3]

[ext_resource type="Script" path="res://brook.gd" id="1"]
[ext_resource type="PackedScene" path="res://Brook.scn" id="2"]
[ext_resource type="Script" path="res://luna/luna.gd" id="3"]
[ext_resource type="PackedScene" path="res://LunaRig.scn" id="4"]

[node name="Bend" type="Node3D"]
script = ExtResource("1")
[node name="Camera" type="Camera3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 0.8979978, 0.44, 0, -0.44, 0.8979978, 0, 14.85, 28.73593)
projection = 1
size = 8.28
current = true
[node name="Brook" parent="." instance=ExtResource("2")]
[node name="Luna" type="Node3D" parent="."]
position = Vector3(0.105, 0.022, 2.21)
rotation = Vector3(0, 0.35, 0)
script = ExtResource("3")
[node name="LunaRig" parent="Luna" instance=ExtResource("4")]
[editable path="Brook"]
[editable path="Luna/LunaRig"]
""")
	print("Baked ",scene.world.get_child_count()," terrain meshes and ",scene.girl.rig.get_bone_count()," bones")
	quit()

func copy_source(dir,path):
	var src=FileAccess.get_file_as_string("res://"+path)
	FileAccess.open(dir.path_join(path),FileAccess.WRITE).store_string(src)
