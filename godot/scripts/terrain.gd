class_name Ter
## The hills. Heights every 20 m; between them the ground is flat triangles, exactly the ones that are drawn.
static var h := PackedFloat32Array()
static var X0 := 0.0
static var Z0 := 0.0
static var NX := 0
static var NZ := 0
static var S := 20.0

static func load_heights(grid: Array) -> void:
	X0 = grid[0]; Z0 = grid[1]; NX = int(grid[2]); NZ = int(grid[3]); S = grid[4]
	var b := FileAccess.get_file_as_bytes("res://data/heights.bin")
	h.resize(b.size() / 2)
	for i in h.size(): h[i] = b.decode_s16(i * 2) / 100.0

static func H(x: float, z: float) -> float:
	var u := clampf((x - X0) / S, 0.0, NX - 1.001)
	var v := clampf((z - Z0) / S, 0.0, NZ - 1.001)
	var i := int(u); var j := int(v); var k := j * NX + i
	u -= i; v -= j
	if u + v <= 1.0:
		var a := h[k]
		return a + (h[k + 1] - a) * u + (h[k + NX] - a) * v
	var d := h[k + NX + 1]
	return d + (h[k + NX] - d) * (1.0 - u) + (h[k + 1] - d) * (1.0 - v)

static func slope(x: float, z: float) -> Vector2:
	return Vector2((H(x + 2, z) - H(x - 2, z)) / 4.0, (H(x, z + 2) - H(x, z - 2)) / 4.0)

## Triangles of the ground for one square of the city, corner at i0, j0, n steps wide
static func faces(i0: int, j0: int, n: int) -> PackedVector3Array:
	var o := PackedVector3Array()
	for j in range(j0, j0 + n):
		for i in range(i0, i0 + n):
			var a := pt(i, j); var b := pt(i + 1, j); var c := pt(i, j + 1); var d := pt(i + 1, j + 1)
			o.append_array([a, b, c, b, d, c])
	return o

static func pt(i: int, j: int) -> Vector3:
	return Vector3(X0 + i * S, h[mini(j, NZ - 1) * NX + mini(i, NX - 1)], Z0 + j * S)

## corners of the triangles of a flat shape. Measured from its first corner: far from the middle of the map small shapes would get none
static func tris(p: PackedVector2Array) -> PackedInt32Array:
	var o := PackedVector2Array()
	for q in p: o.append(q - p[0])
	return Geometry2D.triangulate_polygon(o)

## Walls and tops of upright shapes, for shots and sight. l: corners, bottom, top, kind, then the corners
static func prisms(l: PackedFloat32Array, core := false) -> PackedVector3Array:
	var o := PackedVector3Array(); var i := 0
	while i < l.size():
		var n := int(l[i]); var y0 := l[i + 1]; var y1 := l[i + 2]; var kd := int(l[i + 3]); i += 4
		if kd == 6 or (kd == 8 and not core): i += n * 2; continue      # stairs are made with the room
		var p := PackedVector2Array()
		for k in n: p.append(Vector2(l[i + k * 2], l[i + k * 2 + 1]))
		i += n * 2
		var g := PackedFloat32Array()
		for q in p: g.append(H(q.x, q.y))
		for k in n:
			var m := (k + 1) % n; var a := p[k]; var b := p[m]
			var A := Vector3(a.x, g[k] + y0, a.y); var B := Vector3(b.x, g[m] + y0, b.y)
			var C := Vector3(b.x, g[m] + y1, b.y); var D := Vector3(a.x, g[k] + y1, a.y)
			o.append_array([A, C, B, A, D, C])
		if kd == 7: continue
		var t := tris(p)
		for k in t: o.append(Vector3(p[k].x, g[k] + y1, p[k].y))
		if y0 > 0.0: for k in t: o.append(Vector3(p[k].x, g[k] + y0, p[k].y))      # a ceiling, the underside of a shelf
	return o
