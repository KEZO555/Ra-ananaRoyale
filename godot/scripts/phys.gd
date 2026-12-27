class_name Phys
extends RefCounted
## Upright solid shapes on a grid: walking, standing, pushing out of walls. Heights are measured from the ground under the shape.
## Shots and lines of sight use Godot's own physics with the same shapes (see World).
class Solid:
	var p: PackedVector2Array
	var y0: float
	var y1: float
	var x0 := 1e9
	var z0 := 1e9
	var x1 := -1e9
	var z1 := -1e9
	var house := false
	var hip := 0.0
	var st: Stairs          # a stairwell: many floors above each other, the walls around it are shapes of their own
	var rim := false        # only the low wall along the edge of a roof
	var lid := false        # hangs over a room: only in the way of someone higher than its lower side

## A stairwell up to the roof. Two flights beside each other between a landing at the front (whole floors) and one at the back (half floors).
## Measured from its far back corner: x across, d towards the front. The first flight goes up at x = 0, from the front to the back.
class Stairs:
	const LAND := 1.1
	const THICK := .18
	var o: Vector2
	var u: Vector2
	var n: Vector2
	var w: float
	var l: float
	var r: float            # height of one flight
	var k: int              # pairs of flights
	func _init(p: PackedVector2Array, H: float) -> void:
		o = p[0]; w = p[0].distance_to(p[1]); l = p[0].distance_to(p[3]); u = (p[1] - o) / w; n = (p[3] - o) / l; k = maxi(1, roundi(H / 3.1)); r = H / k / 2
	func has(x: float, z: float, m := 0.0) -> bool: var q := Vector2(x, z) - o; var a := q.dot(u); var d := q.dot(n); return a > m and a < w - m and d > m and d < l - m
	## height of the lowest floor here and how many lie above each other, 2 * r apart
	func low(x: float, z: float) -> Vector2:
		var q := Vector2(x, z) - o; var d := q.dot(n)
		if d >= l - LAND: return Vector2(0, k + 1)
		if d <= LAND: return Vector2(r, k)
		var t := (l - LAND - d) / (l - 2 * LAND)
		return Vector2(t * r if q.dot(u) < w / 2 else (2 - t) * r, k)
	func floor_(x: float, z: float, top: float) -> float: var a := low(x, z); var i := mini(floori((top - a.x) / (2 * r)), int(a.y) - 1); return a.x + 2 * r * i if i >= 0 else -1.0
	func ceil_(x: float, z: float, y: float) -> float: var a := low(x, z); var i := maxi(0, floori((y + .5 - a.x) / (2 * r)) + 1); return a.x + 2 * r * i - THICK if i < a.y else 1e9

const RIM := .22
const C := 10.0
var ox: float
var oz: float
var nx: int
var nz: int
var lim: Dictionary
var cells: Array = []

func _init(x0: float, z0: float, x1: float, z1: float, l: Dictionary) -> void:
	ox = x0; oz = z0; lim = l; nx = int(ceil((x1 - x0) / C)) + 2; nz = int(ceil((z1 - z0) / C)) + 2; cells.resize(nx * nz)

func ix(x: float) -> int: return clampi(floori((x - ox) / C) + 1, 0, nx - 1)
func iz(z: float) -> int: return clampi(floori((z - oz) / C) + 1, 0, nz - 1)

## l: for every shape its corner count, bottom, top, kind (1 house, 2 house with a pitched roof, 3 and 4 the same above an entrance hall, 5 the wall above a doorway, 6 a stairwell, 7 the low wall around a roof, 8 inside a stairwell), then the corners
func add_list(l: PackedFloat32Array) -> Array:
	var o := []; var i := 0
	while i < l.size():
		var s := Solid.new(); var n := int(l[i]); s.y0 = l[i + 1]; s.y1 = l[i + 2]; var kd := int(l[i + 3]); s.house = kd > 0 and kd < 5 or kd == 6; s.rim = kd == 7; s.hip = 0.42 if kd == 2 or kd == 4 else 0.0; s.lid = kd > 2 and kd < 6; i += 4
		for k in n:
			var v := Vector2(l[i], l[i + 1]); i += 2; s.p.append(v)
			s.x0 = minf(s.x0, v.x); s.x1 = maxf(s.x1, v.x); s.z0 = minf(s.z0, v.y); s.z1 = maxf(s.z1, v.y)
		if kd == 6: s.st = Stairs.new(s.p, s.y1)
		for b in range(iz(s.z0 - 0.6), iz(s.z1 + 0.6) + 1):
			for a in range(ix(s.x0 - 0.6), ix(s.x1 + 0.6) + 1):
				var q: int = b * nx + a
				if cells[q] == null: cells[q] = [s]
				else: cells[q].append(s)
		o.append(s)
	return o

func remove_list(o: Array) -> void:
	for s: Solid in o:
		for b in range(iz(s.z0 - 0.6), iz(s.z1 + 0.6) + 1):
			for a in range(ix(s.x0 - 0.6), ix(s.x1 + 0.6) + 1): cells[b * nx + a].erase(s)

func near(x: float, z: float) -> Array:
	var c = cells[iz(z) * nx + ix(x)]
	return c if c != null else []

func top(s: Solid, x: float, z: float) -> float:
	return s.y1 if s.hip == 0.0 else s.y1 + s.hip * edge(s.p, Vector2(x, z))

static func edge(p: PackedVector2Array, q: Vector2) -> float:
	var m := 1e9; var j := p.size() - 1
	for i in p.size():
		m = minf(m, q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, p[j], p[i]))); j = i
	return sqrt(m)

func ground(x: float, z: float, y: float, step := 0.55) -> float:
	var b := Ter.H(x, z); var g := 0.0; y -= b
	for s: Solid in near(x, z):
		if s.st:
			if x > s.x0 and x < s.x1 and z > s.z0 and z < s.z1 and s.st.has(x, z): g = maxf(g, s.st.floor_(x, z, y + step))
			continue
		if x < s.x0 or x > s.x1 or z < s.z0 or z > s.z1 or (s.y1 <= g and s.hip == 0.0) or (s.y1 > y + step and s.hip == 0.0): continue
		if not Geometry2D.is_point_in_polygon(Vector2(x, z), s.p): continue
		if s.rim and edge(s.p, Vector2(x, z)) > RIM: continue
		var t := top(s, x, z)
		if t <= y + step and t > g: g = t
	return g + b

## push an upright cylinder out of everything it overlaps; returns [new place, was something hit]
var hit := false
func resolve(pos: Vector3, r: float, h: float, step := 0.5) -> Vector3:
	hit = false
	for k in 3:
		var moved := false; var y := pos.y - Ter.H(pos.x, pos.z)
		for s: Solid in near(pos.x, pos.z):
			if pos.x < s.x0 - r or pos.x > s.x1 + r or pos.z < s.z0 - r or pos.z > s.z1 + r or s.y0 > y + h or s.st or (s.lid and y < s.y0) or (s.y1 <= y + step and s.hip == 0.0): continue
			if s.hip > 0.0 and top(s, pos.x, pos.z) <= y + step: continue
			var q := Vector2(pos.x, pos.z); var p := s.p; var inside := Geometry2D.is_point_in_polygon(q, p); var bd := 1e9; var b := Vector2(); var j := p.size() - 1
			for i in p.size():
				var c := Geometry2D.get_closest_point_to_segment(q, p[j], p[i]); var d := q.distance_squared_to(c); j = i
				if d < bd: bd = d; b = c
			bd = sqrt(bd)
			if s.rim and inside:      # on the roof: keeps r away from the inner face of the low wall
				if bd >= r + RIM or bd < 1e-4: continue
				var g := (r + RIM - bd) / bd; pos.x += (pos.x - b.x) * g; pos.z += (pos.z - b.y) * g; moved = true; hit = true; continue
			if not inside and bd >= r: continue
			var m := maxf(bd, 1e-4); var f := -(r + bd) / m if inside else (r - bd) / m
			pos.x += (pos.x - b.x) * f; pos.z += (pos.z - b.y) * f; moved = true; hit = true
		if not moved: break
	pos.x = clampf(pos.x, lim.x0, lim.x1); pos.z = clampf(pos.z, lim.z0, lim.z1)
	return pos

## how high the feet of someone h tall may be under the ceiling here
func under(x: float, z: float, y: float, h: float) -> float:
	var b := Ter.H(x, z); var m := 1e9
	for s: Solid in near(x, z):
		if s.st: if s.st.has(x, z): m = minf(m, s.st.ceil_(x, z, y - b) + b - h)
		if s.lid and y - b < s.y0 and x > s.x0 and x < s.x1 and z > s.z0 and z < s.z1 and Geometry2D.is_point_in_polygon(Vector2(x, z), s.p): m = minf(m, s.y0 + b - h)
	return m

func in_house(x: float, z: float, m := 0.0) -> bool:
	for s: Solid in near(x, z):
		if not s.house or x < s.x0 - m or x > s.x1 + m or z < s.z0 - m or z > s.z1 + m: continue
		if Geometry2D.is_point_in_polygon(Vector2(x, z), s.p) or (m > 0.0 and edge(s.p, Vector2(x, z)) < m): return true
	return false
