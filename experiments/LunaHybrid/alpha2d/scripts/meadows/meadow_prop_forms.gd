extends RefCounted
## F6's finite library of physical authored prop forms. Appearance belongs to
## the identity (and is saved with it), whereas size/mass/modules remain normal
## editable entity state. Existing art only; no runtime-generated substitutes.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const META:=&"meadow_prop_form"
const FORMS:={
	"lamp":{"label":"Фонарный столб","material":"METAL","size":1.0,"pickable":false,"mass":2.4,"spring":.18,"edge":180.,"art":preload("res://alpha2d/assets/meadows_slice/world/stamp-lamp.webp")},
	"stone":{"label":"Камень","material":"STONE","size":.82,"pickable":true,"mass":2.3,"spring":.17,"edge":39.,"art":preload("res://alpha2d/assets/meadows_slice/ui/remote/props/stone.webp")},
	"log":{"label":"Бревно","material":"WOOD","size":1.1,"pickable":true,"mass":1.15,"spring":.30,"edge":61.,"art":preload("res://alpha2d/assets/meadows_slice/ui/remote/props/log.webp")},
	"bench":{"label":"Скамейка","material":"WOOD","size":1.9,"pickable":false,"mass":2.0,"spring":.20,"edge":135.,"art":preload("res://alpha2d/assets/meadows_slice/ui/remote/props/bench.webp")},
	"meadow_bush":{"label":"Куст","material":"WOOD","size":1.35,"pickable":false,"mass":.9,"spring":.36,"edge":76.,"art":preload("res://alpha2d/assets/meadows_slice/ui/remote/props/meadow-bush.webp")},
}
static func form(body:Node)->String:
	return str(body.get_meta(META,"")) if is_instance_valid(body) else ""

static func known(id:Variant)->bool:
	return id is String and FORMS.has(id)

static func is_lamp(body:Node)->bool:
	return is_instance_valid(body) and (body.entity_id=="MEADOWS_LAMP_DONOR" or form(body)=="lamp")

static func initial_size(id:String)->float:
	return float(FORMS.get(id,{}).get("size",1.))

static func texture(id:String)->Texture2D:
	return FORMS.get(id,{}).get("art") as Texture2D

static func texture_for(body:Node)->Texture2D:
	return texture(form(body))

## Only authoring the source creates its single native token; copies and
## restoration must use the recorded components, never this constructor.
static func mount_new(world:Node,spec:Dictionary)->Body:
	var kind:String=spec.form
	if not known(kind):return null
	var definition:Dictionary=FORMS[kind]
	var body:Body=world.spawn_entity({"id":spec.id,"category":"prop","label":definition.label,"material":definition.material},spec.point,spec.height)
	if not is_instance_valid(body):return null
	if not body.set_parameter("size",definition.size) or not body.set_parameter("pickable",definition.pickable):
		world.entities.unregister_entity(body.entity_id)
		body.free()
		return null
	body.reparent(world.layer,true)
	body.set_meta(META,kind)
	if kind=="lamp":
		# Distinct source identity; switching it off never removes the token.
		var token:="LAMP_GLOW_"+str(spec.id).sha256_text().substr(0,24)
		body.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"GLOW","enabled":spec.glow_enabled,"protected":false}}})
		world.utility_artifacts.reality_stamp.mount_lamp(body)
		body.configure_dynamics(definition.mass,definition.spring)
	else:
		mount_ordinary(world,body,kind)
	return body

static func mount_ordinary(world:Node,body:Body,kind:String)->bool:
	if not known(kind) or kind=="lamp" or not is_instance_valid(body) or body.record.category!="prop":return false
	var definition:Dictionary=FORMS[kind]
	body.set_meta(META,kind)
	var art:=Sprite2D.new()
	art.texture=definition.art
	var scale_factor:=float(definition.edge)/maxf(art.texture.get_width(),art.texture.get_height())
	art.scale=Vector2.ONE*scale_factor
	art.position=Vector2(0,-art.texture.get_height()*scale_factor*.46)
	body.add_child(art)
	body._marker.hide()
	world._register_loose_item_art(body,art)
	# Scale remains relative to the authored form, not to an edited size
	# already loaded from a profile. No re-growing to a new base on restore.
	art.set_meta(&"base_size",float(definition.size))
	body.configure_dynamics(definition.mass,definition.spring)
	world._inventory_bodies[body.entity_id]=body
	# Real source texture for backpack and notebook, not a potion fallback.
	world.hud.instance_item_art[body.entity_id]="@prop/"+kind
	world.fire.track_body(body,art)
	return true
