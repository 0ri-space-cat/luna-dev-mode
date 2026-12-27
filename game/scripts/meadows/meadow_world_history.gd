extends RefCounted
## A bounded, process-local record of actually completed simulation ticks.
## It stores immutable JSON checkpoints, never the live Node graph, and never
## infers past state from the displayed hour or synthesizes skipped samples.
const HOUR:=60.0 # Current clock: one simulated second = one in-game minute.
const INTERVAL:=1.0
const RETENTION:=75.0
const MAX_GAP:=1.5
const MAX_RECORDS:=76
const MAX_BYTES:=24*1024*1024
var now:=0.0
var bytes:=0
var branch:=0
var _next:=0.0
var _records:Array[Dictionary]=[]

func advance(sim_seconds:float,capture:Callable)->void:
	if not is_finite(sim_seconds) or sim_seconds<=0.0:return
	now+=sim_seconds
	_trim()
	if now+0.000001<_next:return
	# At most one sample even after a large tick. An unavailable checkpoint
	# creates a genuine gap rather than a fictional record at the old time.
	_next=now+INTERVAL
	var state:Variant=capture.call()
	if not state is Dictionary or state.is_empty():return
	var encoded:=JSON.stringify(state,"",true,true).to_utf8_buffer()
	var size:=encoded.size()
	if size<=0 or size>MAX_BYTES:return
	_records.append({"stamp":now,"bytes":size,"encoded":encoded})
	bytes+=size
	_trim()

func _trim()->void:
	while not _records.is_empty() and (now-float(_records[0].stamp)>RETENTION or bytes>MAX_BYTES or _records.size()>MAX_RECORDS):
		bytes-=int(_records.pop_front().bytes)

func count()->int:return _records.size()

func selection(seconds:float=HOUR)->Dictionary:
	if not is_finite(seconds) or seconds<=0.0 or seconds>HOUR:return {}
	var desired:=now-seconds
	if desired<0.:return {}
	for i in range(_records.size()-1,-1,-1):
		var row:=_records[i]
		var stamp:float=row.stamp
		if stamp>desired+0.000001:continue
		if desired-stamp>MAX_GAP:return {}
		var decoded:Variant=JSON.parse_string(row.encoded.get_string_from_utf8())
		if not decoded is Dictionary or decoded.is_empty():return {}
		return {"stamp":stamp,"age":now-stamp,"branch":branch,"state":decoded}
	return {}

# Re-read the immutable record rather than trusting a mutable copy held by
# a caller. The branch and timestamp are the transaction's stable identity.
func checkpoint(choice:Dictionary)->Dictionary:
	if not choice.get("stamp") is float or choice.get("branch")!=branch:return {}
	var at:float=choice.stamp
	if not is_finite(at):return {}
	for row in _records:
		if row.stamp!=at:continue
		var decoded:Variant=JSON.parse_string(row.encoded.get_string_from_utf8())
		return decoded if decoded is Dictionary else {}
	return {}


## Only call after a staging scene has successfully validated the selected
## immutable checkpoint. An abandoned/failed restore must not erase history.
func commit_selection(choice:Dictionary)->bool:
	if not choice.get("stamp") is float or choice.get("branch")!=branch:return false
	var at:float=choice.stamp
	if not is_finite(at):return false
	var found:=-1
	for i in _records.size():
		if _records[i].stamp==at:
			found=i
			break
	if found<0:return false
	while _records.size()>found+1:
		bytes-=int(_records.pop_back().bytes)
	now=at
	_next=now+INTERVAL
	branch+=1
	_trim()
	return true

func reset()->void:
	_records.clear()
	bytes=0
	now=0.
	_next=0.
	branch+=1
