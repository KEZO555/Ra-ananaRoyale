class_name Stage
extends Node3D
## What stands behind the menu: the player's team in a street of Raanana, filmed slowly, or the chosen weapon from close.
## Pages choose the shot; between two shots the camera glides.
const SPOTS := [[Vector2(330, 262), 1.2], [Vector2(420, 285), -1.2], [Vector2(300, 245), 1.6], [Vector2(520, 300), 1.7], [Vector2(-40, 20), .4], [Vector2(420, 285), 2.0]]
const STAND := [Vector3(0, 0, 0), Vector3(1.05, 0, -.75), Vector3(-1.0, 0, -.95), Vector3(-1.95, 0, -1.9)]      # beside the player: right, forward; the first is the player
const TURN := [.18, -.28, .42, .3]
var G: Game
var men: Array[Soldier] = []
var at := Vector3.ZERO
var yaw := 0.0            # where the team looks
var show_gun := Node3D.new()
var body := MeshInstance3D.new()
var mag := MeshInstance3D.new()
var k := ""
var t := 0.0
var from := Transform3D()
var ffov := 40.0
var mix_ := 1.0
var shot := ""
var att := CameraAttributesPractical.new()
var key_l := SpotLight3D.new()
var rim_l := SpotLight3D.new()

func setup(g: Game) -> void:
	G = g; visible = false; add_child(show_gun); show_gun.add_child(body); body.add_child(mag); place(5)
	for e in [[key_l, Color(1, .86, .68), 2.6], [rim_l, Color(.62, .78, 1), 6.0]]: var l: SpotLight3D = e[0]; l.light_color = e[1]; l.light_energy = e[2]; l.spot_range = 14; l.spot_angle = 38; l.spot_attenuation = .7; add_child(l)
	att.dof_blur_far_enabled = G.W.q != "low"; att.dof_blur_far_distance = 11; att.dof_blur_far_transition = 30; att.dof_blur_amount = .07
func place(i: int) -> void:
	var s: Array = SPOTS[i]; at = Vector3(s[0].x, Ter.H(s[0].x, s[0].y), s[0].y); yaw = s[1]
func off(v: Vector3) -> Vector3:      # right, up, forward of the team
	var p := at + Vector3(cos(yaw), 0, -sin(yaw)) * v.x + Vector3(-sin(yaw), 0, -cos(yaw)) * v.z; return Vector3(p.x, Ter.H(p.x, p.z) + v.y, p.z)

func team() -> void:
	var n := Config.squad + 1
	while men.size() < 4: var s := Soldier.new(); add_child(s); s.setup([2, 1, 3, 0][men.size()]); men.append(s)
	for i in 4: var s := men[i]; s.visible = i < n; s.position = off(STAND[i]); s.rotation.y = yaw + TURN[i]
	men[0].arm(Config.gun); for i in [1, 2, 3]: men[i].arm(["smg", "lmg", "dmr"][i - 1])
func weapon() -> void:
	if k == Config.gun: return
	k = Config.gun
	for e in [[body, "body"], [mag, "mag"]]:
		var m := Guns.mesh(k, e[1]); e[0].mesh = m; e[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m.get_surface_count(): e[0].set_surface_override_material(i, ViewModel.vmat(m.surface_get_material(i)))
	var b := body.mesh.get_aabb().merge(mag.mesh.get_aabb()); body.position = -b.get_center(); show_gun.scale = Vector3.ONE * minf(1.3, .74 / b.size.z)

func leave() -> void:
	if not visible: return
	visible = false; shot = ""; G.cam.attributes = null
## what: team, hero, gun, city
func view(what: String) -> void:
	if what == shot: return
	if shot == "" or what == "city" or shot == "city": mix_ = 1
	else: from = G.cam.transform; ffov = G.cam.fov; mix_ = 0
	shot = what; visible = true; team(); for s in men: if what == "gun": s.visible = false
	G.cam.attributes = att if what != "city" else null; show_gun.visible = what == "gun"

func update(dt: float) -> void:
	t += dt; mix_ = minf(1, mix_ + dt / 1.1); var c := G.cam; var f := 40.0; var a: Vector3; var b: Vector3; var u := t * .22
	match shot:
		"city": G.orbit += dt * .03; var e := G.eye0(); a = e + Vector3(cos(G.orbit) * 150, 58, sin(G.orbit) * 150); b = e + Vector3(0, 6, 0); f = 55
		"hero": a = off(Vector3(.4 + sin(u) * .1, .55 + sin(u * .7) * .04, 2.5)); b = off(Vector3(-.62, 1.42, 0)); f = 44
		_: a = off(Vector3(.1 + sin(u) * .16, 1.28 + sin(u * .73) * .05, 4.3 + cos(u * .6) * .12)); b = off(Vector3(-1.05, 1.2, 0)); f = 40
	var T := Transform3D(Basis(), a).looking_at(b); var h := mix_ * mix_ * (3 - 2 * mix_)
	if mix_ < 1: T = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(T.basis.get_rotation_quaternion(), h)), from.origin.lerp(T.origin, h)); f = lerpf(ffov, f, h)
	c.transform = T; c.fov = f; G.fov = f
	for i in men.size(): if men[i].visible: men[i].pose(dt, 0, 0, false, false, 0)
	key_l.look_at_from_position(off(Vector3(-2.6, 3.0, 3.6)), off(Vector3(0, 1.2, 0))); rim_l.look_at_from_position(off(Vector3(2.4, 3.2, -3.4)), off(Vector3(0, 1.3, 0)))
	if shot == "gun": weapon(); show_gun.global_transform = c.global_transform * Transform3D(Basis.from_euler(Vector3(.12, t * .5, 0)).scaled(show_gun.scale), Vector3(-.42, .02, -1.5))
