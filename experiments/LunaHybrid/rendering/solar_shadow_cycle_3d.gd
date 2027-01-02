extends RefCounted
## Lighting direction is a pure projection of the canonical world minute.
## Artwork and daylight palette remain the existing Daylight3D contract.
## X is the east-west axis in Meadows; the camera looks along -Z.
## A bounded low-sun elevation avoids enormous dark streaks across the art.
const KEYS:=[
 [0.,Vector3(.32,.85,.40),.105,.075,.075,Color("#202d53")],
 [280.,Vector3(.32,.85,.40),.105,.075,.075,Color("#202d53")],
 [325.,Vector3(.12,.95,.28),.035,.090,.080,Color("#2b3650")],
 [360.,Vector3(-.84,.46,.24),.225,.076,.065,Color("#423722")],
 [420.,Vector3(-.70,.63,.30),.315,.065,.060,Color("#354125")],
 [540.,Vector3(-.52,.78,.43),.34,.060,.054,Color("#263b23")],
 [720.,Vector3(-.16,.96,.20),.34,.060,.054,Color("#263b23")],
 [900.,Vector3(.49,.81,.32),.34,.060,.054,Color("#263b23")],
 [1010.,Vector3(.63,.68,.38),.33,.063,.056,Color("#354125")],
 [1080.,Vector3(.79,.52,.30),.27,.070,.062,Color("#41392b")],
 [1140.,Vector3(.84,.46,.24),.22,.080,.070,Color("#423722")],
 [1200.,Vector3(.44,.84,.30),.035,.090,.080,Color("#2d3450")],
 [1320.,Vector3(.32,.85,.40),.105,.075,.075,Color("#202d53")],
 [1440.,Vector3(.32,.85,.40),.105,.075,.075,Color("#202d53")]]
const INTERIOR={"light":Vector3(-.16,.96,.20),"dark":.13,"blur":.085,"penumbra":.078,"ink":Color("#243650")}
const VOID={"light":Vector3(-.10,.99,.08),"dark":.09,"blur":.085,"penumbra":.072,"ink":Color("#514569")}
static func at_minute(minute:float,region:String="meadow")->Dictionary:
 if region=="void":return VOID.duplicate()
 if region=="lake":return INTERIOR.duplicate()
 var t:=fposmod(minute,1440.)
 for i in range(1,KEYS.size()):
  var a:Array=KEYS[i-1];var b:Array=KEYS[i]
  if t<=float(b[0]):
   var k:=smoothstep(0.,1.,inverse_lerp(float(a[0]),float(b[0]),t))
   var from:Vector3=a[1];var to:Vector3=b[1]
   var color:Color=a[5];var end:Color=b[5]
   return {"light":from.normalized().slerp(to.normalized(),k).normalized(),"dark":lerpf(a[2],b[2],k),"blur":lerpf(a[3],b[3],k),"penumbra":lerpf(a[4],b[4],k),"ink":color.lerp(end,k)}
 return INTERIOR.duplicate()
