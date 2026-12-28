class_name Person
extends RefCounted
## What the player and the bots have in common.
var name := ""
var is_p := false
var pos := Vector3()
var vel := Vector3()
var yaw := 0.0
var pitch := 0.0
var hp := 100.0
var armor := 0.0
var alive := true
var kills := 0
var mode := ""          # plane, fall, chute, drop, car, zip; empty: on foot
var crouch := false
var loud := -9.0        # when the last shot was heard
var last_hit := -9.0
var by: Person
var tgt: Person
var seen := 0.0
var react := 0.0
var team := 0           # 0: alone
var down := false       # badly wounded: lies there until a friend helps or time runs out
var downer: Person      # who did it
var help := 0.0         # how far the help has come, 0 to 1
var aid_t := -9.0
var spot_t := -9.0      # when one of the player's side saw this one
var zip := {}           # on a cable between two roofs
var safe := 0.0         # until when bots leave a friend who plays along alone, after the landing
var blind := 0.0        # until when a flash blinds
func eye() -> Vector3: return pos + Vector3(0, .55 if down else 1.05 if crouch else 1.6, 0)
func friend(o: Person) -> bool: return o == self or (team > 0 and o.team == team)
func up() -> bool: return alive and not down
static func turn(a: float, b: float) -> float: return wrapf(b - a, -PI, PI)
