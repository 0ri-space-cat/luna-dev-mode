extends RefCounted
## The label is independent of the bounded physical response.
const RESPONSE_END := 1000000.0
const STEP := .1
# End of the 1:1 section, end of the everyday rail, safe physics ceiling.
const CURVES := {
	"size": Vector3(1.2, 7.0, 2.0),
	"speed": Vector3(1.2, 10.0, 2.7),
	"mass": Vector3(1.2, 20.0, 12.0),
	"gravity_scale": Vector3(1.2, 8.0, 3.0),
	"bounciness": Vector3(.7, 3.0, 1.0),
}


static func rule(field: Dictionary, luna := false) -> Dictionary:
	var key: String = field.get("id","")
	if not CURVES.has(key):
		return {}
	var curve: Vector3 = CURVES[key]
	if luna and key == "size":
		# Her hat extends far higher than fauna; retain the painted camera reserve.
		curve = Vector3(1.0,7.0,1.2)
	var limit := minf(curve.z, float(field["max"]))
	var is_giant := key == "size" and not luna and float(field["max"]) > limit
	var result := {"lo": ceilf(float(field["min"])*10.0)*.1, "knee":curve.x, "end":curve.y,
		"cap":limit, "shoulder":limit if is_giant else lerpf(curve.x, limit, .72)}
	if is_giant:
		result["giant"] = float(field["max"])
		result["rail_end"] = 160.0
	return result


static func canonical(text: String) -> String:
	var clean := text.strip_edges().replace(" ","").replace("\u202F","").replace("\u00A0","").replace(",",".")
	if clean.is_empty() or clean.begins_with(".") or clean.ends_with(".") or clean.count(".") > 1:
		return ""
	if not _digits_only(clean.replace(".","")):
		return ""
	var parts := clean.split(".")
	var whole := parts[0].lstrip("0")
	if whole.is_empty(): whole = "0"
	var fraction := parts[1].rstrip("0") if parts.size() > 1 else ""
	return whole if fraction.is_empty() else whole + "." + fraction


static func numeric(input: Variant) -> float:
	if input is float or input is int:
		var number := float(input)
		return minf(number, RESPONSE_END) if is_finite(number) else NAN
	if not input is String:
		return NAN
	var clean := canonical(input)
	if clean.is_empty():
		return NAN
	# Flow only a bounded approximation into physics. The literal stays intact.
	if clean.get_slice(".",0).length() > 6:
		return RESPONSE_END
	return minf(clean.left(18).to_float(), RESPONSE_END)


static func _digits_only(value: String) -> bool:
	for ch in value:
		if ch < "0" or ch > "9":
			return false
	return not value.is_empty()


static func format(number: float) -> String:
	return display(String.num(maxf(number, 0.0), 1))


static func display(input: Variant) -> String:
	var clean := canonical(input) if input is String else canonical(String.num(float(input), 1))
	if clean.is_empty():
		return ""
	var split_at := clean.find(".")
	var whole := clean if split_at < 0 else clean.left(split_at)
	var chunks := PackedStringArray()
	var head := whole.length() % 3
	if head > 0:
		chunks.append(whole.left(head))
	for i in range(head,whole.length(),3):
		chunks.append(whole.substr(i,3))
	var grouped := "\u202F".join(chunks)
	return grouped if split_at < 0 else grouped + "," + clean.substr(split_at + 1)


static func response(dial: float, policy: Dictionary) -> float:
	var knee: float = policy["knee"]
	var end: float = policy["end"]
	var shoulder: float = policy["shoulder"]
	if dial <= knee:
		return maxf(dial,policy["lo"])
	if dial <= end:
		var t := (dial-knee)/(end-knee)
		return lerpf(knee,shoulder,1.0-pow(1.0-t,3.0))
	# Logarithmic tail: each order of magnitude still matters, while the
	# final decades taper into the engine limit instead of jumping to it.
	var t := log(clampf(dial,end,RESPONSE_END)/end)/log(RESPONSE_END/end)
	var eased := 1.0 - pow(1.0-t, 1.2)
	if policy.has("giant"):
		# Steeper first decades make giants easy to reach without flattening
		# the upper range. The offset keeps the join at 7 continuous.
		const OFFSET := .011
		const EXPONENT := .4
		var start := pow(OFFSET, EXPONENT)
		eased = (pow(t + OFFSET, EXPONENT) - start) / (pow(1.0 + OFFSET, EXPONENT) - start)
	return lerpf(shoulder, float(policy.get("giant",policy["cap"])), eased)


static func reading(actual: float, policy: Dictionary) -> float:
	if actual <= float(policy["knee"]):
		return maxf(roundf(actual*10.0)*.1,policy["lo"])
	if is_equal_approx(actual,float(policy["shoulder"])):
		return policy["end"]
	var low: float = policy["knee"]
	var high := RESPONSE_END
	for i in 32:
		var mid := (low+high)*.5
		if response(mid,policy) < actual: low = mid
		else: high = mid
	return roundf((low+high)*5.0)*.1
