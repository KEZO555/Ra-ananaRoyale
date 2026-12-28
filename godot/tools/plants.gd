extends SceneTree
## Makes the trees (own models): godot --path godot --script tools/plants.gd   (needs a renderer or xvfb, pictures from tools/leaves.py imported)
## t0 broad street tree, t1 smaller one with several stems, t2 date palm (t5 the same, dry), t3 cypress, t4 bush, hedge. <name>_hi is drawn within 45 m, <name> further away.
var R := RandomNumberGenerator.new()
var leaf: SurfaceTool
var wood: SurfaceTool
var M := {}

func _process(_d):
	for k in [["twig", "leaf_twig", Vector3(1.0, .92, 1.0), .42, 1.0], ["frond", "leaf_frond", Vector3(.86, .82, .9), .4, .7], ["cypress", "leaf_cypress", Vector3(1.15, 1.0, 1.05), .4, .35]]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/foliage.gdshader"); m.set_shader_parameter("map", load("res://assets/pics/%s.webp" % k[1])); m.set_shader_parameter("tone", k[2]); m.set_shader_parameter("cut", k[3]); m.set_shader_parameter("sway", k[4]); ResourceSaver.save(m, "res://materials/%s.tres" % k[1]); M[k[0]] = load("res://materials/%s.tres" % k[1])
	for b in [["bark", "t0", Color(1, .96, .9)], ["palm", "t2", Color(.86, .76, .66)]]:
		var m: StandardMaterial3D = load("res://materials/%s.tres" % b[1]).duplicate(); m.albedo_color = b[2]; m.vertex_color_use_as_albedo = false; ResourceSaver.save(m, "res://materials/trunk_%s.tres" % b[0]); M[b[0]] = load("res://materials/trunk_%s.tres" % b[0])
	for hi in [true, false]:
		var x := "_hi" if hi else ""
		start(11); broad(hi, 3.05, 6.75, 2.55, 11, .2); done("t0" + x, "twig", "bark")
		start(23); broad(hi, 2.45, 5.95, 1.7, 8, .13, 3); done("t1" + x, "twig", "bark")
		start(5); palm(hi); done("t2" + x, "frond", "palm"); start(5); palm(hi); done("t5" + x, "frond", "palm")
		start(31); cypress(hi); done("t3" + x, "cypress", "bark")
		start(8); bush(hi); done("t4" + x, "twig", ""); start(9); hedge(hi); done("hedge" + x, "twig", "")
	quit(); return true

func start(s: int) -> void: R.seed = s; leaf = SurfaceTool.new(); leaf.begin(Mesh.PRIMITIVE_TRIANGLES); wood = SurfaceTool.new(); wood.begin(Mesh.PRIMITIVE_TRIANGLES)
func done(name: String, l: String, w: String) -> void:
	var m := ArrayMesh.new()
	if w != "": wood.index(); wood.generate_tangents(); wood.set_material(M[w]); wood.commit(m)
	leaf.index(); leaf.set_material(M[l]); leaf.commit(m); var n := 0
	for i in m.get_surface_count(): n += m.surface_get_array_index_len(i) / 3
	print("saved ", name, " ", ResourceSaver.save(m, "res://models/%s.res" % name, ResourceSaver.FLAG_COMPRESS), " triangles ", n, " ", m.get_aabb())

func r(a: float, b: float) -> float: return R.randf_range(a, b)
func ball() -> Vector3:
	var y := r(-1, 1); var a := r(0, TAU); return Vector3(cos(a) * sqrt(1 - y * y), y, sin(a) * sqrt(1 - y * y))
## a tube through points; radii at its ends
func tube(p: Array, a: float, b: float, n := 7, v := 0.0) -> void:
	var rings := []; var L := v
	for i in p.size():
		var d: Vector3 = ((p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]) as Vector3).normalized(); var x := d.cross(Vector3(.3, .1, 1)).normalized(); var y := x.cross(d); var q := lerpf(a, b, i / float(p.size() - 1)); var g := []
		if i: L += (p[i] - p[i - 1]).length()
		for k in n + 1: var t := TAU * k / n; var m := x * cos(t) + y * sin(t); g.append([p[i] + m * q, m, Vector2(k / float(n) * 2, L / 1.6)])
		rings.append(g)
	for i in p.size() - 1: for k in n: for c in [rings[i][k], rings[i + 1][k], rings[i][k + 1], rings[i][k + 1], rings[i + 1][k], rings[i + 1][k + 1]]: wood.set_normal(c[1]); wood.set_uv(c[2]); wood.add_vertex(c[0])
## a flat picture: from its foot along u, w wide, h long
func card(o: Vector3, u: Vector3, s: Vector3, w: float, h: float, n: Vector3, c: float, tint := Color.WHITE) -> void:
	var z := R.randf(); var q := [[o - s * w / 2, Vector2(0, 1)], [o + s * w / 2, Vector2(1, 1)], [o - s * w / 2 + u * h, Vector2(0, 0)], [o + s * w / 2 + u * h, Vector2(1, 0)]]
	for i in [0, 2, 1, 1, 2, 3]: leaf.set_normal(n); leaf.set_uv(q[i][1]); leaf.set_uv2(Vector2(z, 0)); leaf.set_color(Color(sqrt(c * tint.r), sqrt(c * tint.g), sqrt(c * tint.b))); leaf.add_vertex(q[i][0])
## a cloud of twigs around c. mid: the middle of the whole crown
func puff(c: Vector3, rad: Vector3, n: int, size: float, mid: Vector3, big: Vector3) -> void:
	for i in n:
		var d := ball(); if d.y < -.55: d.y *= -.6; d = d.normalized()
		var p := c + d * rad * pow(r(.35, 1), .5); var u := (d + ball() * .75 + Vector3(0, .25, 0)).normalized(); var s := u.cross(ball()).normalized(); var e := (p - mid) / big; var out := clampf(e.length(), 0, 1)
		var nn := (d * .6 + e.normalized() * .8 + Vector3(0, .25, 0)).normalized(); var ao := lerpf(.46, 1.0, smoothstep(.35, 1.0, out)) * lerpf(.74, 1.06, clampf(e.y * .5 + .55, 0, 1)); var z := size * r(.8, 1.2)
		card(p - u * z * .45, u, s, z, z, nn, ao * r(.86, 1.1), Color(1, r(.93, 1.04), r(.85, 1.05)))

func broad(hi: bool, rad: float, top: float, fork: float, lobes: int, thick: float, stems := 1) -> void:
	var big := Vector3(rad, (top - fork) * .56, rad); var mid := Vector3(0, top - big.y * 1.02, 0); var tips := []
	for i in lobes:
		var a := i * 2.4 + r(-.3, .3); var h := r(-.25, .25) + (.42 if i % 3 == 0 else -.12); var k := .62 if i % 3 else .3; tips.append(mid + Vector3(cos(a) * rad * k, h * big.y, sin(a) * rad * k))
	tips.append(mid + Vector3(r(-.2, .2), big.y * .5, r(-.2, .2)))
	if stems == 1: tube([Vector3(0, -.1, 0), Vector3(.02, .22, 0), Vector3(.06, fork * .55, .04), Vector3(.02, fork, 0)], thick * 1.25, thick * .82, 9 if hi else 5)
	for i in tips.size():
		var t: Vector3 = tips[i]; var s := Vector3(.02, fork, 0)
		if stems > 1:
			var a := i * TAU / stems; var f := Vector3(cos(a), 0, sin(a))
			if i < stems: tube([f * .06 - Vector3(0, .1, 0), f * .16 + Vector3(0, fork * .5, 0), f * .42 + Vector3(0, fork, 0)], thick, thick * .7, 7 if hi else 4)
			s = f * .42 + Vector3(0, fork, 0)
		if hi or i % 2 == 0: var m := s.lerp(t, .5) + Vector3(0, -.12, 0) + (t - s) * Vector3(.08, 0, .08); tube([s, m, t.lerp(mid, .1)], thick * .52, thick * .14, 6 if hi else 4)
		var q := rad * r(.4, .52); puff(t, Vector3(q, q * .82, q), 46 if hi else 17, 1.02 if hi else 1.5, mid, big)

func frond(a: float, lift: float, len: float, droop: float, hi: bool, c: float, tint: Color, o: Vector3) -> void:
	var n := 6 if hi else 3; var f := Vector3(cos(a), 0, sin(a)); var s := Vector3(-f.z, 0, f.x); var p := o + f * .1; var e := lift; var z := R.randf(); var w := .5; var last := []
	for i in n + 1:
		var t := i / float(n); var d := f * cos(e) + Vector3.UP * sin(e); var up := d.cross(s) * -1.0; if up.y < 0 and lift > 0: up = -up
		var ww := w * (1.0 if i < n else .7); var v := up * ww * .42; var g := [p - s * ww + v, p, p + s * ww + v, up]; var ao := c * lerpf(.55, 1.05, t)
		if i:
			for h in [[0, 1, 0.0, .5], [1, 2, .5, 1.0]]:
				var q := [[last[h[0]], Vector2(h[2], 1 - (t - 1.0 / n)), last[3]], [last[h[1]], Vector2(h[3], 1 - (t - 1.0 / n)), last[3]], [g[h[0]], Vector2(h[2], 1 - t), up], [g[h[1]], Vector2(h[3], 1 - t), up]]
				for k in [0, 2, 1, 1, 2, 3]: var side: Vector3 = s * (-.45 if h[0] == 0 else .45); leaf.set_normal((q[k][2] - side + f * .2).normalized()); leaf.set_uv(q[k][1]); leaf.set_uv2(Vector2(z, 0)); leaf.set_color(Color(sqrt(ao * tint.r), sqrt(ao * tint.g), sqrt(ao * tint.b))); leaf.add_vertex(q[k][0])
		last = g; p += d * len / n; e -= droop / n * (.5 + t)
func palm(hi: bool) -> void:
	var H := 6.9; var p := []; for i in 8: var t := i / 7.0; p.append(Vector3(sin(t * 1.7) * .13, H * t - .05, cos(t * 1.3) * .1 - .1))
	var o: Vector3 = p[-1]; tube(p, .26, .2, 12 if hi else 6); tube([o - Vector3(0, .75, 0), o - Vector3(0, .3, 0), o + Vector3(0, .12, 0)], .22, .3, 10 if hi else 5); var n := 64 if hi else 36
	for i in n:
		var t := i / float(n - 1); frond(i * 2.39996 + r(-.1, .1), lerpf(1.35, -.42, pow(t, .85)) + r(-.08, .08), lerpf(2.2, 3.05, minf(1, t * 2.5)) * r(.92, 1.05), lerpf(.85, 1.25, t) + r(-.1, .15), hi, lerpf(1.05, .62, t), Color(1, 1, 1) if t < .9 else Color(1.15, .95, .7), o)
	for i in (12 if hi else 5): frond(i * 2.39996 + .7, -1.05 + r(-.15, .1), r(1.3, 1.9), .5, hi, .62, Color(1.75, 1.12, .75), o - Vector3(0, .25, 0))      # the old ones hang along the trunk
func cypress(hi: bool) -> void:
	var H := 8.4; tube([Vector3(0, -.1, 0), Vector3(0, 1.2, 0), Vector3(0, H * .8, 0)], .15, .03, 7 if hi else 4); var n := 460 if hi else 120
	for i in n:
		var t := (i + .5) / n; t = 1 - pow(1 - t, .78); var rad := .84 * pow(1 - t, .62) * smoothstep(-.06, .16, t) + .03; var a := i * 2.39996; var d := Vector3(cos(a), 0, sin(a)); var k := r(.45, 1.0)
		var u := (Vector3.UP + d * r(.05, .3)).normalized(); var s := (Vector3(-d.z, 0, d.x) + d * r(-.8, .8)).normalized(); var z := (1.0 if hi else 1.6) * lerpf(1, .62, t) * r(.8, 1.2); card(Vector3(0, .35 + t * (H - .9), 0) + d * rad * k, u, s, z * .44 * (1.0 if hi else 1.15), z, (d + Vector3(0, .3, 0)).normalized(), lerpf(.4, 1.05, smoothstep(.5, 1.0, k)) * r(.85, 1.1))
func bush(hi: bool) -> void:
	for c in [[Vector3(0, .62, 0), .72], [Vector3(.42, .45, .3), .5], [Vector3(-.35, .5, -.4), .52], [Vector3(-.2, .42, .5), .45]]: puff(c[0], Vector3.ONE * c[1] * .82, 26 if hi else 8, .68 if hi else 1.0, Vector3(0, .35, 0), Vector3(1.0, 1.05, 1.0))
func hedge(hi: bool) -> void:
	for i in (150 if hi else 46):
		var f := R.randi() % 5; var p := Vector3(r(-1.2, 1.2), r(-.2, .92), 0); p.z = .42 if f < 2 else -.42; var n := Vector3(0, .25, signf(p.z))
		if f == 4: p = Vector3(r(-1.2, 1.2), .95, r(-.45, .45)); n = Vector3.UP
		var u := (n * .7 + ball() * .7 + Vector3(0, .5, 0)).normalized(); var z := (.62 if hi else 1.0) * r(.85, 1.15); card(p - u * z * .5, u, u.cross(ball()).normalized(), z, z, (n + ball() * .2).normalized(), lerpf(.42, 1.05, clampf((p.y + .2) / 1.1, 0, 1)) * r(.85, 1.1))
