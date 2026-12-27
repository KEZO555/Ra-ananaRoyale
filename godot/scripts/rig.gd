class_name Rig
## Moving the bones of one skeleton: reaching with the arms, turning hands onto a weapon.
var sk: Skeleton3D
var id := {}
var up := {}
const Q := ["idle", "walk", "run", "fast", "crouch"]
static var clips := {}

static func load_clips(s: Skeleton3D) -> void:
	if not clips.is_empty(): return
	var lib: AnimationLibrary = load("res://models/moves.res")
	for k in Q:
		var a := lib.get_animation(k); var n := int(a.length * 30); var bones := PackedInt32Array(); var frames := []; var hip := PackedFloat32Array(); var tr := []
		for t in a.get_track_count():
			var b := s.find_bone(a.track_get_path(t).get_concatenated_subnames())
			if b < 0: continue
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D: bones.append(b); tr.append(t)
			else: for f in n: hip.append(a.position_track_interpolate(t, f / 30.0).y)
		for f in n:
			var l: Array[Quaternion] = []
			for t in tr: l.append(a.rotation_track_interpolate(t, f / 30.0))
			frames.append(l)
		clips[k] = {n = n, bones = bones, frames = frames, hip = hip}

func _init(s: Skeleton3D) -> void:
	sk = s; load_clips(s)
	for i in s.get_bone_count(): var n := s.get_bone_name(i).trim_prefix("Bip01 "); id[n] = i
	for c in ["L", "R"]: up[c] = {u = id[c + " UpperArm"], f = id[c + " Forearm"], h = id[c + " Hand"], i = id[c + " Finger1"], m = id[c + " Finger2"], p = id.get(c + " Finger4", id[c + " Finger3"])}

func at(b: int) -> Vector3: return sk.get_bone_global_pose(b).origin
func turn(b: int, q: Quaternion) -> void:
	var g := sk.get_bone_global_pose(b).basis; var p := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis
	sk.set_bone_pose_rotation(b, (p.inverse() * (Basis(q) * g)).get_rotation_quaternion())
func aim(b: int, child: int, to: Vector3) -> void:
	var a := at(b); turn(b, Quaternion((at(child) - a).normalized(), (to - a).normalized()))
func ik(s: String, to: Vector3, pole: Vector3) -> void:
	var A: Dictionary = up[s]; var u := at(A.u); var e := at(A.f); var a := e.distance_to(u); var b := at(A.h).distance_to(e); var v := to - u; var d := clampf(v.length(), absf(a - b) + 0.01, a + b - 0.002); v = v.normalized()
	var c := clampf((a * a + d * d - b * b) / (2 * a * d), -1, 1); var p := (pole - v * pole.dot(v)).normalized()
	aim(A.u, A.f, u + v * a * c + p * a * sqrt(1 - c * c)); aim(A.f, A.h, u + v * d)
static func frame(f: Vector3, k: Vector3) -> Basis: var x := f.normalized(); var y := (k - x * k.dot(x)).normalized(); return Basis(x, y, x.cross(y))
func orient(s: String, f: Vector3, k: Vector3) -> void:
	var A: Dictionary = up[s]; turn(A.h, (frame(f, k) * frame(at(A.m) - at(A.h), at(A.i) - at(A.p)).transposed()).get_rotation_quaternion())
func curl(s: String, amt: float, trigger := false) -> void:
	for i in range(1, 5):
		for j in ["", "1", "2"]:
			var b: int = id.get("%s Finger%d%s" % [s, i, j], -1)
			if b >= 0: sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(Vector3(0, 0, 1), (0.55 if s == "R" and i == 1 and trigger else 1.0) * amt * (1.0 if j != "" else 0.8)))
	var t: int = id.get(s + " Finger01", -1)
	if t >= 0: sk.set_bone_pose_rotation(t, sk.get_bone_pose_rotation(t) * Quaternion(Vector3(0, 0, 1), amt * 0.3))
## Camera only: when the weapon is further than the arm can reach, the shoulder (not seen) comes along
var rest := {}
func reach(s: String, to: Vector3) -> void:
	var b: int = up[s].u
	if not rest.has(s): rest[s] = sk.get_bone_pose_position(b)
	sk.set_bone_pose_position(b, rest[s]); var h := at(b); var L := at(up[s].f).distance_to(h) + at(up[s].h).distance_to(at(up[s].f)); var g := to - h; var d := g.length()
	if d > L * 0.94: sk.set_bone_pose_position(b, sk.get_bone_global_pose(sk.get_bone_parent(b)).affine_inverse() * (h + g / d * (d - L * 0.94)))
