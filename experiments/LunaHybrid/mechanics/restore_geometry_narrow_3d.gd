extends RefCounted
## Conservative exact narrow phase for the only mixed shape pair covered here.
## Capsule is a closed line segment swept by a sphere; transform it into the
## orthonormal box frame, minimize the piecewise quadratic squared distance
## from that segment to the axis-aligned box. No sampling or envelope guess.
const CONTACT_MARGIN:=.002
static func _point_box_distance_sq(p:Vector3,half:Vector3)->float:
 var gap:=Vector3(maxf(absf(p.x)-half.x,0.),maxf(absf(p.y)-half.y,0.),maxf(absf(p.z)-half.z,0.))
 return gap.length_squared()

static func segment_box_distance_sq(a:Vector3,b:Vector3,half:Vector3)->float:
 var d:=b-a
 var cuts:Array[float]=[0.,1.]
 for axis in 3:
  if absf(d[axis])<1.e-9:continue
  for sign_axis in [-1.,1.]:
   var t:float=(float(sign_axis)*half[axis]-a[axis])/d[axis]
   if t>0. and t<1.:cuts.append(t)
 cuts.sort()
 var best:=minf(_point_box_distance_sq(a,half),_point_box_distance_sq(b,half))
 for i in cuts.size()-1:
  var left:float=cuts[i];var right:float=cuts[i+1]
  if right-left<1.e-9:continue
  var mid:=a+d*((left+right)*.5)
  var aa:=0.;var bb:=0.
  for axis in 3:
   var edge:float
   if mid[axis]<-half[axis]:edge=-half[axis]
   elif mid[axis]>half[axis]:edge=half[axis]
   else:continue
   aa+=d[axis]*d[axis];bb+=d[axis]*(a[axis]-edge)
  var optimum:=clampf(-bb/aa,left,right) if aa>1.e-12 else left
  best=minf(best,_point_box_distance_sq(a+d*optimum,half))
 return best

static func capsule_box_disjoint(capsule:CapsuleShape3D,capsule_pose:Transform3D,box:BoxShape3D,box_pose:Transform3D)->bool:
 # Restored rigid poses are orthonormal. Refuse to infer nonintersection
 # for unexpected scale/skew, invalid dimensions or nonfinite math.
 if not capsule_pose.is_finite() or not box_pose.is_finite() or not box.size.is_finite():return false
 if not capsule_pose.basis.is_conformal() or not box_pose.basis.is_conformal():return false
 if not capsule_pose.basis.get_scale().is_equal_approx(Vector3.ONE) or not box_pose.basis.get_scale().is_equal_approx(Vector3.ONE):return false
 if capsule.radius<=0. or capsule.height<2.*capsule.radius or box.size.min_axis_index()<0 or minf(box.size.x,minf(box.size.y,box.size.z))<=0.:return false
 var segment_half:=maxf(0.,capsule.height*.5-capsule.radius)
 var local:=box_pose.affine_inverse()*capsule_pose
 var a:=local*Vector3(0.,-segment_half,0.);var b:=local*Vector3(0.,segment_half,0.)
 var distance_sq:=segment_box_distance_sq(a,b,box.size*.5)
 var threshold:=capsule.radius+CONTACT_MARGIN
 return is_finite(distance_sq) and distance_sq>threshold*threshold

static func disjoint(a:Shape3D,a_pose:Transform3D,b:Shape3D,b_pose:Transform3D)->bool:
 if a is CapsuleShape3D and b is BoxShape3D:return capsule_box_disjoint(a,a_pose,b,b_pose)
 if a is BoxShape3D and b is CapsuleShape3D:return capsule_box_disjoint(b,b_pose,a,a_pose)
 return false
