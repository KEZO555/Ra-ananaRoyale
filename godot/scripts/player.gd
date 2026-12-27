class_name Player
extends Person
var eye_h := 1.66
var slots: Array = [null, null, null]
var cur := 0
var res := {}
var money := 0
var meds := 0
var plates := 0
var nades := 0
var smokes := 0
var flashes := 0
var scans := 0
var thr := "nade"         # what G throws
var cut_ := 0.0
var slide := 0.0
var climb: Dictionary = {}
var cool := 0.0
var rl := 0.0
var use := 0.0
var use_t := 1.0
var use_k := ""
var shake := 0.0
var hurt := 0.0
var bloom := 0.0
var jp := false
var ride: Dictionary = {}
var lock_run := false
var auto := false
var on := true
var lift := 0.0
var rp := 0.0
var ry := 0.0
var still := 0.0
var sh_t := -9.0
var dir := 0.0
var dir_t := 0.0
var hm_t := 0.0
var hm_c := Color.WHITE
var place := 0
var saves := 0            # friends helped up
func _init() -> void: is_p = true; name = "אתה"
func eye() -> Vector3: return pos + Vector3(0, eye_h, 0)
func slot() -> Dictionary: return slots[cur]
