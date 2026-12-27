class_name Soldier
extends Node3D
## One soldier: mixes walking and running, holds the weapon with both hands, falls.
const SHADE := [Color(1, 1, 1), Color(.78, .8, .56), Color(1, .9, .72), Color(.6, .66, .72)]
static var mats := {}
var body := Node3D.new()
var rig: Rig
var sk: Skeleton3D
var gun := MeshInstance3D.new()
var mag := MeshInstance3D.new()
var chute := MeshInstance3D.new()
var k := "rifle"
var dead := 0.0
var fd := 1.0
var ai := 0.0
var cr := 0.0
var ly := 0.0
var ft := 0.0
var kick := 0.0
var fr := 0
var time := {}
var low := false

func setup(i: int) -> void:
	var t := i % 4; sk = load("res://models/troop%d.scn" % t).instantiate(); add_child(body); body.add_child(sk); sk.rotation.y = PI; sk.scale = Vector3.ONE * (0.97 + ((i * 37) % 7) * 0.01)
	var m: MeshInstance3D = sk.get_node("Mesh"); m.custom_aabb = AABB(Vector3(-1.3, -.6, -1.3), Vector3(2.6, 3, 2.6)); var c := (i * 5 + (i >> 2)) % 4; var parts: Array = sk.get_meta("parts")
	for j in parts.size():
		var key := "%d_%s_%d" % [t, parts[j], c]
		if not mats.has(key):
			var a: StandardMaterial3D = load("res://materials/troop%d_%s.tres" % [t, parts[j]])
			if parts[j] != "head": a = a.duplicate(); a.albedo_color = SHADE[c].linear_to_srgb()
			mats[key] = a
		m.set_surface_override_material(j, mats[key])
	rig = Rig.new(sk); rig.curl("R", 0.95, true); rig.curl("L", 0.8)
	for q in Rig.Q: time[q] = randf() * 5
	add_child(gun); gun.add_child(mag); chute.mesh = load("res://models/chute.res"); chute.position.y = 3.1; chute.visible = false; add_child(chute); arm("rifle")

func arm(g: String) -> void: k = g; gun.mesh = Guns.mesh(g, "body"); mag.mesh = Guns.mesh(g, "mag")

static func damp(a: float, b: float, r: float, dt: float) -> float: return lerpf(a, b, 1 - exp(-r * dt))

## rel: direction of movement against the direction of the face
func pose(dt: float, speed: float, rel := 0.0, crouch := false, aiming := false, pitch := 0.0, fly := false, reload := 0.0, dist := 0.0) -> void:
	ft += dt
	if dist > 45:
		fr += 1
		if fr % (4 if dist > 110 else 2): return
	dt = ft; ft = 0
	if dead > 0:
		if dead >= 1: return
		dead = minf(1, dead + dt * 1.9); var e := 1 - pow(1 - dead, 2.4); body.rotation = Vector3(fd * e * 1.5, 0, 0.18 * e); body.position.y = 0.1 * e; gun.visible = false
		if dead > 0.12: for q in [["L Calf", .045], ["R Calf", .02], ["L Forearm", .05], ["R UpperArm", .035], ["Spine1", .012]]: var b: int = rig.id[q[0]]; sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(Vector3(0, 0, 1), -q[1] * dt * 60 * (1 - dead)))
		return
	cr = damp(cr, 1.0 if crouch else 0.0, 9, dt); var mv := clampf(speed / 1.2, 0, 1); var run := clampf((speed - 2) / 1.6, 0, 1); var fast := clampf(speed - 4.6, 0, 1); ai = damp(ai, 1.0 if aiming else 0.0, 9, dt)
	var dir := 1.0; var r := rel if speed > 0.5 else 0.0
	if absf(r) > 1.9: r = wrapf(r + PI, -PI, PI); dir = -1
	ly = damp(ly, clampf(r, -1.1, 1.1), 8, dt)
	var w := [(1 - mv) * (1 - cr), mv * (1 - run) * (1 - cr * .45), mv * run * (1 - fast) * (1 - cr * .45), mv * fast, cr * (1 - mv * .55)]
	if fly: w = [1.0, 0.0, 0.0, 0.0, 0.0]
	var sp := [1.0, dir * speed / 1.45, dir * speed / 3.7, dir * speed / 5.4, 1.0]; mix(dt, w, sp)
	body.rotation.y = ly; var inv := (global_transform.basis.orthonormalized() * Basis(Vector3.UP, ly + PI)).transposed(); var y := rotation.y; var F := Vector3(-sin(y), 0, -cos(y)); var R := Vector3(cos(y), 0, -sin(y)); var id := rig.id
	if not fly:
		rig.turn(id["Spine1"], Quaternion(Vector3.UP, -ly * .95)); rig.turn(id["Spine2"], Quaternion((inv * R).normalized(), pitch * .45 * ai - .1 * run))
	var T := sk.global_transform; var I := T.affine_inverse(); var neck := T * rig.at(id["Neck"])
	if fly:
		gun.visible = false
		for s in [-1.0, 1.0]: rig.ik("L" if s < 0 else "R", I * (neck + R * s * .3 + Vector3(0, .5, 0) + F * .06), inv * (R * s - F * .3))
		return
	body.position.y = 0; body.rotation.x = 0
	if low:      # wounded: bent over on the ground, one hand on the body
		gun.visible = false; body.rotation.x = -.62; body.position.y = -.12
		rig.ik("L", I * (neck + Vector3(0, -.5, 0) + F * .2 - R * .05), inv * (R * -.7 - Vector3(0, .6, 0))); rig.ik("R", I * (neck + Vector3(0, -.62, 0) + F * .42 + R * .22), inv * (R * .8 - Vector3(0, .3, 0))); return
	gun.visible = true; var pis := k == "pistol"; var p := pitch * ai; var ru := sin(clampf(reload, 0, 1) * PI) if reload > 0 else 0.0; kick = damp(kick, 0, 16, dt)
	var off := neck + R * lerpf(.03, .05 if pis else .135, ai) + Vector3(0, lerpf(-.33, .1 if pis else 0.0, ai) + sin(p) * .12, 0) + F * (lerpf(.27, .47 if pis else .25, ai) - kick * .05)
	gun.position = global_transform.affine_inverse() * off; gun.basis = Basis.from_euler(Vector3(lerpf(-.38, p, ai) - ru * .25, lerpf(.62, 0, ai) + ru * .2, ru * .35)); var g := gun.global_transform; var gb := inv * g.basis
	rig.ik("R", I * (g * Vector3(.028, -.02 if pis else -.05, .09)), inv * (R * .75 - Vector3(0, .8, 0) - F * .25)); rig.orient("R", gb * Vector3(-.1, -.12, -1), gb * Vector3(0, 1, -.15)); var l := Guns.left(k)
	if pis: rig.ik("L", I * (g * Vector3(-.035, -.07, .06)), inv * (R * -.7 - Vector3(0, .8, 0))); rig.orient("L", gb * Vector3(.45, 0, -1), gb * Vector3(0, 1, 0))
	else: rig.ik("L", I * (g * (l + Vector3(-.035 - ru * .04, -.055 - ru * .1, .075 + ru * .14))), inv * (R * -.55 - Vector3(0, 1, 0))); rig.orient("L", gb * Vector3(.3, .28, -1), gb * Vector3(-1, .35, 0))
	if ai > .01: rig.turn(id["Head"], Quaternion((inv * R).normalized(), p * .4))

func mix(dt: float, w: Array, sp: Array) -> void:
	var sum := 0.0; var hip := 0.0; var res: Array[Quaternion] = []; var bones: PackedInt32Array
	for i in 5:
		var c: Dictionary = Rig.clips[Rig.Q[i]]; var t: float = time[Rig.Q[i]] + dt * sp[i]; time[Rig.Q[i]] = t
		if w[i] < .01: continue
		var f := fposmod(t * 30, c.n); var a := int(f); var u := f - a; var A: Array[Quaternion] = c.frames[a]; var B: Array[Quaternion] = c.frames[(a + 1) % c.n]
		hip += w[i] * lerpf(c.hip[a], c.hip[(a + 1) % c.n], u); sum += w[i]
		if res.is_empty(): bones = c.bones; for j in A.size(): res.append(A[j].slerp(B[j], u))
		else: var q: float = w[i] / sum; for j in mini(A.size(), res.size()): res[j] = res[j].slerp(A[j].slerp(B[j], u), q)
	for j in bones.size(): sk.set_bone_pose_rotation(bones[j], res[j])
	sk.set_bone_pose_position(rig.id["Bip01"] if rig.id.has("Bip01") else 0, Vector3(0, hip / sum, 0))

## what a bullet can meet: [place, radius, head, factor]
func hits() -> Array:
	var o := []; var T := sk.global_transform; var id := rig.id
	var a := func(b: String, r: float, h: bool, m: float, u := 0.0): o.append([T * rig.at(id[b]) + Vector3(0, u, 0), r, h, m])
	a.call("Head", .135, true, 2.0, .08); a.call("Spine2", .215, false, 1.0, .04); a.call("Spine1", .205, false, 1.0); a.call("Spine", .19, false, 1.0, -.06)
	for s in ["L", "R"]:
		a.call(s + " Calf", .12, false, .75); a.call(s + " Foot", .1, false, .75, .05); a.call(s + " Forearm", .075, false, .75); o.append([(T * rig.at(id[s + " Thigh"])).lerp(T * rig.at(id[s + " Calf"]), .45), .13, false, .8])
	return o
func rise() -> void: dead = 0; body.rotation = Vector3.ZERO; body.position = Vector3.ZERO; gun.visible = true; visible = true
func die(front: bool) -> void: dead = .001; fd = 1.0 if front else -1.0
