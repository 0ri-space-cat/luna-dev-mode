extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node
func _initialize():call_deferred("test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func test():
 var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 var g:Node=w.gameplay;var r:Node=g.script_recovery
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false)
 var good:=0;var refused:=false
 for y in range(235,585,42):
  for x in range(290,1120,46):
   var at:=Stage.ground_point(Vector2(x,y))
   if not w.stage.is_walkable(at) or w.stage.in_water(at):continue
   var former:int=r.population_count()
   var b:RigidBody3D=g.spawn_fox(at,{"size":.55,"ai_enabled":false})
   if is_instance_valid(b):good+=1;assert(r.population_count()==former+1)
   elif r.pending:refused=true;break
  if refused:break
 assert(refused and good>=40 and r.population_count()==r.POPULATION_LIMIT,str([good,r.population_count(),r.history]))
 await process_frame
 assert(paused and r.active and r.history.back().source=="POPULATION" and r.history.back().cost==r.POPULATION_LIMIT+1)
 assert(r.report.visible and r.report.lines[2]=="LIVE POPULATION: 49 / 48" and r.report.lines[3]=="UNCOMMITTED SPAWN DISCARDED")
 var ids:Array=g.foxes.keys().duplicate()
 await create_timer(r.remaining+.2,true).timeout;await process_frame
 assert(not paused and not r.report.visible and g.foxes.keys()==ids and r.population_count()==48)
 var snap:Dictionary=r.snapshot();assert(r.restore(snap) and r.history.back().source=="POPULATION")
 print("PASS real population overload from ",good," actual physical new bodies, rejected next spawn, authentic report, true recovery retains every identity ",hz);quit()
