extends RefCounted
## When an authentic 2D icon crosses the native game viewport's edge or
## another application, present the very same texture/transformation on
## the shell foreground. Never duplicate the native drag icon or custody.
var host:Control
var layer:Control
var texture:Texture2D
var rect:=Rect2()
var transform:=Transform2D.IDENTITY
var source_id:=""
func setup(owner:Control):
 host=owner
 layer=Control.new();layer.name="DesktopFlatItemForeground";layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.z_index=12;layer.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 host.add_child(layer);layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);layer.draw.connect(_paint);layer.hide()
func _paint():
 if texture==null:return
 layer.draw_set_transform_matrix(transform)
 layer.draw_texture_rect(texture,rect,false,Color.WHITE)
 layer.draw_set_transform_matrix(Transform2D.IDENTITY)
func _native(hud:Control,enabled:bool):
 if hud.shell_flat_overlay!=enabled:hud.shell_flat_overlay=enabled;hud.queue_redraw()
func sync():
 if not is_instance_valid(host.world) or not is_instance_valid(host.world.gameplay):return
 var hud:Control=host.world.gameplay.hud.hud
 var returning:bool=not hud.returning_drag_item.is_empty()
 var held:bool=hud.native_flat_drag and not hud.dragged_item.is_empty()
 if not is_instance_valid(layer) or not host.desktop_unlocked() or host.display_mode!=host.WINDOWED or not (returning or held):
  _native(hud,false);texture=null;source_id="";layer.hide();return
 var id:String=hud.returning_drag_item if returning else hud.dragged_item
 var edge:float=hud.return_drag_edge if returning else hud.drag_flat_edge
 var tilt:float=hud.return_drag_tilt if returning else hud.drag_tilt
 var center:Vector2=hud.return_drag_center if returning else hud.drag_screen+Vector2(0.,edge*.34).rotated(tilt)
 var art:Texture2D=hud.showcase_tool_art(id.trim_prefix("TOOL_PREVIEW/")) if id.begins_with("TOOL_PREVIEW/") else hud.pocket_art(id)
 if art==null:
  _native(hud,false);texture=null;source_id="";layer.hide();return
 var frame:Rect2=host.game_rect()
 var scale_factor:Vector2=frame.size/Vector2(host.game_viewport.size)
 var icon_rect:Rect2=hud._pocket_art_rect(art,Vector2.ZERO,edge)
 var native_transform:=Transform2D(tilt,center)
 var frame_transform:=Transform2D(Vector2(scale_factor.x,0.),Vector2(0.,scale_factor.y),frame.position)
 var outer_transform:=frame_transform*native_transform
 var footprint:=outer_transform*icon_rect
 var foreign:bool=not frame.encloses(footprint) or host.alpha.window.visible and host.alpha.window.get_global_rect().intersects(footprint)
 _native(hud,foreign)
 if not foreign:texture=null;source_id="";layer.hide();return
 source_id=id;texture=art;rect=icon_rect;transform=outer_transform
 layer.show();layer.queue_redraw()
