class_name ViewModel
extends Node3D
## The weapon and the arms the player sees.
var g := Node3D.new()
var body := MeshInstance3D.new()
var mag := MeshInstance3D.new()
var supp := MeshInstance3D.new()
var grip := MeshInstance3D.new()
var red := MeshInstance3D.new()
var fl := MeshInstance3D.new()
var arms: Skeleton3D
var rig: Rig
var k := "pistol"
var ads := 0.0
var kick := 0.0
var kr := 0.0
var sw := Vector2()
var bob := 0.0
var draw := 0.0
var sprint := 0.0
var fl_t := 0.0
var clock := 0.0
var has := {}
var lh := Vector3()
var knife := MeshInstance3D.new()
var cut_ := 0.0
static var vmats := {}

func _init() -> void:
	add_child(g)
	for m in [body, mag, supp, grip, red, fl]: g.add_child(m); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(supp, load("res://models/x_supp.res")); put(grip, load("res://models/x_grip.res"))
	var s := SphereMesh.new(); s.radius = .0011; s.height = .0022; red.mesh = s; var r := StandardMaterial3D.new(); r.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; r.albedo_color = Color(1, .16, .09); r.use_z_clip_scale = true; r.z_clip_scale = .1; red.material_override = r
	var st := SurfaceTool.new()
	for e in [[Vector2(.26, .26), Basis()], [Vector2(.13, .34), Basis(Vector3.RIGHT, PI / 2)], [Vector2(.13, .34), Basis(Vector3.BACK, PI / 2) * Basis(Vector3.RIGHT, PI / 2)]]:
		var q := QuadMesh.new(); q.size = e[0]; st.append_from(q, 0, Transform3D(e[1], Vector3(0, 0, 0 if e[0].x > .2 else -.1)))
	fl.mesh = st.commit(); var f := StandardMaterial3D.new(); f.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; f.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; f.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; f.albedo_texture = load("res://assets/pics/flash.webp"); f.albedo_color = Color(3, 2.4, 1.5); f.cull_mode = BaseMaterial3D.CULL_DISABLED; f.use_z_clip_scale = true; f.z_clip_scale = .1; fl.material_override = f; fl.visible = false
	g.add_child(knife); knife.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; put(knife, Gear.mesh("knife")); knife.visible = false
	arms = load("res://models/troop0.scn").instantiate(); add_child(arms); arms.rotation.y = PI; arms.position = Vector3(0, -1.66, .04); var m: MeshInstance3D = arms.get_node("Mesh"); m.mesh = load("res://models/arms.res"); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	for e in [body, mag, supp, grip, red, fl, knife, m]: e.layers = 2      # the light on the weapon does not fall on the weapon itself
	rig = Rig.new(arms); rig.curl("R", .95, true); rig.curl("L", .8)

func put(e: MeshInstance3D, m: Mesh) -> void:
	e.mesh = m
	for i in m.get_surface_count(): e.set_surface_override_material(i, vmat(m.surface_get_material(i)))
## the same material for something held close to the eye
static func vmat(a: Material) -> Material:
	if not vmats.has(a):
		if a is StandardMaterial3D: var b: StandardMaterial3D = a.duplicate(); b.use_z_clip_scale = true; b.z_clip_scale = .1; vmats[a] = b
		else: var b := ShaderMaterial.new(); b.shader = load("res://shaders/gun_view.gdshader"); vmats[a] = b
	return vmats[a]

## the colour the player has chosen for all weapons
static func paint() -> void:
	var s: Array = Profile.SKINS[Profile.d.skin]
	for m in vmats.values():
		if m is StandardMaterial3D: m.albedo_color = Color.WHITE.lerp(Color(s[2].r * 1.7 + .12, s[2].g * 1.7 + .12, s[2].b * 1.7 + .12), s[4]); continue
		m.set_shader_parameter("paint", Color(s[2], s[4])); m.set_shader_parameter("paint2", s[3])
func arm(s: Dictionary) -> void:
	paint.call_deferred()
	k = s.k; var x: Dictionary = s.x; has = x; var i := Guns.info(k); put(body, Guns.mesh(k, "body")); put(mag, Guns.mesh(k, "mag")); supp.visible = x.has("supp"); grip.visible = x.has("grip"); mag.scale = Vector3(1, 1.3 if x.has("mag") else 1.0, 1.12 if x.has("mag") and k != "lmg" else 1.0)
	lh = Guns.left(k); var my := .04 if k == "pistol" else .044 if k == "sniper" else .036; supp.position = Vector3(0, my, i.mz - .06); grip.position = Vector3(0, 0.0 if k == "smg" else .008, lh.z + (.02 if k == "smg" else -.04)); fl.position = Vector3(0, .036, i.mz - .03)
	red.visible = k in ["rifle", "smg", "lmg", "dmr"]; red.position = Vector3(0, Guns.GUNS[k].sight, -.08 if k == "smg" else -.1 if k == "dmr" else -.09); draw = 1

func fire(p: float) -> void: kick = minf(1.6, kick + p); kr = randf() - .5; fl.visible = not supp.visible; fl.rotation.z = randf() * 6; fl.scale = Vector3.ONE * (.75 + randf() * .6); fl_t = .035

func stab() -> void: cut_ = .5
func update(dt: float, hide_it: bool, aiming := false, running := false, speed := 0.0, mx := 0.0, my := 0.0, R := 0.0) -> void:
	var d: Dictionary = Guns.GUNS[k]; var dm := Soldier.damp; ads = dm.call(ads, 1.0 if aiming else 0.0, 9.0 if d.has("scope") else 14.0, dt); sprint = dm.call(sprint, 1.0 if running else 0.0, 9.0, dt); kick = dm.call(kick, 0.0, 13.0, dt); draw = dm.call(draw, 0.0, 9.0, dt); sw = sw.lerp(Vector2(mx, my) * .0009, 1 - exp(-12 * dt)); clock += dt
	if fl_t > 0: fl_t -= dt; if fl_t <= 0: fl.visible = false
	bob += dt * speed * 1.55; var a := ads; var h := 1 - a; var b := minf(1, speed / 5) * (h * .9 + .07); var rk := sin(minf(1, R) * PI) if R > 0 else 0.0
	g.position = Vector3(.115 * h + sin(bob) * .012 * b + sin(clock * 1.1) * .0016 * (h + .1) - sw.x * h + sprint * .03, -.135 * h - d.sight * a - absf(cos(bob)) * .012 * b + sin(clock * 1.7) * .002 * (h + .08) - draw * .3 + sw.y * h - rk * .06 - sprint * .05, -.29 * h - (.34 if k == "pistol" else .2) * a + kick * .045)
	g.rotation = Vector3(kick * .035 * (h + .3) - sw.y * 1.3 - sprint * .28 + rk * .25 - draw * .6, -sw.x * 1.5 + sprint * .75, rk * -.42 + kr * kick * .05 + sprint * .12 - sw.x * h)
	if cut_ > 0:      # the knife comes from the right, cuts across and goes back
		cut_ -= dt; var q := clampf(1 - cut_ / .5, 0, 1); var c := smoothstep(.12, .42, q); var e := sin(q * PI); g.position = Vector3(lerpf(.24, -.12, c), -.19 + e * .07, -.3 - e * .16); g.rotation = Vector3(.55 + e * .15, lerpf(-.5, .95, c), -.5)
	var kn := cut_ > 0; knife.visible = kn; body.visible = not kn; mag.visible = not kn
	if kn: fl.visible = false
	supp.visible = not kn and has.has("supp"); grip.visible = not kn and has.has("grip"); red.visible = not kn and k in ["rifle", "smg", "lmg", "dmr"]
	var m := sin(clampf((R - .15) / .55, 0, 1) * PI) if R > 0 else 0.0; mag.position = Vector3(0, -m * .22, m * .04); var l := lh + Vector3(-m * .02, -m * .18, (-.12 - lh.z) * minf(1, m * 1.6) if m > 0 else 0.0)
	if kn: l = g.transform.affine_inverse() * Vector3(-.3, -.42, -.16)
	visible = not (d.has("scope") and a > .86) and not hide_it
	if visible: hands(l, m)

func hands(l: Vector3, m: float) -> void:
	var I := arms.transform.affine_inverse(); var G := I * g.transform; var gb := G.basis.orthonormalized(); var cb := I.basis; var pis := k == "pistol"
	var r := G * (Vector3(.032, -.016, .092) if pis else Vector3(.034, -.035, .1) if k == "sniper" else Vector3(.034, -.05, .092)); rig.reach("R", r); rig.ik("R", r, cb * Vector3(.8, -1, .1)); rig.orient("R", gb * Vector3(-.1, -.1, -1), gb * Vector3(0, 1, -.15))
	if pis and m < .02: r = G * Vector3(-.05, -.045, .078); rig.reach("L", r); rig.ik("L", r, cb * Vector3(-.8, -1, 0)); rig.orient("L", gb * Vector3(.42, .05, -1), gb * Vector3(0, 1, 0))
	else: r = G * (l + Vector3(-.03, -.05, .085)); rig.reach("L", r); rig.ik("L", r, cb * Vector3(-.7, -1, 0)); rig.orient("L", gb * Vector3(.32, .25, -1), gb * Vector3(-1, .35, 0))
