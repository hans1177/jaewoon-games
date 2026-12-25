class_name PortVisualGrowth
extends RefCounted
## Presentation only, based on original PortBuildings HarborGrowth cargo/signals
## and StreetGrowth plazaLamps. Existing quay, berth, buildings and trade stay.
const CARGO := [2,4,6,8,10]
# No regular streetlamp row at the 1517 start; local door/watch lights are separate.
const LAMPS := [0,0,0,0,0]
const SIGNALS := [0,1,2,3,4]
static func plan(level: int) -> Dictionary:
	var i := clampi(level,1,5)-1
	return {"cargo": CARGO[i], "lamps": LAMPS[i], "buoys": maxi(2,SIGNALS[i])}
static func lamp_offset(i:int,count:int)->Vector3:
	return Vector3(lerpf(-90.0,90.0,float(i)/maxi(1,count-1)),0,10)
static func cargo_offset(i:int)->Vector3:
	return Vector3(-40.0+i*5.5,0,3)
static func buoy_offset(i:int)->Vector3:
	return [Vector3(-30,0,74),Vector3(40,0,74),Vector3(-66,0,74),Vector3(76,0,74)][i]
