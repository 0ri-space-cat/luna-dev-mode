"""Lossless native GDScript resource packaging for generate_cat_mesh.py."""
from pathlib import Path
import base64,zlib
root=Path(__file__).parent
data=(root/'sdf_cat.meshbin').read_bytes()
encoded=base64.b64encode(zlib.compress(data,9)).decode()
parts=[encoded[i:i+100000] for i in range(0,len(encoded),100000)]
for i,p in enumerate(parts):(root/f'mesh_data_{i:02}.gd').write_text('extends RefCounted\nconst DATA="'+p+'"\n')
(root/'sdf_cat_mesh_data.gd').write_text('extends RefCounted\n## Deflated exact generated mesh data. Included as GDScript resources so native builds need no external data generator.\nconst RAW_SIZE:='+str(len(data))+'\nconst PARTS=['+','.join('preload("res://cat/mesh_data_%02d.gd")'%i for i in range(len(parts)))+']\nstatic func bytes()->PackedByteArray:\n var encoded:=""\n for part in PARTS:encoded+=part.DATA\n return Marshalls.base64_to_raw(encoded).decompress(RAW_SIZE,FileAccess.COMPRESSION_DEFLATE)\n')
