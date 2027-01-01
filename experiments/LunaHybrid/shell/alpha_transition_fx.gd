extends RefCounted
## Expressive transfer visual. The native body handoff remains in
## AlphaDesktop, and only the active avatar receives this local presentation.
const RASTER=preload("res://shell/alpha_transition_raster.gdshader")
const Love=preload("res://mechanics/element_love_3d.gd")
const DUR:=.7
const PINK:=Color("#ff88ce")
const CYAN:=Color("#76ecff")
const GOLD:=Color("#ffe5a0")
const LILAC:=Color("#d9b8ff")
const MILK:=Color("#fff6e8")
var driver:RefCounted
var material3:ShaderMaterial
var material2:ShaderMaterial
var saved3:Material
var saved2:Material
var saved_inherit:=false
var sprite_bound:=false
var boundary_cel:Sprite2D
var boundary_source:Sprite2D
var saved_cel_visible:=true
var kind:=0
var active:=false
var t:=0.
var point:=Vector2.ZERO
var height:=160.
var base_moon_position:=Vector2.ZERO
var voxel_palette:Array[Dictionary]=[]
var voxel_nodes:Array[MeshInstance3D]=[]
var voxel_light:DirectionalLight3D
var voxel_root:Node3D
var voxel_container:SubViewportContainer
var voxel_view:SubViewport
var voxel_camera:Camera3D
var saved_cull_mask:=0
var voxel_cell:=12.
var voxel_width:=90.
var voxel_height:=160.
var captured_voxels:=false
var puff_panel:SubViewportContainer
var puff_view:SubViewport
var puff_cloud:Node3D
func duration()->float:return .36 if kind==7 else DUR
func start(owner:RefCounted,variant:int):
 driver=owner;kind=variant;active=true;t=0.
 saved3=driver.host.frame_runtime.desktop_container.material
 material3=ShaderMaterial.new();material3.shader=RASTER
 material2=ShaderMaterial.new();material2.shader=RASTER
 material3.set_shader_parameter("mode",kind);material2.set_shader_parameter("mode",kind)
 driver.host.frame_runtime.desktop_container.material=material3
 base_moon_position=driver.scene.moon.position
 if driver.scene.active:_bind_sprite()
 captured_voxels=false
 if kind==6 and driver.scene.active and not voxel_palette.is_empty():_build_voxels()
 if kind==7:_build_white_puff()
func _bind_sprite():
 if sprite_bound:return
 saved2=driver.scene.moon.material
 saved_inherit=driver.scene.moon._sprite.use_parent_material
 driver.scene.moon.material=material2
 driver.scene.moon._sprite.use_parent_material=true
 sprite_bound=true
# When the actual native cel crosses the window edge, the SubViewport
# would clip it before the inverse transformation has a chance to play.
# Present the same atlas cel/flip, transform and material in the containing
# shell, hiding the original cel. There is still exactly one visible Luna.
func _boundary_cel_at(foot:Vector2):
 if kind not in [1,7]:return
 var r:Rect2=driver.content_rect()
 var near_edge:=not r.grow(-36.).has_point(foot)
 if not near_edge:
  _clear_boundary_cel();return
 var source:Sprite2D=driver.scene.moon._sprite
 if not is_instance_valid(boundary_cel):
  boundary_source=source;saved_cel_visible=source.visible
  boundary_cel=source.duplicate(0) as Sprite2D
  driver.host.add_child(boundary_cel);boundary_cel.z_index=10
  boundary_cel.use_parent_material=false;boundary_cel.material=material2
  driver.host.get_tree().process_frame.connect(_refresh_boundary_cel)
 _refresh_boundary_cel()
func _refresh_boundary_cel():
 # The old actor can update its true cel later in the same fixed tick.
 # Copy the final source cel at render time too: never hold an earlier pose.
 if not is_instance_valid(boundary_cel) or not is_instance_valid(boundary_source):return
 var source:=boundary_source;var r:Rect2=driver.content_rect()
 source.hide();boundary_cel.show()
 boundary_cel.texture=source.texture;boundary_cel.flip_h=source.flip_h;boundary_cel.flip_v=source.flip_v
 boundary_cel.region_enabled=source.region_enabled;boundary_cel.region_rect=source.region_rect
 boundary_cel.hframes=source.hframes;boundary_cel.vframes=source.vframes;boundary_cel.frame=source.frame
 var stretch:Vector2=r.size/Vector2(driver.viewport.size)
 var project:=Transform2D(Vector2(stretch.x,0.),Vector2(0.,stretch.y),r.position)
 boundary_cel.global_transform=project*source.get_global_transform_with_canvas()
func _clear_boundary_cel():
 if is_instance_valid(driver) and is_instance_valid(driver.host) and driver.host.get_tree().process_frame.is_connected(_refresh_boundary_cel):driver.host.get_tree().process_frame.disconnect(_refresh_boundary_cel)
 if is_instance_valid(boundary_source):boundary_source.visible=saved_cel_visible
 if is_instance_valid(boundary_cel):boundary_cel.hide();boundary_cel.queue_free()
 boundary_cel=null;boundary_source=null
func _use_shader(mat:ShaderMaterial,q:float,view_size:Vector2,box:Rect2):
 mat.set_shader_parameter("distortion",q)
 mat.set_shader_parameter("motion_time",t*DUR)
 mat.set_shader_parameter("viewport_pixels",view_size)
 mat.set_shader_parameter("box_origin",box.position/view_size)
 mat.set_shader_parameter("box_size",box.size/view_size)
func _rhythm(q:float)->Vector2:
 if kind!=2:return Vector2.ZERO
 # Short abrupt whole-character steps, not moving individual mesh parts.
 var beat:=posmod(floori(t*DUR*19.),7)
 var steps:=[Vector2.ZERO,Vector2(-5.,1.),Vector2(3.,-1.),Vector2(6.,0.),Vector2(-3.,0.),Vector2(2.,2.),Vector2.ZERO]
 return steps[beat]*smoothstep(.05,.4,q)
func model_pose(model:Node3D,base:Basis,q:float,ratio:float):
 var camera:Basis=driver.host.frame_runtime.desktop_camera.global_basis
 var sx:=1.;var sy:=1.;var yaw:=0.;var roll:=0.
 match kind:
  1:
   sx=1.+.13*sin(PI*q);sy=1.+.09*sin(PI*q);yaw=TAU*.86*q;roll=.10*sin(PI*q)
  2:sx=1.-.20*smoothstep(.68,1.,q)
  3:
   sx=lerpf(1.,.12,smoothstep(.18,1.,q));yaw=PI*.5*q;roll=.32*sin(PI*q)
  4:pass
  5:pass
 var spin:=Basis(Vector3.UP,yaw)
 var local:=Basis(Vector3(0,0,1),roll)*Basis.from_scale(Vector3(sx,sy,1.)*ratio)
 model.basis=camera*local*camera.inverse()*spin*base
func _sprite_pose(q:float):
 _bind_sprite()
 var moon:Node2D=driver.scene.moon
 var shape:=Vector2.ONE;var roll:=0.
 match kind:
  1:shape=Vector2.ONE*(1.+.15*sin(PI*q)-.14*pow(q,4.));roll=.20*sin(PI*q)
  2:shape=Vector2(1.-.16*smoothstep(.68,1.,q),1.)
  3:shape=Vector2(lerpf(1.,.04,smoothstep(.18,1.,q)),1.);roll=-.32*sin(PI*q)
 var view:Vector2=driver.content_rect().size
 var fx_motion:Vector2=_rhythm(q)*Vector2(driver.viewport.size)/view/driver.scene.cam.zoom
 moon.scale=shape;moon.rotation=roll;moon.position=base_moon_position+fx_motion
func visual(dt:float,progress:float):
 t=progress
 var outgoing:=t<.5
 var q:=smoothstep(0.,.5,t) if outgoing else 1.-smoothstep(.5,1.,t)
 var f:RefCounted=driver.host.frame_runtime
 var model:Node3D=driver.host.world.girl
 var use_native:bool=driver.scene.active
 if use_native:
  _sprite_pose(q)
  var native_box:Rect2=driver.scene._self_click_bounds()
  if not native_box.has_area():native_box=Rect2(Vector2(200.,120.),Vector2(160.,300.))
  _use_shader(material2,q,Vector2(driver.viewport.size),native_box)
  point=driver._screen_foot()
  _boundary_cel_at(point)
 else:
  _clear_boundary_cel()
  var ratio:float=lerpf(1.,driver.apparent_ratio,q)
  var jitter:=_rhythm(q)
  f.outer_point+=jitter;f._position_model()
  model_pose(model,driver.original_basis,q,ratio)
  point=f.outer_point
  var w:float=maxf(62.,(f.margins.x+f.margins.z)*ratio)
  var h:float=maxf(100.,(f.margins.y+f.margins.w)*ratio)
  _use_shader(material3,q,driver.host.size,Rect2(point-Vector2(w*.5,h),Vector2(w,h)))
 height=maxf(115.,f.margins.y*driver.apparent_ratio)
 if kind==6:_voxels(progress)
 if kind==7:_white_puff(progress)
func finish():
 if not active:return
 _clear_voxels();_clear_boundary_cel();_clear_white_puff()
 var moon:Node2D=driver.scene.moon
 if sprite_bound:
  moon.material=saved2;moon._sprite.use_parent_material=saved_inherit
  moon.scale=Vector2.ONE;moon.rotation=0.;moon.position=base_moon_position
 driver.host.frame_runtime.desktop_container.material=saved3
 sprite_bound=false;active=false
func _ink(c:Color,alpha:float)->Color:return Color(c.r,c.g,c.b,c.a*alpha)
func _star(canvas:Control,p:Vector2,r:float,c:Color,k:float):
 if k<.015:return
 var poly:=PackedVector2Array()
 for i in 8:
  var angle:=float(i)*PI/4.-PI*.5
  poly.append(p+Vector2(cos(angle),sin(angle))*r*(1. if i%2==0 else .22))
 canvas.draw_colored_polygon(poly,_ink(c,k))
func _stroke(canvas:Control,points:PackedVector2Array,c:Color,width:float,k:float):
 if points.size()<2 or k<=.01:return
 canvas.draw_polyline(points,_ink(c,k*.10),width+8.,true)
 canvas.draw_polyline(points,_ink(c,k*.26),width+3.,true)
 canvas.draw_polyline(points,_ink(c,k),width,true)
func paint(canvas:Control):
 if not active:return
 var q:=1.-absf(2.*t-1.)
 var k:=smoothstep(.02,.24,q)*(1.-smoothstep(.93,1.,t))
 var center:=point-Vector2(0.,height*.51)
 match kind:
  1:_fairy(canvas,center,k)
  2:_glitch(canvas,center,k)
  3:_paper(canvas,center,k)
  4:_scan(canvas,center,k)
  5:_pixel(canvas,center,k)
  6,7:pass
func _fairy(c:Control,center:Vector2,k:float):
 # A pair of luminous ribbons spiral around the real figure, with
 # foreground/back depth implied by varying width and transparency.
 for band in 2:
  var path:=PackedVector2Array()
  var travel:=smoothstep(0.,.72,t)
  for i in 46:
   var s:=float(i)/45.
   var a:=s*TAU*1.38+TAU*(t*.92)+float(band)*PI
   var y:=height*.65*(.5-s)+height*.20*(.5-travel)
   var r:=height*.30*(.78+.22*sin(s*PI))
   path.append(center+Vector2(cos(a)*r,y+sin(a)*height*.10))
  _stroke(c,path,[LILAC,GOLD][band],2.2,k*.83)
 for i in 24:
  var idx:=float(i)
  var a:=idx*2.399+t*TAU*.65
  var r:=height*(.18+.28*fposmod(idx*.618,1.))
  var lift:=height*(fposmod(idx*.37+t*.66,1.)-.5)
  var p:=center+Vector2(cos(a)*r,lift+sin(a)*height*.08)
  var wink:=pow(maxf(0.,sin(idx*1.2+t*TAU*2.)),.75)
  var tone:Color=[MILK,GOLD,LILAC,PINK][i%4]
  _star(c,p,2.4+3.5*wink,tone,k*wink)
 var flash:=pow(maxf(0.,1.-absf(t-.5)/.105),2.)
 if flash>.01:
  c.draw_circle(center,22.+24.*flash,_ink(MILK,.18*flash),true,-1.,true)
  _star(c,center,26.+12.*flash,MILK,flash*.86)
func _glitch(c:Control,center:Vector2,k:float):
 var beat:=posmod(floori(t*DUR*16.),7)
 var pulse:=k*(.35+.65*float(beat in [1,3,6]))
 # Three restrained chromatic edges and short scan interruptions: these
 # never touch the legacy viewport/HUD itself.
 for i in 7:
  var a:=float(i)*1.71+float(beat)
  var y:=center.y+height*(float(i)/6.-.5)
  var dx:=height*(.25+.08*sin(a))
  var off:=float(posmod(beat+i,3))*2.
  c.draw_line(Vector2(center.x-dx-7.,y),Vector2(center.x-dx+2.+off,y),_ink(CYAN,.85*pulse),1.7,true)
  c.draw_line(Vector2(center.x+dx-2.-off,y-1.),Vector2(center.x+dx+7.,y-1.),_ink(PINK,.80*pulse),1.7,true)
 if absf(t-.5)<.11:
  for i in 3:
   var y:=center.y+height*(float(i)*.27-.27)
   c.draw_rect(Rect2(center.x-height*.23,y,height*.46,1.6),_ink(MILK,pulse*.55))
func _paper(c:Control,center:Vector2,k:float):
 var w:=height*.34;var h:=height*.56
 var lean:=cos(PI*t)*w*.36
 # A slender illustration sheet turns, its cream edges and ink accents
 # tracing the original pose rather than substituting a drawn character.
 var polygon:=PackedVector2Array([center+Vector2(-w+lean,-h),center+Vector2(w+lean,-h+8),center+Vector2(w-lean,h),center+Vector2(-w-lean,h-8)])
 var fold:=PackedVector2Array([polygon[1],polygon[2],center+Vector2(w*.57-lean,h*.50)])
 c.draw_colored_polygon(polygon,_ink(MILK,.10*k))
 c.draw_colored_polygon(fold,_ink(LILAC,.23*k))
 polygon.append(polygon[0]);_stroke(c,polygon,MILK,1.5,k*.57)
 for i in 5:
  var a:=(-1.3+float(i)*.64+t*.7)
  var p:=center+Vector2(cos(a)*w,sin(a)*h)
  c.draw_line(p,p+Vector2(8.,-5.),_ink(LILAC,k*.75),1.1,true)
 _star(c,center+Vector2(w*.85,-h*.85),7.,GOLD,k)
func _scan(c:Control,center:Vector2,k:float):
 var w:=height*.33;var h:=height*.54
 var box:=Rect2(center-Vector2(w,h),Vector2(w*2.,h*2.))
 var sweep:=1.-smoothstep(0.,.5,t) if t<.5 else smoothstep(.5,1.,t)
 var y:=lerpf(box.position.y,box.end.y,sweep)
 c.draw_rect(box,_ink(CYAN,.055*k))
 for i in 5:
  var x:=lerpf(box.position.x,box.end.x,float(i)/4.)
  c.draw_line(Vector2(x,box.position.y),Vector2(x,box.end.y),_ink(CYAN,k*.19),1.,true)
 for i in 8:
  var iy:=lerpf(box.position.y,box.end.y,float(i)/7.)
  c.draw_line(Vector2(box.position.x,iy),Vector2(box.end.x,iy),_ink(CYAN,k*.15),1.,true)
 var left:=Vector2(box.position.x-9.,y);var right:=Vector2(box.end.x+9.,y)
 _stroke(c,PackedVector2Array([left,right]),CYAN,3.,k)
 c.draw_line(left,right,_ink(MILK,k),1.5,true)
 for p in [box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]:
  var d:Vector2=(center-p).sign()
  c.draw_line(p,p+Vector2(d.x*12.,0.),_ink(CYAN,k*.8),2.,true)
  c.draw_line(p,p+Vector2(0.,d.y*12.),_ink(CYAN,k*.8),2.,true)
func _pixel(c:Control,center:Vector2,k:float):
 var bloom:=sin(PI*t)
 for i in 32:
  var n:=float(i)
  var a:=n*2.39996
  var r:=height*(.19+.44*bloom*(.5+.5*fposmod(n*.618,1.)))
  var p:=center+Vector2(cos(a)*r,sin(a)*r*.83)
  var wink:=smoothstep(.05,.30,bloom)*(.35+.65*absf(sin(n*1.7+t*4.)))
  var block:=3.+3.*fposmod(n*.37,1.)
  var tone:Color=[CYAN,PINK,LILAC,MILK,GOLD][i%5]
  c.draw_rect(Rect2(p-Vector2.ONE*block*.5,Vector2.ONE*block),_ink(tone,k*wink),true)
  if i%5==0:c.draw_rect(Rect2(p-Vector2.ONE*block*.5,Vector2.ONE*block),_ink(MILK,k*wink*.58),false,1.)

# Optional concept 07 only: same native rounded white comic cloud as a
# successful icon-to-world drop, isolated from the actor's fading viewport.
# The actual rig/cel handoff and precise cursor custody remain unchanged.
func _build_white_puff():
 _clear_white_puff()
 if Love.cloud_scene==null:
  var source=Love.new();source._build_cloud();source.free()
 puff_panel=SubViewportContainer.new();puff_panel.name="AlphaComicCloud";puff_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;puff_panel.stretch=true;puff_panel.z_index=12
 driver.host.add_child(puff_panel);puff_panel.size=Vector2.ONE*180.
 puff_view=SubViewport.new();puff_view.size=Vector2i(256,256);puff_view.own_world_3d=true;puff_view.transparent_bg=true;puff_view.msaa_3d=Viewport.MSAA_4X;puff_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 puff_panel.add_child(puff_view)
 var stage:=Node3D.new();puff_view.add_child(stage)
 var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=.94;camera.position=Vector3(0.,0.,3.);stage.add_child(camera);camera.current=true
 puff_cloud=Love.cloud_scene.instantiate();stage.add_child(puff_cloud)
 for child:Node in puff_cloud.get_children():
  if child.name.begins_with("ComicStar_"):child.hide()
 puff_cloud.hide()
func _white_puff(progress:float):
 if not is_instance_valid(puff_cloud):return
 var center:=point-Vector2(0.,height*.48)
 puff_panel.size=Vector2.ONE*height*1.35;puff_panel.position=center-puff_panel.size*.5
 # Two-dimensional cloud bank is not stamped here: this is the same
 # actual volumetric Love cloud, puffing around the true active avatar.
 var swell:=smoothstep(.0,.24,progress)*(1.-smoothstep(.64,1.,progress))
 puff_cloud.visible=swell>.015
 puff_cloud.scale=Vector3(1.25,2.38,1.15)*maxf(.001,swell)
func _clear_white_puff():
 if is_instance_valid(puff_panel):puff_panel.hide();puff_panel.queue_free()
 puff_panel=null;puff_view=null;puff_cloud=null
func _clear_voxels():
 if is_instance_valid(voxel_root):voxel_root.queue_free()
 if is_instance_valid(voxel_container):voxel_container.queue_free()
 if saved_cull_mask!=0 and is_instance_valid(driver):
  driver.host.frame_runtime.desktop_camera.cull_mask=saved_cull_mask
 saved_cull_mask=0;voxel_root=null;voxel_light=null;voxel_container=null;voxel_view=null;voxel_camera=null;voxel_nodes.clear()
func _capture_voxels()->bool:
 if DisplayServer.get_name()=="headless":return false
 var f:RefCounted=driver.host.frame_runtime
 var im:Image=f.desktop_viewport.get_texture().get_image()
 if im==null or im.is_empty():return false
 var used:Rect2i=im.get_used_rect()
 if used.size.x<10 or used.size.y<20:return false
 # Cell colours are read from the actually rendered transparent avatar,
 # never guessed or from a new picture. Preserve the silhouette.
 voxel_palette.clear()
 var cols:=8;var rows:=14
 for y in rows:
  for x in cols:
   var uv:=Vector2((float(x)+.5)/float(cols),(float(y)+.5)/float(rows))
   var pos:=Vector2i(Vector2(used.position)+uv*Vector2(used.size))
   var color:=im.get_pixel(pos.x,pos.y)
   if color.a<.42:continue
   # At this coarse cell resolution a single central pixel may hit an
   # ink outline; choose a representative fill from the local footprint.
   var best:=color
   var best_score:=best.get_luminance()
   for dy in [-3,0,3]:
    for dx in [-3,0,3]:
     var q:=Vector2i(clampi(pos.x+dx,0,im.get_width()-1),clampi(pos.y+dy,0,im.get_height()-1))
     var sample_color:=im.get_pixel(q.x,q.y)
     if sample_color.a>.70 and sample_color.get_luminance()>best_score:
      best=sample_color;best_score=best.get_luminance()
   color=best
   color.a=1.
   voxel_palette.append({"p":Vector2(uv.x-.5,uv.y-1.),"color":color,"row":uv.y})
 voxel_cell=maxf(8.,float(used.size.y)/float(rows))
 voxel_height=float(used.size.y);voxel_width=float(used.size.x)
 return voxel_palette.size()>=12
func _build_voxels():
 _clear_voxels()
 var f:RefCounted=driver.host.frame_runtime
 # Use a second *camera layer*, not another actor. The outgoing raster
 # shader must not accidentally dim the real cubes on the shared model
 # viewport. The same 3D world contains both; cameras isolate render layers.
 saved_cull_mask=f.desktop_camera.cull_mask;f.desktop_camera.cull_mask=saved_cull_mask & ~(1<<15)
 voxel_container=SubViewportContainer.new();voxel_container.name="VolumeCellForeground";voxel_container.stretch=true;voxel_container.mouse_filter=Control.MOUSE_FILTER_IGNORE;voxel_container.z_index=12
 driver.host.add_child(voxel_container);voxel_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 voxel_view=SubViewport.new();voxel_view.world_3d=f.desktop_viewport.world_3d;voxel_view.transparent_bg=true;voxel_view.msaa_3d=f.desktop_viewport.msaa_3d;voxel_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;voxel_container.add_child(voxel_view)
 voxel_camera=Camera3D.new();voxel_camera.projection=Camera3D.PROJECTION_ORTHOGONAL;voxel_camera.cull_mask=1<<15;voxel_camera.near=.1;voxel_camera.far=100.;voxel_view.add_child(voxel_camera);voxel_camera.current=true
 voxel_camera.global_transform=f.desktop_camera.global_transform;voxel_camera.size=f.desktop_camera.size
 voxel_root=Node3D.new();voxel_root.name="NativeAvatarVolumeCells";f.desktop_stage.add_child(voxel_root)
 voxel_light=DirectionalLight3D.new();voxel_light.light_cull_mask=1<<15
 voxel_light.rotation=Vector3(-.6,-.7,.1);voxel_light.light_energy=1.5;voxel_root.add_child(voxel_light)
 for cell:Dictionary in voxel_palette:
  var cube:=MeshInstance3D.new()
  var mesh:=BoxMesh.new();mesh.size=Vector3.ONE;cube.mesh=mesh
  # Readable palette, restrained faceted shading independent of the
  # secondary viewport environment and directional light visibility.
  var mat:=ShaderMaterial.new();var shader:=Shader.new()
  shader.code="shader_type spatial; render_mode unshaded, cull_back; uniform vec4 cell_color : source_color; void fragment(){ float facet=0.76+0.24*max(0.0,dot(normalize(NORMAL),normalize(vec3(-0.4,0.6,1.0)))); ALBEDO=cell_color.rgb*facet; }"
  mat.shader=shader;mat.set_shader_parameter("cell_color",cell.color)
  cube.material_override=mat;cube.layers=1<<15;cube.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  voxel_root.add_child(cube);cube.hide();voxel_nodes.append(cube)
func _voxels(progress:float):
 if DisplayServer.get_name()=="headless":return
 var f:RefCounted=driver.host.frame_runtime
 if not captured_voxels:
  if driver.entering and progress>=.06 and progress<.30:
   if _capture_voxels():captured_voxels=true;_build_voxels()
  elif not driver.entering and not voxel_palette.is_empty():
   captured_voxels=true
 if voxel_nodes.is_empty():return
 var strength:=smoothstep(.08,.30,progress)*(1.-smoothstep(.70,.97,progress))
 var cam:Camera3D=f.desktop_camera
 var basis:=cam.global_basis
 var unit:=cam.size/maxf(1.,driver.host.size.y)
 voxel_camera.global_transform=cam.global_transform;voxel_camera.size=cam.size
 var target_height:=lerpf(voxel_height,height,smoothstep(.12,.55,progress)) if driver.entering else lerpf(height,voxel_height,smoothstep(.45,.94,progress))
 var w:=voxel_width*target_height/maxf(1.,voxel_height)
 for i in voxel_nodes.size():
  var cell:Dictionary=voxel_palette[i]
  var cube:MeshInstance3D=voxel_nodes[i]
  var row:float=cell.row
  var depth:=lerpf(1.,.045,smoothstep(.12+row*.16,.61+row*.15,progress)) if driver.entering else lerpf(.045,1.,smoothstep(.12+(1.-row)*.18,.69+(1.-row)*.10,progress))
  var stagger:=smoothstep(.0,.23,progress-row*.12)*smoothstep(.0,.26,1.-progress-(1.-row)*.11)
  var k:=clampf(strength*stagger*1.6,0.,1.)
  if k<.015:cube.hide();continue
  cube.show()
  var spread:=sin(PI*progress)*(.08+.17*depth)
  var p:Vector2=cell.p
  var screen:=point+Vector2(p.x*w,p.y*target_height)*(1.+spread)+Vector2(sin(float(i)*2.1)*12.*depth,sin(float(i)*1.7)*7.*depth)
  cube.global_position=cam.project_position(screen,20.0)
  var angle:=Vector3(.52*depth,.70*depth,.04*sin(float(i)))
  var edge:=voxel_cell*unit*lerpf(.85,1.10,k)
  cube.global_basis=basis*Basis.from_euler(angle)*Basis.from_scale(Vector3(edge,edge,maxf(edge*.045,edge*depth))*maxf(.04,k))
