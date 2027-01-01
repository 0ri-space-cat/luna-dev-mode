extends "res://qa/time_forward_core_3d.gd"
var out:=""
var ix:=0
func capture(n:int):
 for i in n:
  if DisplayServer.get_name()=="headless":await frames(1);continue
  await RenderingServer.frame_post_draw
  assert(root.get_texture().get_image().save_jpg(out.path_join("%04d.jpg"%ix),.95)==OK)
  ix+=1
  await process_frame
func run():
 hz=30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);out=OS.get_environment("NAP_REEL");await _fresh()
 DirAccess.make_dir_recursive_absolute(out)
 await _move_fixture(Stage.ground_point(Vector2(640,455)))
 g.select_tool("time-button");tap(KEY_2);await frames(hz);await _quiet()
 var n:RefCounted=g.luna_nap;var hero:CharacterBody3D=w.player;var hero_rid:RID=hero.get_rid()
 await capture(12)
 assert(n.begin(5.))
 var phases:Array[float]=[.12,.28,.40,.48,.56,.64,.76,.88,.99]
 var passed:=0
 for i in ceili(hz*(n.FALL+.2)):
  await capture(1)
  if passed>=phases.size() or n.amount<phases[passed]:continue
  var rig:Skeleton3D=w.girl.rig
  var p:Vector3=rig.get_bone_global_pose(w.girl.joints.Pelvis).origin
  var wrist:Vector3=rig.get_bone_global_pose(w.girl.joints.WristL).origin
  var shoulder:Vector3=rig.get_bone_global_pose(w.girl.joints.ShoulderL).origin
  var floor_y:float=w.girl.knockdown_contact_y()
  var minima:Dictionary={}
  var lowest_hat:Dictionary={};var lowest_hat_y:=INF;var lowest_hat_point:=Vector3.ZERO
  for sample:Dictionary in w.girl.down_contact_samples:
   if not sample.mesh.is_visible_in_tree():continue
   var pt:=Vector3.ZERO
   for weight:Dictionary in sample.points:pt+=(rig.get_bone_global_pose(weight.bone)*Vector3(weight.point))*float(weight.weight)
   var label:String=sample.mesh.name
   minima[label]=minf(minima.get(label,INF),pt.y)
   if label=="hat" and pt.y<lowest_hat_y:
    lowest_hat_y=pt.y;lowest_hat=sample;lowest_hat_point=pt
  var labels:=minima.keys();labels.sort_custom(func(a,b):return minima[a]<minima[b])
  var lower:Array=[]
  for j in mini(4,labels.size()):lower.append([labels[j],minima[labels[j]]])
  print("FLOOR PARTS ",lower)
  if n.amount>.8:
   var parts:Array=[]
   for weight:Dictionary in lowest_hat.points:parts.append([rig.get_bone_name(weight.bone),weight.point,weight.weight])
   print("HAT MIN ",lowest_hat_point," ",parts)
  print("NAP PHASE ",n.amount," pelvis ",p," wrist ",wrist," shoulder ",shoulder," floor ",floor_y," eyelid ",w.girl.nap_eye_amount)
  assert(floor_y>-.065 and floor_y<.12)
  if n.amount>=.46 and n.amount<.70:
   assert(p.y<.34 and wrist.y<.125 and minima.get("OpenPalmL",INF)<.025,"supporting palm must genuinely touch the ground")
  if n.amount>.99:
   assert(p.y<.55 and minima.get("locks",INF)<.09 and minima.get("armL",INF)<.10,"resting body should not balance only on rigid hat")
  passed+=1
 assert(passed==phases.size())
 assert(n.asleep() and n.amount>.99 and hero.get_rid()==hero_rid)
 await capture(22)
 tap(KEY_SPACE);await capture(ceili(hz*(n.RISE+.35)))
 assert(not n.active() and hero.get_rid()==hero_rid)
 print("PASS real same-body fall asleep, hold, wake at gameplay scale")
 quit()
