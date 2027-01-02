extends RefCounted
## Original F6 directed scenes, supported native adapters only.
const CAMERA:="camera"
const HOURGLASS:="hourglass"
const IDS:Array[String]=[CAMERA,HOURGLASS]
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
static func allows_airborne_ground(id:String)->bool:return id in IDS
