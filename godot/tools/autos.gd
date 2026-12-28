extends SceneTree
## Makes the parked and driven cars (own models, no real make): godot --path godot --script tools/autos.gd
## car0 a saloon, car1 a small off-roader, car2 a big one; <name>_low is what stands in the baked blocks. The drawing on them is in shaders/car.gdshader.
var st: SurfaceTool
var c: Dictionary
const CARS := [
	{L = 4.45, W = .885, belt = .93, hood = .80, roof = 1.44, sill = .19, wb = 1.34, off = -.05, R = .325, ws = [-1.02, -.28], rw = [.95, 1.62], deck = .98, rh = .58, doors = [-.82, .18, 1.06, 1.28], suv = 0.0},
	{L = 4.32, W = .895, belt = 1.02, hood = .93, roof = 1.63, sill = .25, wb = 1.31, off = -.03, R = .345, ws = [-1.0, -.38], rw = [1.62, 2.02], deck = 1.05, rh = .62, doors = [-.86, .1, 1.0, 1.58], suv = 1.0},
	{L = 4.42, W = .91, belt = 1.12, hood = 1.05, roof = 1.82, sill = .29, wb = 1.35, off = -.03, R = .37, ws = [-1.06, -.52], rw = [1.84, 2.1], deck = 1.14, rh = .69, doors = [-.92, .04, .98, 1.82], suv = 1.0}]

static func s_(a: float, b: float, x: float) -> float: return smoothstep(a, b, x)
func top(z: float) -> float:
	var L: float = c.L / 2; var h: float = c.hood
	if z < c.ws[0]: var t := inverse_lerp(-L, c.ws[0], z); return lerpf(h - .02, c.belt + .015, pow(t, .8)) - .13 * pow(1 - clampf(t / .12, 0, 1), 2)
	if z < c.ws[1]: var t := inverse_lerp(c.ws[0], c.ws[1], z); return lerpf(c.belt + .015, c.roof - .025, t * .86 + .14 * sin(t * PI / 2))
	if z < c.rw[0]: var t := inverse_lerp(c.ws[1], c.rw[0], z); return c.roof - .025 + .1 * t * (1 - t) - .03 * t * t
	if z < c.rw[1]: var t := inverse_lerp(c.rw[0], c.rw[1], z); return lerpf(c.roof - .055, c.deck, t * .82 + .18 * t * t)
	var u := inverse_lerp(c.rw[1], L, z); return c.deck - .02 * u - .1 * pow(clampf((u - .75) / .25, 0, 1), 2)
func half(z: float) -> float:
	var L: float = c.L / 2; var f := clampf((z + L) / .5, 0, 1); var r := clampf((L - z) / .42, 0, 1); return c.W * (1 - .15 * pow(1 - f, 2.6)) * (1 - .1 * pow(1 - r, 2.6)) * (1 - .035 * s_(.3, L, absf(z)))
func low(z: float) -> float:
	var L: float = c.L / 2; var b: float = c.sill + .06 * s_(L - .5, L, absf(z)); var R: float = c.R + .055
	for w in [c.off - c.wb, c.off + c.wb]: var d: float = absf(z - w); if d < R: b = maxf(b, c.R + sqrt(R * R - d * d))
	return b
## the outline at z: [x, y, u]
func ring(z: float, hi: bool) -> Array:
	var o := []; var T := top(z); var B := minf(c.belt, T - .03); var g := clampf((T - B - .02) / (c.roof - c.belt - .06), 0, 1); var H := half(z); var b := low(z); var n := 9 if hi else 4
	for i in n + 1:
		var t := i / float(n); var y := lerpf(b, B, t); var q: float = (y - c.sill) / (c.belt - c.sill); var x: float = H * (1 - .075 * pow(clampf(1 - q * 2.1, 0, 1), 1.7) - .05 * pow(clampf((q - .45) / .55, 0, 1), 1.6)); o.append([x, y, minf(clampf(q, 0, 1), t if q > .98 else q) if i < n else 1.0])
	var x0: float = o[-1][0]; var rh := lerpf(x0 - .1, c.rh, g); var k := 4 if hi else 2; var e := maxf(T - .045 * (.35 + .65 * g), lerpf(B, T, .4)); var bow := .02 * g
	for i in range(1, k + 1): var t := i / float(k); o.append([lerpf(x0, rh, t) + bow * sin(t * PI), lerpf(B, e, t), 1 + t])
	k = 6 if hi else 3
	for i in range(1, k + 1): var t := i / float(k); o.append([rh * (1 - t), lerpf(e, T, 1 - pow(1 - t, 2.4)), 2 + t])
	return o
func stations(hi: bool) -> Array:
	var L: float = c.L / 2; var o := []
	for d in ([0.0, .015, .04, .08, .14, .22, .32, .45] if hi else [0.0, .05, .18, .4]): o.append_array([-L + d, L - d])
	for w in [c.off - c.wb, c.off + c.wb]:
		var R: float = c.R + .055; var n := 14 if hi else 6
		for i in n + 1: o.append(w - R * cos(PI * i / n))
		o.append_array([w - R - .003, w + R + .003])
	for q in [c.ws[0], c.ws[1], c.rw[0], c.rw[1]]: o.append(q)
	var n := 30 if hi else 8
	for i in n: o.append(lerpf(-L + .5, L - .5, i / float(n - 1)))
	o.sort(); var r := []
	for z in o: if r.is_empty() or z - r[-1] > .0025: r.append(z)
	return r
func body(hi: bool) -> void:
	var zs := stations(hi); var P := []; var L: float = c.L / 2; var m := 0
	for z in zs:
		var g := []; for q in ring(z, hi): var bend := .1 * s_(.55, 0, z + L) - .07 * s_(.4, 0, L - z); g.append([Vector3(q[0], q[1], z + bend * pow(q[0] / c.W, 2)), q[2]])
		P.append(g); m = g.size()
	var N := []
	for i in P.size():
		var l := []
		for j in m:
			var a: Vector3 = P[mini(i + 1, P.size() - 1)][j][0] - P[maxi(i - 1, 0)][j][0]; var b: Vector3 = P[i][mini(j + 1, m - 1)][0] - P[i][maxi(j - 1, 0)][0]
			if j == m - 1: b = Vector3(-1, 0, 0)
			if j == 0: b = P[i][2][0] - P[i][0][0]; a = Vector3(0, 0, 1) if absf(a.y) > .02 else a
			var n := b.cross(a).normalized() * -1.0; if n.x < 0 or (j > m - 4 and n.y < 0): n = -n
			if i == 0: n = (n * .6 + Vector3.FORWARD).normalized()
			if i == P.size() - 1: n = (n * .6 + Vector3.BACK).normalized()
			l.append(n)
		N.append(l)
	var h := []; for z in zs: h.append(maxf(0, top(z) - c.belt))
	for side in [1.0, -1.0]:
		var S := Vector3(side, 1, 1); var put := func(i: int, j: int) -> void: st.set_normal(N[i][j] * S); st.set_uv(Vector2(P[i][j][1], h[i])); st.set_uv2(Vector2.ZERO); st.add_vertex(P[i][j][0] * S)
		for i in P.size() - 1:
			for j in m - 1:
				for q in ([[i, j], [i + 1, j], [i, j + 1], [i, j + 1], [i + 1, j], [i + 1, j + 1]] if side > 0 else [[i, j], [i, j + 1], [i + 1, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]): put.call(q[0], q[1])
		for i in [0, P.size() - 1]:      # the nose and the back
			for j in m - 1:
				for k in 6:
					var a: Array = P[i][j]; var b: Array = P[i][j + 1]
					for q in ([[a, k], [b, k], [a, k + 1], [b, k], [b, k + 1], [a, k + 1]] if (side > 0) == (i == 0) else [[a, k], [a, k + 1], [b, k], [b, k], [a, k + 1], [b, k + 1]]):
						var s: float = 1 - q[1] / 6.0; var v: Vector3 = q[0][0]; var z0: float = zs[i]; v = Vector3(v.x * s, v.y, z0 + (v.z - z0) * s * s); st.set_normal(Vector3(v.x * .45 * side, .12 * (v.y - .55), -1.0 if i == 0 else 1.0).normalized()); st.set_uv(Vector2(minf(q[0][1], 1.0), 0)); st.set_uv2(Vector2.ZERO); st.add_vertex(Vector3(v.x * side, v.y, v.z))
	var y: float = c.sill + .05; var w: float = c.W * .9
	for q in [Vector3(-w, y, -L + .05), Vector3(w, y, -L + .05), Vector3(-w, y, L - .05), Vector3(w, y, -L + .05), Vector3(w, y, L - .05), Vector3(-w, y, L - .05)]: st.set_normal(Vector3.DOWN); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2(2, 0)); st.add_vertex(q)
	for x: float in [-c.W * .6, c.W * .6]:      # a dark wall behind the wheels, or one looks through the car above them
		for q in [Vector3(x, y, -L + .15), Vector3(x, y, L - .15), Vector3(x, c.belt - .12, -L + .3), Vector3(x, c.belt - .12, -L + .3), Vector3(x, y, L - .15), Vector3(x, c.belt - .12, L - .3)]: st.set_normal(Vector3(signf(x), 0, 0)); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2(2, 0)); st.add_vertex(q)
func wheel(o: Vector3, side: float, hi: bool) -> void:
	var R: float = c.R; var n := 28 if hi else 12; var prof := [[.0, .075, 0], [.62, .06, 0], [.7, .1, 0], [.74, .112, 0], [.93, .115, 0], [1.0, .085, 1], [1.0, -.1, 1]]      # radius, how far out, which way it looks
	if not hi: prof = [[.0, .08, 0], [.72, .1, 0], [.94, .115, 0], [1.0, .08, 1], [1.0, -.1, 1]]
	for i in prof.size() - 1:
		for k in n:
			var q := []
			for e in [[i, k], [i + 1, k], [i, k + 1], [i + 1, k + 1]]: var a: float = TAU * e[1] / n; var f: Array = prof[e[0]]; var d := Vector3(0, sin(a), cos(a)); q.append([o + d * f[0] * R + Vector3(side * f[1], 0, 0), d if f[2] else (Vector3(side, 0, 0) + d * (-.12 if f[0] < .7 else .3)).normalized(), Vector2(cos(a), sin(a)) * f[0]])
			for j in ([0, 1, 2, 1, 3, 2] if side < 0 else [0, 2, 1, 1, 2, 3]): st.set_normal(q[j][1]); st.set_uv(q[j][2]); st.set_uv2(Vector2(1, 0)); st.add_vertex(q[j][0])
func lump(o: Vector3, s: Vector3, part: float, n: int) -> void:
	for i in n: for k in n * 2:
		var q := []
		for e in [[i, k], [i + 1, k], [i, k + 1], [i + 1, k + 1]]: var a: float = PI * e[0] / n; var b: float = TAU * e[1] / (n * 2); var d := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)); var v := Vector3(signf(d.x) * pow(absf(d.x), .6), signf(d.y) * pow(absf(d.y), .6), signf(d.z) * pow(absf(d.z), .6)); q.append([o + v * s, (d / s).normalized()])
		for j in [0, 1, 2, 1, 3, 2]: st.set_normal(q[j][1]); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2(part, 0)); st.add_vertex(q[j][0])
func _process(_d):
	for i in 3:
		c = CARS[i]; var L: float = c.L / 2; var m := ShaderMaterial.new(); m.shader = load("res://shaders/car.gdshader")
		m.set_shader_parameter("ends", Vector4(-L, L, c.belt, c.hood)); m.set_shader_parameter("doors", Vector4(c.doors[0], c.doors[1], c.doors[2], c.doors[3])); m.set_shader_parameter("screen", Vector4(c.ws[0], c.ws[1], c.rw[0], c.rw[1])); m.set_shader_parameter("wheels", Vector4(c.off - c.wb, c.off + c.wb, c.R + .055, c.R)); m.set_shader_parameter("suv", c.suv); ResourceSaver.save(m, "res://materials/auto%d.tres" % i); m = load("res://materials/auto%d.tres" % i)
		for hi in [true, false]:
			st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); body(hi)
			for z in [c.off - c.wb, c.off + c.wb]: for s in [1.0, -1.0]: wheel(Vector3(s * (c.W - .135), c.R, z), s, hi)
			for s in [1.0, -1.0]:
				var x: float = c.W * .94; lump(Vector3(s * (x + .1), c.belt + .09, c.ws[0] + .33), Vector3(.095, .07, .05), 3, 6 if hi else 3); lump(Vector3(s * (x + .01), c.belt + .03, c.ws[0] + .32), Vector3(.06, .015, .03), 2, 3)
				if c.suv > 0: lump(Vector3(s * (c.rh - .03), c.roof - .05, .56), Vector3(.018, .02, .78), 2, 4 if hi else 3)
			st.index(); st.set_material(m); var o := st.commit(); var k := "car%d%s" % [i, "" if hi else "_low"]; print("saved ", k, " ", ResourceSaver.save(o, "res://models/%s.res" % k, ResourceSaver.FLAG_COMPRESS), " triangles ", o.surface_get_array_index_len(0) / 3, " ", o.get_aabb())
	quit(); return true
