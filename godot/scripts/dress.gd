class_name Dress
extends RefCounted
## What the baked blocks lack: windows, pipes and storey lines on walls that were left blank, signs and traffic lights at the crossings.
## Made in the worker thread together with the block (World.make), the same every time. Only for the eye: nothing here is solid.
const G := 24.0
static var houses := {}       # square of G metres -> outlines of the buildings there; written once, read by the threads
static var roads := {}        # the same for road_at of World
static var paint: StandardMaterial3D
static var glass: ShaderMaterial
static var cube: Mesh
static var sign_m: Mesh
static var light_m: Mesh

static func setup(W: World) -> void:
	houses.clear(); roads = W.road_at
	for b in W.D.blds:
		var p := PackedVector2Array(); for v in b.p: p.append(Vector2(v[0], v[1]))
		var r := Rect2(p[0], Vector2.ZERO); for v in p: r = r.expand(v)
		for x in range(floori(r.position.x / G), floori(r.end.x / G) + 1): for z in range(floori(r.position.y / G), floori(r.end.y / G) + 1): houses.get_or_add(Vector2i(x, z), []).append(p)
	if paint: return
	paint = StandardMaterial3D.new(); paint.vertex_color_use_as_albedo = true; paint.vertex_color_is_srgb = true; paint.roughness = .75
	glass = ShaderMaterial.new(); glass.shader = load("res://shaders/pane.gdshader"); cube = load("res://models/box.res")
	var grey := Color(.42, .44, .45); var blue := Color(.03, .19, .56); var white := Color(.92, .93, .93); var black := Color(.04, .04, .045)
	sign_m = model([[Vector3(0, 1.45, 0), Vector3(.03, 1.45, .03), grey], [Vector3(0, 2.6, .035), Vector3(.31, .31, .012), white], [Vector3(0, 2.6, .043), Vector3(.29, .29, .012), blue]],
		[[Vector2(-.23, 2.4), Vector2(.23, 2.4), Vector2(0, 2.83), .06, white], [Vector2(-.03, 2.63), Vector2(.05, 2.63), Vector2(.01, 2.7), .064, black], [Vector2(-.05, 2.53), Vector2(.06, 2.53), Vector2(.01, 2.64), .064, black], [Vector2(-.08, 2.43), Vector2(-.03, 2.43), Vector2(.02, 2.56), .064, black], [Vector2(.04, 2.43), Vector2(.09, 2.43), Vector2(0, 2.56), .064, black]])
	light_m = model([[Vector3(0, 1.75, 0), Vector3(.055, 1.75, .055), Color(.2, .21, .22)], [Vector3(0, .2, 0), Vector3(.12, .2, .12), Color(.2, .21, .22)], [Vector3(0, 3.05, .12), Vector3(.17, .48, .1), black], [Vector3(0, 3.05, .02), Vector3(.24, .56, .012), black], [Vector3(.1, 1.15, .02), Vector3(.07, .1, .06), Color(.85, .62, .08)],
		[Vector3(0, 3.35, .225), Vector3(.085, .085, .01), Color(.5, .05, .04)], [Vector3(0, 3.05, .225), Vector3(.085, .085, .01), Color(1, .62, .1)], [Vector3(0, 2.75, .225), Vector3(.085, .085, .01), Color(.04, .3, .14)]], [])

## boxes (middle, half sizes, colour) and flat triangles that look towards +z
static func model(l: Array, t: Array) -> Mesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var q: Array = cube.surface_get_arrays(0)
	for b in l: for i in q[Mesh.ARRAY_INDEX]: s.set_color(b[2]); s.set_normal(q[Mesh.ARRAY_NORMAL][i]); s.add_vertex(b[0] + q[Mesh.ARRAY_VERTEX][i] * b[1])
	for a in t: for i in [0, 2, 1]: s.set_color(a[4]); s.set_normal(Vector3.BACK); s.add_vertex(Vector3(a[i].x, a[i].y, a[3]))
	s.set_material(paint); return s.commit()

static func built(p: Vector2) -> bool:
	for h: PackedVector2Array in houses.get(Vector2i(floori(p.x / G), floori(p.y / G)), []): if Geometry2D.is_point_in_polygon(p, h): return true
	return false
static func on_road(p: Vector2) -> bool:
	for r in roads.get(Vector2i(floori(p.x / 240), floori(p.y / 240)), []):
		if not r[2].big or not r[3].grow(r[2].w).has_point(p): continue
		var l: PackedVector2Array = r[0]
		for i in range(1, l.size()): if p.distance_to(Geometry2D.get_closest_point_to_segment(p, l[i - 1], l[i])) < r[2].w / 2 + .25: return true
	return false
static func dice(p: Vector2, k: int) -> float: return fposmod(sin(p.x * 12.9898 + p.y * 78.233 + k * 37.719) * 43758.5453, 1.0)

## the rectangles of a baked surface: two triangles that follow each other. Returns [lower left, lower right, height, normal] seen from outside
static func walls(n: Node, name: String) -> Array:
	var e: MeshInstance3D = n.get_node_or_null(name); var o := []
	if e == null: return o
	var a := e.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var i := 0
	while i + 5 < x.size():
		var m := N[x[i]]
		if absf(m.y) > .1 or N[x[i + 3]].distance_squared_to(m) > .001: i += 3; continue
		var u := Vector2(m.z, -m.x).normalized(); var s0 := 1e9; var s1 := -1e9
		for k in 6: var p := v[x[i + k]]; var s := p.x * u.x + p.z * u.y; s0 = minf(s0, s); s1 = maxf(s1, s)
		var A := Vector3(0, 1e9, 0); var B := A; var top := -1e9; var ok := true; var far := 0.0
		for k in 6:
			var p := v[x[i + k]]; var s := p.x * u.x + p.z * u.y
			if s - s0 < .02: A = p if p.y < A.y else A; top = maxf(top, p.y)
			elif s1 - s < .02: B = p if p.y < B.y else B
			else: ok = false
			far = maxf(far, absf((p - v[x[i]]).dot(m)))
		if not ok or far > .03 or A.y > 1e8 or B.y > 1e8 or s1 - s0 < .3: i += 3; continue
		o.append([A, B, top - A.y, m]); i += 6
	return o

static func make(n: Node3D, doors: Array) -> void:
	var box := PackedFloat32Array(); var pane := PackedFloat32Array(); var names := []
	for k in ["name0", "name1", "name2", "num"]: for w in walls(n, k): var c: Vector3 = (w[0] + w[1]) / 2; names.append([Vector2(c.x, c.z), w[0].distance_to(w[1]) / 2])
	for w in walls(n, "plain"):
		if w[2] < 2.55: continue
		var A: Vector3 = w[0]; var B: Vector3 = w[1]; var L := Vector2(A.x - B.x, A.z - B.z).length(); var d := (B - A) / L; var m: Vector3 = w[3]; var H: float = w[2]; var low := A.y - Ter.H(A.x, A.z); var mid := (A + B) / 2
		if L < .7 or built(Vector2(mid.x + m.x * 1.3, mid.z + m.z * 1.3)): continue
		var key := Vector2(snappedf(A.x, .1), snappedf(A.z, .1)); var tone := Color(.9, .89, .86) if dice(key, 1) < .6 else Color(.36, .33, .3)
		var b := Basis(d, Vector3.UP, m)      # along the wall, which follows the slope of the street
		var put := func(l: PackedFloat32Array, s: float, y: float, z: float, hx: float, hy: float, hz: float, c: Color) -> void:
			var o := A + d * s + Vector3(0, y, 0) + m * z; var X := b.x * hx; var Z := b.z * hz; l.append_array([X.x, 0, Z.x, o.x, X.y, hy, Z.y, o.y, X.z, 0, Z.z, o.z, c.r, c.g, c.b, c.a])
		var free := func(s: float, r: float, y: float) -> bool:
			var p := Vector2(A.x + d.x * s, A.z + d.z * s)
			for e in names: if p.distance_to(e[0]) < e[1] + r + .25: return false
			if low + y < 3: for e in doors: if p.distance_to(e[0]) < e[1] + r + .3: return false
			return true
		var fl := maxi(1, roundi(H / 3.1)); var fh := H / fl; var bays := maxi(1, roundi(L / 3.3)); var bw := L / bays
		if fl > 1 and L > 2.1:      # lines between the storeys, and a cornice
			for f in range(1, fl): put.call(box, L / 2, fh * f, .02, L / 2, .05, .025, Color(.78, .75, .69))
		if L > 5 and fl > 0 and free.call(.35, .1, 0): put.call(box, .35, H / 2, .06, .045, H / 2, .045, Color(.72, .7, .66)); put.call(box, .35, .25, .08, .07, .07, .1, Color(.5, .49, .47))
		for f in fl:
			for j in bays:
				var s := (j + .5) * bw; var r := dice(key, 7 + f * 31 + j * 5); var y := fh * f; var ground: bool = f == 0 and low < 1.5
				if L < 2.1:      # short pieces make round walls: tall windows
					if L < 1.0 or not free.call(s, L * .3, y): continue
					put.call(box, s, y + fh * .54, .02, L * .33, fh * .3, .035, tone); put.call(pane, s, y + fh * .54, .045, L * .33 - .05, fh * .3 - .05, .02, Color(.5, .5, .5, r)); continue
				if bw < 1.6 or not free.call(s, .7, y): continue
				if ground and r < .16:      # a cupboard for electricity
					put.call(box, s, 1.05, .14, .42, .62, .14, Color(.6, .61, .59)); put.call(box, s, 1.05, .285, .008, .56, .006, Color(.3, .3, .3)); put.call(box, s, 1.72, .15, .45, .03, .17, Color(.5, .51, .5)); continue
				if r > (.62 if ground else .8): continue
				var small := r < .36; var hx := .36 if small else minf(.75, bw * .3); var hy := .27 if small else .58; var c := y + (2.05 if small else 1.65) * fh / 3.1
				put.call(box, s, c, .02, hx + .07, hy + .07, .03, tone); put.call(pane, s, c, .038, hx, hy, .02, Color(.5, .5, .5, dice(key, 90 + f * 7 + j)))
				if not small: put.call(box, s, c, .05, .025, hy, .02, tone); put.call(box, s, c - hy - .1, .07, hx + .12, .03, .1, Color(.8, .78, .73))
				if ground or (small and r > .28): for g in range(-2, 3): put.call(box, s + g * hx * .4, c, .075, .012, hy, .012, Color(.16, .17, .18))      # a grating
	add(n, "d_box", cube, box, paint); add(n, "d_pane", cube, pane, glass); crossings(n)

static func add(n: Node3D, name: String, m: Mesh, b: PackedFloat32Array, mt: Material) -> void:
	if b.is_empty(): return
	var q := MultiMesh.new(); q.transform_format = MultiMesh.TRANSFORM_3D; q.use_colors = true; q.mesh = m; q.instance_count = b.size() / 16; q.buffer = b
	var e := MultiMeshInstance3D.new(); e.name = name; e.multimesh = q; e.material_override = mt; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(e)

## a crossing is a row of white stripes of 3 by half a metre
static func crossings(n: Node3D) -> void:
	var e: MeshInstance3D = n.get_node_or_null("mark"); if e == null: return
	var a := e.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var l := []
	for i in range(0, x.size() - 5, 6):
		var p := PackedVector2Array(); for k in 6: var q := v[x[i + k]]; p.append(Vector2(q.x, q.z))
		var ab := p[1] - p[0]; var bc := p[2] - p[1]; var ca := p[0] - p[2]; var s := [ab, bc, ca]; s.sort_custom(func(g, h): return g.length() < h.length())
		if absf(s[0].length() - .5) < .04 and absf(s[1].length() - 3) < .06: l.append([(p[0] + p[1] + p[2] + p[3] + p[4] + p[5]) / 6, s[1].normalized()])
	var sg := PackedFloat32Array(); var li := PackedFloat32Array(); var used := {}; var all := []
	for i in l.size():
		if used.has(i): continue
		var g := [i]; used[i] = true; var k := 0
		while k < g.size():
			for j in l.size(): if not used.has(j) and l[j][0].distance_to(l[g[k]][0]) < 1.25: used[j] = true; g.append(j)
			k += 1
		if g.size() < 5: continue
		var u: Vector2 = l[i][1]; var r := Vector2(-u.y, u.x); var c := Vector2(); var s0 := 1e9; var s1 := -1e9
		for j in g: c += l[j][0]; var t: float = l[j][0].dot(r); s0 = minf(s0, t); s1 = maxf(s1, t)
		all.append([c / g.size(), u, r, (s1 - s0) / 2, g.size() >= 9])
	for e2 in all:      # traffic lights where at least three wide crossings meet, a sign at all others
		var c: Vector2 = e2[0]; var u: Vector2 = e2[1]; var r: Vector2 = e2[2]; var w: float = e2[3]; var big: bool = e2[4] and all.filter(func(o): return o[4] and o[0].distance_to(c) < 32).size() > 2
		for f in [1.0, -1.0]:      # each for the drivers who come from its side: on their right, before the stripes
			var p: Vector2 = c + r * f * (w + 1.25) - u * f * 2.1; var o: Vector2 = -u * f
			if built(p) or on_road(p): continue
			var X := Vector2(o.y, -o.x); (li if big else sg).append_array([X.x, 0, o.x, p.x, 0, 1, 0, Ter.H(p.x, p.y), X.y, 0, o.y, p.y, 1, 1, 1, 1])
	add(n, "d_sign", sign_m, sg, null); add(n, "d_light", light_m, li, null)
	for k in ["d_sign", "d_light"]: if n.has_node(k): n.get_node(k).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
