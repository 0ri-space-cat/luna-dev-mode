extends RefCounted
## Finite synchronous work queue. Each recipient needs one dispatch, each
## condition and action one evaluation. Never apply part of an overflowing
## batch; keep only the bounded prefix in memory, then discard it.
const LIMIT := 512
var cost := 0
var jobs: Array[Dictionary] = []
var owners := {}
var overflow := false

func admit(key:String,entry:Dictionary,body:Node,work:int,lease:bool=false,skip_hop:bool=false,skip_heal:bool=false,resume:Array=[])->void:
	cost+=work
	owners[key]=true
	if cost>LIMIT:
		overflow=true
		jobs.clear()
	elif not overflow:
		jobs.append({"key":key,"entry":entry,"body":body,"lease":lease,"skip_hop":skip_hop,"skip_heal":skip_heal,"resume":resume})
