extends RefCounted
## F6 portable notebook state, deliberately not an immutable time-history
## witness. Persist documents, logical bindings, timer progress and the
## already-chosen WAIT branch; never serialize a Node, RID, UID or callback.
const Language=preload("res://mechanics/notebook_language_3d.gd")
const REFERENCES=["preset","jump"]
const OUTCOMES=["Ожидает события","Выполнено","Программа остановлена"]
const MAX_COUNT:=1000000000
const MAX_INSTALLED:=16
const MAX_WAITING:=16*5*24
static func _integer(v:Variant,low:int=0,high:int=MAX_COUNT)->bool:
 return (v is int or v is float) and is_finite(float(v)) and float(v)==floorf(float(v)) and float(v)>=low and float(v)<=high
static func _number(v:Variant,low:float,high:float)->bool:
 return (v is int or v is float) and is_finite(float(v)) and float(v)>=low and float(v)<=high
static func _same_keys(row:Variant,keys:Array)->bool:
 return row is Dictionary and row.size()==keys.size() and row.has_all(keys)
static func _host(parsed:Dictionary)->String:
 return "" if parsed.carrier=="NOTEBOOK" else str(parsed.bindings[parsed.carrier])
static func _source(parsed:Dictionary,index:int)->String:
 var r:Dictionary=parsed.rules[index]
 if r.event=="TIMER":return "TIMER"
 return "LUNA" if r.source=="LUNA" else str(parsed.bindings[r.source])
static func _member(parsed:Dictionary,index:int,id:String,species:String)->bool:
 var targets:=Language.selector(parsed.rules[index].target,parsed.bindings)
 for alias in targets.get("aliases",[]):
  if parsed.bindings[alias]==id:return true
 for scope:String in targets.get("scopes",[]):
  if scope.get_slice("(",1).trim_suffix(")").to_lower()==species:return true
 return false
static func _available(raw:Dictionary)->Dictionary:
 if not raw.get("fauna") is Dictionary or not raw.get("pockets") is Dictionary or not raw.pockets.get("items") is Array:return {}
 var available:Dictionary={}
 for id in raw.fauna:
  if not id is String or not raw.fauna[id] is Dictionary or not raw.fauna[id].get("species") is String:return {}
  available[id]="fauna"
 for row in raw.pockets.items:
  if not row is Dictionary or not row.get("id") is String or available.has(row.id):return {}
  available[row.id]="carrier"
 return {"map":available}
static func _plan(value:Variant,raw:Dictionary)->Dictionary:
 if value is Dictionary and value.is_empty():return {"ok":true,"documents":{},"waiting":[],"installs":0,"runs":0,"dispatch":0,"unbound":REFERENCES.duplicate()}
 if not _same_keys(value,["installed","waiting","unbound","installs","runs","dispatch"]) or not value.installed is Dictionary or value.installed.size()>MAX_INSTALLED or not value.waiting is Array or value.waiting.size()>MAX_WAITING or not value.unbound is Array:return {}
 if not _integer(value.installs) or not _integer(value.runs) or not _integer(value.dispatch):return {}
 var refs:Array=[]
 for id in value.unbound:
  if not id is String or id not in REFERENCES or id in refs:return {}
  refs.append(id)
 var roster:=_available(raw)
 if roster.is_empty():return {}
 var available:Dictionary=roster.map;var docs:Dictionary={};var total:=0
 var keys:Array=value.installed.keys()
 for key in keys:
  if not key is String or not key.is_valid_int() or str(int(key))!=key or not _integer(int(key),1,int(value.installs)):return {}
 # The portable JSON writer sorts text keys (1,10,2). Runtime program IDs
 # are monotonic insertion order, which determines actual conflicting
 # actions on one event. Rebuild that order, not lexicographic file order.
 keys.sort_custom(func(a,b):return int(a)<int(b))
 for key in keys:
  var row:Variant=value.installed[key]
  if not _same_keys(row,["source","host","name","enabled","elapsed","executions","last"]) or not row.source is String or not row.host is String or not row.name is String or not row.enabled is bool or not row.elapsed is Array or not _integer(row.executions) or not row.last is String or not row.last in OUTCOMES:return {}
  var parsed:=Language.parse(row.source,available)
  if not parsed.ok or parsed.name!=row.name or _host(parsed)!=row.host or row.elapsed.size()!=parsed.rules.size():return {}
  var timers:Dictionary={}
  for i in parsed.rules.size():
   var rule:Dictionary=parsed.rules[i]
   if not _number(row.elapsed[i],0.,float(rule.period) if rule.event=="TIMER" else 0.):return {}
   if rule.event=="TIMER":timers[i]=float(row.elapsed[i])
  parsed.enabled=row.enabled;parsed.executions=int(row.executions);parsed.last=row.last;parsed.timers=timers
  docs[int(key)]=parsed;total+=int(row.executions)
 if total>int(value.runs):return {}
 var tickets:Dictionary={};var slots:Dictionary={};var waits:Array=[]
 for row in value.waiting:
  if not _same_keys(row,["key","row","id","source","passed","next","remaining","counted","dispatch","ticket_counted"]) or not row.key is String or not row.key.is_valid_int() or str(int(row.key))!=row.key or not docs.has(int(row.key)) or not row.id is String or not row.source is String or not row.passed is bool or not row.counted is bool or not row.ticket_counted is bool:return {}
  var doc:Dictionary=docs[int(row.key)]
  if not doc.enabled or not _integer(row.row,0,doc.rules.size()-1) or not _integer(row.dispatch,1,int(value.dispatch)) or not raw.fauna.has(row.id) or raw.fauna[row.id].get("stored",true)!=false:return {}
  var i:=int(row.row);var source:=_source(doc,i)
  if row.source!=source or (source not in ["TIMER","LUNA"] and raw.fauna.has(source) and raw.fauna[source].get("stored",true)!=false):return {}
  if not _member(doc,i,row.id,str(raw.fauna[row.id].species)):return {}
  var branch:=Language.expanded(doc.rules[i],row.passed)
  if not _integer(row.next,1,branch.size()-1):return {}
  var n:=int(row.next)
  if branch[n-1].op!="WAIT" or not _number(row.remaining,0.,float(branch[n-1].value)) or float(row.remaining)<=0. or (n==1 and row.counted) or (row.counted and not row.ticket_counted) or (row.ticket_counted and doc.executions<=0):return {}
  var ticket_id:=int(row.dispatch);var identity:Array=[row.key,i,source,row.ticket_counted]
  if tickets.has(ticket_id) and tickets[ticket_id]!=identity:return {}
  tickets[ticket_id]=identity
  var slot:Array=[row.key,i,row.id]
  if slots.has(slot):return {}
  slots[slot]=true;waits.append(row.duplicate(true))
 return {"ok":true,"documents":docs,"waiting":waits,"installs":int(value.installs),"runs":int(value.runs),"dispatch":int(value.dispatch),"unbound":refs}
static func valid(value:Variant,raw:Dictionary)->bool:return not _plan(value,raw).is_empty()
static func capture(runtime:Node,raw:Dictionary)->Dictionary:
 if not runtime.profile_quiet():return {}
 if not runtime.has_profile_state():return {"ok":true,"state":{}}
 var state:Dictionary={"installed":{},"waiting":[],"unbound":[],"installs":runtime.next_id-1,"runs":runtime.runs,"dispatch":runtime.dispatch_serial}
 for id in REFERENCES:
  if id not in runtime.panel.used_references:state.unbound.append(id)
 for id in runtime.programs:
  var doc:Dictionary=runtime.programs[id];var elapsed:Array=[]
  for alias in doc.subjects:
   var ref:Dictionary=doc.subjects[alias]
   var body:Node=runtime._item(ref.id) if ref.carrier else runtime.game.foxes.get(ref.id)
   if not is_instance_valid(body) or body.is_queued_for_deletion() or body.get_instance_id()!=ref.uid or ref.id!=doc.bindings[alias]:return {}
  for i in doc.rules.size():elapsed.append(float(doc.timers.get(i,0.)))
  state.installed[str(id)]={"source":doc.source,"host":_host(doc),"name":doc.name,"enabled":doc.enabled,"elapsed":elapsed,"executions":doc.executions,"last":doc.last}
 for wait in runtime.waiting.values():
  if not runtime._wait_live(wait):continue
  var doc:Dictionary=runtime.programs[wait.id];var source:=_source(doc,wait.index)
  if source in ["LUNA","TIMER"]:
   if wait.source!=source:return {}
  else:
   var origin:Node=runtime._body(doc,doc.rules[wait.index].source)
   if origin==null or wait.source!=origin.get_instance_id():return {}
  state.waiting.append({"key":str(wait.id),"row":wait.index,"id":wait.body.entity_id,"source":source,"passed":wait.passed,"next":wait.next,"remaining":wait.remaining,"counted":wait.counted,"dispatch":wait.ticket.get("serial",-1),"ticket_counted":wait.ticket.counted})
 return {"ok":true,"state":state} if valid(state,raw) else {}
static func restore_staging(runtime:Node,value:Variant,raw:Dictionary)->bool:
 var plan:=_plan(value,raw)
 if plan.is_empty() or not runtime.game.get_meta(&"profile_import_staging",false) or runtime.owns_pause or not runtime.programs.is_empty() or not runtime.waiting.is_empty():return false
 var docs:Dictionary={};var available:Dictionary={}
 for id in runtime.game.foxes:available[id]=runtime.game.foxes[id]
 for id in runtime.game.pockets.records:
  var body:Node=runtime._item(id)
  if body==null:return false
  available[id]=body
 for id in plan.documents:
  var saved:Dictionary=plan.documents[id];var doc:=Language.parse(saved.source,available)
  if not doc.ok or doc.bindings!=saved.bindings or doc.rules!=saved.rules:return false
  var subjects:Dictionary={}
  for alias in doc.bindings:
   var body:Node=available[doc.bindings[alias]]
   if not is_instance_valid(body) or body.is_queued_for_deletion():return false
   subjects[alias]={"id":doc.bindings[alias],"uid":body.get_instance_id(),"carrier":Language.carrier_value(body)}
  if not runtime.validate_actions(doc,available,subjects).is_empty():return false
  if doc.carrier!="NOTEBOOK":doc.carrier_icon=runtime.game.hud.hud.pocket_art(doc.bindings[doc.carrier])
  doc.subjects=subjects;doc.stage=runtime.game.world.stage.get_instance_id();doc.enabled=saved.enabled;doc.executions=saved.executions;doc.last=saved.last;doc.timers=saved.timers.duplicate(true)
  if subjects.size()==1:doc.id=subjects.values()[0].id
  docs[id]=doc
 var waiting:Dictionary={};var tickets:Dictionary={}
 for row in plan.waiting:
  var id:=int(row.key);var i:=int(row.row);var doc:Dictionary=docs[id];var body:Node=runtime.game.foxes.get(row.id)
  if not runtime.eligible(body) or body.entity_id!=row.id:return false
  var source:Variant=row.source
  if source not in ["LUNA","TIMER"]:
   var emitter:Node=runtime._body(doc,doc.rules[i].source)
   if emitter==null:return false
   source=emitter.get_instance_id()
  var serial:=int(row.dispatch)
  if not tickets.has(serial):tickets[serial]={"serial":serial,"counted":row.ticket_counted}
  waiting[runtime._wait_key(id,i,body)]={"id":id,"index":i,"body":body,"source":source,"ticket":tickets[serial],"passed":row.passed,"next":int(row.next),"remaining":float(row.remaining),"counted":row.counted}
 # Only now attach the fully staged notebook. The caller has already
 # restored every actual native identity in a disposable fresh world.
 runtime.programs=docs;runtime.waiting=waiting;runtime.next_id=plan.installs+1;runtime.runs=plan.runs;runtime.dispatch_serial=plan.dispatch
 runtime.panel.used_references.clear()
 for id in REFERENCES:
  if id not in plan.unbound:runtime.panel.used_references.append(id)
 runtime._select(0);runtime.panel.refresh_programs(docs,0)
 if runtime.has_profile_state():runtime.profile_seed_observers()
 return true
