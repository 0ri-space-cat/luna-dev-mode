extends RefCounted
const PortalWallSurface=preload("res://scripts/meadows/meadow_portal_wall_surface.gd")
const Clock=preload("res://scripts/runtime2d/world_clock_2d.gd")
const ObservationSurfaces=preload("res://scripts/meadows/meadow_observation_surfaces.gd")
## Ordinary F6 spaces share one world plane, but not one implicit address.
## Special pockets deliberately have no ordinary spatial record.
const Ground=preload("res://scripts/meadows/meadow_ground_contour.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Door=preload("res://scripts/meadows/meadow_luna_door.gd")
const Void=preload("res://scripts/meadows/meadow_white_void.gd")
const BlackVoid=preload("res://scripts/meadows/meadow_black_void.gd")
const MEADOW_ID:="ET_MEADOWS_ART_TEST"
const MEADOW_ART:=Rect2(-112,-152,1504,912)
const MAX_REGIONS:=32
# Each ordinary screen can declare its own residents. The bounded total
# is separate from the F6 runtime reserve (inventory, births, summons).
# All admitted residents still live in one actual world and history.
const MAX_AUTHORED_BODIES:=12
const MAX_AUTHORED_TOTAL:=60
# Bits 1..8: physical terrace heights. Bit 0 is the outer contour,
# bit 9 breakable terrain, bits 10..19 conditional doors / bag isolation.
const MAX_TERRACE_HEIGHTS:=8
const MAX_TERRACES:=32
const MAX_PLATFORMS:=32
# Bits 22..29 are reserved for authored solid raised slabs.
const MAX_SLAB_LAYERS:=8
const MAX_SLABS:=32
const MAX_STAIR_RUNS:=12
const MAX_RAMPS:=12
const MAX_RAMP_GRADE:=.60
const MAX_STAIR_STEPS:=12
const STAIR_LAYER:=1<<30
# Last dedicated native band, all basin shore rims share height zero.
const BASIN_LAYER:=1<<31
const MAX_BASINS:=4
const BANK_WIDTH:=24.0
const Body=preload("res://scripts/skeleton/elevation_body_2d.gd")
const CLEARANCE:=18.0
const Motion=preload("res://scripts/skeleton/elevation_motion_2d.gd")
const BODY_SEPARATION:=26.0
const ENTRY_CLEARANCE:=42.0
const PropForms=preload("res://scripts/meadows/meadow_prop_forms.gd")
const EmotEcology=preload("res://scripts/meadows/meadow_antimemetic.gd")
const HostilityFields=preload("res://scripts/meadows/meadow_hostility_fields.gd")
const BreathField=preload("res://scripts/meadows/meadow_breath_field.gd")
const TidyRound=preload("res://scripts/meadows/meadow_tidy_round.gd")
const FountainSupply=preload("res://scripts/meadows/meadow_fountain_supply.gd")
const LampRound=preload("res://scripts/meadows/meadow_lamp_round.gd")
const AmbientCarrier=preload("res://scripts/meadows/meadow_ambient_carrier.gd")
const CarrierPresentation=preload("res://scripts/meadows/meadow_carrier_presentation.gd")
const AUTHORED_FORMS:={"fox":"fox","turtle":"turtle","emot":"emot","antimemetic_monolith":"prop","donut":"food","rainbow_donut":"food","healing_potion":"drink","color_potion":"drink"}
var regions:Dictionary={}
var population:Dictionary={}
var flow_links:Dictionary={}
var swim_passages:Dictionary={}
var air_fields:Dictionary={}
var phenomena:Dictionary={}
var rifts:Dictionary={}
var blind_trials:Dictionary={}
var passenger_routes:Dictionary={}
var burrow_routes:Dictionary={}
var montage_seams:Dictionary={}
var last_error:=""

func rift_destinations()->Array[String]:
	var result:Array[String]=[]
	for address:String in regions:
		if regions[address].get("rift_destination",false):result.append(address)
	result.sort()
	return result

static func _number(v:Variant,low:float,high:float)->bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=low and float(v)<=high

static func _point(v:Variant)->Vector2:
	if not v is Array or v.size()!=2 or not _number(v[0],-9900,9900) or not _number(v[1],-9900,9900):return Vector2.INF
	return Vector2(v[0],v[1])

static func _rect(v:Variant)->Rect2:
	if not v is Array or v.size()!=4:return Rect2()
	var p:=_point(v.slice(0,2))
	var size:=_point(v.slice(2,4))
	if not p.is_finite() or not size.is_finite() or size.x<16 or size.y<16 or absf(p.x+size.x)>9900 or absf(p.y+size.y)>9900:return Rect2()
	return Rect2(p,size)

static func _texture(path:Variant)->Texture2D:
	if not path is String or not path.begins_with("res://assets/") or ".." in path or not ResourceLoader.exists(path,"Texture2D"):return null
	return load(path) as Texture2D

func _fail(reason:String)->bool:
	last_error=reason
	return false

func import_catalog(document:Dictionary,router:RefCounted)->bool:
	var source:Variant=document.get("locations")
	if not source is Array:return _fail("Missing location rows")
	var raw_biomes:Variant=document.get("biomes",[])
	if not raw_biomes is Array or raw_biomes.size()>32:return _fail("Invalid biome registry")
	var biomes:Dictionary={}
	for bio in raw_biomes:
		if not bio is Dictionary or not bio.keys().all(func(k):return k in ["id","start_location","start_entry"]):return _fail("Invalid biome row")
		var bio_id:Variant=bio.get("id")
		var start:Variant=bio.get("start_location")
		var entry:Variant=bio.get("start_entry","entry")
		if not bio_id is String or not bio_id.is_valid_identifier() or bio_id.length()>96 or biomes.has(bio_id) or not start is String or not entry is String:return _fail("Invalid biome start")
		biomes[bio_id]={"address":start,"entry":entry}
	var prepared:Dictionary={}
	var prepared_flows:Dictionary={}
	var prepared_air:Dictionary={}
	var prepared_phenomena:Dictionary={}
	var prepared_rifts:Dictionary={}
	var conditional_gate_ids:Dictionary={}
	var conditional_gate_heights:Dictionary={}
	var assigned_gates:Dictionary={}
	var residents:Dictionary={}
	var height_layers:Dictionary={}
	var slab_layers:Dictionary={}
	var bridge_ids:Dictionary={}
	var path_ids:Dictionary={}
	for row in source:
		if not row is Dictionary:return _fail("Invalid location row")
		if not row.has("spatial"):
			if row.get("id")==Door.ROOM_ID and row.get("entities",[]).is_empty():continue
			return _fail("Ordinary address has no spatial passport "+str(row.get("id")))
		var id:String=str(row.get("id",""))
		var data:Variant=row.spatial
		if not router.locations.has(id) or prepared.has(id) or not data is Dictionary:return _fail("Invalid spatial row "+id)
		var kind:Variant=data.get("kind")
		var region:Dictionary={}
		match kind:
			"MEADOW":
				if id!=MEADOW_ID:return _fail("Meadow provider belongs to its original address")
				region={"bounds":MEADOW_ART,"deck":{"bounds":Ground.LIMIT,"height":0.0,"outline":PackedVector2Array(Ground.RIM)},"walls":Ground.outside_bands(),"segments":Ground.contact_segments(),"water":[]}
				region.walls.append_array(PortalWallSurface.walls())
			"LAKE":
				if id!=Lake.ID:return _fail("Lake provider belongs to its original address")
				var water:Array=[]
				for bounds:Rect2 in Lake.water_bounds():
					water.append({"bounds":bounds,"bottom":-12.0,"surface":3.5,"flow":Vector2.ZERO,"drag":1.3})
				region={"bounds":Lake.ART,"deck":Lake.deck(),"walls":Lake.walls(),"segments":PackedVector2Array(),"water":water}
			"POLYGON":
				if row.get("scene")!="res://scenes/meadows/interface_demo.tscn":return _fail("Ordinary polygon must use the shared F6 scene")
				region=_polygon(data,height_layers,slab_layers)
			_:return _fail("Unknown spatial provider "+id)
		if region.is_empty():return _fail("Invalid geometry or art "+id)
		if region.bounds.intersects(Door.ROOM_ART) or region.bounds.intersects(Void.ART) or region.bounds.intersects(BlackVoid.ART):return _fail("Spatial region overlaps a special pocket "+id)
		# Real spatial footprints cannot overlap, including decorative camera
		# reserves. No location is inferred from a gap in the world plane.
		for other in prepared.values():
			if region.bounds.intersects(other.bounds):return _fail("Overlapping spatial regions "+id)
		region.kind=kind
		# Quiet background giants are not gameplay bodies. Their
		# authoring contract is optical and calendar-driven.
		var ambient:Variant=data.get("ambient_carriers",[])
		if not ambient is Array or ambient.size()>AmbientCarrier.MAX_VIEWS or (kind!="POLYGON" and not ambient.is_empty()):return _fail("Invalid distant carrier list "+id)
		region.ambient_carriers=[]
		for appearance:Variant in ambient:
			var view_spec:=AmbientCarrier.parse(appearance,region,id)
			if view_spec.is_empty():return _fail("Invalid distant carrier "+id)
			var lookout:Vector3=view_spec.lookout
			if not _dry_anchor(region,Vector2(lookout.x,lookout.y),lookout.z):return _fail("Distant carrier lookout must have real dry support "+id)
			region.ambient_carriers.append(view_spec)
		# Accidental travel is opt-in. The two legacy public providers are
		# allowed by their older passports; new polygon rooms must explicitly
		# opt in, never infer a secret's accessibility from its title.
		var legacy_public:bool=kind in ["MEADOW","LAKE"] and int(router.locations[id].access)==0 and router.locations[id].title.mode=="NAMED"
		var rift_destination:Variant=data.get("rift_destination",legacy_public)
		if not rift_destination is bool:return _fail("Invalid rift destination "+id)
		if rift_destination and (int(router.locations[id].access)!=0 or router.locations[id].title.mode!="NAMED"):return _fail("Anomalous or protected room cannot be a rift destination "+id)
		region.rift_destination=rift_destination
		var biome:Variant=row.get("biome","")
		if not biome is String or (not biome.is_empty() and not biomes.has(biome)):return _fail("Unknown biome "+id)
		region.biome=biome
		if kind!="POLYGON" and data.has("abyss_zones"):return _fail("Open cliff requires authored polygon "+id)
		if not region.has("abyss_zones"):region.abyss_zones=[]
		if kind!="POLYGON" and (data.has("terraces") or data.has("platforms") or data.has("slabs") or data.has("stairs") or data.has("ramps") or data.has("entry_heights")):return _fail("Legacy geometry cannot mix terrace/entry height data "+id)
		if data.has("camera_anchor"):
			var anchor:=_point(data.camera_anchor)
			if not anchor.is_finite() or not region.bounds.has_point(anchor):return _fail("Invalid camera anchor "+id)
			region.camera_anchor=anchor
		var raw_heights:Variant=data.get("entry_heights",{})
		if not raw_heights is Dictionary:return _fail("Invalid entry heights "+id)
		var entries:Dictionary=router.locations[id].entries
		if not entries.has("entry"):return _fail("Ordinary region needs its default entry "+id)
		for key in raw_heights:
			if not key is String or not entries.has(key) or not _number(raw_heights[key],0.,180.):return _fail("Invalid named entry height "+id)
		region.entry_heights={}
		for key:String in entries:
			var height:=float(raw_heights.get(key,0.))
			if not _dry_anchor(region,entries[key],height):return _fail("Location entry is outside dry support "+id+"/"+key)
			region.entry_heights[key]=height
		if data.has("console"):
			var console:Variant=data.console
			if kind!="POLYGON" or not console is Dictionary or not console.keys().all(func(k):return k in ["point","height"]):return _fail("Invalid ancient console "+id)
			var at:=_point(console.get("point"))
			var raw_height:Variant=console.get("height",0.)
			if not _number(raw_height,0.,180.) or not _dry_anchor(region,at,float(raw_height)):return _fail("Ancient console is outside dry support "+id)
			region.console={"point":at,"height":float(raw_height)}
		# A physical directional air volume is data, never a fake movement
		# trigger. Its upstream face, walls and elevation remain meaningful.
		var winds:Variant=data.get("air_fields",[])
		if not winds is Array or winds.size()>8 or prepared_air.size()+winds.size()>32 or (kind!="POLYGON" and not winds.is_empty()):return _fail("Invalid air fields "+id)
		for wind in winds:
			if not wind is Dictionary or not wind.keys().all(func(k):return k in ["id","bounds","bottom","top","force","breath"]):return _fail("Invalid air field "+id)
			var identity:Variant=wind.get("id")
			var rect:=_rect(wind.get("bounds"))
			var bottom:Variant=wind.get("bottom")
			var top:Variant=wind.get("top")
			var vector:Variant=wind.get("force")
			if not identity is String or not identity.is_valid_identifier() or identity.length()>96 or prepared_air.has(identity) or not rect.has_area() or not _rect_inside(region,rect):return _fail("Invalid air geometry "+id)
			if not _number(bottom,0.,180.) or not _number(top,float(bottom)+8.,360.) or not vector is Array or vector.size()!=3 or not vector.all(func(n):return _number(n,-1200.,1200.)):return _fail("Invalid air height/force "+identity)
			var force:=Vector3(float(vector[0]),float(vector[1]),float(vector[2]))
			if force.length()<1. or force.length()>1200.:return _fail("Invalid air strength "+identity)
			prepared_air[identity]={"id":identity,"location":id,"bounds":rect,"bottom":float(bottom),"top":float(top),"force":force}
			if wind.has("breath"):
				var breath:=BreathField.prepare(wind.breath)
				if breath.is_empty():return _fail("Invalid air breath "+identity)
				prepared_air[identity].breath=breath
		# Wind links use the same physical-identity transit lease as water,
		# but admit only air-driven movement within an existing field.
		var air_outlets:Variant=data.get("air_links",[])
		if not air_outlets is Array or air_outlets.size()>8 or (kind!="POLYGON" and not air_outlets.is_empty()):return _fail("Invalid air links "+id)
		for outlet in air_outlets:
			if not outlet is Dictionary or not outlet.keys().all(func(k):return k in ["id","field","bounds","bottom","top","destination","entry","seconds"]):return _fail("Invalid air link "+id)
			var link:Variant=outlet.get("id")
			var field_id:Variant=outlet.get("field")
			var target:Variant=outlet.get("destination")
			var entry:Variant=outlet.get("entry","entry")
			var duration:Variant=outlet.get("seconds")
			var rect:=_rect(outlet.get("bounds"))
			var bottom:Variant=outlet.get("bottom")
			var top:Variant=outlet.get("top")
			if not link is String or not link.is_valid_identifier() or link.length()>96 or prepared_flows.has(link) or not field_id is String or not prepared_air.has(field_id) or not target is String or target==id or not entry is String or not _number(duration,.25,600.) or not rect.has_area():return _fail("Invalid air outlet "+id)
			var field:Dictionary=prepared_air[field_id]
			if field.location!=id or not field.bounds.encloses(rect) or not _number(bottom,field.bottom,field.top) or not _number(top,float(bottom)+4.,field.top):return _fail("Air outlet outside field "+link)
			for other:Dictionary in prepared_flows.values():
				if other.source==id and other.bounds.intersects(rect):return _fail("Overlapping air outlet "+link)
			prepared_flows[link]={"medium":"AIR","field":field_id,"source":id,"bounds":rect,"bottom":float(bottom),"top":float(top),"destination":target,"entry":entry,"seconds":float(duration),"park":entries.entry,"park_height":region.entry_heights.entry}
		# An outlet must be inside an authored moving water volume.
		var outlets:Variant=data.get("flow_links",[])
		if not outlets is Array or outlets.size()>8 or (kind!="POLYGON" and not outlets.is_empty()):return _fail("Invalid flow links "+id)
		for outlet in outlets:
			if not outlet is Dictionary or not outlet.keys().all(func(k):return k in ["id","bounds","destination","entry","seconds"]):return _fail("Invalid flow link "+id)
			var link:Variant=outlet.get("id")
			var target:Variant=outlet.get("destination")
			var entry:Variant=outlet.get("entry","entry")
			var duration:Variant=outlet.get("seconds")
			var rect:=_rect(outlet.get("bounds"))
			if not link is String or not link.is_valid_identifier() or link.length()>96 or prepared_flows.has(link) or not target is String or target==id or not entry is String or not _number(duration,.25,600.) or not rect.has_area():return _fail("Invalid flow address "+id)
			var current:=Vector2.ZERO
			for wet in region.water:
				if wet.bounds.encloses(rect) and wet.flow.length_squared()>1.0:
					if current!=Vector2.ZERO:return _fail("Ambiguous outlet current "+link)
					current=wet.flow
			if current==Vector2.ZERO:return _fail("Outlet requires real current "+link)
			for other:Dictionary in prepared_flows.values():
				if other.source==id and other.bounds.intersects(rect):return _fail("Overlapping flow outlets "+link)
			prepared_flows[link]={"medium":"WATER","source":id,"bounds":rect,"current":current,"destination":target,"entry":entry,"seconds":float(duration),"park":entries.entry,"park_height":region.entry_heights.entry}
		region.gates=[]
		var gates:Variant=data.get("gates",[])
		if not gates is Array or gates.size()>16:return _fail("Invalid gate list "+id)
		for gate in gates:
			if not gate is Dictionary or not gate.get("door") is String or assigned_gates.has(gate.door):return _fail("Invalid gate ID "+id)
			var at:=_point(gate.get("point"))
			var entry:Variant=gate.get("entry","entry")
			var raw_height:Variant=gate.get("height",0.)
			var forward:Variant=gate.get("forward","BLOCKED")
			if not forward is String or forward not in ["PUBLIC","LIGHT_SECRET","BLOCKED"]:return _fail("Invalid autonomous access "+id)
			if not entry is String or not _number(raw_height,0.,180.) or not _dry_anchor(region,at,float(raw_height)):return _fail("Gate is not on its declared dry support "+id)
			if _resolve_gate(router,gate.door,entry).is_empty():return _fail("Unresolved gate "+gate.door)
			for existing in region.gates:
				if is_equal_approx(float(existing.height),float(raw_height)) and existing.point.is_equal_approx(at):return _fail("Ambiguous gate position "+id)
			assigned_gates[gate.door]=true
			region.gates.append({"door":gate.door,"point":at,"entry":entry,"height":float(raw_height),"forward":forward})
		# Ordinary hidden bridges are permanent real top supports. Their
		# only special presentation is the truthful outline in the underside.
		for field:String in ["hidden_bridges","fragile_bridges","observation_bridges"]:
			var fragile:=field=="fragile_bridges"
			var observed:=field=="observation_bridges"
			var bridges:Variant=data.get(field,[])
			if not bridges is Array or bridges.size()>32 or (observed and not bridges.is_empty() and kind!="POLYGON"):return _fail("Invalid bridge list "+id)
			region[field]=[]
			for bridge in bridges:
				var keys:=["id","outline","height"]
				if fragile:keys.append("reform_seconds")
				if observed:keys.append("rule")
				if not bridge is Dictionary or not bridge.keys().all(func(k):return k in keys):return _fail("Invalid bridge "+id)
				var identity:Variant=bridge.get("id")
				var shape:Variant=bridge.get("outline")
				var height:Variant=bridge.get("height")
				if not identity is String or not identity.is_valid_identifier() or identity.length()>96 or bridge_ids.has(identity):return _fail("Invalid bridge ID "+id)
				if not _number(height,0.,180.) or not shape is Array or shape.size()<3 or shape.size()>64:return _fail("Invalid bridge geometry "+identity)
				var points:=PackedVector2Array()
				for raw in shape:
					var p:=_point(raw)
					if not p.is_finite() or not region.bounds.grow(.001).has_point(p):return _fail("Bridge outside registered region "+identity)
					points.append(p)
				var bounds:=Rect2(points[0],Vector2.ZERO)
				for p:Vector2 in points:bounds=bounds.expand(p)
				if not ObservationSurfaces.valid_outline(bounds,points) or (observed and not region.bounds.encloses(bounds)):return _fail("Malformed bridge outline "+identity)
				var rule:Variant=bridge.get("rule") if observed else ("JUMP_FRAGILE" if fragile else "ALWAYS")
				# Only the already distinct personal-eye and outside-camera
				# laws are authored here. The Underlayer is not a switch for
				# ordinary hidden geometry.
				if not rule is String or (observed and rule not in ["EYES_OBSERVED","EYES_UNOBSERVED","CAMERA_OBSERVED","CAMERA_UNOBSERVED"]):return _fail("Invalid observation bridge rule "+identity)
				bridge_ids[identity]=true
				var spec:Dictionary={"id":identity,"location":id,"bounds":bounds,"outline":points,"height":float(height),"rule":rule}
				if fragile:
					var reform:Variant=bridge.get("reform_seconds",ObservationSurfaces.REFORM_DEFAULT)
					if not _number(reform,.5,ObservationSurfaces.REFORM_MAX):return _fail("Invalid fragile bridge reform time "+identity)
					spec.reform_seconds=float(reform)
				elif not observed:spec.hidden_bridge=true
				region[field].append(spec)
		# Moving one-way supports use real mass, not a perception switch. The
		# first contract is intentionally isolated from static raised geometry.
		var carriers:Variant=data.get("carriers",[])
		if not carriers is Array or carriers.size()>16 or (not carriers.is_empty() and kind!="POLYGON"):return _fail("Invalid carrier list "+id)
		region.carriers=[]
		for carrier in carriers:
			if not carrier is Dictionary or not carrier.keys().all(func(k):return k in ["id","bounds","height","minimum","capacity","speed","appearance"]):return _fail("Invalid carrier "+id)
			var identity:Variant=carrier.get("id")
			var bounds:=_rect(carrier.get("bounds"))
			var high:Variant=carrier.get("height")
			var low:Variant=carrier.get("minimum")
			var capacity:Variant=carrier.get("capacity")
			var speed:Variant=carrier.get("speed")
			if not identity is String or not identity.is_valid_identifier() or identity.length()>96 or bridge_ids.has(identity):return _fail("Invalid carrier ID "+id)
			if not bounds.has_area() or bounds.size.x<44 or bounds.size.y<44 or not _rect_inside(region,bounds.grow(CLEARANCE)):return _fail("Invalid carrier footprint "+identity)
			if not _number(low,4.,174.) or not _number(high,float(low)+6.,180.) or not _number(capacity,.1,100.) or not _number(speed,1.,60.):return _fail("Invalid carrier load or range "+identity)
			for other in region.water+region.walls+region.terraces+region.platforms+region.slabs+region.stair_steps+region.hidden_bridges+region.fragile_bridges+region.observation_bridges+region.carriers:
				if bounds.grow(CLEARANCE).intersects(other.bounds):return _fail("Carrier needs isolated clearance "+identity)
			bridge_ids[identity]=true
			var spec:Dictionary={"id":identity,"location":id,"rule":"CARRIER","bounds":bounds,"height":float(high),"minimum":float(low),"capacity":float(capacity),"speed":float(speed)}
			if carrier.has("appearance"):
				if CarrierPresentation.parse(carrier.appearance,bounds,float(low)).is_empty():return _fail("Invalid carrier appearance "+identity)
				spec.appearance=carrier.appearance.duplicate(true)
			region.carriers.append(spec)
		if not _read_phenomena(data,region,entries,id,prepared_phenomena,bridge_ids,conditional_gate_ids,conditional_gate_heights):return false
		if not _read_observation_gates(data,region,entries,id,bridge_ids,conditional_gate_ids,conditional_gate_heights):return false
		var raw_rifts:Variant=data.get("rifts",[])
		if not raw_rifts is Array or raw_rifts.size()>8:return _fail("Invalid rift list "+id)
		for rift_row in raw_rifts:
			if not rift_row is Dictionary or not rift_row.keys().all(func(k):return k in ["id","point","width","bottom","top","depth","height"]):return _fail("Invalid rift "+id)
			var identity:Variant=rift_row.get("id")
			var point:=_point(rift_row.get("point"))
			var width:Variant=rift_row.get("width")
			var bottom:Variant=rift_row.get("bottom")
			var top:Variant=rift_row.get("top")
			var depth:Variant=rift_row.get("depth",16.)
			var height:Variant=rift_row.get("height",0.)
			if not identity is String or not identity.is_valid_identifier() or identity.length()>96 or prepared_rifts.has(identity) or prepared_rifts.size()>=16:return _fail("Invalid rift identity "+id)
			if not _number(width,24.,90.) or not _number(bottom,0.,45.) or not _number(top,float(bottom)+34.,300.) or not _number(depth,8.,35.) or not _number(height,0.,180.) or not _dry_anchor(region,point,float(height)):return _fail("Invalid physical rift "+identity)
			var footprint:=Rect2(point-Vector2(float(width)*.5,float(depth)),Vector2(float(width),float(depth)*2.))
			if not _rect_inside(region,footprint) or region.water.any(func(w):return footprint.intersects(w.bounds)):return _fail("Rift needs clear dry space "+identity)
			for obstacle:Dictionary in region.walls+region.get("terraces",[])+region.get("slabs",[])+region.get("stair_steps",[])+region.get("observation_gates",[]):
				if footprint.intersects(obstacle.bounds) and float(obstacle.height)>float(height)+float(bottom) and float(obstacle.get("bottom",0.))<float(height)+float(top):return _fail("Rift overlaps solid "+identity)
			for other in prepared_rifts.values():
				if other.location==id and footprint.intersects(other.footprint):return _fail("Overlapping rifts "+identity)
			prepared_rifts[identity]={"id":identity,"location":id,"point":point,"width":float(width),"bottom":float(bottom)+float(height),"top":float(top)+float(height),"depth":float(depth),"height":float(height),"footprint":footprint}

		# Only intentionally chosen lightweight routes can be used in a
		# FORWARD episode. The runtime verifies real live support on each leg.
		var paths:Variant=data.get("forward_paths",[])
		if not paths is Array or paths.size()>16:return _fail("Invalid autonomous path list "+id)
		region.forward_paths=[]
		for path in paths:
			if not path is Dictionary or not path.keys().all(func(k):return k in ["id","height","points"]):return _fail("Invalid autonomous path "+id)
			var path_id:Variant=path.get("id")
			var raw_points:Variant=path.get("points")
			var at_height:Variant=path.get("height")
			if not path_id is String or not path_id.is_valid_identifier() or path_id.length()>96 or path_ids.has(path_id):return _fail("Invalid autonomous path ID "+id)
			if not _number(at_height,0.,180.) or not raw_points is Array or raw_points.size()<2 or raw_points.size()>20:return _fail("Malformed autonomous path "+path_id)
			var waypoints:=PackedVector2Array()
			var length:=0.0
			for raw in raw_points:
				var p:=_point(raw)
				if not p.is_finite() or not region.bounds.has_point(p):return _fail("Path outside registered region "+path_id)
				if not waypoints.is_empty():
					var leg:=p.distance_to(waypoints[-1])
					if leg<10.0 or leg>400.0:return _fail("Invalid autonomous path leg "+path_id)
					length+=leg
				waypoints.append(p)
			if length>1200.0 or not _dry_anchor(region,waypoints[0],float(at_height)) or not _dry_anchor(region,waypoints[-1],float(at_height)):return _fail("Path needs real dry banks "+path_id)
			path_ids[path_id]=true
			region.forward_paths.append({"id":path_id,"points":waypoints,"height":float(at_height)})
		# Optional real refuges, e.g. a tree branch above a creature's
		# approach. Both endpoints must already belong to authored geometry.
		var refuges:Variant=data.get("forward_refuges",[])
		if not refuges is Array or refuges.size()>16:return _fail("Invalid autonomous refuge list "+id)
		region.forward_refuges=[]
		for refuge in refuges:
			if not refuge is Dictionary or not refuge.keys().all(func(k):return k in ["approach","approach_height","perch","height"]):return _fail("Invalid refuge "+id)
			var approach:=_point(refuge.get("approach"))
			var perch:=_point(refuge.get("perch"))
			var low:Variant=refuge.get("approach_height",0.)
			var high:Variant=refuge.get("height")
			if not _number(low,0.,180.) or not _number(high,0.,180.) or float(high)-float(low)<12.0 or float(high)-float(low)>65.0:return _fail("Invalid refuge height "+id)
			if not _dry_anchor(region,approach,float(low)) or not _dry_anchor(region,perch,float(high)) or approach.distance_to(perch)>105.0:return _fail("Refuge must use existing reachable supports "+id)
			region.forward_refuges.append({"approach":approach,"approach_height":float(low),"perch":perch,"height":float(high)})
		# An optional basin must expose a genuine bank lane for a normal
		# swimmer even with all authored solid barriers closed. This is a
		# construction check, never a new switch, teleport or recovery point.
		for basin:Dictionary in region.get("basins",[]):
			basin.exits=_basin_exits(region,basin,Body.BODY_HEIGHT)
			if basin.exits.is_empty():return _fail("Deep basin has no physical exit "+id)
			basin.ride_exits=_basin_exits(region,basin,Body.BODY_HEIGHT*2.+16.)
		var authored:Array=router.locations[id].entities
		if not authored.is_empty() and kind!="POLYGON":return _fail("Legacy provider cannot mix authored population "+id)
		if authored.size()>MAX_AUTHORED_BODIES:return _fail("Authored population exceeds screen budget "+id)
		if residents.size()+authored.size()>MAX_AUTHORED_TOTAL:return _fail("Authored population exceeds world budget")
		for body in authored:
			var spec:=_resident(body,region,entries,residents,id,prepared_phenomena)
			if spec.is_empty():return _fail("Invalid authored body "+str(body.get("id")))
			var clearance:=CLEARANCE
			if spec.form==EmotEcology.MONOLITH_FORM:
				clearance=maxf(clearance,Body.FOOT_RADIUS*_resident_size(spec.form,spec.inscription)+2.)
			for barrier:Dictionary in region.natural_barriers+region.observation_gates:
				if float(spec.height)<barrier.height and barrier.bounds.grow(clearance).has_point(spec.point):return _fail("Conditional barrier overlaps authored resident "+spec.id)
			residents[spec.id]=spec
		prepared[id]=region
	if not LampRound.validate_catalog(residents):return _fail("Invalid physical lamp round")
	if not BreathField.validate_catalog(prepared_air,residents):return _fail("Invalid physical air source")
	if not FountainSupply.validate_catalog(prepared,residents):return _fail("Invalid physical fountain source")
	if not TidyRound.validate_catalog(residents):return _fail("Invalid physical tidy round")
	if not HostilityFields.validate_catalog(residents):return _fail("Invalid local Emot hostility field")
	if not AmbientCarrier.valid_set(prepared):return _fail("Invalid shared distant carrier identity")
	if conditional_gate_ids.keys().any(func(g):return bridge_ids.has(g)):return _fail("Duplicate conditional geometry identity")
	if conditional_gate_ids.size()>128 or conditional_gate_heights.size()>10:return _fail("Conditional barrier budget exceeded")
	if bridge_ids.size()>ObservationSurfaces.LIMIT:return _fail("Too many authored observation supports")
	if not prepared.has(MEADOW_ID) or not prepared.has(Lake.ID) or prepared.size()>MAX_REGIONS:return _fail("Missing baseline regions or too many regions")
	# Resolve authored biome starts only after all ordinary geometry is
	# validated. Legacy rows without a biome keep their own safe entry.
	for id:String in prepared:
		var region:Dictionary=prepared[id]
		var biome:String=region.biome
		var destination:Dictionary={"address":id,"entry":"entry"} if biome.is_empty() else biomes[biome]
		var address:String=destination.address
		if not prepared.has(address) or (not biome.is_empty() and prepared[address].biome!=biome):return _fail("Biome start is outside its biome "+id)
		if not prepared[address].entry_heights.has(destination.entry) or int(router.locations[address].access)>int(router.locations[id].access):return _fail("Biome start is inaccessible "+id)
		region.respawn=destination.duplicate()
	for region in prepared.values():
		for gate in region.gates:
			var destination:Dictionary=_resolve_gate(router,gate.door,gate.entry)
			if not prepared.has(destination.address):return _fail("Ordinary gate points to unmounted space")
	# A blind trial is assembled only from already validated physical
	# regions and gates. A malformed passport never mutates the live one.
	var prepared_blind:=_read_blind_trials(document.get("blind_trials",[]),prepared,router)
	if not prepared_blind.ok:return _fail("Invalid blind passage: "+prepared_blind.error)
	var prepared_rides:=_read_passenger_routes(document.get("passenger_routes",[]),prepared,router,prepared_blind.trials)
	if not prepared_rides.ok:return _fail("Invalid passenger route: "+prepared_rides.error)
	var prepared_seams:=_read_montage_seams(document.get("montage_seams",[]),prepared,prepared_blind.trials,prepared_rides.routes,prepared_rifts)
	if not prepared_seams.ok:return _fail("Invalid montage seam: "+prepared_seams.error)
	var prepared_burrows:=_read_burrow_routes(document.get("burrow_routes",[]),prepared,router,prepared_blind.trials,prepared_rides.routes)
	if not prepared_burrows.ok:return _fail("Invalid burrow route: "+prepared_burrows.error)
	# The lake's existing ecology and return path need their two real gates.
	for pair in [[MEADOW_ID,"MEADOWS_LAKE_GATE",Lake.ID],[Lake.ID,"LAKE_MEADOWS_GATE",MEADOW_ID]]:
		var found:=false
		for gate in prepared[pair[0]].gates:
			if gate.door==pair[1] and _resolve_gate(router,gate.door,gate.entry).get("address")==pair[2]:found=true
		if not found:return _fail("Missing lake route "+pair[1])
	for link:String in prepared_flows:
		var spec:Dictionary=prepared_flows[link]
		if not prepared.has(spec.destination) or not prepared[spec.destination].entry_heights.has(spec.entry):return _fail("Flow arrival has no physical shore "+link)
		# Water connects geography; it cannot bypass access-controlled areas.
		if int(router.locations[spec.destination].access)>int(router.locations[spec.source].access):return _fail("Flow enters inaccessible area "+link)
	var passages:Variant=document.get("swim_passages",[])
	if not passages is Array or passages.size()>32:return _fail("Invalid submerged passage list")
	var prepared_passages:Dictionary={}
	var passage_ids:Dictionary={}
	for passage in passages:
		if not passage is Dictionary or not passage.keys().all(func(k):return k in ["id","ends","half_width","floor","ceiling"]):return _fail("Invalid submerged passage")
		var key:Variant=passage.get("id")
		var ends:Variant=passage.get("ends")
		var half:Variant=passage.get("half_width")
		var floor_z:Variant=passage.get("floor")
		var ceil_z:Variant=passage.get("ceiling")
		if not key is String or not key.is_valid_identifier() or key.length()>96 or passage_ids.has(key) or not ends is Array or ends.size()!=2 or not _number(half,Body.FOOT_RADIUS+2.,80.) or not _number(floor_z,-80.,-27.) or not _number(ceil_z,float(floor_z)+Body.BODY_HEIGHT+2.,0.):return _fail("Invalid submerged passage aperture")
		passage_ids[key]=true
		var mouths:Array[Dictionary]=[]
		for end in ends:
			if not end is Dictionary or not end.keys().all(func(k):return k in ["location","point","outward"]):return _fail("Invalid submerged mouth "+key)
			var location:Variant=end.get("location")
			var point:=_point(end.get("point"))
			var normal:=_point(end.get("outward"))
			if not location is String or not prepared.has(location) or not point.is_finite() or normal not in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:return _fail("Invalid submerged mouth address "+key)
			var aperture:=_swim_mouth(prepared[location],point,normal,float(half),float(floor_z),float(ceil_z))
			if aperture.is_empty():return _fail("Submerged mouth has no physical clearance "+key)
			for existing:Dictionary in prepared_passages.get(location,[]):
				if existing.point.distance_to(point)<existing.half_width+float(half)+30.:return _fail("Overlapping submerged mouths "+key)
			mouths.append({"location":location,"point":point,"normal":normal,"bounds":aperture.bounds,"bed":aperture.bottom,"surface":aperture.surface,"flow":aperture.flow,"half_width":float(half),"floor":float(floor_z),"ceiling":float(ceil_z)})
		# A reciprocal seam has congruent depths and opposite faces. It must
		# not implement an access shortcut or an arbitrary coordinate warp.
		if mouths[0].location==mouths[1].location or mouths[0].normal!=-mouths[1].normal or mouths[0].bed!=mouths[1].bed or mouths[0].surface!=mouths[1].surface or router.locations[mouths[0].location].access!=router.locations[mouths[1].location].access:return _fail("Incompatible submerged passage ends "+key)
		var axis:Vector2=mouths[0].normal
		if axis.dot(mouths[0].flow)*axis.dot(mouths[1].flow)<-.01:return _fail("Opposing current through submerged seam "+key)
		for i in 2:
			var mouth:=mouths[i].duplicate()
			mouth.id=key
			mouth.destination=mouths[1-i].duplicate()
			if not prepared_passages.has(mouth.location):prepared_passages[mouth.location]=[]
			prepared_passages[mouth.location].append(mouth)
	# Compile itineraries only after every real region and mouth is known.
	for spec:Dictionary in residents.values():
		var raw:Array=spec.get("journey_raw",[])
		spec.erase("journey_raw")
		if raw.is_empty():continue
		var journey:=_swim_journey(raw,spec,prepared,prepared_passages)
		if journey.is_empty():return _fail("Invalid submerged journey "+spec.id)
		spec.journey_route=journey
	regions=prepared
	swim_passages=prepared_passages
	flow_links=prepared_flows
	air_fields=prepared_air
	phenomena=prepared_phenomena
	rifts=prepared_rifts
	blind_trials=prepared_blind.trials
	passenger_routes=prepared_rides.routes
	burrow_routes=prepared_burrows.routes
	montage_seams=prepared_seams.seams
	population=residents
	last_error=""
	return true


# Physical tunnel seams sit just inside opposite deep-water banks, so a
# failed crossing still meets the ordinary solid bank. The author supplies
# a continuous aperture, not a dry entry or an arbitrary target coordinate.
static func _swim_mouth(region:Dictionary,point:Vector2,normal:Vector2,half:float,low:float,high:float)->Dictionary:
	var tangent:=normal.orthogonal()
	var obstacles:Array[Dictionary]=[]
	obstacles.assign(region.get("walls",[])+region.get("terraces",[])+region.get("slabs",[])+region.get("stair_steps",[])+region.get("basin_walls",[])+region.get("natural_barriers",[])+region.get("observation_gates",[]))
	for basin:Dictionary in region.get("basins",[]):
		var rect:Rect2=basin.bounds
		if low<float(basin.bottom) or high>float(basin.surface) or not rect.has_point(point):continue
		var gap:float=(rect.end.x-point.x) if normal==Vector2.RIGHT else ((point.x-rect.position.x) if normal==Vector2.LEFT else ((rect.end.y-point.y) if normal==Vector2.DOWN else (point.y-rect.position.y)))
		if gap<Body.FOOT_RADIUS+5. or gap>54.:continue
		# Test the whole aperture prism, not merely its centre. Project
		# authored obstacles against a thin physical approach/exit corridor.
		var approach:=Rect2(point-Vector2.ONE*0.01,Vector2.ONE*.02)
		for sign_value:float in [-1.,1.]:
			for across:float in [-1.,1.]:
				approach=approach.expand(point+normal*sign_value*16.+tangent*across*half)
		if not rect.encloses(approach):continue
		var clear:=true
		for wall:Dictionary in obstacles:
			if float(wall.height)>low+.01 and float(wall.get("bottom",-INF))<high-.01 and wall.bounds.intersects(approach):
				clear=false
				break
		if clear:
			for wet:Dictionary in region.water:
				if wet.get("basin",false) and wet.bounds==rect:
					return {"bounds":rect,"bottom":basin.bottom,"surface":basin.surface,"flow":wet.flow}
	return {}

# Time windows are authoring data, independent of tools, player presence,
# quest flags, and visibility. Multiple physical outputs share one window.
func _read_phenomena(data:Dictionary,region:Dictionary,entries:Dictionary,location:String,events:Dictionary,support_ids:Dictionary,gate_ids:Dictionary,gate_heights:Dictionary)->bool:
	var raw:Variant=data.get("phenomena",[])
	if not raw is Array or raw.size()>16 or (not raw.is_empty() and region.kind!="POLYGON"):return _fail("Invalid natural event list "+location)
	region.natural_supports=[]
	region.natural_barriers=[]
	for event in raw:
		if not event is Dictionary or not event.keys().all(func(k):return k in ["id","start","end","supports","barriers"]):return _fail("Invalid natural event "+location)
		var event_id:Variant=event.get("id")
		if not event_id is String or not event_id.is_valid_identifier() or event_id.length()>96 or events.has(event_id) or not Clock.is_valid_window(event.get("start"),event.get("end")):return _fail("Invalid natural event ID/window "+location)
		var supports:Variant=event.get("supports",[])
		var barriers:Variant=event.get("barriers",[])
		if not supports is Array or supports.size()>8 or not barriers is Array or barriers.size()>8:return _fail("Invalid natural event geometry "+event_id)
		events[event_id]={"location":location,"start":int(event.start),"end":int(event.end)}
		for support in supports:
			if not support is Dictionary or not support.keys().all(func(k):return k in ["id","outline","height"]):return _fail("Invalid natural support "+event_id)
			var identity:Variant=support.get("id")
			var shape:Variant=support.get("outline")
			var height:Variant=support.get("height")
			if not identity is String or not identity.is_valid_identifier() or identity.length()>96 or support_ids.has(identity) or gate_ids.has(identity) or not _number(height,0.,180.) or not shape is Array or shape.size()<3 or shape.size()>64:return _fail("Invalid natural support geometry "+event_id)
			var points:=PackedVector2Array()
			for coord in shape:
				var p:=_point(coord)
				if not p.is_finite() or not region.bounds.grow(.001).has_point(p):return _fail("Natural support outside region "+identity)
				points.append(p)
			var bounds:=Rect2(points[0],Vector2.ZERO)
			for p:Vector2 in points:bounds=bounds.expand(p)
			if not ObservationSurfaces.valid_outline(bounds,points):return _fail("Invalid natural outline "+identity)
			for other in region.natural_supports+region.natural_barriers+region.carriers+region.hidden_bridges+region.fragile_bridges+region.observation_bridges+region.platforms+region.terraces+region.slabs+region.stair_steps:
				if bounds.intersects(other.bounds):return _fail("Natural support overlaps other raised geometry "+identity)
			for wall:Dictionary in region.walls:
				if float(wall.height)>float(height) and bounds.intersects(wall.bounds):return _fail("Natural support crosses solid wall "+identity)
			support_ids[identity]=true
			region.natural_supports.append({"id":identity,"location":location,"rule":"DAILY_WINDOW","event":event_id,"bounds":bounds,"outline":points,"height":float(height)})
		for barrier in barriers:
			if not barrier is Dictionary or not barrier.keys().all(func(k):return k in ["id","bounds","height"]):return _fail("Invalid natural barrier "+event_id)
			var identity:Variant=barrier.get("id")
			var bounds:=_rect(barrier.get("bounds"))
			var height:Variant=barrier.get("height")
			if not identity is String or not identity.is_valid_identifier() or identity.length()>96 or support_ids.has(identity) or gate_ids.has(identity) or not _number(height,1.,180.) or not bounds.has_area() or not _rect_inside(region,bounds.grow(CLEARANCE)):return _fail("Invalid natural barrier geometry "+event_id)
			for other in region.natural_supports+region.natural_barriers+region.carriers+region.hidden_bridges+region.fragile_bridges+region.observation_bridges+region.walls+region.water+region.platforms+region.terraces+region.slabs+region.stair_steps:
				if bounds.intersects(other.bounds):return _fail("Natural barrier overlaps real geometry "+identity)
			for point:Vector2 in entries.values():
				if bounds.grow(ENTRY_CLEARANCE).has_point(point):return _fail("Natural barrier overlaps entry "+identity)
			for gate:Dictionary in region.gates:
				if bounds.grow(ENTRY_CLEARANCE).has_point(gate.point):return _fail("Natural barrier overlaps address gate "+identity)
			if region.has("console") and bounds.grow(ENTRY_CLEARANCE).has_point(region.console.point):return _fail("Natural barrier overlaps console "+identity)
			gate_ids[identity]=true
			gate_heights[float(height)]=true
			region.natural_barriers.append({"id":identity,"location":location,"open_when":"DAILY_WINDOW","event":event_id,"bounds":bounds,"height":float(height)})
	return true


# Personal open/closed eyes and actual external-player-absence laws
# belong to new conditional doors. Underlayer is not a switch for hidden
# routes. Calendar barriers retain their own authoring field and budget.
func _read_observation_gates(data:Dictionary,region:Dictionary,entries:Dictionary,location:String,support_ids:Dictionary,gate_ids:Dictionary,gate_heights:Dictionary)->bool:
	var raw:Variant=data.get("observation_gates",[])
	if not raw is Array or raw.size()>16 or (not raw.is_empty() and region.kind!="POLYGON"):return _fail("Invalid observation gate list "+location)
	region.observation_gates=[]
	for gate in raw:
		if not gate is Dictionary or not gate.keys().all(func(k):return k in ["id","bounds","height","open_when","trial"]):return _fail("Invalid observation gate "+location)
		var identity:Variant=gate.get("id")
		var rule:Variant=gate.get("open_when")
		var bounds:=_rect(gate.get("bounds"))
		var height:Variant=gate.get("height")
		if not identity is String or not identity.is_valid_identifier() or identity.length()>96 or support_ids.has(identity) or gate_ids.has(identity) or not rule is String or rule not in ["EYES_CLOSED","EYES_OPEN","PLAYER_ABSENT","BLIND_ENTRY","BLIND_EXIT"]:return _fail("Invalid observation gate identity or rule "+location)
		var trial:Variant=gate.get("trial","")
		if not trial is String or (rule in ["BLIND_ENTRY","BLIND_EXIT"] and (not trial.is_valid_identifier() or trial.length()>96)) or (rule not in ["BLIND_ENTRY","BLIND_EXIT"] and gate.has("trial")):return _fail("Invalid blind gate link "+location)
		if not _number(height,1.,180.) or not bounds.has_area() or not _rect_inside(region,bounds.grow(CLEARANCE)):return _fail("Invalid observation gate geometry "+identity)
		for other:Dictionary in region.natural_supports+region.natural_barriers+region.observation_gates+region.carriers+region.hidden_bridges+region.fragile_bridges+region.observation_bridges+region.walls+region.water+region.platforms+region.terraces+region.slabs+region.stair_steps+region.get("ramps",[]):
			if bounds.intersects(other.bounds):return _fail("Observation gate overlaps real geometry "+identity)
		for point:Vector2 in entries.values():
			if bounds.grow(ENTRY_CLEARANCE).has_point(point):return _fail("Observation gate overlaps entry "+identity)
		for threshold:Dictionary in region.gates:
			if bounds.grow(ENTRY_CLEARANCE).has_point(threshold.point):return _fail("Observation gate overlaps address gate "+identity)
		if region.has("console") and bounds.grow(ENTRY_CLEARANCE).has_point(region.console.point):return _fail("Observation gate overlaps console "+identity)
		gate_ids[identity]=true
		gate_heights[float(height)]=true
		var row:Dictionary={"id":identity,"location":location,"open_when":rule,"bounds":bounds,"height":float(height)}
		if not trial.is_empty():row.trial=trial
		region.observation_gates.append(row)
	return true


# Trial passports reference two physical doors and their two independently
# phased conditional barriers. The finish is a small area immediately
# BEFORE the real exit threshold, not a checkpoint granted by arriving.
static func _trial_gate(region:Dictionary,id:String)->Dictionary:
	for gate:Dictionary in region.gates:
		if gate.door==id:return gate
	return {}


static func _trial_wall(region:Dictionary,id:String)->Dictionary:
	for wall:Dictionary in region.observation_gates:
		if wall.id==id:return wall
	return {}


static func _crosses_rect(a:Vector2,b:Vector2,bounds:Rect2)->bool:
	var p:=PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)])
	for i in 4:
		if Geometry2D.segment_intersects_segment(a,b,p[i],p[(i+1)%4])!=null:return true
	return false


static func _blind_error(message:String)->Dictionary:return {"ok":false,"error":message}


static func _read_blind_trials(raw:Variant,prepared:Dictionary,router:RefCounted)->Dictionary:
	if not raw is Array or raw.size()>8:return _blind_error("invalid list")
	var trials:Dictionary={}
	var interiors:Dictionary={}
	var claimed:Dictionary={}
	var doors:Dictionary={}
	for row:Variant in raw:
		if not row is Dictionary or not row.keys().all(func(k):return k in ["id","outside","interior","return_entry","entrance_door","exit_door","entry_barrier","exit_barrier","finish","finish_height"]):return _blind_error("invalid trial passport")
		for field:String in ["id","outside","interior","return_entry","entrance_door","exit_door","entry_barrier","exit_barrier"]:
			if not row.get(field) is String or row[field].is_empty() or row[field].length()>96:return _blind_error("invalid "+field)
		var id:String=row.id
		var outside:String=row.outside
		var interior:String=row.interior
		if not id.is_valid_identifier() or trials.has(id) or interiors.has(interior) or outside==interior or not prepared.has(outside) or not prepared.has(interior):return _blind_error("invalid trial identity or address "+id)
		var outer:Dictionary=prepared[outside]
		var inner:Dictionary=prepared[interior]
		if outer.kind!="POLYGON" or inner.kind!="POLYGON" or inner.rift_destination or int(router.locations[outside].access)!=int(router.locations[interior].access):return _blind_error("trial requires matching physical regions and nonpublic interior "+id)
		if not outer.entry_heights.has(row.return_entry):return _blind_error("missing exterior return "+id)
		var return_point:Vector2=router.locations[outside].entries[row.return_entry]
		var return_height:float=outer.entry_heights[row.return_entry]
		var entrance:=_trial_gate(outer,row.entrance_door)
		var exit:=_trial_gate(inner,row.exit_door)
		if entrance.is_empty() or exit.is_empty() or doors.has(row.entrance_door) or doors.has(row.exit_door) or entrance.forward!="BLOCKED" or exit.forward!="BLOCKED":return _blind_error("invalid or autonomous threshold "+id)
		var destination:=_resolve_gate(router,entrance.door,entrance.entry)
		var reward:=_resolve_gate(router,exit.door,exit.entry)
		if destination.get("address")!=interior or reward.get("address") in [outside,interior] or not prepared.has(reward.get("address")):return _blind_error("wrong entry/exit route "+id)
		var entry_wall:=_trial_wall(outer,row.entry_barrier)
		var exit_wall:=_trial_wall(inner,row.exit_barrier)
		if entry_wall.is_empty() or exit_wall.is_empty() or claimed.has(row.entry_barrier) or claimed.has(row.exit_barrier) or entry_wall.open_when!="BLIND_ENTRY" or exit_wall.open_when!="BLIND_EXIT" or entry_wall.get("trial")!=id or exit_wall.get("trial")!=id:return _blind_error("missing linked physical barriers "+id)
		var finish:=_rect(row.get("finish"))
		var finish_height:Variant=row.get("finish_height",0.)
		if not _number(finish_height,0.,180.) or not finish.has_area() or finish.size.x<12. or finish.size.y<12. or finish.size.x>144. or finish.size.y>144. or not _rect_inside(inner,finish) or finish.intersects(exit_wall.bounds) or finish.get_center().distance_to(exit.point)>=85. or not is_equal_approx(float(exit.height),float(finish_height)) or float(exit_wall.height)<=float(finish_height):return _blind_error("invalid finish zone "+id)
		var midpoint:=finish.get_center()
		for p:Vector2 in [midpoint,finish.position,finish.end-Vector2(.001,.001),Vector2(finish.end.x-.001,finish.position.y),Vector2(finish.position.x,finish.end.y-.001)]:
			if not _dry_anchor(inner,p,float(finish_height),2.) or not Body.clears_walls(p,float(finish_height),Body.FOOT_RADIUS,inner.walls):return _blind_error("finish zone is not a real dry floor "+id)
		if not is_equal_approx(return_height,float(entrance.height)) or float(entry_wall.height)<=return_height or return_point.distance_to(entrance.point)>260. or not _crosses_rect(return_point,entrance.point,entry_wall.bounds) or not _crosses_rect(midpoint,exit.point,exit_wall.bounds):return _blind_error("barriers must stand between the approach and the door "+id)
		trials[id]={"id":id,"outside":outside,"interior":interior,"return_point":return_point,"return_height":return_height,"return_entry":row.return_entry,"entrance_door":row.entrance_door,"exit_door":row.exit_door,"entry_barrier":row.entry_barrier,"exit_barrier":row.exit_barrier,"finish":finish,"finish_height":float(finish_height)}
		interiors[interior]=id
		claimed[row.entry_barrier]=true
		claimed[row.exit_barrier]=true
		doors[row.entrance_door]=true
		doors[row.exit_door]=true
	# No dangling special walls or nested trial areas. The latter would
	# make the forced exterior reset ambiguous.
	for region:Dictionary in prepared.values():
		for wall:Dictionary in region.observation_gates:
			if wall.open_when in ["BLIND_ENTRY","BLIND_EXIT"] and not claimed.has(wall.id):return _blind_error("orphaned trial barrier "+wall.id)
	for trial:Dictionary in trials.values():
		if interiors.has(trial.outside):return _blind_error("nested trial "+trial.id)
	return {"ok":true,"trials":trials}


# Passenger transport reserves real, separately authored loading/fall
# geography. The scene uses the same body, not a second animated copy.
static func _ride_error(error:String)->Dictionary:return {"ok":false,"error":error}

static func _read_passenger_routes(raw:Variant,prepared:Dictionary,router:RefCounted,blind:Dictionary)->Dictionary:
	if not raw is Array or raw.size()>16:return _ride_error("invalid list")
	var rides:Dictionary={}
	var internal:Dictionary={}
	var stations:Array[Dictionary]=[]
	var forbidden:Dictionary={}
	for trial:Dictionary in blind.values():forbidden[trial.interior]=true
	for row:Variant in raw:
		if not row is Dictionary or not row.keys().all(func(k):return k in ["id","station","board_entry","destination","destination_entry","buffer","buffer_entry","frame","fall","fall_entry","edge","edge_entry","duration"]):return _ride_error("invalid passport")
		for field:String in ["id","station","board_entry","destination","destination_entry","buffer","buffer_entry","fall","fall_entry","edge","edge_entry"]:
			if not row.get(field) is String or row[field].is_empty() or row[field].length()>96:return _ride_error("invalid "+field)
		var id:String=row.id
		if not id.is_valid_identifier() or rides.has(id):return _ride_error("duplicate identity "+id)
		var addresses:=[row.station,row.destination,row.buffer,row.fall,row.edge]
		var seen:Dictionary={}
		for address:String in addresses:
			if not prepared.has(address) or seen.has(address) or forbidden.has(address):return _ride_error("missing or overlapping address "+id)
			seen[address]=true
			if int(router.locations[address].access)>int(router.locations[row.station].access):return _ride_error("route bypasses access "+id)
		var result:Dictionary={"id":id}
		for fields:Array in [["station","board_entry"],["destination","destination_entry"],["buffer","buffer_entry"],["fall","fall_entry"],["edge","edge_entry"]]:
			var address:String=row[fields[0]]
			var entry:String=row[fields[1]]
			var region:Dictionary=prepared[address]
			if not region.entry_heights.has(entry):return _ride_error("missing authored entry "+id)
			result[fields[0]]=address
			result[fields[1]]=entry
			result[fields[0]+"_point"]=router.locations[address].entries[entry]
			result[fields[0]+"_height"]=region.entry_heights[entry]
		for address:String in [row.buffer,row.fall]:
			var region:Dictionary=prepared[address]
			if region.kind!="POLYGON" or region.rift_destination or not region.gates.is_empty() or not router.locations[address].entities.is_empty():return _ride_error("loading space must be isolated "+id)
			for field:String in ["water","terraces","platforms","slabs","stairs","ramps","observation_gates","observation_bridges","natural_barriers","natural_supports","abyss_zones","rifts","carriers","hidden_bridges","fragile_bridges"]:
				if not region.get(field,[]).is_empty():return _ride_error("loading floor must stay unobstructed "+id)
			var signature:String="BUFFER" if address==row.buffer else "FALL"
			if internal.has(address) and internal[address]!=signature:return _ride_error("mixed loading spaces "+id)
			internal[address]=signature
		if prepared[row.edge].rift_destination:return _ride_error("breakout cannot reveal public route "+id)
		var frame:=_rect(row.get("frame"))
		var duration:Variant=row.get("duration",6.)
		var runner:Dictionary=prepared[row.buffer]
		if not runner.has("camera_anchor") or Vector2(runner.camera_anchor).distance_to(frame.get_center())>20.:return _ride_error("loading camera must frame the physical boundary "+id)
		if not _number(duration,5.,12.) or not frame.has_area() or frame.size.x<240. or frame.size.x>1200. or frame.size.y<100. or frame.size.y>340. or not frame.grow(-32.).has_point(result.buffer_point) or not _rect_inside(runner,frame.grow(65.)):return _ride_error("frame needs real space beyond its edges "+id)
		for p:Vector2 in [frame.get_center(),frame.position-Vector2(0,55),frame.end+Vector2(0,55),Vector2(frame.end.x,frame.position.y-55),Vector2(frame.position.x,frame.end.y+55)]:
			if not _dry_anchor(runner,p,float(result.buffer_height),CLEARANCE):return _ride_error("loading frame lacks a dry runner floor "+id)
		for other:Dictionary in stations:
			if other.station==row.station and Vector2(other.station_point).distance_to(result.station_point)<100.:return _ride_error("overlapping boarding stops "+id)
		result.frame=frame
		result.duration=float(duration)
		stations.append(result)
		rides[id]=result
	# Ordinary thresholds must not expose the loading space or the
	# one-way fall. Direct public route and secret result remain distinct.
	for region:Dictionary in prepared.values():
		for gate:Dictionary in region.gates:
			if internal.has(_resolve_gate(router,gate.door,gate.entry).get("address")):return _ride_error("ordinary gate enters loading space")
	for row:Dictionary in rides.values():
		if internal.has(row.station) or internal.has(row.destination) or internal.has(row.edge):return _ride_error("route endpoint inside loading space")
		var queue:Array[String]=[row.edge]
		var visited:Dictionary={}
		var safe:=false
		while not queue.is_empty():
			var current:String=queue.pop_front()
			if visited.has(current):continue
			visited[current]=true
			if current in [row.station,row.destination] or prepared[current].rift_destination:
				safe=true
				break
			for gate:Dictionary in prepared[current].gates:
				var next:String=_resolve_gate(router,gate.door,gate.entry).get("address","")
				if prepared.has(next) and not internal.has(next) and int(router.locations[next].access)<=int(router.locations[row.station].access):queue.append(next)
		if not safe:return _ride_error("secret region needs an ordinary return "+row.id)
	return {"ok":true,"routes":rides}



# Invisible underground paths are opt-in author data, never inferred from
# arbitrary coordinates or from the public rift list alone.
static func _read_burrow_routes(raw:Variant,prepared:Dictionary,router:RefCounted,blind:Dictionary,rides:Dictionary)->Dictionary:
	if not raw is Array or raw.size()>128:return _ride_error("invalid burrow list")
	var forbidden:Dictionary={}
	for trial:Dictionary in blind.values():forbidden[trial.interior]=true
	for ride:Dictionary in rides.values():
		for address:String in [ride.buffer,ride.fall,ride.edge]:forbidden[address]=true
	var result:Dictionary={}
	for row:Variant in raw:
		if not row is Dictionary or not row.keys().all(func(k):return k in ["source","delay","exits"]):return _ride_error("invalid burrow passport")
		var source:Variant=row.get("source")
		var delay:Variant=row.get("delay")
		var exits:Variant=row.get("exits")
		if not source is String or not prepared.has(source) or forbidden.has(source) or result.has(source):return _ride_error("duplicate or invalid burrow source")
		if not delay is Array or delay.size()!=2 or not _number(delay[0],1.,120.) or not _number(delay[1],float(delay[0]),120.):return _ride_error("invalid burrow recovery")
		if not exits is Array or exits.is_empty() or exits.size()>32:return _ride_error("invalid burrow exits")
		var normalized:Array[Dictionary]=[]
		var neighbors:Dictionary={}
		for gate:Dictionary in prepared[source].gates:
			neighbors[_resolve_gate(router,gate.door,gate.entry).get("address","")]=true
		var weights:Dictionary={"NEAR":0.,"FAR":0.,"SECRET":0.}
		var unique:Dictionary={}
		for exit:Variant in exits:
			if not exit is Dictionary or not exit.keys().all(func(k):return k in ["address","entry","tier","weight"]):return _ride_error("invalid burrow exit")
			var address:Variant=exit.get("address")
			var entry:Variant=exit.get("entry")
			var tier:Variant=exit.get("tier")
			var weight:Variant=exit.get("weight")
			if not address is String or address==source or not prepared.has(address) or forbidden.has(address) or not entry is String or not prepared[address].entry_heights.has(entry):return _ride_error("unknown burrow landing")
			if not tier is String or not weights.has(tier) or not _number(weight,1.,1000.) or float(weight)!=floorf(float(weight)):return _ride_error("invalid burrow weight")
			if unique.has([address,entry]) or int(router.locations[address].access)>int(router.locations[source].access):return _ride_error("duplicate or protected burrow landing")
			var point:Vector2=router.locations[address].entries[entry]
			var height:float=prepared[address].entry_heights[entry]
			if prepared[address].abyss_zones.any(func(a):return a.grow(CLEARANCE).has_point(point)) or not Body.clears_walls(point,height,Body.FOOT_RADIUS,prepared[address].walls):return _ride_error("burrow landing lacks permanent clearance "+address+" "+entry)
			if tier=="NEAR" and not neighbors.has(address):return _ride_error("near exit must be adjacent")
			if tier=="FAR" and neighbors.has(address):return _ride_error("far exit must be nonadjacent")
			if tier=="SECRET":
				if prepared[address].rift_destination or not _burrow_walk_home(address,entry,source,prepared,router,forbidden):return _ride_error("secret exit needs a dry ordinary walk home")
			elif not prepared[address].rift_destination:return _ride_error("nonpublic exit must be a rare secret")
			unique[[address,entry]]=true
			weights[tier]+=float(weight)
			normalized.append({"address":address,"entry":entry,"tier":tier,"weight":int(weight)})
		var total:float=weights.NEAR+weights.FAR+weights.SECRET
		if weights.NEAR<=total*.5 or weights.SECRET>total*.05 or weights.SECRET>0. and weights.FAR<=weights.SECRET:return _ride_error("near exits must dominate; secrets are rare")
		result[source]={"delay":Vector2(float(delay[0]),float(delay[1])),"exits":normalized,"total":int(total)}
	return {"ok":true,"routes":result}

# Conservative authoring proof: an ordinary PUBLIC, ground-level walking
# leg from the named arrival to each gate, no conditional geometry.
static func _burrow_walk_home(address:String,entry:String,source:String,prepared:Dictionary,router:RefCounted,forbidden:Dictionary)->bool:
	var queue:Array=[{"address":address,"entry":entry}]
	var visited:Dictionary={}
	while not queue.is_empty():
		var node:Dictionary=queue.pop_front()
		var current:String=node.address
		var key:=[current,node.entry]
		if visited.has(key):continue
		visited[key]=true
		if current==source or prepared[current].rift_destination:return true
		var region:Dictionary=prepared[current]
		if float(region.entry_heights[node.entry])!=0.:continue
		var origin:Vector2=router.locations[current].entries[node.entry]
		for gate:Dictionary in region.gates:
			if gate.forward!="PUBLIC" or float(gate.height)!=0.:continue
			var target:Dictionary=_resolve_gate(router,gate.door,gate.entry)
			var next:String=target.get("address","")
			if not prepared.has(next) or forbidden.has(next) or int(router.locations[next].access)>int(router.locations[source].access):continue
			var clear:=true
			var obstacles:Array[Dictionary]=[]
			obstacles.assign(region.walls+region.terraces+region.slabs+region.stair_steps+region.natural_barriers+region.observation_gates)
			var steps:=maxi(1,ceili(origin.distance_to(gate.point)/8.))
			for i in range(steps+1):
				var at:Vector2=origin.lerp(gate.point,float(i)/steps)
				if not _dry_anchor(region,at,0.) or not Body.clears_walls(at,0.,Body.FOOT_RADIUS,obstacles) or region.get("abyss_zones",[]).any(func(a):return a.grow(CLEARANCE).has_point(at)):
					clear=false
					break
			if clear:queue.append({"address":next,"entry":gate.entry})
	return false

# Each cut belongs to actual geography and opens into a different
# physical support in the one existing Black Void, never a new address.
static func _seam_error(error:String)->Dictionary:return {"ok":false,"error":error}

static func _read_montage_seams(raw:Variant,prepared:Dictionary,blind:Dictionary,rides:Dictionary,noise:Dictionary)->Dictionary:
	if not raw is Array or raw.size()>6:return _seam_error("invalid list")
	var seams:Dictionary={}
	var pads:Array[Rect2]=[BlackVoid.START_PAD,BlackVoid.EXIT_PAD]
	var reserved:Dictionary={}
	for trial:Dictionary in blind.values():reserved[trial.interior]=true
	for ride:Dictionary in rides.values():
		reserved[ride.buffer]=true
		reserved[ride.fall]=true
	for row:Variant in raw:
		if not row is Dictionary or not row.keys().all(func(k):return k in ["id","location","point","height","normal","landing"]):return _seam_error("invalid passport")
		var id:Variant=row.get("id")
		var location:Variant=row.get("location")
		if not id is String or not id.is_valid_identifier() or id.length()>96 or seams.has(id) or not location is String or not prepared.has(location) or reserved.has(location):return _seam_error("invalid identity or region")
		var region:Dictionary=prepared[location]
		var point:=_point(row.get("point"))
		var normal:=_point(row.get("normal"))
		var height:Variant=row.get("height",0.)
		var landing:=_point(row.get("landing"))
		if region.kind!="POLYGON" or not point.is_finite() or not normal.is_finite() or not is_equal_approx(normal.length(),1.0) or not _number(height,0.,180.) or not landing.is_finite():return _seam_error("invalid approach or actual arrival "+id)
		for i in 4:
			var approach:=point-normal*8.*float(i)
			if not _dry_anchor(region,approach,float(height),CLEARANCE) or not Body.clears_walls(approach,float(height),Body.FOOT_RADIUS,region.walls):return _seam_error("seam requires a reachable dry approach "+id)
		# A secret hold must not compete with ordinary visible thresholds.
		for gate:Dictionary in region.gates:
			if is_equal_approx(float(gate.height),float(height)) and point.distance_to(gate.point)<100.:return _seam_error("seam overlaps door interaction "+id)
		if region.has("console") and point.distance_to(region.console.point)<100.:return _seam_error("seam overlaps console "+id)
		for portal:Dictionary in noise.values():
			if portal.location==location and absf(float(portal.height)-float(height))<20. and point.distance_to(portal.point)<100.:return _seam_error("seam overlaps noisy rift "+id)
		for ride:Dictionary in rides.values():
			if ride.station==location and absf(float(ride.station_height)-float(height))<20. and point.distance_to(ride.station_point)<100.:return _seam_error("seam overlaps a station "+id)
		for other:Dictionary in seams.values():
			if other.location==location and absf(float(other.height)-float(height))<20. and point.distance_to(other.point)<100.:return _seam_error("overlapping seams "+id)
		for barrier:Dictionary in region.get("observation_gates",[]):
			if float(barrier.height)>float(height) and barrier.bounds.grow(50.).has_point(point):return _seam_error("seam overlaps conditional wall "+id)
		var pad:=BlackVoid.seam_pad_at(landing)
		if not BlackVoid.SPACE.encloses(pad.grow(20.)):return _seam_error("arrival outside the common void "+id)
		for existing:Rect2 in pads:
			if existing.grow(20.).intersects(pad):return _seam_error("arrival overlaps another fragment "+id)
		pads.append(pad)
		seams[id]={"id":id,"location":location,"point":point,"height":float(height),"normal":normal,"landing":landing}
	return {"ok":true,"seams":seams}


func phenomenon_active(id:String,minute:float)->bool:
	if not phenomena.has(id) or not is_finite(minute) or minute<0.0 or minute>=Clock.MINUTES_PER_DAY:return false
	var event:Dictionary=phenomena[id]
	return (minute>=event.start and minute<event.end) if event.start<event.end else (minute>=event.start or minute<event.end)


func natural_support_specs()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for region:Dictionary in regions.values():result.append_array(region.get("natural_supports",[]))
	return result.duplicate(true)


func natural_barrier_specs()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for region:Dictionary in regions.values():result.append_array(region.get("natural_barriers",[]))
	return result.duplicate(true)


func observation_gate_specs()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for region:Dictionary in regions.values():result.append_array(region.get("observation_gates",[]))
	return result.duplicate(true)


# Only real mounted forms, no arbitrary component grants, simulated sprites or
# unknown parameters. Stable dedicated IDs avoid every runtime spawn namespace.
func _resident(row:Dictionary,region:Dictionary,entries:Dictionary,others:Dictionary,location:String,events:Dictionary)->Dictionary:
	if not row.keys().all(func(k):return k in ["id","form","point","patrol","height","dose","daily_schedule","natural_visit","glow_enabled","seat","swim_patrol","air_patrol","swim_journey","inscription","tidy_targets","hostility_field"]):return {}
	var id:Variant=row.get("id")
	var form:Variant=row.get("form")
	if not id is String or not id.begins_with("LEVEL_") or id.length()<=6 or id.length()>96 or not id.is_valid_identifier() or others.has(id):return {}
	if not form is String or (not AUTHORED_FORMS.has(form) and not PropForms.known(form)):return {}
	var category:String="prop" if PropForms.known(form) else AUTHORED_FORMS[form]
	var inscription:Variant=row.get("inscription","")
	if form==EmotEcology.MONOLITH_FORM:
		if not EmotEcology.valid_inscription(inscription) or not row.keys().all(func(k):return k in ["id","form","point","height","inscription"]):return {}
		if inscription==EmotEcology.ALPHABET_KEY and others.values().any(func(b):return b.get("inscription")==EmotEcology.ALPHABET_KEY):return {}
	elif row.has("inscription"):return {}
	if row.has("glow_enabled") and (form!="lamp" or not row.glow_enabled is bool):return {}
	var seat:Variant=row.get("seat",{})
	if not seat is Dictionary:return {}
	if row.has("seat") and (form not in ["fox","turtle"] or not valid_seat(seat)):return {}
	var dose:Variant=row.get("dose",[])
	var colors=preload("res://scripts/meadows/meadow_color_states.gd")
	if not dose is Array or (not dose.is_empty() and category not in ["food","drink"]):return {}
	if not dose.all(func(e):return e is Dictionary and e.get("id") in ["COLOR","RAINBOW"]):return {}
	if not colors.valid_effects(dose,category=="food"):return {}
	if form=="color_potion" and dose.is_empty():return {}
	var at:=_point(row.get("point"))
	var raw_height:Variant=row.get("height",0.0)
	if not _number(raw_height,0.,180.):return {}
	var height:=float(raw_height)
	var size:=_resident_size(form,inscription)
	var radius:=Body.FOOT_RADIUS*size
	var head:=Body.BODY_HEIGHT*size
	if not _dry_anchor(region,at,height,maxf(CLEARANCE,radius+2.)):return {}
	if category in ["prop","emot"]:
		var blocks:Array[Dictionary]=[]
		blocks.assign(region.get("slabs",[])+region.get("stair_steps",[]))
		if not Body.clears_walls(at,height,radius,blocks,head):return {}
	for key:String in entries:
		if is_equal_approx(height,float(region.entry_heights[key])) and entries[key].distance_to(at)<ENTRY_CLEARANCE:return {}
	for gate in region.gates:
		if is_equal_approx(height,float(gate.height)) and at.distance_to(gate.point)<ENTRY_CLEARANCE:return {}
	for other in others.values():
		var other_size:=_resident_size(other.form,other.get("inscription",""))
		var separation:=maxf(BODY_SEPARATION,radius+Body.FOOT_RADIUS*other_size+2.)
		if other.location==location and height<other.height+maxf(42.,Body.BODY_HEIGHT*other_size) and other.height<height+maxf(42.,head) and at.distance_to(other.point)<separation:return {}
	var path:Array=[at,at]
	var walk_route:Array[Vector3]=[]
	var swim_route:Array[Vector3]=[]
	var air_route:Array[Vector3]=[]
	var journey:Variant=row.get("swim_journey",[])
	if row.has("swim_journey") and (form not in ["fox","turtle"] or not journey is Array or journey.size()<3 or journey.size()>12 or row.has("patrol") or row.has("air_patrol") or row.has("swim_patrol") or row.has("daily_schedule") or row.has("natural_visit")):return {}
	if row.has("air_patrol"):
		var raw:Variant=row.air_patrol
		if form not in ["fox","turtle"] or row.has("patrol") or row.has("swim_patrol") or row.has("daily_schedule") or row.has("natural_visit") or not raw is Array or raw.size()<2 or raw.size()>12:return {}
		air_route=_air_points(raw,region,radius,head)
		if air_route.is_empty():return {}
		air_route.push_front(Vector3(at.x,at.y,height))
		if not _route_spacing(air_route,true):return {}
	if row.has("swim_patrol"):
		var raw:Variant=row.swim_patrol
		if form not in ["fox","turtle"] or row.has("patrol") or row.has("daily_schedule") or row.has("natural_visit") or not raw is Array or raw.size()<2 or raw.size()>12:return {}
		swim_route=_swim_points(raw,region,radius,head)
		if swim_route.is_empty():return {}
		swim_route.push_front(Vector3(at.x,at.y,height))
		if not _route_spacing(swim_route,true):return {}
	if row.has("patrol"):
		var raw:Variant=row.patrol
		if form not in ["fox","turtle","emot"] or not raw is Array or raw.is_empty() or raw.size()>16:return {}
		# Explicit XYZ targets use one common physical route. Legacy
		# planar turtle routes retain their exact contract.
		if raw[0] is Array and raw[0].size()==3:
			walk_route=_walk_points(raw,region)
			if walk_route.is_empty():return {}
			walk_route.push_front(Vector3(at.x,at.y,height))
			if not _route_spacing(walk_route,true):return {}
		else:
			if form!="turtle":return {}
			path=[at]
			for v in raw:
				var target:=_point(v)
				if not _dry_anchor(region,target,height):return {}
				path.append(target)
			# A straight leg through water or a concave edge is not a walkable route.
			for i in path.size():
				var a:Vector2=path[i]
				var b:Vector2=path[(i+1)%path.size()]
				var steps:=maxi(1,ceili(a.distance_to(b)/8.0))
				for step in range(steps+1):
					if not _dry_anchor(region,a.lerp(b,float(step)/steps),height):return {}
	var raw_schedule:Variant=row.get("daily_schedule",[])
	# One event declaration drives the actual visit of an already-existing
	# resident. Compile to the existing shared timetable: no spawning, no
	# teleport or independent date to keep synchronized.
	if row.has("natural_visit"):
		var visit:Variant=row.natural_visit
		if row.has("daily_schedule") or not visit is Dictionary or not visit.keys().all(func(k):return k in ["event","path"]):return {}
		var event_id:Variant=visit.get("event")
		if not event_id is String or not events.has(event_id) or events[event_id].location!=location:return {}
		var event:Dictionary=events[event_id]
		raw_schedule=[{"at":event.start,"action":"WAIT","path":visit.get("path")},{"at":event.end,"action":"WANDER"}]
		raw_schedule.sort_custom(func(a,b):return a.at<b.at)
	if not raw_schedule is Array or raw_schedule.size()>8 or (not raw_schedule.is_empty() and form not in ["fox","turtle","emot"]):return {}
	var schedule:Array=[]
	var last:=-1
	for moment in raw_schedule:
		if not moment is Dictionary or not moment.keys().all(func(k):return k in ["at","action","path","lamp_stops"]):return {}
		var minute:Variant=moment.get("at")
		var action:Variant=moment.get("action")
		if not _number(minute,0.,1439.) or float(minute)!=floorf(float(minute)) or int(minute)<=last or action not in ["WANDER","WAIT","REST"]:return {}
		last=int(minute)
		var route:Array=[]
		var route3d:Array[Vector3]=[]
		if action=="WANDER":
			if moment.has("path") or moment.has("lamp_stops"):return {}
		else:
			var raw:Variant=moment.get("path")
			if not raw is Array or raw.is_empty() or raw.size()>12:return {}
			if raw[0] is Array and raw[0].size()==3:
				route3d=_walk_points(raw,region)
				if route3d.is_empty() or not _route_spacing(route3d,false):return {}
			else:
				for waypoint in raw:
					var p:=_point(waypoint)
					if not _dry_anchor(region,p,height):return {}
					if not route.is_empty():
						var a:Vector2=route.back()
						var gap:=a.distance_to(p)
						if gap<1.0 or gap>400.0:return {}
						var count:=maxi(1,ceili(gap/8.0))
						for step in range(count+1):
							if not _dry_anchor(region,a.lerp(p,float(step)/count),height):return {}
					route.append(p)
		var phase:Dictionary={"at":last,"action":action,"path":route}
		if not route3d.is_empty():phase.path3d=route3d
		if moment.has("lamp_stops"):
			if form!="emot" or action!="WAIT" or route3d.is_empty():return {}
			var stops:=LampRound.prepare_stops(moment.lamp_stops,route3d.size())
			if stops.is_empty():return {}
			phase.lamp_stops=stops
		schedule.append(phase)
	var result:Dictionary={"id":id,"form":form,"category":category,"point":at,"path":path,"height":height,"location":location,"dose":dose.duplicate(true),"daily_schedule":schedule,"walk_route":walk_route,"swim_route":swim_route,"air_route":air_route,"journey_raw":journey,"glow_enabled":row.get("glow_enabled",true) if form=="lamp" else false,"seat":seat.duplicate(true)}
	if row.has("tidy_targets"):
		if form!="emot" or row.has("patrol") or row.has("daily_schedule") or row.has("natural_visit"):return {}
		var tidy:=TidyRound.prepare(row.tidy_targets)
		if tidy.is_empty():return {}
		result.tidy_targets=tidy
	if row.has("hostility_field"):
		if form!="emot" or row.has("tidy_targets") or row.has("patrol") or row.has("daily_schedule") or row.has("natural_visit"):return {}
		var field:=HostilityFields.prepare(row.hostility_field)
		if field.is_empty():return {}
		result.hostility_field=field
	if form==EmotEcology.MONOLITH_FORM:result.inscription=inscription
	return result

static func _resident_size(form:String,inscription:String="")->float:
	if form=="emot":return EmotEcology.EMOT_SIZE
	if form==EmotEcology.MONOLITH_FORM:return EmotEcology.monolith_size(inscription)
	return PropForms.initial_size(form)

# Per-form authored saddle dimensions, independent of the ability bank.
# The same finite values are used by the existing attachment snapshot.
static func valid_seat(value:Variant)->bool:
	return value is Dictionary and value.size()==3 and _number(value.get("height"),4.,48.) and _number(value.get("capacity"),.1,32.) and value.get("protected") is bool

static func _walk_points(raw:Array,region:Dictionary)->Array[Vector3]:
	var points:Array[Vector3]=[]
	for value in raw:
		if not value is Array or value.size()!=3 or not _number(value[2],0.,180.):return []
		var at:=_point(value.slice(0,2))
		var h:=float(value[2])
		if not _dry_anchor(region,at,h):return []
		points.append(Vector3(at.x,at.y,h))
	return points

static func _swim_points(raw:Array,region:Dictionary,radius:float,head:float,require_wet:=true)->Array[Vector3]:
	var points:Array[Vector3]=[]
	var wet:=false
	var obstacles:Array[Dictionary]=[]
	obstacles.assign(region.walls+region.terraces+region.slabs+region.stair_steps+region.basin_walls+region.natural_barriers+region.observation_gates)
	for value in raw:
		if not value is Array or value.size()!=3 or not _number(value[2],-80.,180.):return []
		var at:=_point(value.slice(0,2))
		var h:=float(value[2])
		if not _dry_anchor(region,at,h,maxf(CLEARANCE,radius+2.)):
			var submerged:=false
			for basin:Dictionary in region.basins:
				if basin.bounds.grow(-radius-4.).has_point(at) and h>=float(basin.bottom) and h<float(basin.surface)-.01 and Body.clears_walls(at,h,radius,obstacles,head):
					submerged=true;break
			if not submerged:return []
			wet=true
		points.append(Vector3(at.x,at.y,h))
	if require_wet and not wet:points.clear()
	return points

# An itinerary names only an existing physical passage, never an address
# to teleport to. The following XYZ is interpreted on its opposite side.
# Birth and the closed return leg remain ordinary physical goals.
static func _swim_journey(raw:Array,spec:Dictionary,regions_by_id:Dictionary,mouths:Dictionary)->Array[Dictionary]:
	var location:String=spec.location
	var previous:=Vector3(spec.point.x,spec.point.y,spec.height)
	var route:Array[Dictionary]=[{"location":location,"point":previous}]
	var size:=PropForms.initial_size(spec.form)
	var radius:=Body.FOOT_RADIUS*size
	var head:=Body.BODY_HEIGHT*size
	var crossings:=0
	var foreign_goal:=false
	for entry in raw:
		if entry is Array:
			var points:=_swim_points([entry],regions_by_id[location],radius,head,false)
			if points.is_empty() or previous.distance_to(points[0])<1. or previous.distance_to(points[0])>1600.:return []
			previous=points[0]
			route.append({"location":location,"point":previous})
			if location!=spec.location:foreign_goal=true
			continue
		if not entry is Dictionary or entry.size()!=2 or not entry.get("passage") is String or not _number(entry.get("depth"),-80.,0.):return []
		var mouth:Dictionary={}
		for candidate:Dictionary in mouths.get(location,[]):
			if candidate.id==entry.passage:mouth=candidate;break
		if mouth.is_empty():return []
		var h:=float(entry.depth)
		if h<float(mouth.floor)+2. or h+head+2.>float(mouth.ceiling) or radius+4.>float(mouth.half_width):return []
		var near:Vector2=mouth.point-mouth.normal*10.
		var far:Vector2=mouth.point+mouth.normal*8.
		var arrival:Vector2=mouth.destination.point+mouth.normal*8.
		var exit:Vector2=mouth.destination.point+mouth.normal*24.
		if not mouth.bounds.grow(-radius-4.).has_point(near) or not mouth.bounds.grow(-radius-4.).has_point(far) or not mouth.destination.bounds.grow(-radius-4.).has_point(arrival) or not mouth.destination.bounds.grow(-radius-4.).has_point(exit):return []
		var approach:=Vector3(near.x,near.y,h)
		if previous.distance_to(approach)>1600.:return []
		route.append({"location":location,"point":approach,"approach":true})
		route.append({"location":location,"point":Vector3(far.x,far.y,h),"passage":mouth.id,"destination":mouth.destination.location,"arrival":Vector3(arrival.x,arrival.y,h),"approach_point":approach,"plane":mouth.point,"normal":mouth.normal,"floor":mouth.floor,"ceiling":mouth.ceiling,"half_width":mouth.half_width})
		location=mouth.destination.location
		previous=Vector3(exit.x,exit.y,h)
		# Leave the reciprocal plane at the same depth BEFORE choosing a
		# new shore lane. Otherwise a current or arrival braking can
		# immediately send the resident back through the same seam.
		route.append({"location":location,"point":previous,"approach":true})
		crossings+=1
	if crossings<2 or not foreign_goal or location!=spec.location or previous.distance_to(route[0].point)<1. or previous.distance_to(route[0].point)>1600.:return []
	return route

# Authoring points must be in the actual air column, not inside a
# solid, under a dry floor or in water. Live connectivity is checked
# again with the mounted standard body and the common volume graph.
static func _air_points(raw:Array,region:Dictionary,radius:float,head:float)->Array[Vector3]:
	var points:Array[Vector3]=[]
	var airborne:=false
	var obstacles:Array[Dictionary]=[]
	obstacles.assign(region.get("walls",[])+region.get("terraces",[])+region.get("slabs",[])+region.get("stair_steps",[])+region.get("basin_walls",[])+region.get("natural_barriers",[])+region.get("observation_gates",[]))
	var outline:PackedVector2Array=region.deck.get("outline",PackedVector2Array())
	if outline.size()<3:return []
	for value in raw:
		if not value is Array or value.size()!=3 or not _number(value[2],0.,330.):return []
		var at:=_point(value.slice(0,2))
		var h:=float(value[2])
		if not _contains(region,at):return []
		for i in outline.size():
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at,outline[i],outline[(i+1)%outline.size()]))<radius+4.:return []
		if not Body.clears_walls(at,h,radius+4.,obstacles,head+2.):return []
		if region.get("water",[]).any(func(w):return h<float(w.surface)+1. and w.bounds.grow(radius+4.).has_point(at)):return []
		if not _dry_anchor(region,at,h,maxf(CLEARANCE,radius+4.)):
			if h<=.01:return []
			airborne=true
		points.append(Vector3(at.x,at.y,h))
	if not airborne:points.clear()
	return points

static func _route_spacing(points:Array[Vector3],closed:bool)->bool:
	for i in range(1,points.size()):
		if points[i].distance_to(points[i-1])<1. or points[i].distance_to(points[i-1])>1600.:return false
	return not closed or (points[0].distance_to(points.back())>=1. and points[0].distance_to(points.back())<=1600.)

static func _resolve_gate(router:RefCounted,id:String,entry:String)->Dictionary:
	var destination:Variant=router.door_destinations.get(id)
	if not router.locations.has(destination):return {}
	var resolved:Dictionary=router.resolve_door(id,int(router.locations[destination].access),entry)
	return resolved if resolved.get("ok",false) else {}


func _polygon(data:Dictionary,height_layers:Dictionary,slab_layers:Dictionary)->Dictionary:
	var bounds:=_rect(data.get("bounds"))
	var source:Variant=data.get("outline")
	var plate:=_texture(data.get("plate"))
	var minimap:=_texture(data.get("minimap"))
	if not bounds.has_area() or bounds.size.x>4096 or bounds.size.y>4096 or not source is Array or source.size()<3 or source.size()>128 or plate==null or minimap==null:return {}
	var sky:Variant=data.get("portal_sky_uv")
	if not sky is Array or sky.size()!=4 or not sky.all(func(n):return _number(n,0.,1.)):return {}
	var sky_uv:=Rect2(sky[0],sky[1],sky[2],sky[3])
	if sky_uv.size.x<=0 or sky_uv.size.y<=0 or sky_uv.end.x>1.000001 or sky_uv.end.y>1.000001:return {}
	var outline:=PackedVector2Array()
	for pair in source:
		var at:=_point(pair)
		if not at.is_finite() or not bounds.grow(.01).has_point(at) or outline.has(at):return {}
		outline.append(at)
	if Geometry2D.triangulate_polygon(outline).size()!=3*(outline.size()-2):return {}
	var segments:=Ground.segments_for(outline)
	var water:Array=[]
	var basins:Array[Dictionary]=[]
	var raw_water:Variant=data.get("water",[])
	if not raw_water is Array or raw_water.size()>32:return {}
	for r in raw_water:
		if not r is Dictionary:return {}
		var wet:=_rect(r.get("bounds"))
		if not wet.has_area() or not bounds.encloses(wet):return {}
		var corners:=PackedVector2Array([wet.position,Vector2(wet.end.x,wet.position.y),wet.end,Vector2(wet.position.x,wet.end.y)])
		for at in corners:
			if not Geometry2D.is_point_in_polygon(at,outline):return {}
		for i in outline.size():
			if wet.has_point(outline[i]):return {}
			for k in 4:
				if Geometry2D.segment_intersects_segment(outline[i],outline[(i+1)%outline.size()],corners[k],corners[(k+1)%4])!=null:return {}
		var bottom:Variant=r.get("bottom",-12.0)
		var surface:Variant=r.get("surface",3.5)
		var flow:=_point(r.get("flow",[0,0]))
		var drag:Variant=r.get("drag",1.3)
		if not _number(bottom,-200,0) or not _number(surface,.1,100) or not flow.is_finite() or flow.length()>500 or not _number(drag,0,20):return {}
		var deep:Variant=r.get("basin",false)
		if not deep is bool:return {}
		if deep:
			# Opt-in deep physics only. Beds remain above ordinary terminal
			# falling recovery and every bank has actual dry clearance.
			if basins.size()>=MAX_BASINS or not _number(bottom,-80.,-36.) or wet.size.x<96. or wet.size.y<96.:return {}
			var rim:=wet.grow(BANK_WIDTH+CLEARANCE)
			if not _rect_inside({"bounds":bounds,"deck":{"outline":outline}},rim):return {}
			basins.append({"bounds":wet,"bottom":float(bottom),"surface":float(surface)})
		var volume:Dictionary={"bounds":wet,"bottom":float(bottom),"surface":float(surface),"flow":flow,"drag":float(drag),"basin":deep}
		if r.has("supply"):
			if deep or float(bottom)<-12. or float(surface)>12.:return {}
			var supply:=FountainSupply.prepare(r.supply)
			if supply.is_empty():return {}
			volume.supply=supply
		water.append(volume)
	# Conditional shallow volumes never compete with another volume in
	# the same physical footprint; all independent/deep rules remain.
	for wet:Dictionary in water:
		if not wet.has("supply"):continue
		for other:Dictionary in water:
			if is_same(wet,other):continue
			if wet.bounds.intersects(other.bounds):return {}
	# No overlapping deep water or overlapping shore volumes. Existing
	# adjacent/overlapping legacy shallow sections retain their contract.
	for basin in basins:
		for wet in water:
			if wet.basin and wet.bounds==basin.bounds and wet.bottom==basin.bottom and wet.surface==basin.surface:continue
			if basin.bounds.grow(BANK_WIDTH).intersects(wet.bounds):return {}
		if basins.filter(func(other):return other.bounds==basin.bounds).size()!=1:return {}
	# One smooth collision/placement boundary implementation for all polygons.
	var raw_abysses:Variant=data.get("abyss_zones",[])
	if not raw_abysses is Array or raw_abysses.size()>16:return {}
	var abysses:Array[Rect2]=[]
	for raw in raw_abysses:
		var zone:=_rect(raw)
		if not zone.has_area() or not bounds.encloses(zone) or zone.size.x<32.0 or zone.size.y<32.0:return {}
		var one:Array[Rect2]=[zone]
		var clipped:=Ground.open_cliff_segments(segments,one)
		if clipped==segments:return {} # Must actually open an exterior edge.
		if clipped.is_empty():return {}
		for existing:Rect2 in abysses:
			if existing.intersects(zone):return {}
		abysses.append(zone)
		segments=clipped
	var walls:=Ground.open_cliff_bands(Ground.outside_bands_for(bounds,outline),abysses)
	var region:={"bounds":bounds,"kind":"POLYGON","abyss_zones":abysses,"deck":{"bounds":bounds,"height":0.0,"outline":outline},"walls":walls,"segments":segments,"water":water,"plate":plate,"minimap":minimap,"portal_sky_uv":sky_uv,"basins":basins,"basin_walls":[]}
	if not basins.is_empty():
		var holes:Array[Rect2]=[]
		for basin:Dictionary in basins:
			var rect:Rect2=basin.bounds
			holes.append(rect)
			# Native solid side strips live OUTSIDE the water footprint.
			# They never add a new top/landing lip at the edge.
			for strip:Rect2 in [Rect2(rect.position-Vector2(BANK_WIDTH,BANK_WIDTH),Vector2(BANK_WIDTH,rect.size.y+2.*BANK_WIDTH)),Rect2(Vector2(rect.end.x,rect.position.y-BANK_WIDTH),Vector2(BANK_WIDTH,rect.size.y+2.*BANK_WIDTH)),Rect2(rect.position-Vector2(0.,BANK_WIDTH),Vector2(rect.size.x,BANK_WIDTH)),Rect2(Vector2(rect.position.x,rect.end.y),Vector2(rect.size.x,BANK_WIDTH))]:
				region.basin_walls.append({"bounds":strip,"height":0.,"layer":BASIN_LAYER,"basin_bank":true})
		region.deck.holes=holes
	var terraces:Variant=data.get("terraces",[])
	if not terraces is Array or terraces.size()>MAX_TERRACES:return {}
	region.terraces=[]
	for row in terraces:
		if not row is Dictionary or not row.keys().all(func(k):return k in ["bounds","height","phantom_permeable"]) or not row.get("phantom_permeable",false) is bool:return {}
		var footprint:=_rect(row.get("bounds"))
		var raw_h:Variant=row.get("height")
		if footprint.size.x<2.*CLEARANCE+8 or footprint.size.y<2.*CLEARANCE+8 or not _number(raw_h,8.,180.) or float(raw_h)!=floorf(float(raw_h)):return {}
		var h:=float(raw_h)
		# Full rectangular footprint and a dry clearance ring must fit inside
		# the same ground polygon. Water bridges and overhangs are separate laws.
		var rim:=footprint.grow(CLEARANCE)
		var corners:=PackedVector2Array([rim.position,Vector2(rim.end.x,rim.position.y),rim.end,Vector2(rim.position.x,rim.end.y)])
		for at in corners:
			if not _contains(region,at) or _wet(region,at):return {}
		for i in outline.size():
			if rim.has_point(outline[i]):return {}
			for k in 4:
				if Geometry2D.segment_intersects_segment(outline[i],outline[(i+1)%outline.size()],corners[k],corners[(k+1)%4])!=null:return {}
		for wet in water:
			if rim.intersects(wet.bounds):return {}
		# No intersecting solid sides, only disjoint blocks or a higher block
		# wholly inside the lower with room to stand around it.
		for other in region.terraces:
			if not footprint.intersects(other.bounds):continue
			if h>other.height and other.bounds.grow(-CLEARANCE*2.).encloses(footprint):continue
			if h<other.height and footprint.grow(-CLEARANCE*2.).encloses(other.bounds):continue
			return {}
		if not height_layers.has(h):
			if height_layers.size()>=MAX_TERRACE_HEIGHTS:return {}
			height_layers[h]=1<<(height_layers.size()+1)
		var terrace:Dictionary={"bounds":footprint,"height":h,"layer":height_layers[h]}
		if row.get("phantom_permeable",false):terrace.phantom_permeable=true
		region.terraces.append(terrace)
	# Permanent raised one-way supports use the very same vertical contact
	# law as the perception-dependent platforms. They have no solid column
	# or ceiling; terrain below remains independent.
	var raw_platforms:Variant=data.get("platforms",[])
	if not raw_platforms is Array or raw_platforms.size()>MAX_PLATFORMS:return {}
	region.platforms=[]
	for row in raw_platforms:
		if not row is Dictionary or not row.keys().all(func(k):return k in ["bounds","height"]):return {}
		var footprint:=_rect(row.get("bounds"))
		var raw_h:Variant=row.get("height")
		if footprint.size.x<2.*CLEARANCE+8 or footprint.size.y<2.*CLEARANCE+8 or not _number(raw_h,8.,180.) or float(raw_h)!=floorf(float(raw_h)):return {}
		var h:=float(raw_h)
		if not _rect_inside(region,footprint.grow(CLEARANCE)):return {}
		for wet in water:
			if footprint.grow(CLEARANCE).intersects(wet.bounds) and h<=float(wet.surface):return {}
		for terrace in region.terraces:
			if footprint.intersects(terrace.bounds) and h<terrace.height:return {}
		for other in region.platforms:
			if footprint==other.bounds and h==other.height:return {}
		region.platforms.append({"bounds":footprint,"height":h})
	# A finite raised solid volume has a real underside, sides and top.
	# One-way decks remain a deliberately different law.
	var raw_slabs:Variant=data.get("slabs",[])
	if not raw_slabs is Array or raw_slabs.size()>MAX_SLABS:return {}
	region.slabs=[]
	for row in raw_slabs:
		if not row is Dictionary or not row.keys().all(func(k):return k in ["bounds","bottom","top"]):return {}
		var footprint:=_rect(row.get("bounds"))
		var lower:Variant=row.get("bottom")
		var upper:Variant=row.get("top")
		if footprint.size.x<2.*CLEARANCE+8 or footprint.size.y<2.*CLEARANCE+8 or not bounds.encloses(footprint) or not _number(lower,4.,172.) or not _number(upper,8.,180.) or float(upper)-float(lower)<4.:return {}
		var bottom:=float(lower)
		var top:=float(upper)
		for terrace in region.terraces:
			if footprint.intersects(terrace.bounds) and float(terrace.height)>bottom:return {}
		for platform in region.platforms:
			if footprint.intersects(platform.bounds) and float(platform.height)>bottom and float(platform.height)<top:return {}
		for other in region.slabs:
			if footprint.intersects(other.bounds) and bottom<float(other.height) and top>float(other.bottom):return {}
		var pair:=Vector2(bottom,top)
		if not slab_layers.has(pair):
			if slab_layers.size()>=MAX_SLAB_LAYERS:return {}
			slab_layers[pair]=1<<(22+slab_layers.size())
		region.slabs.append({"bounds":footprint,"bottom":bottom,"height":top,"layer":slab_layers[pair]})
	# Solid stair runs are data on the same spatial passport, not scripts
	# attached to individual doors or particular creatures. Their ends
	# must actually join existing ordinary supports.
	var raw_stairs:Variant=data.get("stairs",[])
	if not raw_stairs is Array or raw_stairs.size()>MAX_STAIR_RUNS:return {}
	region.stair_steps=[]
	region.stair_runs=[]
	for row in raw_stairs:
		if not row is Dictionary or not row.keys().all(func(k):return k in ["bounds","direction","steps","from_height","to_height"]):return {}
		var footprint:=_rect(row.get("bounds"))
		var direction:Variant=row.get("direction")
		var count:Variant=row.get("steps")
		var low:Variant=row.get("from_height",0.)
		var high:Variant=row.get("to_height")
		var axes:Dictionary={"EAST":Vector2.RIGHT,"WEST":Vector2.LEFT,"SOUTH":Vector2.DOWN,"NORTH":Vector2.UP}
		if not direction is String or not axes.has(direction) or not _number(count,2.,MAX_STAIR_STEPS) or float(count)!=floorf(float(count)) or not _number(low,0.,174.) or not _number(high,1.,180.):return {}
		var n:=int(count)
		var lower:=float(low)
		var upper:=float(high)
		var rise:=(upper-lower)/float(n)
		if rise<=0. or rise>Motion.MAX_STEP_RISE:return {}
		var axis:Vector2=axes[direction]
		var depth:=absf(footprint.size.dot(axis))/float(n)
		var width:=absf(footprint.size.dot(axis.orthogonal()))
		if depth<2.*CLEARANCE+4 or width<2.*CLEARANCE+8 or not _rect_inside(region,footprint.grow(CLEARANCE)):return {}
		for wet in water:
			if footprint.grow(CLEARANCE).intersects(wet.bounds):return {}
		for other in region.stair_runs:
			if footprint.intersects(other.bounds):return {}
		for terrace in region.terraces:
			if footprint.intersects(terrace.bounds):return {}
		var center:=footprint.get_center()
		var entry:=center-axis*(depth*float(n)*.5+CLEARANCE+2.)
		var exit:=center+axis*(depth*float(n)*.5+CLEARANCE+2.)
		if not _dry_anchor(region,entry,lower) or not _dry_anchor(region,exit,upper):return {}
		var run:={"bounds":footprint,"axis":axis,"entry":entry,"exit":exit,"from_height":lower,"to_height":upper}
		for i in n:
			var step_center:=center+axis*((float(i)+.5)*depth-depth*float(n)*.5)
			var extent:=Vector2(depth,width) if absf(axis.x)>.5 else Vector2(width,depth)
			var tread:={"bounds":Rect2(step_center-extent*.5,extent),"height":lerpf(lower,upper,float(i+1)/n),"layer":STAIR_LAYER,"stair_step":true,"walk_up":true}
			for slab:Dictionary in region.slabs:
				if tread.bounds.intersects(slab.bounds) and float(slab.bottom)<float(tread.height):return {}
			for platform:Dictionary in region.platforms:
				if tread.bounds.intersects(platform.bounds) and float(platform.height)<float(tread.height):return {}
			region.stair_steps.append(tread)
		region.stair_runs.append(run)
	# A rectangular one-way inclined deck has no fake staircase, column or
	# solid underside. It can meet ordinary raised decks exactly at its
	# endpoint seams; the lower floor remains independently walkable.
	var raw_ramps:Variant=data.get("ramps",[])
	if not raw_ramps is Array or raw_ramps.size()>MAX_RAMPS:return {}
	region.ramps=[]
	region.ramp_runs=[]
	var axes:Dictionary={"EAST":Vector2.RIGHT,"WEST":Vector2.LEFT,"SOUTH":Vector2.DOWN,"NORTH":Vector2.UP}
	for row in raw_ramps:
		if not row is Dictionary or not row.keys().all(func(k):return k in ["bounds","direction","from_height","to_height"]):return {}
		var footprint:=_rect(row.get("bounds"))
		var direction:Variant=row.get("direction")
		var low:Variant=row.get("from_height",0.)
		var high:Variant=row.get("to_height")
		if not direction is String or not axes.has(direction) or not _number(low,0.,174.) or not _number(high,1.,180.):return {}
		var lower:=float(low)
		var upper:=float(high)
		var axis:Vector2=axes[direction]
		var depth:=absf(footprint.size.dot(axis))
		var width:=absf(footprint.size.dot(axis.orthogonal()))
		if upper<=lower or depth<40. or width<2.*CLEARANCE+8 or (upper-lower)/depth>MAX_RAMP_GRADE or not _rect_inside(region,footprint.grow(CLEARANCE)):return {}
		for wet in water:
			if footprint.grow(CLEARANCE).intersects(wet.bounds):return {}
		for other:Dictionary in region.platforms+region.ramps:
			if footprint.intersects(other.bounds):return {}
		# First incline contract is one-way deck to one-way deck or base
		# terrain. A solid side at the high seam would stop the native
		# footprint before it arrives at the matching height.
		for solid:Dictionary in region.terraces+region.slabs+region.stair_steps:
			if footprint.grow(CLEARANCE).intersects(solid.bounds):return {}
		var center:=footprint.get_center()
		var entry:=center-axis*(depth*.5+CLEARANCE+2.)
		var exit:=center+axis*(depth*.5+CLEARANCE+2.)
		if not _dry_anchor(region,entry,lower) or not _dry_anchor(region,exit,upper):return {}
		# A safe anchor alone could be beyond an unwalkable gap. Sample
		# the adjacent flat deck immediately beyond the real seam across
		# the whole usable width, not just its center.
		var flats:Array=[region.deck]+region.platforms
		for side in [-1.,1.]:
			var height_at_edge:=lower if side<0. else upper
			for lateral in [-width*.5+CLEARANCE,0.,width*.5-CLEARANCE]:
				var at:Vector2=center+axis*side*(depth*.5+.01)+axis.orthogonal()*lateral
				if not flats.any(func(s):return absf(float(s.height)-height_at_edge)<.002 and Motion.surface_contains(s,at)):return {}
		region.ramps.append({"bounds":footprint,"height":lower,"ramp_axis":axis,"ramp_rise":upper-lower})
		region.ramp_runs.append({"bounds":footprint,"axis":axis,"entry":entry,"exit":exit,"from_height":lower,"to_height":upper})
	return region

static func _rect_inside(region:Dictionary,rect:Rect2)->bool:
	var outline:PackedVector2Array=region.deck.outline
	var corners:=PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
	for at in corners:
		if not _contains(region,at):return false
	for i in outline.size():
		if rect.has_point(outline[i]):return false
		for k in 4:
			if Geometry2D.segment_intersects_segment(outline[i],outline[(i+1)%outline.size()],corners[k],corners[(k+1)%4])!=null:return false
	return true

static func _contains(region:Dictionary,at:Vector2)->bool:
	return at.is_finite() and region.bounds.has_point(at) and Geometry2D.is_point_in_polygon(at,region.deck.outline)

static func _wet(region:Dictionary,at:Vector2)->bool:
	return region.water.any(func(w):return w.bounds.has_point(at))

# Sample actual perimeter lanes at authoring time. Full body clearance
# from the vertical rise column to a dry bank is required. A one-way
# deck is NOT an obstructing ceiling. Dynamic actors may still walk
# across these lanes; the result never grants an ability or a path.
static func _basin_exits(region:Dictionary,basin:Dictionary,head:float)->Array[Vector2]:
	var result:Array[Vector2]=[]
	var rect:Rect2=basin.bounds
	var obstacles:Array[Dictionary]=[]
	obstacles.assign(region.walls+region.terraces+region.slabs+region.stair_steps+region.natural_barriers+region.observation_gates)
	var radius:=Body.FOOT_RADIUS
	for normal:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		var span:=absf(rect.size.dot(normal.orthogonal()))
		var inset:=CLEARANCE+2.
		var slices:=clampi(ceili((span-2.*inset)/24.),1,48)
		for index in range(slices+1):
			var side:=rect.get_center()+normal*absf(rect.size.dot(normal))*.5+normal.orthogonal()*lerpf(-span*.5+inset,span*.5-inset,float(index)/float(slices))
			var inside:=side-normal*(radius+2.)
			var outside:=side+normal*(CLEARANCE+4.)
			if not _dry_anchor(region,outside,0.) or not Body.clears_walls(inside,0.,radius,obstacles,head):continue
			var clear:=true
			for i in 12:
				var p:=inside.lerp(outside,float(i)/11.)
				if not Body.clears_walls(p,0.,radius,obstacles,head):clear=false;break
			if clear:result.append(outside)
	return result

static func _dry_anchor(region:Dictionary,at:Vector2,height:=0.0,margin:=CLEARANCE)->bool:
	if not _contains(region,at):return false
	if region.get("kind")!="POLYGON":return height==0.0 and not _wet(region,at)
	var supported:=height==0.0 and Motion.surface_contains(region.deck,at,margin)
	for terrace in region.get("terraces",[]):
		var rect:Rect2=terrace.bounds
		if terrace.height>height and rect.grow(margin).has_point(at):return false
		if terrace.height==height and Motion.surface_contains(terrace,at,margin):supported=true
	for platform in region.get("platforms",[]):
		if platform.height==height and Motion.surface_contains(platform,at,margin):supported=true
	for slab:Dictionary in region.get("slabs",[]):
		if slab.height==height and Motion.surface_contains(slab,at,margin):supported=true
		if not Body.clears_walls(at,height,Body.FOOT_RADIUS,[slab]):return false
	for tread:Dictionary in region.get("stair_steps",[]):
		if not Body.clears_walls(at,height,Body.FOOT_RADIUS,[tread]):return false
		if is_equal_approx(float(tread.height),height) and Motion.surface_contains(tread,at,margin):supported=true
	for ramp:Dictionary in region.get("ramps",[]):
		if Motion.surface_contains(ramp,at,margin) and is_equal_approx(Motion.surface_height(ramp,at),height):supported=true
	if not supported and not region.get("ramps",[]).is_empty():
		var floors:Array[Dictionary]=[]
		floors.assign([region.deck]+region.get("terraces",[])+region.get("platforms",[])+region.get("slabs",[])+region.ramps)
		supported=Motion.ramp_safe_anchor(at,height,floors,margin)
	if not supported:return false
	for barrier:Dictionary in region.get("observation_gates",[]):
		if float(barrier.height)>height and barrier.bounds.grow(margin).has_point(at):return false
	# A normal Luna must fit here, not only a mathematical point.

	var outline:PackedVector2Array=region.deck.outline
	for i in outline.size():
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at,outline[i],outline[(i+1)%outline.size()]))<margin:return false
	return not region.water.any(func(w):return height<float(w.surface) and w.bounds.grow(margin).has_point(at))

func biome_start(location:String)->Dictionary:
	return regions.get(location,{}).get("respawn",{}).duplicate(true)


func is_abyss_at(location:String,point:Vector2)->bool:
	var region:Dictionary=regions.get(location,{})
	if region.is_empty() or _contains(region,point):return false
	for zone:Rect2 in region.get("abyss_zones",[]):
		if zone.has_point(point):return true
	return false


func top_height(at:Vector2)->float:
	var region:Dictionary=regions.get(address_at(at),{})
	var height:=0.0
	for basin in region.get("basins",[]):
		if basin.bounds.has_point(at):height=float(basin.bottom);break
	for surface in region.get("terraces",[])+region.get("platforms",[])+region.get("slabs",[])+region.get("stair_steps",[])+region.get("ramps",[]):
		if surface.bounds.has_point(at):height=maxf(height,Motion.surface_height(surface,at))
	return height

func address_at(at:Vector2)->String:
	if not at.is_finite():return ""
	for id:String in regions:
		if regions[id].bounds.has_point(at):return id
	return ""

func contains(at:Vector2)->bool:
	var id:=address_at(at)
	return not id.is_empty() and _contains(regions[id],at)

func resolve_entry(router:RefCounted,location:String,access:=0,entry:="entry")->Dictionary:
	var result:Dictionary=router.resolve_address(location,access,entry)
	if not result.get("ok",false):return result
	var region:Dictionary=regions.get(location,{})
	var heights:Dictionary=region.get("entry_heights",{})
	if not heights.has(entry) or not _dry_anchor(region,result.position,float(heights[entry])):
		return {"ok":false,"error":"UNMOUNTED_OR_UNSUPPORTED_ENTRY"}
	result.height=float(heights[entry])
	return result

func hidden_bridge_specs()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for region:Dictionary in regions.values():result.append_array(region.get("hidden_bridges",[]))
	return result.duplicate(true)


func fragile_bridge_specs()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for region:Dictionary in regions.values():result.append_array(region.get("fragile_bridges",[]))
	return result.duplicate(true)


func observation_bridge_specs()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for region:Dictionary in regions.values():result.append_array(region.get("observation_bridges",[]))
	return result.duplicate(true)


func carrier_specs()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for region:Dictionary in regions.values():result.append_array(region.get("carriers",[]))
	return result.duplicate(true)


func forward_paths_for(location:String)->Array:
	return regions.get(location,{}).get("forward_paths",[]).duplicate(true)


func forward_refuges_for(location:String)->Array:
	return regions.get(location,{}).get("forward_refuges",[]).duplicate(true)


func gates_for(location:String)->Array:
	return regions.get(location,{}).get("gates",[]).duplicate(true)


func gate_by_id(location:String,door:String)->Dictionary:
	for gate in regions.get(location,{}).get("gates",[]):
		if gate.door==door:return gate
	return {}


func gate_near(id:String,at:Vector2,max_distance:float,height:=0.0)->Dictionary:
	var found:Dictionary={}
	var best:=max_distance
	for gate in regions.get(id,{}).get("gates",[]):
		if not is_equal_approx(height,float(gate.height)):continue
		var distance:float=at.distance_to(gate.point)
		if distance<best:
			found=gate
			best=distance
	return found
