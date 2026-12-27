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
var mode := ""          # plane, fall, chute, drop; empty: on foot
var crouch := false
var loud := -9.0        # when the last shot was heard
var last_hit := -9.0
var by: Person
var tgt: Person
var seen := 0.0
var react := 0.0
func eye() -> Vector3: return pos + Vector3(0, 1.05 if crouch else 1.6, 0)
static func turn(a: float, b: float) -> float: return wrapf(b - a, -PI, PI)
