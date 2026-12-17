extends RefCounted
## The wand offers a readable dial. Only the bounded response enters physics.
## Other tools and saved physics values continue to use their existing units.
const MAX_LABEL := 1000000.0
const STEP := .1
# end of the identity section, end of the rail, maximum physical response
const CURVES := {
	"size": Vector3(1.2, 7.0, 2.0),
	"speed": Vector3(1.2, 10.0, 2.7),
	"mass": Vector3(1.2, 20.0, 12.0),
	"gravity_scale": Vector3(1.2, 8.0, 3.0),
	"bounciness": Vector3(1.0, 1.0, 1.0),
}


static func rule(field: Dictionary, luna := false) -> Dictionary:
	var key: String = field.get("id","")
	if not CURVES.has(key):
		return {}
	var curve: Vector3 = CURVES[key]
	if luna and key == "size":
		# Her hat extends far higher than fauna; retain the painted camera reserve.
		curve = Vector3(1.0,7.0,1.2)
	var result := {"lo": ceilf(float(field["min"])*10.0)*.1, "knee":curve.x, "end":curve.y, "cap":curve.z}
	if key == "size" and not luna and float(field["max"]) > curve.z:
		result["giant"] = float(field["max"])
		result["rail_end"] = 160.0
	return result


static func parse(text: String) -> float:
	var clean := text.strip_edges().replace(" ","").replace("\u202F","").replace("\u00A0","").replace(",",".")
	# Disallow scientific notation and partial/invalid text; cap long digit strings
	# before conversion, so infinity can never reach a field or the physics body.
	if clean.is_empty() or clean.begins_with(".") or clean.begins_with("-") or clean.ends_with(".") \
			or clean.count(".") > 1:
		return NAN
	var digits := clean.replace(".","")
	if not _digits_only(digits):
		return NAN
	var parts := clean.split(".")
	var whole := parts[0].lstrip("0")
	if whole.length() > 6:
		return MAX_LABEL
	var number := clean.to_float()
	return roundf(minf(number, MAX_LABEL) * 10.0) * .1


static func _digits_only(value: String) -> bool:
	for ch in value:
		if ch < "0" or ch > "9":
			return false
	return not value.is_empty()


static func format(number: float) -> String:
	var whole := str(int(number))
	var result := ""
	for i in whole.length():
		if i > 0 and (whole.length()-i) % 3 == 0:
			result += "\u202F"
		result += whole[i]
	var tenth := roundi(number*10.0) % 10
	return result if tenth == 0 else result + "," + str(tenth)


static func response(dial: float, policy: Dictionary) -> float:
	var knee: float = policy["knee"]
	var end: float = policy["end"]
	var cap: float = policy["cap"]
	if end <= knee:
		return clampf(dial, policy["lo"], cap)
	if dial <= knee:
		return maxf(dial,policy["lo"])
	if dial >= end:
		if policy.has("giant"):
			# Keep the ordinary scale intact. The upper decade deliberately
			# goes beyond the viewport in a meadow with room to stand.
			var dial_end: float = policy["rail_end"]
			var t := log(clampf(dial,end,dial_end)/end)/log(dial_end/end)
			return lerpf(cap,policy["giant"],smoothstep(0.0,1.0,t))
		return cap
	var fraction := (dial-knee)/(end-knee)
	return lerpf(knee,cap,1.0-pow(1.0-fraction,3.0))


static func reading(actual: float, policy: Dictionary) -> float:
	var knee: float = policy["knee"]
	var end: float = policy["end"]
	var cap: float = policy["cap"]
	if policy.has("giant") and actual > cap:
		var low := end
		var high: float = policy["rail_end"]
		for i in 16:
			var mid := (low+high)*.5
			if response(mid,policy) < actual: low = mid
			else: high = mid
		return roundf((low+high)*5.0)*.1
	if end <= knee or actual <= knee:
		return clampf(roundf(actual*10.0)*.1,policy["lo"],end)
	var fraction := clampf((actual-knee)/(cap-knee),0.0,1.0)
	return roundf(lerpf(knee,end,1.0-pow(1.0-fraction,1.0/3.0))*10.0)*.1
