extends RefCounted
## Original F6 directed scenes, supported native adapters only.
const CAMERA:="camera"
const HOURGLASS:="hourglass"
const PRISM:="prism"
const IDS:Array[String]=[CAMERA,HOURGLASS,PRISM]
const PRISM_REST:=Vector2(.50,.52)
const PRISM_TWITCH:=Vector2(.009,.012)
const PRISM_PULSE:=.5
const PRISM_DIRECTIONS:Array[Vector2]=[Vector2.LEFT,Vector2(1.,-.6),Vector2(.25,1.)]
const PRISM_BEATS:Array[float]=[0.,1.,.55,0.,-.35,.4,.18,0.]
const DURATION:=60.
const CAPACITY:=24
const RETRY:=.22
const HOURGLASS_PHASES:Array[Dictionary]=[
 {"rate":.18,"delay":.72,"minute":-1.},
 {"rate":7.,"delay":.38,"minute":400.},
 {"rate":7.,"delay":.38,"minute":785.},
 {"rate":7.,"delay":.38,"minute":1120.},
 {"rate":7.,"delay":.38,"minute":60.},
 {"rate":.18,"delay":.72,"minute":-1.}]
static func supported(id:String)->bool:return id in IDS
static func real_phase_clock(id:String)->bool:return id==HOURGLASS
static func allows_airborne_ground(id:String)->bool:return id in [CAMERA,HOURGLASS]
