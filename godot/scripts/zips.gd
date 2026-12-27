class_name Zips
extends Node3D
## Cables between roofs that have stairs. They are looked for around the player while the houses there are loaded, and are the same every time.
const UP := 3.2           # of the cable over the roof
const HANG := 2.05        # from the cable to the feet
const SPEED := 15.0
var G: Game
var list := []            # {a, b: ends of the cable, h, o: the halls, n: what is drawn}
var done := {}
var tick := 0.0

func clear() -> void:
	for z in list: z.n.queue_free()
	list.clear(); done.clear()

## a place on the roof near the edge that faces q
func foot(h: Halls.Hall, q: Vector2) -> Vector3:
	var c := Vector2(); for v in h.p: c += v
	c /= h.p.size(); var d := (q - c).normalized(); var s := Vector2(-d.y, d.x)
	for o in [0.0, 1.8, -1.8, 3.6, -3.6]:
		var x: Vector2 = c + s * o; var m := -1.0
		for i in h.p.size():
			var y = Geometry2D.segment_intersects_segment(x, x + d * 90, h.p[i], h.p[(i + 1) % h.p.size()])
			if y != null: m = maxf(m, x.distance_to(y))
		if m < 1.5: continue
		var e := x + d * (m - 1.3)
		if not Geometry2D.is_point_in_polygon(e, h.p) or h.shaft(e.x, e.y, .9): continue
		var g := Ter.H(e.x, e.y) + h.H; var p := Vector3(e.x, g, e.y); G.W.ph.resolve(p, .45, 1.8, .2)
		if not G.W.ph.hit and absf(G.W.ph.ground(e.x, e.y, g, .3) - g) < .1: return p
	return Vector3(1e9, 0, 0)

func pair(h: Halls.Hall, o: Halls.Hall) -> bool:
	var a := foot(h, o.corner(0, 0)); var b := foot(o, h.corner(0, 0))
	if a.x > 1e8 or b.x > 1e8: return false
	var l := a.distance_to(b)
	if l < 14 or l > 85 or absf(a.y - b.y) > l * .42: return false
	a.y += UP; b.y += UP; var d := (b - a).normalized(); var low := Vector3(0, HANG - .12, 0); var s := d.cross(Vector3.UP).normalized() * .4
	for e in [Vector3.ZERO, low, low * .5 + s, low * .5 - s]: if not G.W.los(a + d * .3 - e, b - d * .3 - e): return false
	for z in list:      # not across another one
		if Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(z.a.x, z.a.z), Vector2(z.b.x, z.b.z)) != null: return false
	var steel := Gear.mat(Color(.3, .31, .33), .4, .8); var n := MeshInstance3D.new(); var paint := Gear.mat(Color(.85, .55, .1), .6, .1); var parts := [[Gear.cyl(.018, .018, l, 5), steel, (a + b) / 2, Basis(Quaternion(Vector3.UP, d)).get_euler()]]
	for q in [a, b]: parts.append_array([[Gear.cyl(.06, .05, UP + .1, 8), steel, q - Vector3(0, UP / 2 - .05, 0)], [Gear.cyl(.065, .065, .25, 8), paint, q - Vector3(0, 1.3, 0)], [Gear.cube(.5, .06, .5), steel, q - Vector3(0, UP - .03, 0)]])
	var mid := (a + b) / 2
	for q in parts: q[2] -= mid
	n.mesh = Gear.join(parts); n.position = mid; add_child(n); list.append({a = a, b = b, h = h, o = o, n = n}); return true

func update(p: Vector3, dt: float) -> void:
	tick -= dt
	if tick > 0: return
	tick = .35
	for z in list.duplicate():
		if minf(z.a.distance_to(p), z.b.distance_to(p)) > 260 or z.h.plug == null or z.o.plug == null: z.n.queue_free(); list.erase(z); done.erase(z.h)
	var k := 0
	for h: Halls.Hall in G.W.halls.around(p.x, p.z, 150):
		if h.st == null or h.plug == null or done.has(h): continue
		k += 1; if k > 2: return
		done[h] = true
		if h.dice % 5 > 1: continue
		var l := []; var c := h.corner(0, 0)
		for o: Halls.Hall in G.W.halls.around(c.x, c.y, 85): if o != h and o.st and o.plug != null: l.append([c.distance_to(o.corner(0, 0)), o.i, o])
		l.sort(); var made := 0
		for e in l.slice(0, 7):
			if list.any(func(z): return (z.h == h and z.o == e[2]) or (z.h == e[2] and z.o == h)): continue
			if pair(h, e[2]): made += 1; if made == 1: break
	for h in done.keys(): if h.plug == null: done.erase(h)

## the end of a cable within reach: [from, to]
func at(p: Vector3) -> Array:
	for z in list:
		for e in [[z.a, z.b], [z.b, z.a]]:
			var q: Vector3 = e[0]
			if Vector2(q.x - p.x, q.z - p.z).length() < 2.0 and absf(q.y - UP - p.y) < 1.2: return e
	return []
static func ride(e: Array) -> Dictionary: return {a = e[0], b = e[1], s = 0.0, l = e[0].distance_to(e[1])}
## moves someone along; true at the end
static func slide(x: Person, dt: float) -> bool:
	var z := x.zip; z.s += SPEED * dt * clampf(.35 + z.s / 5, 0, 1); var k := clampf(z.s / z.l, 0, 1); x.pos = z.a.lerp(z.b, k) - Vector3(0, HANG + .12 * 4 * k * (1 - k), 0); x.vel = (z.b - z.a) / z.l * SPEED; return k >= 1
