class_name Halls
extends Node3D
## Entrance halls one can walk into. tools/halls.gd finds the doors and cuts them out of the walls; here the building's solid shape gets
## its hole, every loaded block gets its door frames, and the rooms near the camera are built and furnished.
## Many also have stairs up to the roof, in a corner of the room; they come out in a small house on the roof, and a low wall runs around it.
## The rooms are invented (nobody photographed them): plain, and without names. Like everything in the city they lie on the slope of the ground.
const N := 10
const TALL := 2.25      # of a doorway
const W := .2           # thickness of the outer wall
const NEAR := 46.0
const SW := 2.7         # the stairwell from outside, its wall, its doors: place across, half width, height
const SD := 5.0
const ST := .12
const DX := 1.99
const DH := .5
const DT := 2.1
const HEAD := 2.4
const G := 40.0
enum {PAINT, FLOOR, WOOD, STEEL, LAMP, CLOTH, LEAF, GOODS, TILE}
const WALL := Color(.74, .69, .6); const DADO := Color(.46, .42, .35); const CEIL := Color(.82, .81, .78); const DARK := Color(.05, .05, .055); const GREY := Color(.5, .51, .53); const BROWN := Color(.3, .17, .09); const WHITE := Color(.78, .78, .75)

class Hall:
	var i := 0
	var a: Vector2          # where the wall starts, along it, out of it
	var u: Vector2
	var n: Vector2
	var c := 0.0            # the door: place along the wall, half its width
	var h := 0.0
	var r0 := 0.0
	var r1 := 0.0
	var D := 0.0
	var hc := 0.0
	var kind := 0           # 0 flats, 1 shop, 2 house, 3 public
	var dice := 0
	var room: Node3D
	var solid := []
	var task := -1
	var made := {}
	var plug: MultiMesh     # the closed doors seen from far away: number, place
	var plugs := []
	var H := 0.0            # height of the roof
	var p: PackedVector2Array
	var st: Phys.Stairs
	var core: PackedFloat32Array      # what stands between the flights
	var hide := false
	func at(s: float, d: float) -> Vector2: return a + u * s + n * d
	func on(s: float, d: float, y := 0.0) -> Vector3: var q := at(s, d); return Vector3(q.x, Ter.H(q.x, q.y) + y, q.y)
	func door() -> Vector2: return at(c, 0)
	func mid() -> Vector3: return on((r0 + r1) / 2, -W - D * .5)
	## where something may lie: the middle of the room is always free
	func spot() -> Vector2: return at((r0 + r1) / 2, -W - D + maxf(D * .45, 2.6 if D > 4.5 and kind != 2 else 0.0))
	# the stairwell: x across from the wall further from the door, d from the back of the room
	func sx(x: float) -> float: return r1 - x if c < (r0 + r1) / 2 + .01 else r0 + x
	func sp(x: float, d: float, y := 0.0) -> Vector3: return on(sx(x), d - W - D, y)
	func corner(x: float, d: float) -> Vector2: return at(sx(x), d - W - D)
	func shaft(x: float, z: float, m := 0.0) -> bool: return st != null and st.has(x, z, -ST - m)
	func up() -> PackedVector3Array:      # from the room to the roof
		var o := PackedVector3Array([sp(DX, SD + .7), sp(DX, SD - .7)])
		for i in st.k: o.append_array([sp(.7, SD - .75, 2 * i * st.r), sp(.7, .65, (2 * i + 1) * st.r), sp(2, .65, (2 * i + 1) * st.r), sp(2, SD - .7, (2 * i + 2) * st.r)])
		o.append(sp(DX, SD + .9, H)); return o
	func over(q: Vector3) -> bool: return st != null and q.y - Ter.H(q.x, q.z) > H - .4 and not shaft(q.x, q.z) and Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), p)
	## from q, on the roof or on the stairs, down into the room
	func down(q: Vector3) -> PackedVector3Array:
		var o := PackedVector3Array()
		if st == null: return o
		var y := q.y - Ter.H(q.x, q.z); var l := up(); l.reverse()
		if over(q): o = past(q); o.reverse(); o.append_array(l); return o
		if st != null and shaft(q.x, q.z): for e in l: if e.y - Ter.H(e.x, e.z) < y + .1: o.append(e)
		return o
	func climb(q: Vector3) -> PackedVector3Array:
		if not shaft(q.x, q.z): return up()
		var y := q.y - Ter.H(q.x, q.z); var o := PackedVector3Array()
		for e in up(): if e.y - Ter.H(e.x, e.z) > y - .1: o.append(e)
		return o
	## between the door on the roof and a place behind the stair head: around its corner
	func past(q: Vector3) -> PackedVector3Array:
		var v := Vector2(q.x, q.z) - corner(0, 0); var x := v.dot(st.u); var d := v.dot(st.n); var o := PackedVector3Array()
		if d > SD + .3: return o
		var s := -.8 if x < 0 and d > -.4 else SW + .8
		o.append(sp(s, SD + .8, H)); if d < 0: o.append(sp(s, -.8, H))
		return o
	func post() -> Vector2: return at(c, -1.0)      # behind the low wall, above the street
	func loft() -> Vector2: return corner(SW + 1.2, SD - 1.0)
	func way() -> PackedVector3Array: return [on(c, 1.8), on(c, .3), on(c, -1.1)]      # from the street inwards
	func inside(x: float, z: float, m := 0.0) -> bool:
		var q := Vector2(x, z) - a; var s := q.dot(u); var d := -q.dot(n)
		return s > r0 + m and s < r1 - m and d > W + m and d < W + D - m

var list: Array[Hall] = []
var grid := {}
var of := {}            # number of the building -> hall
var city: World
var on := {}
var lamps: Array[OmniLight3D] = []
var tick := 0.0
static var mat: ShaderMaterial

## the solid shapes of all buildings, with rooms and doorways left open
## which rooms have a corner for stairs, H metres up to a flat roof
static func tall(kind: int, w: float, d: float, H: float, hip: bool) -> bool: return not hip and H > 4 and kind != 2 and w > (6.3 if kind == 0 else 7.9) and d > (6.9 if kind == 0 else 7.9)
func open(houses: PackedFloat32Array) -> PackedFloat32Array:
	var hl := FileAccess.get_file_as_bytes("res://data/halls.bin").to_float32_array(); var o := PackedFloat32Array(); var at_ := {}; var i := 0; var k := 0
	for q in range(0, hl.size(), N): at_[int(hl[q])] = q
	while i < houses.size():
		var n := int(houses[i]); var e := i + 4 + n * 2
		if not at_.has(k): o.append_array(houses.slice(i, e))
		else:
			var q: int = at_[k]; var p := PackedVector2Array()
			for c in n: p.append(Vector2(houses[i + 4 + c * 2], houses[i + 5 + c * 2]))
			var h := Hall.new(); var w := int(hl[q + 1]); h.i = list.size(); h.a = p[w]; h.u = p[w].direction_to(p[(w + 1) % n]); h.n = Vector2(h.u.y, -h.u.x)
			if Geometry2D.is_point_in_polygon(p[w].lerp(p[(w + 1) % n], .5) + h.n * .15, p): h.n = -h.n
			h.c = hl[q + 2]; h.h = hl[q + 3]; h.r0 = hl[q + 4]; h.r1 = hl[q + 5]; h.D = hl[q + 6]; h.hc = hl[q + 7]; h.kind = int(hl[q + 8]); h.dice = int(hl[q + 9]); list.append(h); of[k] = h; var g := h.door()
			grid.get_or_add(Vector2i(floori(g.x / G), floori(g.y / G)), []).append(h)
			var L := h.c - h.h; var R := h.c + h.h; var b := -W - h.D; var y1 := houses[i + 2]; var ring := PackedVector2Array()
			for c in n:
				ring.append(p[c])
				if c == w: ring.append_array([h.at(L, 0), h.at(L, -W), h.at(h.r0, -W), h.at(h.r0, b), h.at(h.r1, b), h.at(h.r1, -W), h.at(R, -W), h.at(R, 0)])
			h.H = y1; h.p = p; shape(o, ring, 0, y1, 0)
			if tall(h.kind, h.r1 - h.r0, h.D, y1, houses[i + 3] > 1.5): p = stairs(o, h, w)
			shape(o, p, h.hc, y1, 3 if houses[i + 3] < 1.5 else 4); shape(o, [h.at(L, 0), h.at(L, -W), h.at(R, -W), h.at(R, 0)], TALL, h.hc, 5)
		i = e; k += 1
	return o
## the shapes of a stairwell; returns the building's outline with a hole for it
func stairs(o: PackedFloat32Array, h: Hall, w: int) -> PackedVector2Array:
	var H := h.H; var q := func(x0: float, x1: float, d0: float, d1: float) -> PackedVector2Array: return [h.corner(x0, d0), h.corner(x1, d0), h.corner(x1, d1), h.corner(x0, d1)]
	var a := DX - DH; var b := DX + DH; var i0 := ST; var i1 := SW - ST; var l := SD - ST; var L := Phys.Stairs.LAND; var c := PackedVector2Array()
	for e in [[a, SD], [0, SD], [0, 0], [SW, 0], [SW, SD], [b, SD], [b, l], [i1, l], [i1, i0], [i0, i0], [i0, l], [a, l]]: c.append(h.corner(e[0], e[1]))
	var inner: PackedVector2Array = q.call(i0, i1, i0, l); h.st = Phys.Stairs.new(inner, H); var r := h.st.r
	shape(o, c, 0, H + HEAD, 0); shape(o, q.call(a, b, l, SD), DT, H, 5); shape(o, q.call(a, b, l, SD), H + DT, H + HEAD, 5); shape(o, q.call(-.1, SW + .1, -.1, SD + .1), H + HEAD, H + HEAD + .12, 5)
	shape(o, inner, 0, H, 6)
	var k := o.size(); shape(o, q.call(1.3, 1.4, i0 + L, l - L), 0, H + HEAD, 8); shape(o, q.call(1.4, i1, i0 + L, l - L), 0, r - .1, 8); shape(o, q.call(i0, 1.3, l - L - .06, l - L), H - .2, H + 1, 8); h.core = o.slice(k)
	shape(o, h.p, H, H + .95, 7)
	for e in [[1.0, .01], [.4, .02], [2.2, .02], [1.6, .04]]:      # a hole needs a slit to the outside; not every place suits the triangles
		var x: float = e[0]; var x2: float = x + e[1]; var hole := [h.corner(x, SD), h.corner(0, SD), h.corner(0, 0), h.corner(SW, 0), h.corner(SW, SD), h.corner(x2, SD)]; var s0 := h.sx(x); var s1 := h.sx(x2)
		if s0 > s1: hole.reverse(); var t := s0; s0 = s1; s1 = t
		var f := clampf(s0, .1, h.p[w].distance_to(h.p[(w + 1) % h.p.size()]) - .2)      # the room may reach past the end of this wall
		var p := h.p.slice(0, w + 1); p.append(h.at(f, 0)); p.append_array(hole); p.append(h.at(f + s1 - s0, 0)); p.append_array(h.p.slice(w + 1))
		if e[0] == 1.6 or Ter.tris(p).size(): return p
	return h.p
static func shape(o: PackedFloat32Array, p: PackedVector2Array, y0: float, y1: float, kind: int) -> void:
	o.append_array([p.size(), y0, y1, kind])
	for q in p: o.append(q.x); o.append(q.y)

## where the doors of a block are, and half their width
func ways(l: PackedFloat32Array) -> Array:
	var o := []
	for q in range(0, l.size(), N): var h: Hall = of.get(int(l[q])); if h: o.append([h.door(), h.h])
	return o
func around(x: float, z: float, r: float) -> Array:
	var o := []
	for i in range(floori((x - r) / G), floori((x + r) / G) + 1): for j in range(floori((z - r) / G), floori((z + r) / G) + 1): o.append_array(grid.get(Vector2i(i, j), []))
	return o
## the hall a place lies in, or null; hall_y: not when it is above the ceiling
func hall(x: float, z: float, m := 0.0) -> Hall:
	for h: Hall in around(x, z, 14): if h.inside(x, z, m): return h
	return null
func hall_y(q: Vector3) -> Hall: var h := hall(q.x, q.z); return h if h != null and q.y - Ter.H(q.x, q.z) < h.hc else null
func clear_at(x: float, z: float, m: float) -> bool: var h := hall(x, z, m); return h != null and not h.shaft(x, z, m)
## the hall whose room, stairs or roof this is
func home(q: Vector3) -> Hall:
	var y := q.y - Ter.H(q.x, q.z)
	for h: Hall in around(q.x, q.z, 45): if (h.inside(q.x, q.z) and (y < h.hc or h.shaft(q.x, q.z))) or h.over(q): return h
	return null

# ---------- door frames of one block
func dress(b: Node3D, l: PackedFloat32Array, heads := {}) -> void:
	var plain := []; var prop := []; var plug := []; var hs := []
	for q in range(0, l.size(), N):
		var h: Hall = of.get(int(l[q])); if h == null or hs.has(h): continue      # a few buildings are listed twice
		var C := h.c; var H := h.h; var F := Color(.09, .09, .1) if h.kind != 2 else Color(.42, .4, .37)
		for s in [C - H - .035, C + H + .035]: prop.append([h, s, .035, TALL / 2 + .035, .035, .035, TALL / 2 + .035, F])
		prop.append([h, C, .035, TALL + .035, H, .035, .035, F])
		if h.kind != 1:      # a plain band around the door covers halves of windows
			var S := Color(.8, .75, .66) if h.dice % 3 else Color(.62, .58, .52)
			for s in [C - H - .21, C + H + .21]: plain.append([h, s, .012, TALL / 2 + .1, .15, .012, TALL / 2 + .1, S])
			if h.kind != 2: plain.append([h, C, .55, TALL + .2, H + .4, .55, .06, S])
		plug.append([h, C, -.12, TALL / 2 - .1, H, .03, TALL / 2 + .1, [Color(.05, .07, .08), Color(.05, .07, .085), Color(.27, .15, .08), Color(.06, .08, .09)][h.kind]]); hs.append(h); h.plugs = [plug.size() - 1]
		if h.st:      # the small house on the roof
			var Y := h.H; var b0 := -W - h.D; var S := Color(.8, .75, .66)
			for e: Vector2 in heads: if e.distance_squared_to(h.corner(1, 1)) < 900 and Geometry2D.is_point_in_polygon(e, h.p): S = heads[e]
			for e in [[ST / 2, SD / 2, ST / 2, SD / 2], [SW - ST / 2, SD / 2, ST / 2, SD / 2], [SW / 2, ST / 2, SW / 2 - ST, ST / 2], [(DX - DH + ST) / 2, SD - ST / 2, (DX - DH - ST) / 2, ST / 2], [(DX + DH + SW - ST) / 2, SD - ST / 2, (SW - ST - DX - DH) / 2, ST / 2]]: plain.append([h, h.sx(e[0]), b0 + e[1], Y + HEAD / 2 - .075, e[2], e[3], HEAD / 2 + .075, S])
			plain.append([h, h.sx(DX), b0 + SD - ST / 2, Y + (DT + HEAD) / 2, DH, ST / 2, (HEAD - DT) / 2, S]); plain.append([h, h.sx(SW / 2), b0 + SD / 2, Y + HEAD + .06, SW / 2 + .1, SD / 2 + .1, .06, S])
			for x in [DX - DH - .035, DX + DH + .035]: prop.append([h, h.sx(x), b0 + SD + .02, Y + DT / 2 + .03, .035, .025, DT / 2 + .03, F])
			prop.append([h, h.sx(DX), b0 + SD + .02, Y + DT + .035, DH, .025, .035, F]); plug.append([h, h.sx(DX), b0 + SD - .05, Y + DT / 2, DH, .03, DT / 2, Color(.2, .21, .22)]); h.plugs.append(plug.size() - 1)
	put(b, plain, "plain"); put(b, prop, "prop"); var m := put(b, plug, "prop")
	for h in hs: h.plug = m; h.plugs = h.plugs.map(func(i): return [i, m.get_instance_transform(i)]); h.hide = false

## boxes as instances of one cube, the way the block's own ones are kept: [hall, along, out, up, half sizes in the same order, colour]
func put(b: Node3D, l: Array, k: String) -> MultiMesh:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; m.use_custom_data = true; m.mesh = load("res://models/box.res"); m.instance_count = l.size()
	for i in l.size():
		var e: Array = l[i]; var h: Hall = e[0]; var c: Color = e[7]; var u := Vector3(h.u.x, 0, h.u.y); var n := Vector3(h.n.x, 0, h.n.y); var z := u.cross(Vector3.UP); if z.dot(n) < 0: u = -u; z = -z
		var f := 4.0 if k == "plain" else 1.0
		m.set_instance_transform(i, Transform3D(Basis(u * e[4], Vector3.UP * e[6], z * e[5]), h.on(e[1], e[2], e[3]))); m.set_instance_color(i, Color(sqrt(c.r / f), sqrt(c.g / f), sqrt(c.b / f), e[3])); m.set_instance_custom_data(i, Color(e[4], e[6], e[5], .33))
	var o := MultiMeshInstance3D.new(); o.multimesh = m; o.material_override = load("res://materials/%s.tres" % k); b.add_child(o); return m

# ---------- rooms come and go
func setup(w: World) -> void:
	city = w; mat = ShaderMaterial.new(); mat.shader = load("res://shaders/hall.gdshader")
	for i in {"low": 1, "med": 3, "high": 5}[w.q]: var o := OmniLight3D.new(); o.light_color = Color(1, .9, .74); o.omni_attenuation = .8; o.visible = false; add_child(o); lamps.append(o)

func update(p: Vector3, high: bool, dt: float) -> void:
	for h: Hall in on.keys():
		if h.task >= 0 and WorkerThreadPool.is_task_completed(h.task): WorkerThreadPool.wait_for_task_completion(h.task); h.task = -1; show_room(h); break      # one a frame
	tick -= dt
	if tick > 0: return
	tick = .15; var l := []; var c := Vector2(p.x, p.z)
	if not high: for h: Hall in around(p.x, p.z, NEAR): var d := h.door().distance_to(c); if d < NEAR and h.plug != null: l.append([d, h.i, h])
	l.sort(); var busy := 0
	for h: Hall in on: if h.task >= 0: busy += 1
	for e in l: if busy < 3 and not on.has(e[2]): on[e[2]] = true; busy += 1; begin(e[2])
	for h: Hall in on.keys(): if h.task < 0 and (high or h.plug == null or h.door().distance_to(c) > NEAR + 14): forget(h)
	for i in lamps.size():
		var o := lamps[i]; o.visible = i < l.size() and l[i][0] < 30 and l[i][2].room != null
		if o.visible: var h: Hall = l[i][2]; var q := h.mid(); o.position = q + Vector3(0, h.hc - .7, 0); o.omni_range = maxf(h.D, h.r1 - h.r0) * .5 + 3; o.light_energy = 1.1
	if l.size() and lamps[0].visible and l[0][2].shaft(p.x, p.z): var h: Hall = l[0][2]; var y := p.y - Ter.H(p.x, p.z); if y < h.H + 2: lamps[0].position = h.sp(1.35, SD / 2, y + .5); lamps[0].omni_range = 6; lamps[0].light_energy = .8      # goes along on the stairs

func begin(h: Hall) -> void: h.task = WorkerThreadPool.add_task(func(): h.made = Room.new(h).out())
## for tests, and at the landing: at once
func now(h: Hall) -> void:
	if h.room or h.plug == null: return
	on[h] = true
	if h.task >= 0: WorkerThreadPool.wait_for_task_completion(h.task); h.task = -1
	else: h.made = Room.new(h).out()
	show_room(h)
func show_room(h: Hall) -> void:
	if h.plug == null: forget(h); return
	var r := Node3D.new(); var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, h.made.mesh); m.surface_set_material(0, mat); var e := MeshInstance3D.new(); e.mesh = m; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; r.add_child(e)
	var fs: PackedVector3Array = h.made.faces
	if fs.size(): var b := StaticBody3D.new(); b.collision_mask = 0; var c := CollisionShape3D.new(); var s := ConcavePolygonShape3D.new(); s.backface_collision = true; s.set_faces(fs); c.shape = s; b.add_child(c); r.add_child(b)
	if h.st: var t := Label3D.new(); t.text = "מדרגות לגג"; t.font = Hud.bold; t.font_size = 48; t.pixel_size = .0035; t.outline_size = 0; t.modulate = Color(.75, .95, .8); t.position = h.sp(DX, SD + .02, DT + .22); t.basis = Basis(Vector3.UP.cross(Vector3(h.n.x, 0, h.n.y)), Vector3.UP, Vector3(h.n.x, 0, h.n.y)); r.add_child(t)
	h.solid = city.ph.add_list(h.made.solid); h.made = {}; h.room = r; add_child(r); door(h, true)
func forget(h: Hall) -> void:
	on.erase(h); h.made = {}; city.ph.remove_list(h.solid); h.solid = []; door(h, false)
	if h.room: h.room.queue_free(); h.room = null
func door(h: Hall, open_: bool) -> void: if h.plug != null and h.hide != open_: h.hide = open_; for e in h.plugs: h.plug.set_instance_transform(e[0], Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), e[1].origin) if open_ else e[1])
func undress(l: PackedFloat32Array) -> void: for q in range(0, l.size(), N): var h: Hall = of.get(int(l[q])); if h: h.plug = null
func _exit_tree() -> void: for h: Hall in on: if h.task >= 0: WorkerThreadPool.wait_for_task_completion(h.task); h.task = -1

# ---------- one room: walls, floor, ceiling and what stands in it. Made outside the main thread: numbers only
class Room:
	var h: Hall
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	var k := PackedVector2Array()
	var solid := PackedFloat32Array()
	var slabs := PackedVector3Array()
	var rn := RandomNumberGenerator.new()
	var U: Vector3
	var O: Vector3
	var b := 0.0            # back wall and front wall, measured out of the building's face
	var f := -Halls.W
	func _init(hall_: Hall) -> void:
		h = hall_; rn.seed = h.dice * 131 + h.i; U = Vector3(h.u.x, 0, h.u.y); O = Vector3(h.n.x, 0, h.n.y); b = f - h.D; shell(); [flats, shop, home, office][h.kind].call(); if h.st: well()
	func out() -> Dictionary:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = t; a[Mesh.ARRAY_TEX_UV2] = k
		return {mesh = a, solid = solid, faces = Ter.prisms(solid) + Ter.prisms(h.core, true) + slabs}
	func quad(q: Array, N_: Vector3, uv: Array, col: Color, m: int) -> void:
		var o := [0, 1, 2, 0, 2, 3] if (q[1] - q[0]).cross(q[2] - q[0]).dot(N_) < 0 else [0, 2, 1, 0, 3, 2]; var e := Color(sqrt(col.r), sqrt(col.g), sqrt(col.b))
		for i in o: v.append(q[i]); n.append(N_); c.append(e); t.append(uv[i]); k.append(Vector2(m, 0))
	## a wall along the front (d fixed) or across (s fixed), in pieces of about a metre, because the ground is not flat
	func along(s0: float, s1: float, d: float, y0: float, y1: float, sg: float, col: Color, m: int) -> void:
		if s1 - s0 < .01 or y1 - y0 < .01: return
		var e := ceili(s1 - s0)
		for i in e: var p := lerpf(s0, s1, i / float(e)); var q := lerpf(s0, s1, (i + 1) / float(e)); quad([h.on(p, d, y0), h.on(q, d, y0), h.on(q, d, y1), h.on(p, d, y1)], O * sg, [Vector2(p, y0), Vector2(q, y0), Vector2(q, y1), Vector2(p, y1)], col, m)
	func across(s: float, d0: float, d1: float, y0: float, y1: float, sg: float, col: Color, m: int) -> void:
		var e := ceili(d1 - d0)
		for i in e: var p := lerpf(d0, d1, i / float(e)); var q := lerpf(d0, d1, (i + 1) / float(e)); quad([h.on(s, p, y0), h.on(s, q, y0), h.on(s, q, y1), h.on(s, p, y1)], U * sg, [Vector2(p, y0), Vector2(q, y0), Vector2(q, y1), Vector2(p, y1)], col, m)
	func flat(s0: float, s1: float, d0: float, d1: float, y: float, sg: float, col: Color, m: int) -> void:
		var e := ceili(s1 - s0); var g := ceili(d1 - d0)
		for i in e:
			for j in g:
				var p := lerpf(s0, s1, i / float(e)); var q := lerpf(s0, s1, (i + 1) / float(e)); var x := lerpf(d0, d1, j / float(g)); var z := lerpf(d0, d1, (j + 1) / float(g))
				quad([h.on(p, x, y), h.on(q, x, y), h.on(q, z, y), h.on(p, z, y)], Vector3.UP * sg, [Vector2(p, x), Vector2(q, x), Vector2(q, z), Vector2(p, z)], col, m)
	## a box; s0 and s1, d0 and d1 in any order. hard: one bumps into it
	func box(col: Color, m: int, s0: float, s1: float, d0: float, d1: float, y0: float, y1: float, hard := false) -> void:
		if s0 > s1: var x := s0; s0 = s1; s1 = x
		if d0 > d1: var x := d0; d0 = d1; d1 = x
		if s1 - s0 < .004 or d1 - d0 < .004 or y1 - y0 < .004: return
		var g := h.on((s0 + s1) / 2, (d0 + d1) / 2).y; var low := -.12 if y0 <= 0 else y0
		var P := func(s: float, d: float, y: float) -> Vector3: var q := h.at(s, d); return Vector3(q.x, g + y, q.y)
		for e in [[s1, 1.0], [s0, -1.0]]: quad([P.call(e[0], d0, low), P.call(e[0], d1, low), P.call(e[0], d1, y1), P.call(e[0], d0, y1)], U * e[1], [Vector2(d0, y0), Vector2(d1, y0), Vector2(d1, y1), Vector2(d0, y1)], col, m)
		for e in [[d1, 1.0], [d0, -1.0]]: quad([P.call(s0, e[0], low), P.call(s1, e[0], low), P.call(s1, e[0], y1), P.call(s0, e[0], y1)], O * e[1], [Vector2(s0, y0), Vector2(s1, y0), Vector2(s1, y1), Vector2(s0, y1)], col, m)
		for e in [[y1, 1.0], [y0, -1.0]]: if e[1] > 0 or y0 > .3: quad([P.call(s0, d0, e[0]), P.call(s1, d0, e[0]), P.call(s1, d1, e[0]), P.call(s0, d1, e[0])], Vector3.UP * e[1], [Vector2(s0, d0), Vector2(s1, d0), Vector2(s1, d1), Vector2(s0, d1)], col, m)
		if hard: Halls.shape(solid, [h.at(s0, d0), h.at(s1, d0), h.at(s1, d1), h.at(s0, d1)], 0 if y0 < .5 else y0, y1, 0)
	func shell() -> void:
		var L := h.c - h.h; var R := h.c + h.h; var two := h.kind in [0, 3]; var wc := Halls.WALL.lerp([Color(.72, .75, .72), Color(.8, .74, .62), Color(.76, .7, .66), Color(.7, .73, .78)][h.dice % 4], .6)
		flat(h.r0, h.r1, b, f, .03, 1, [Color(.62, .57, .49), Color(.66, .65, .62), Color(.55, .4, .26), Color(.6, .6, .58)][h.kind], WOOD if h.kind == 2 and h.dice % 2 else FLOOR); flat(L, R, f, .03, .03, 1, Color(.5, .48, .44), PAINT); 
		if h.st: level(Halls.SW, w(), 0, h.D, h.hc - .01, -1, Halls.CEIL, PAINT); level(0, Halls.SW, Halls.SD, h.D, h.hc - .01, -1, Halls.CEIL, PAINT)
		else: flat(h.r0, h.r1, b, f, h.hc - .01, -1, Halls.CEIL, PAINT)
		for e in ([[0.0, 1.15, Halls.DADO, TILE], [1.15, h.hc, wc, PAINT]] if two else [[0.0, h.hc, wc, PAINT]]):
			along(h.r0, h.r1, b + .01, e[0], e[1], 1, e[2], e[3]); across(h.r0 + .01, b, f, e[0], e[1], 1, e[2], e[3]); across(h.r1 - .01, b, f, e[0], e[1], -1, e[2], e[3]); along(h.r0, L, f - .01, e[0], e[1], -1, e[2], e[3]); along(R, h.r1, f - .01, e[0], e[1], -1, e[2], e[3])
		along(L, R, f - .01, Halls.TALL, h.hc, -1, wc, PAINT); across(L + .005, f, 0, 0, Halls.TALL, 1, wc, PAINT); across(R - .005, f, 0, 0, Halls.TALL, -1, wc, PAINT); flat(L, R, f, 0, Halls.TALL - .005, -1, wc, PAINT)
		var leaf := minf(h.h, .95); var dm := WOOD if h.kind == 2 else STEEL      # the leaves stand open
		for e in [[L - .06, L - .01]] if h.kind == 2 else [[L - .06, L - .01], [R + .01, R + .06]]: if e[0] > h.r0 + .02 and e[1] < h.r1 - .02: box(Halls.BROWN if h.kind == 2 else Halls.GREY, dm, e[0], e[1], f - leaf, f - .02, .04, Halls.TALL - .06)
		var nx := maxi(1, roundi((h.r1 - h.r0) / 3.2)); var nd := maxi(1, roundi(h.D / 3.2))
		for i in nx:
			for j in nd:
				var s := lerpf(h.r0, h.r1, (i + .5) / nx); var d := lerpf(b, f, (j + .5) / nd); if h.st and absf(s - h.sx(0)) < 3.4 and d - b < 5.3: continue
				box(Halls.DARK, STEEL, s - .62, s + .62, d - .17, d + .17, h.hc - .06, h.hc - .015); box(Color(1, .94, .82), LAMP, s - .58, s + .58, d - .13, d + .13, h.hc - .07, h.hc - .058)
	# far(x): x metres from the side wall further from the door; near(x): from the other one
	func far(x: float) -> float: return h.r1 - x if h.c < (h.r0 + h.r1) / 2 + .01 else h.r0 + x
	func near(x: float) -> float: return h.r0 + x if h.c < (h.r0 + h.r1) / 2 + .01 else h.r1 - x
	func w() -> float: return h.r1 - h.r0
	# the same in the measures of the stairwell
	func wall(x0: float, x1: float, d: float, y0: float, y1: float, sg: float, col: Color, m := PAINT) -> void: var p := h.sx(x0); var q := h.sx(x1); along(minf(p, q), maxf(p, q), b + d, y0, y1, sg, col, m)
	func side(x: float, d0: float, d1: float, y0: float, y1: float, sg: float, col: Color, m := PAINT) -> void: across(h.sx(x), b + d0, b + d1, y0, y1, sg if h.sx(1) > h.sx(0) else -sg, col, m)
	func level(x0: float, x1: float, d0: float, d1: float, y: float, sg: float, col: Color, m: int) -> void: var p := h.sx(x0); var q := h.sx(x1); flat(minf(p, q), maxf(p, q), b + d0, b + d1, y, sg, col, m)
	func slope(x0: float, x1: float, da: float, ya: float, db: float, yb: float, sg: float, col: Color, m: int) -> Array:
		var q := [h.sp(x0, da, ya), h.sp(x1, da, ya), h.sp(x1, db, yb), h.sp(x0, db, yb)]; quad(q, Vector3.UP * sg, [Vector2(x0, da), Vector2(x1, da), Vector2(x1, db), Vector2(x0, db)], col, m); return q
	func solid4(q: Array) -> void: slabs.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	func well() -> void:
		var S := h.st; var r := S.r; var i0 := Halls.ST; var i1 := Halls.SW - Halls.ST; var l := Halls.SD - Halls.ST; var e0 := i0 + S.LAND; var e1 := l - S.LAND; var a := Halls.DX - Halls.DH; var z := Halls.DX + Halls.DH; var T := Halls.DT; var Y := h.H - .15
		var wc := Color(.74, .72, .66); var stone := Color(.6, .57, .5); var th := S.THICK; var two := h.kind in [0, 3]
		# seen from the room
		for e in ([[0.0, 1.15, Halls.DADO, TILE], [1.15, h.hc, wc, PAINT]] if two else [[0.0, h.hc, wc, PAINT]]):
			side(Halls.SW, 0, Halls.SD, e[0], e[1], 1, e[2], e[3]); wall(0, a, Halls.SD, e[0], e[1], 1, e[2], e[3]); wall(z, Halls.SW, Halls.SD, e[0], e[1], 1, e[2], e[3])
		wall(a, z, Halls.SD, T, h.hc, 1, wc)
		for y in [0.0, h.H]: side(a, l, Halls.SD, y, y + T, 1, wc); side(z, l, Halls.SD, y, y + T, -1, wc)
		level(a, z, l, Halls.SD, T, -1, wc, PAINT); level(a, z, l, Halls.SD, h.H + .01, 1, stone, FLOOR)
		# inside
		side(i0, i0, l, 0, Y, 1, wc); side(i1, i0, l, 0, Y, -1, wc); wall(i0, i1, i0, 0, Y, 1, wc); wall(i0, a, l, 0, Y, -1, wc); wall(z, i1, l, 0, Y, -1, wc); wall(a, z, l, T, Y, -1, wc)
		var top := h.H + Halls.HEAD; side(1.3, e0, e1, 0, top, -1, wc); side(1.4, e0, e1, 0, top, 1, wc); wall(1.3, 1.4, e0, 0, top, -1, wc); wall(1.3, 1.4, e1, 0, top, 1, wc); wall(1.4, i1, e1, 0, 2 * r - th, 1, wc)
		var m := ceili(r / .17); var g := (e1 - e0) / m
		for k in S.k:
			for lane in 2:
				var x0 := i0 if lane == 0 else 1.4; var x1 := 1.3 if lane == 0 else i1; var y0 := (2 * k + lane) * r; var da := e1 if lane == 0 else e0; var q := -g if lane == 0 else g; var sg := 1.0 if lane == 0 else -1.0
				for i in m: slope(x0, x1, da + q * i, y0 + (i + .5) * r / m, da + q * (i + 1), y0 + (i + .5) * r / m, 1, stone, FLOOR); wall(x0, x1, da + q * i, y0 + maxf(0, i - .5) * r / m, y0 + (i + .5) * r / m, sg, stone * .85)
				slope(x0, x1, da, y0 - th, da + q * m, y0 + r - th, -1, wc, PAINT); solid4(slope(x0, x1, da, y0 - .02, da + q * m, y0 + r - .02, 1, stone, PAINT))
			for e in [[i0, e0, (2 * k + 1) * r], [e1, l, (2 * k + 2) * r]]:      # landings
				level(i0, i1, e[0], e[1], e[2], 1, stone, FLOOR); level(i0, i1, e[0], e[1], e[2] - th, -1, wc, PAINT); wall(i0, i1, e0 if e[0] == i0 else e1, e[2] - th, e[2], 1 if e[0] == i0 else -1, stone * .85)
				var c := []; for x in [[i0, e[0]], [i1, e[0]], [i1, e[1]], [i0, e[1]]]: c.append(h.sp(x[0], x[1], e[2] - .02))
				solid4(c)
			var y := (2 * k + 1) * r; box(Color(1, .94, .82), LAMP, h.sx(.9), h.sx(1.8), b + i0, b + i0 + .05, y + 1.9, y + 1.98)
			if k < S.k - 1: box(Halls.BROWN, WOOD, h.sx(Halls.DX - .45), h.sx(Halls.DX + .45), b + l - .04, b + l, y + r, y + r + 2.02); box(Halls.GREY, STEEL, h.sx(Halls.DX - .36), h.sx(Halls.DX - .26), b + l - .08, b + l - .04, y + r + 1, y + r + 1.04)      # a flat's front door, closed
		box(Halls.GREY, STEEL, h.sx(i0), h.sx(1.3), b + e1 - .05, b + e1 - .01, h.H + .04, h.H + 1)
	func plant(s: float, d: float) -> void:
		box(Halls.WHITE, PAINT, s - .2, s + .2, d - .2, d + .2, 0, .42, true)
		for i in 9:
			var a := i * .7 + rn.randf(); var l := .25 + .25 * rn.randf(); var p := h.on(s, d, .42); var q := h.on(s + l * cos(a), d + l * sin(a), 1.0 + .5 * rn.randf()); q.y += p.y - .42 - h.on(s + l * cos(a), d + l * sin(a)).y; var e := (U * -sin(a) + O * cos(a)) * .09; var m := p.lerp(q, .6); quad([p, m - e, q, m + e], Vector3(cos(a) * .3, .9, sin(a) * .3).normalized(), [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Color(.07, .17, .05), LEAF)
	func flats() -> void:
		var stairs := h.st == null and w() >= 4.2 and h.D >= 4.8 and h.hc > 2.5
		if stairs:      # up along the far wall to a landing with a closed door
			var m := 5; var d0 := b + 1.1 + m * .3
			for i in m: box(Color(.6, .57, .5), PAINT, far(0), far(1.25), d0 - (i + 1) * .3, d0 - i * .3, 0, .16 * (i + 1), true)
			box(Color(.6, .57, .5), PAINT, far(0), far(1.25), b, b + 1.1, 0, .16 * m, true); box(Halls.BROWN, WOOD, far(.2), far(1.1), b, b + .05, .16 * m, minf(.16 * m + 1.85, h.hc - .02))
			for i in range(0, m + 1): box(Halls.GREY, STEEL, far(1.23), far(1.27), d0 - i * .3 - .02, d0 - i * .3 + .02, .16 * i, .16 * i + .9)
			box(Halls.GREY, STEEL, far(1.225), far(1.275), b, b + 1.1, .16 * m + .88, .16 * m + .93)
		for x in ([.95, 2.45] if w() >= 5.4 else [.95]):      # lifts
			var q := near(x); box(Halls.DARK, STEEL, q - .62, q + .62, b, b + .05, 0, 2.2); box(Halls.GREY, STEEL, q - .52, q - .01, b + .05, b + .08, 0, 2.1); box(Halls.GREY, STEEL, q + .01, q + .52, b + .05, b + .08, 0, 2.1); box(Halls.GREY, STEEL, q + .7, q + .8, b, b + .03, 1.0, 1.3); box(Color(1, .5, .2), LAMP, q - .12, q + .12, b + .05, b + .06, 2.13, 2.18)
		var m0 := b + 1.0; var m1 := minf(m0 + 2.1, f - 1.4)      # post boxes
		if m1 - m0 > .7:
			box(Halls.DARK, STEEL, near(0), near(.14), m0, m1, .85, 1.75)
			for i in int((m1 - m0) / .3): for j in 5: box(Halls.GREY, STEEL, near(.14), near(.16), m0 + .03 + i * .3, m0 + .28 + i * .3, .88 + j * .172, 1.03 + j * .172)
		if w() >= 3.4: plant(far(.45), f - .5)
		if w() >= 3.4 and h.D >= 4.4: box(Color(.5, .05, .04), GOODS, far(0), far(.18), f - 1.7, f - 1.2, .9, 1.6)      # fire hose
	func shop() -> void:
		for sd in 2:
			var x := near if sd else far; var d := b + 1.2 if sd or h.st == null else b + Halls.SD + .2
			while d < f - 1.9:
				box(Halls.DARK, STEEL, x.call(0), x.call(.06), d, d + 1.2, 0, 1.9); Halls.shape(solid, [h.at(x.call(0), d), h.at(x.call(.42), d), h.at(x.call(.42), d + 1.2), h.at(x.call(0), d + 1.2)], 0, 1.9, 0)
				for j in 4:
					box(Halls.WHITE, PAINT, x.call(.02), x.call(.42), d, d + 1.2, .12 + j * .48, .16 + j * .48); var q := d + .05
					while q < d + 1.0: var g := .12 + .2 * rn.randf(); goods(x.call(.06), x.call(.2 + .15 * rn.randf()), q, q + g, .16 + j * .48, .12 + .2 * rn.randf(), .65); q += g + .03
				d += 1.25
		if w() > 6.4 and h.st == null:      # an island in the middle, away from the door's line
			var q := far(w() * .33); var d := b + 2.6
			while d < f - 2.2:
				box(Halls.DARK, STEEL, q - .05, q + .05, d, d + 1.2, 0, 1.35); Halls.shape(solid, [h.at(q - .42, d), h.at(q + .42, d), h.at(q + .42, d + 1.2), h.at(q - .42, d + 1.2)], 0, 1.35, 0)
				for j in 3:
					box(Halls.WHITE, PAINT, q - .42, q + .42, d, d + 1.2, .1 + j * .45, .14 + j * .45)
					for sg in [-1, 1]: for z in [.08, .62]: goods(q + sg * .12, q + sg * .36, d + z, d + z + .3 + .2 * rn.randf(), .14 + j * .45, .14 + .14 * rn.randf(), .75)
				d += 1.2
		if h.D > 3.4: var e := far if h.st == null else near; var q0: float = e.call(.7); var q1: float = e.call(minf(3.0, w() * .6)); box(Halls.BROWN, WOOD, q0, q1, b + .95, b + 1.5, 0, 1.0, true); box(Halls.DARK, STEEL, q0, q1, b + .9, b + 1.55, 1.0, 1.04); var m := (q0 + q1) / 2; box(Halls.DARK, STEEL, m - .2, m + .2, b + 1.1, b + 1.15, 1.06, 1.4)
	func goods(s0: float, s1: float, d0: float, d1: float, y: float, tall: float, often: float) -> void: if rn.randf() < often: box([Color(.55, .36, .14), Color(.55, .08, .06), Color(.14, .24, .42), Color(.75, .73, .66), Color(.12, .3, .13), Color(.75, .55, .1)][rn.randi() % 6], GOODS, s0, s1, d0, d1, y, y + tall)
	func home() -> void:
		var e := b + minf(2.5, h.D - 1.6); var S := [Color(.2, .26, .34), Color(.42, .3, .2), Color(.3, .32, .28)][h.dice % 3] as Color
		box(S, CLOTH, far(.05), far(.95), b + .5, e, 0, .42, true); box(S, CLOTH, far(.05), far(.28), b + .5, e, .42, .85)
		for d in [b + .5, e - .2]: box(S, CLOTH, far(.05), far(.95), d, d + .2, .42, .62)
		if w() > 3.8: box(Halls.BROWN, WOOD, far(1.45), far(2.0), b + .9, b + 1.9, .32, .4, true); for x in [1.5, 1.95]: for d in [.97, 1.83]: box(Halls.DARK, STEEL, far(x) - .03, far(x) + .03, b + d - .03, b + d + .03, 0, .32)
		box(Halls.BROWN, WOOD, near(0), near(.42), b + .7, b + minf(2.2, h.D - 1.4), 0, .55, true); box(Halls.DARK, GOODS, near(.05), near(.1), b + .85, b + minf(2.0, h.D - 1.5), .7, 1.4)
		if h.D > 3.8: var m := (h.r0 + h.r1) / 2; box(Halls.WHITE, PAINT, m - .9, m + .9, b, b + .58, 0, .88, true); box(Halls.DARK, STEEL, m - .92, m + .92, b, b + .6, .88, .92); box(Halls.BROWN, WOOD, m - .9, m + .9, b, b + .34, 1.45, 2.15)
		if w() > 3.4: plant(far(.4), f - .45)
	func office() -> void:
		var m := (h.r0 + h.r1) / 2 if h.st == null else near((w() - Halls.SW) / 2); var q := minf(1.7, w() * .3) if h.st == null else 1.4
		if h.D > 4.5: box(Halls.BROWN, WOOD, m - q, m + q, b + 1.5, b + 2.1, 0, 1.08, true); box(Halls.DARK, STEEL, m - q - .05, m + q + .05, b + 1.45, b + 2.15, 1.08, 1.12)
		for sd in 2:
			var x := near if sd else far; var d := b + 2.4 if sd or h.st == null else b + Halls.SD + .2
			while d < f - 2.4:
				box(Halls.BROWN, WOOD, x.call(.08), x.call(.5), d, d + 1.6, .4, .46, true)
				for z in [.15, 1.4]: box(Halls.GREY, STEEL, x.call(.2), x.call(.4), d + z, d + z + .05, 0, .4)
				d += 2.0
		box(Halls.DARK, STEEL, m - 1, m + 1, b, b + .04, 1.3, 2.1); box(Halls.WHITE, PAINT, m - .95, m + .95, b + .04, b + .05, 1.35, 2.05)
		if w() > 7: for z in ([.22, .78] if h.st == null else [.24]): var s := lerpf(h.r0, h.r1, z) if h.st == null else near(w() * z); box(Halls.WALL, PAINT, s - .2, s + .2, b + h.D * .5 - .2, b + h.D * .5 + .2, 0, h.hc, true)
		if w() > 3.4: plant(far(.45), f - .5)
