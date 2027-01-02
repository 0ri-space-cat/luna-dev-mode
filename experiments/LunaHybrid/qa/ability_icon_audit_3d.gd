extends SceneTree
## Read-only visual audit of the actual approved property textures.
## This does not install, grant, unlock or pretend to implement any ability.
const Bank=preload("res://mechanics/module_bank_3d.gd")
const Props=preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
const F6_RUNTIME:=["FLY","GLOW","SLOW_FALL","SWIM","STOMP","BOUNCY_BACK","PARALYSIS","STICKY_TONGUE","GUST","FIRE_BREATH","ELECTRICITY","FROST","CRYSTAL_ARMOR","TURNING_RED","WATER_STREAM","FROM_ASHES","TIME_JUMP","BURROW","CLAW_GRIP","STRONG_HUG","CALL_FOR_HELP","REGENERATION","DUPLICATE"]
const PLACEHOLDER:=["SWIM","BURROW","REGENERATION"]
var pane:Control
var proof:=""
func _initialize():call_deferred("_test")
func _label(text:String,at:Vector2,size:int,color:Color)->Label:
 var n:=Label.new();n.text=text;n.position=at;n.add_theme_font_size_override("font_size",size);n.add_theme_color_override("font_color",color);pane.add_child(n);return n
func _rect(at:Vector2,s:Vector2,color:Color)->ColorRect:
 var n:=ColorRect.new();n.position=at;n.size=s;n.color=color;pane.add_child(n);return n
func _draw_page(first:int,last:int,page:int):
 for n in pane.get_children():n.queue_free()
 await process_frame
 _rect(Vector2.ZERO,Vector2(1280,720),Color("#202536"))
 _label("Аудит иконок свойств • "+str(page)+"/2",Vector2(28,14),28,Color("#fff6ef"))
 _label("Зелёный — работает в 3D   •   Янтарный — работает в F6   •   Серый — только карточка",Vector2(29,53),17,Color("#d4d7e5"))
 var keys:Array=Props.ROWS.keys()
 for i in range(first,mini(last,keys.size())):
  var id:String=keys[i]
  var slot:=i-first
  var x:=28.+float(slot%5)*246.
  var y:=91.+float(floori(float(slot)/5.))*148.
  var c:=Color("#7ae2aa") if Bank.supports(id) else Color("#ffcc7c") if id in F6_RUNTIME else Color("#aab5cc")
  _rect(Vector2(x,y),Vector2(232,137),Color("#30394c"))
  _rect(Vector2(x,y),Vector2(4,137),c)
  var icon:=TextureRect.new();icon.position=Vector2(x+10,y+9);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;icon.size=Vector2(68,68);icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.texture=Props.icon(id);pane.add_child(icon)
  var label:String=Props.ROWS[id][0]
  var title:=_label("",Vector2(x+84,y+12),15,Color("#fff6ef"));title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;title.size=Vector2(136,53);title.text=label
  _label(id,Vector2(x+11,y+88),11,Color("#cdd2e1"))
  var note:="3D • работает" if Bank.supports(id) else "F6 • работало" if id in F6_RUNTIME else "Только карточка"
  _label(note,Vector2(x+11,y+107),13,c)
  if id in PLACEHOLDER:_label("Заимствованный значок",Vector2(x+84,y+62),10,Color("#f8c7a2"))
func _test():
 root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ABILITY_ICON_AUDIT_PROOF")
 pane=Control.new();pane.size=Vector2(1280,720);root.add_child(pane)
 var unique:Dictionary={}
 assert(Props.ROWS.keys().filter(func(id):return Bank.supports(id)).size()==2)
 for id in F6_RUNTIME:assert(Props.ROWS.has(id))
 assert(Props.ROWS.size()==39 and F6_RUNTIME.size()==23)
 for id:String in Props.ROWS:
  var tex:Texture2D=Props.icon(id);assert(is_instance_valid(tex),"missing actual texture "+id)
  var im:Image
  if tex is AtlasTexture:
   var atlas:Image=tex.atlas.get_image()
   if atlas.is_compressed():atlas.decompress()
   im=atlas.get_region(Rect2i(tex.region))
  else:
   im=tex.get_image()
   if im.is_compressed():im.decompress()
  assert(im!=null and not im.is_empty() and im.get_used_rect().has_area(),"blank icon "+id)
  var fingerprint:=im.get_data().hex_encode().sha256_text()
  assert(not unique.has(fingerprint),"duplicate icon "+id+" / "+str(unique.get(fingerprint)))
  unique[fingerprint]=id
  print("ICON ",id," ",im.get_width(),"x",im.get_height()," ",str(tex.region) if tex is AtlasTexture else tex.resource_path," placeholder=",id in PLACEHOLDER)
 for page in 2:
  await _draw_page(page*20,(page+1)*20,page+1)
  await process_frame
  for child in pane.get_children():
   if child is TextureRect:assert(child.size==Vector2(68,68),str([child.position,child.size]))
   if child is Label:assert(child.position.x+child.size.x<1280.,str([child.text,child.position,child.size]))
  if proof.is_empty() or DisplayServer.get_name()=="headless":continue
  await process_frame;await RenderingServer.frame_post_draw
  assert(root.get_texture().get_image().save_png(proof.path_join("ability-icons-%02d.png"%(page+1)))==OK)
 print("PASS 39 actual nonempty distinct displayed textures, 23 F6 transferable IDs, two current real modules, three borrowed icons")
 quit()
