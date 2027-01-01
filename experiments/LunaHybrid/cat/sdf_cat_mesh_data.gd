extends RefCounted
## Deflated exact generated mesh data. Included as GDScript resources so native builds need no external data generator.
const RAW_SIZE:=1750520
const PARTS=[preload("res://cat/mesh_data_00.gd"),preload("res://cat/mesh_data_01.gd"),preload("res://cat/mesh_data_02.gd"),preload("res://cat/mesh_data_03.gd"),preload("res://cat/mesh_data_04.gd"),preload("res://cat/mesh_data_05.gd"),preload("res://cat/mesh_data_06.gd"),preload("res://cat/mesh_data_07.gd"),preload("res://cat/mesh_data_08.gd"),preload("res://cat/mesh_data_09.gd"),preload("res://cat/mesh_data_10.gd"),preload("res://cat/mesh_data_11.gd"),preload("res://cat/mesh_data_12.gd"),preload("res://cat/mesh_data_13.gd"),preload("res://cat/mesh_data_14.gd"),preload("res://cat/mesh_data_15.gd")]
static func bytes()->PackedByteArray:
 var encoded:=""
 for part in PARTS:encoded+=part.DATA
 return Marshalls.base64_to_raw(encoded).decompress(RAW_SIZE,FileAccess.COMPRESSION_DEFLATE)
