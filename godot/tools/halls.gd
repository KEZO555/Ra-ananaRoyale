extends SceneTree
## Finds a way in for every building and cuts the doorway out of its wall. The baked blocks stay as they are: only the cut walls are written.
##   godot --headless --path godot --script tools/halls.gd -- cut <from> <to>     city/halls/<block>.res: the cut walls and the block's halls
##   godot --headless --path godot --script tools/halls.gd -- join                data/halls.bin: all halls, for walking and shooting
## Needs public/city.json of the web project (what kind of building). Run again after build.gd cells / far.
## Where the hall has stairs (Halls.tall) the roof gets a hole too, and what stands around it is listed in "gone": shape, its first triangle corner, 1 for an old stair head
## A hall is N numbers: corner of the wall it starts from (house, edge), place of the door along it, half its width, room from, to, depth, height, kind, dice
const N := 10
const CELL := 180.0
const KIND := {"flats": 0, "shop": 1, "house": 2, "public": 3}
const HIGH := [2.7, 3.2, 2.65, 2.9]
const HALF := [.9, 1.2, .7, 1.1]
const ROOMS := [[Vector2(6.4, 7), Vector2(5.6, 6.4), Vector2(4.8, 5.8), Vector2(4.4, 5), Vector2(3.6, 4.4), Vector2(3, 3.6), Vector2(2.6, 3)],
	[Vector2(10, 9), Vector2(8, 8), Vector2(7, 7), Vector2(6, 6), Vector2(5, 5), Vector2(4, 4.4), Vector2(3.2, 3.4), Vector2(2.8, 2.8)],
	[Vector2(5.6, 5.2), Vector2(5, 4.6), Vector2(4.2, 4.2), Vector2(3.6, 3.6), Vector2(3, 3), Vector2(2.6, 2.6)],
	[Vector2(10, 9), Vector2(8, 8), Vector2(7, 7), Vector2(6, 6), Vector2(5, 5), Vector2(4, 4), Vector2(3, 3)]]
const PUB := ["school", "public", "civic", "townhall", "commercial", "retail", "office", "industrial", "warehouse", "kindergarten", "synagogue", "hospital", "university", "sports_hall", "sports_centre", "train_station", "religious"]
const SHED := ["roof", "shed", "garage", "garages", "carport", "hut", "greenhouse", "bunker", "construction", "cowshed", "stairs", "parking", "kiosk", "service"]
const WALLS := ["f0", "f1", "f2", "f3", "plain", "shop", "conc", "brick", "clad", "band", "sttw", "win", "stone"]
var ph: Phys
var ncx := 0
var ncz := 0
var roads := {}
var solids := {}
var hs: Array[Dictionary] = []

func _init() -> void:
	var a := OS.get_cmdline_user_args(); var t := Time.get_ticks_msec()
	if a[0] == "join": join()
	else: setup(); var n := 0; for i in range(int(a[1]), mini(int(a[2]), ncx * ncz)): n += block(i); if i == int(a[2]) - 1: print("halls: ", n)
	print(a[0], " done in ", Time.get_ticks_msec() - t, " ms"); quit()

func setup() -> void:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/meta.json")); Ter.load_heights(D.grid)
	ncx = int((Ter.NX - 1) * Ter.S / CELL); ncz = int((Ter.NZ - 1) * Ter.S / CELL)
	ph = Phys.new(Ter.X0, Ter.Z0, Ter.X0 + (Ter.NX - 1) * Ter.S, Ter.Z0 + (Ter.NZ - 1) * Ter.S, D.lim)
	var l := FileAccess.get_file_as_bytes("res://data/houses.bin").to_float32_array(); var sl := ph.add_list(l); var at := {}
	for i in sl.size(): at[key(sl[i].p[0])] = i
	var C: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../public/city.json")))
	for b in C.b:
		var t: String = b.get("t", "yes"); var k: int = at.get(key(Vector2(b.p[0][0], b.p[0][1])), -1)
		if k < 0 or b.has("k") or t in SHED or not sl[k].house or sl[k].p.size() != b.p.size(): continue
		var s: Phys.Solid = sl[k]; var m := Vector2(); for q in s.p: m += q / s.p.size()
		var pub: bool = t in PUB or b.get("c", "") in ["kindergarten", "place_of_worship", "townhall", "school"]
		hs.append({i = k, s = s, m = m, cell = clampi(int((m.y - Ter.Z0) / CELL), 0, ncz - 1) * ncx + clampi(int((m.x - Ter.X0) / CELL), 0, ncx - 1), kind = 3 if pub else 2 if s.hip > 0 or (b.a < 285 and t != "apartments" and b.get("l", 0) <= 2) else 0, num = b.get("h", "") != ""})
	for r in D.roads:
		for i in range(1, r.p.size()):
			var a := Vector2(r.p[i - 1][0], r.p[i - 1][1]); var b := Vector2(r.p[i][0], r.p[i][1]); var s := [a, b, r.w / 2.0 + (0.0 if r.big else 6.0)]   # paths count as further away than streets
			for x in range(floori((minf(a.x, b.x) - 60) / 60), floori((maxf(a.x, b.x) + 60) / 60) + 1):
				for z in range(floori((minf(a.y, b.y) - 60) / 60), floori((maxf(a.y, b.y) + 60) / 60) + 1): roads.get_or_add(Vector2i(x, z), []).append(s)

static func key(p: Vector2) -> Vector2i: return Vector2i(roundi(p.x * 50), roundi(p.y * 50))
func street(p: Vector2) -> float:
	var m := 90.0
	for s in roads.get(Vector2i(floori(p.x / 60), floori(p.y / 60)), []): m = minf(m, p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])) - s[2])
	return m

func need(i: int) -> void:   # walls of gardens, trees, lamps of the blocks around
	for d in [0, 1, -1, ncx, -ncx, ncx + 1, ncx - 1, 1 - ncx, -1 - ncx]:
		var k: int = i + d; var p := "res://city/cells/%d.scn" % k
		if solids.has(k) or not ResourceLoader.exists(p): continue
		solids[k] = true; var n: Node = load(p).instantiate(); ph.add_list(n.get_meta("solid", PackedFloat32Array())); n.free()

## triangles that lie in one wall, as (along, height above the ground, -)
func flat_tris(T: Array, a: Vector2, u: Vector2, n: Vector2, len_: float) -> Array:
	var o := []
	for e in T:
		var v: PackedVector3Array = e.v; var ix: PackedInt32Array = e.ix
		for t in range(0, ix.size(), 3):
			var q := []; var ok := true
			for k in 3:
				var p := v[ix[t + k]]; var r := Vector2(p.x, p.z) - a
				if absf(r.dot(n)) > .06: ok = false; break
				q.append(Vector2(r.dot(u), p.y - Ter.H(p.x, p.z)))
			if ok and maxf(q[0].x, maxf(q[1].x, q[2].x)) > 0 and minf(q[0].x, minf(q[1].x, q[2].x)) < len_: o.append([q, e.name])
	return o

func block(i: int) -> int:
	var mine := hs.filter(func(h): return h.cell == i); var p := "res://city/cells/%d.scn" % i; var f := "res://city/halls/%d.res" % i
	if mine.is_empty() or not ResourceLoader.exists(p): return 0
	need(i); var root_: Node = load(p).instantiate(); var T := []; var Rf := []; var gone := PackedInt32Array(); var sol: PackedFloat32Array = root_.get_meta("solid", PackedFloat32Array()); var fs: PackedVector3Array = root_.get_node("Solid/Shape").shape.get_faces() if root_.has_node("Solid/Shape") else PackedVector3Array(); var L := PackedFloat32Array()
	for c in root_.get_children():
		if c is MeshInstance3D and (str(c.name) in WALLS or c.name == "roof"): var A: Array = c.mesh.surface_get_arrays(0); (Rf if c.name == "roof" else T).append({name = str(c.name), A = A, v = A[Mesh.ARRAY_VERTEX], ix = A[Mesh.ARRAY_INDEX], mat = c.mesh.surface_get_material(0), cut = false})
	for h in mine:
		var r := find(h, T)
		if r.is_empty(): continue
		L.append_array([h.i, r.e, r.c, r.h, r.r0, r.r1, r.D, r.hc, r.kind, h.i % 997]); cut(T, r)
		if Halls.tall(r.kind, r.r1 - r.r0, r.D, h.s.y1, h.s.hip > 0): hole(Rf, r, h.s); gone.append_array(clear(sol, fs, r, h.s))
	root_.free()
	if L.is_empty(): return 0
	var o := Resource.new(); var M := {}
	for e in T + Rf:
		if not e.cut: continue
		e.A[Mesh.ARRAY_INDEX] = e.ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tidy(e.A)); m.surface_set_material(0, e.mat); M[e.name] = m
	o.set_meta("walls", M); o.set_meta("halls", L); o.set_meta("gone", gone); DirAccess.make_dir_recursive_absolute("res://city/halls"); var err := ResourceSaver.save(o, f, ResourceSaver.FLAG_COMPRESS)
	if err: push_error("%s: %d" % [f, err])
	return L.size() / N

func find(h: Dictionary, T: Array) -> Dictionary:
	var s: Phys.Solid = h.s; var p := s.p; var W := []
	if s.y1 < 2.9: return {}
	for i in p.size():
		var a := p[i]; var b := p[(i + 1) % p.size()]; var l := a.distance_to(b)
		if l < 2.3: continue
		var u := (b - a) / l; var n := Vector2(u.y, -u.x); var m := (a + b) / 2
		if Geometry2D.is_point_in_polygon(m + n * .15, p): n = -n
		W.append([street(m + n * 2), i, a, u, n, l])
	if W.is_empty(): return {}
	W.sort_custom(func(x, y): return x[0] < y[0]); var near: float = W[0][0]; var best := {}; var bs := 1e9
	for g in 2:
		for w in W:
			if (w[0] < near + 6) != (g == 0): continue
			var a: Vector2 = w[2]; var u: Vector2 = w[3]; var n: Vector2 = w[4]; var l: float = w[5]; var F := flat_tris(T, a, u, n, l)
			if F.is_empty(): continue
			var steps := maxi(1, int(l / .7))
			for k in steps:
				var c := (k + .5) * l / steps; var on := on_wall(F, Vector2(c, 1.2))
				if on == "": continue
				var kind: int = 1 if on == "shop" else h.kind; var hw := minf(HALF[kind], l / 2 - .3)
				if hw < .6 or c < hw + .25 or c > l - hw - .25: continue
				if on_wall(F, Vector2(c - hw + .05, .5)) == "" or on_wall(F, Vector2(c + hw - .05, 2.1)) == "": continue
				var cost: float = absf(c - l / 2) / l + (w[0] - near) * .05 + (.6 if h.num and absf(c - minf(.8, l / 2)) < hw + .35 else 0.0)
				if cost > bs: continue
				var free := true
				for d in [.55, 1.1, 1.8, 2.4]:
					var q: Vector2 = a + u * c + n * float(d); ph.resolve(Vector3(q.x, Ter.H(q.x, q.y), q.y), .4, 1.8, .3)
					if ph.hit: free = false; break
				if not free: continue
				for rank in ROOMS[kind].size():
					var z: float = cost + rank * .5
					if z >= bs: break
					var R: Vector2 = ROOMS[kind][rank]; var fit = null
					for off in [0.0, R.x / 2 - hw - .35, -(R.x / 2 - hw - .35)]:
						var r0: float = c + off - R.x / 2; var r1: float = c + off + R.x / 2
						if r0 > c - hw - .2 or r1 < c + hw + .2: continue
						if fits(s, a, u, n, r0 - .15, r1 + .15, R.y + .4): fit = [r0, r1]; break
					if fit: bs = z; best = {e = w[1], a = a, u = u, n = n, c = c, h = hw, r0 = fit[0], r1 = fit[1], D = R.y, hc = minf(HIGH[kind], s.y1 - .2), kind = kind}; break
		if best: break
	return best

func on_wall(F: Array, q: Vector2) -> String:
	for e in F: if Geometry2D.point_is_inside_triangle(q, e[0][0], e[0][1], e[0][2]): return e[1]
	return ""

## the room, with its walls, lies inside the building, inside no other one, and its floor is not too steep
func fits(s: Phys.Solid, a: Vector2, u: Vector2, n: Vector2, s0: float, s1: float, d: float) -> bool:
	var lo := 1e9; var hi := -1e9
	for i in 6:
		for j in 6:
			var q := a + u * lerpf(s0, s1, i / 5.0) - n * lerpf(.05, d, j / 5.0)
			if not Geometry2D.is_point_in_polygon(q, s.p): return false
			var y := Ter.H(q.x, q.y); lo = minf(lo, y); hi = maxf(hi, y)
			for o: Phys.Solid in ph.near(q.x, q.y): if o != s and o.house and Geometry2D.is_point_in_polygon(q, o.p): return false
	for q in s.p: var r := q - a; var x := r.dot(u); var y := -r.dot(n); if x > s0 and x < s1 and y > .05 and y < d: return false
	return hi - lo < .75

func cut(T: Array, r: Dictionary) -> void:
	var a: Vector2 = r.a; var s0: float = r.c - r.h; var s1: float = r.c + r.h; var h := func(s: float) -> float: var q: Vector2 = a + r.u * s; return Ter.H(q.x, q.y)
	var h0: float = h.call(s0); var h1: float = h.call(s1)
	for e in T:
		var A: Array = e.A; var ix: PackedInt32Array = e.ix; var out := PackedInt32Array(); var v: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var hit := false
		for t in range(0, ix.size(), 3):
			var P := []; var S := []; var near := true
			for k in 3:
				var q := v[ix[t + k]]; var w := Vector2(q.x, q.z) - a; var x: float = w.dot(r.u)
				if absf(w.dot(r.n)) > .12: near = false; break
				P.append(ix[t + k]); S.append(Vector2(x, q.y - lerpf(h0, h1, (x - s0) / (s1 - s0))))
			if not near or maxf(S[0].x, maxf(S[1].x, S[2].x)) <= s0 or minf(S[0].x, minf(S[1].x, S[2].x)) >= s1 or minf(S[0].y, minf(S[1].y, S[2].y)) >= Halls.TALL: out.append_array([ix[t], ix[t + 1], ix[t + 2]]); continue
			hit = true
			clip(A, P, S, [[0, s0, 1.0], [0, s1, -1.0], [1, Halls.TALL, -1.0]], out)
		if hit: e.ix = out; e.v = A[Mesh.ARRAY_VERTEX]; e.cut = true

## what of the triangle P, at S in the plane, lies outside the shape within the sides (axis, limit, direction)
func clip(A: Array, P: Array, S: Array, sides: Array, out: PackedInt32Array) -> void:
	for side in sides:
		var ip := []; var is_ := []; var op := []
		for k in P.size():
			var m := (k + 1) % P.size(); var x: float = (S[k][side[0]] - side[1]) * side[2]; var y: float = (S[m][side[0]] - side[1]) * side[2]
			if x >= 0: ip.append(P[k]); is_.append(S[k])
			else: op.append(P[k])
			if (x >= 0) != (y >= 0): var f := x / (x - y); var id := mix(A, P[k], P[m], f); ip.append(id); is_.append(S[k].lerp(S[m], f)); op.append(id)
		for k in range(1, op.size() - 1): out.append_array([op[0], op[k], op[k + 1]])
		P = ip; S = is_
		if P.size() < 3: break

## the hall's own way to measure, for the corner with the stairs
func as_hall(r: Dictionary) -> Halls.Hall:
	var h := Halls.Hall.new(); h.a = r.a; h.u = r.u; h.n = r.n; h.c = r.c; h.r0 = r.r0; h.r1 = r.r1; h.D = r.D; return h
func hole(Rf: Array, r: Dictionary, s: Phys.Solid) -> void:
	var h := as_hall(r); var o := h.corner(0, 0); var u := o.direction_to(h.corner(1, 0)); var n := o.direction_to(h.corner(0, 1)); var e0 := .06; var w := Halls.SW - .06; var l := Halls.SD - .06
	for e in Rf:
		var A: Array = e.A; var ix: PackedInt32Array = e.ix; var out := PackedInt32Array(); var v: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var hit := false
		for t in range(0, ix.size(), 3):
			var P := [ix[t], ix[t + 1], ix[t + 2]]; var S := []; var near := true
			for k in P: var q := v[k]; if absf(q.y - Ter.H(q.x, q.z) - s.y1) > .3: near = false
			for k in P: var q := Vector2(v[k].x, v[k].z) - o; S.append(Vector2(q.dot(u), q.dot(n)))
			if not near or maxf(S[0].x, maxf(S[1].x, S[2].x)) <= e0 or minf(S[0].x, minf(S[1].x, S[2].x)) >= w or maxf(S[0].y, maxf(S[1].y, S[2].y)) <= e0 or minf(S[0].y, minf(S[1].y, S[2].y)) >= l: out.append_array(P); continue
			hit = true; clip(A, P, S, [[0, e0, 1.0], [0, w, -1.0], [1, e0, 1.0], [1, l, -1.0]], out)
		if hit: e.ix = out; e.v = A[Mesh.ARRAY_VERTEX]; e.cut = true

## solar heaters too close to the stairs, and the stair head that was drawn there before
func clear(l: PackedFloat32Array, fs: PackedVector3Array, r: Dictionary, s: Phys.Solid) -> PackedInt32Array:
	var h := as_hall(r); var o := h.corner(0, 0); var u := o.direction_to(h.corner(1, 0)); var n := o.direction_to(h.corner(0, 1)); var out := PackedInt32Array(); var i := 0; var k := 0; var guess := 0
	while i < l.size():
		var c := int(l[i])
		if c == 4 and absf(l[i + 1] - s.y1) < .02:
			var a := Vector2(l[i + 4], l[i + 5]); var m := (a + Vector2(l[i + 8], l[i + 9])) / 2; var head := absf(l[i + 2] - s.y1 - 2.5) < .02; var q := m - o; var x := q.dot(u); var d := q.dot(n)
			if Geometry2D.is_point_in_polygon(m, s.p) and (head or (x > -1.2 and x < Halls.SW + 2.6 and d > -1.2 and d < r.D)):
				var at := -1; var v := Vector3(a.x, Ter.H(a.x, a.y) + l[i + 1], a.y)
				for t in 200:      # the triangles are in the order of the shapes, but some shapes have a few less
					for g: int in [guess - t * 3, guess + t * 3]: if at < 0 and g >= 0 and g + 30 <= fs.size() and fs[g].distance_to(v) < .02 and absf(fs[g + 1].y - v.y - l[i + 2] + l[i + 1]) < .7: at = g
					if at >= 0: break
				if at < 0: push_error("no triangles for a shape on a roof")
				else: out.append_array([k, at, 1 if head else 0])
		k += 1; i += 4 + c * 2; guess += c * 6 + (c - 2) * 3
	return out

## a new corner between two others
func mix(A: Array, i: int, j: int, f: float) -> int:
	for k in A.size():
		if A[k] == null or k == Mesh.ARRAY_INDEX: continue
		if k == Mesh.ARRAY_TANGENT: for c in 4: A[k].append(A[k][i * 4 + c])
		else: A[k].append(A[k][i].lerp(A[k][j], f))
	return A[Mesh.ARRAY_VERTEX].size() - 1

func tidy(A: Array) -> Array:   # leaves out corners nobody uses
	var was := {}; var ix: PackedInt32Array = A[Mesh.ARRAY_INDEX]; var o := []; o.resize(Mesh.ARRAY_MAX)
	for i in ix.size(): ix[i] = was.get_or_add(ix[i], was.size())
	for k in A.size():
		if A[k] == null or k == Mesh.ARRAY_INDEX: continue
		var l = A[k].slice(0, 0); var w := 4 if k == Mesh.ARRAY_TANGENT else 1
		for i in was: for c in w: l.append(A[k][i * w + c])
		o[k] = l
	o[Mesh.ARRAY_INDEX] = ix; return o

func join() -> void:
	var o := PackedFloat32Array(); var n := [0, 0, 0, 0]
	var l := Array(DirAccess.get_files_at("res://city/halls")).filter(func(f): return f.ends_with(".res")); l.sort()
	for f in l: o.append_array(load("res://city/halls/" + f).get_meta("halls"))
	for i in range(0, o.size(), N): n[int(o[i + 8])] += 1
	var w := FileAccess.open("res://data/halls.bin", FileAccess.WRITE); w.store_buffer(o.to_byte_array()); w.close(); print("flats %d, shops %d, houses %d, public %d, all %d" % [n[0], n[1], n[2], n[3], o.size() / N])
