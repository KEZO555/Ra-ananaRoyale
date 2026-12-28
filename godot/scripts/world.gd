class_name World
extends Node3D
## The city. A light copy of all of it is always there; full blocks of 180 m are loaded around the player and dropped behind.
const CELL := 180.0
const REACH := {"low": 60.0, "med": 110.0, "high": 240.0}
const VIEW := {"low": [1500.0, 600.0], "med": [2600.0, 1100.0], "high": [6000.0, 2400.0]}   # how far houses and trees are drawn
const LOD := ["car0", "car1", "car2", "ccar", "barrier", "plamp", "bench", "shrub", "t0", "t1", "t2", "t3", "t4", "t5", "hedge"]      # the trees' full models are called <name>_hi

var D: Dictionary
var ph: Phys
var lim: Dictionary
var ncx: int
var ncz: int
var q := "high"
var reach := 240.0
var blocks := {}          # number -> loaded block
var wanted := {}          # number -> being read
var making := {}          # number -> read, and being put together beside the game
var have := {}            # numbers that have a block at all
var far := {}             # number -> things of the light copy
var version := 0
var also := []             # another place whose blocks are needed: around the friend, when this computer runs the bots
var nodes := PackedVector3Array()
var links := {}
var main := PackedInt32Array()
var astar := AStar3D.new()
var closest := AStar3D.new()
var spots := PackedVector2Array()
var hood_grid := PackedByteArray()
var segs := {}
var road_at := {}
var road_n := 0
var grass := Grass.new()
var halls := Halls.new()
var cut := {}             # blocks with doorways
var full := {}            # full models of what stands near the camera
var stand := {}           # data/near.res: block -> kind -> where they stand
var near_at := Vector3(1e9, 0, 0)
var env: Environment
var sun: DirectionalLight3D
signal progress(text: String, part: float)

func build(quality: String) -> void:
	q = quality; reach = REACH[q]
	progress.emit("קורא את המפה", 0.05); await get_tree().process_frame
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data/meta.json")); lim = D.lim; Ter.load_heights(D.grid)
	ncx = int((Ter.NX - 1) * Ter.S / CELL); ncz = int((Ter.NZ - 1) * Ter.S / CELL)
	for f in ResourceLoader.list_directory("res://city/cells"): have[int(f)] = true
	for f in ResourceLoader.list_directory("res://city/halls"): cut[int(f)] = true
	progress.emit("מיישר את הגבעות", 0.15); await get_tree().process_frame
	ph = Phys.new(Ter.X0, Ter.Z0, Ter.X0 + (Ter.NX - 1) * Ter.S, Ter.Z0 + (Ter.NZ - 1) * Ter.S, lim)
	light(); hills()
	progress.emit("מקים את רעננה", 0.35); await get_tree().process_frame
	var hs := FileAccess.get_file_as_bytes("res://data/houses.bin").to_float32_array(); add_child(halls); hs = halls.open(hs); halls.setup(self); ph.add_list(hs); body(Ter.prisms(hs), 1)
	progress.emit("מצייר את העיר מרחוק", 0.5); await get_tree().process_frame
	var fs: Node3D = load("res://city/far.scn").instantiate(); add_child(fs); whiten(fs)
	for c: GeometryInstance3D in fs.get_children():
		var s := c.name.rsplit("_", true, 1); var i := int(s[1]); far.get_or_add(i, []).append(c)
		c.visibility_range_end = VIEW[q][1] if c.name.begins_with("tree") else VIEW[q][0]
	var lm: Node3D = load("res://city/landmarks.scn").instantiate(); add_child(lm); whiten(lm); mellow(lm)
	progress.emit("מחבר את הרחובות", 0.7); await get_tree().process_frame
	net(); Dress.setup(self); await get_tree().process_frame
	add_child(grass); grass.setup(self)
	if ResourceLoader.exists("res://data/near.res"): stand = load("res://data/near.res").get_meta("near")
	for k in LOD:
		var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; var hi := "res://models/%s_hi.res" % k; m.mesh = load(hi if ResourceLoader.exists(hi) else "res://models/%s.res" % k); m.instance_count = 64; m.visible_instance_count = 0
		var e := MultiMeshInstance3D.new(); e.multimesh = m; e.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 300, 10000)); add_child(e); whiten(e); m = e.multimesh; full[k] = {"m": m, "on": {}, "node": e}

# ---------- light
func light() -> void:
	sun = DirectionalLight3D.new(); add_child(sun); sun.look_at_from_position(Vector3(-0.62, 0.66, 0.5), Vector3.ZERO)
	sun.light_color = Color(1, 0.886, 0.729); sun.light_energy = 1.35; sun.shadow_enabled = true; sun.light_angular_distance = 0.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q != "low" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = {"low": 120.0, "med": 220.0, "high": 420.0}[q]; sun.directional_shadow_split_1 = 0.05; sun.directional_shadow_split_2 = 0.16; sun.directional_shadow_split_3 = 0.42; sun.directional_shadow_blend_splits = q == "high"
	sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.2; sun.directional_shadow_fade_start = 0.85
	var s := ShaderMaterial.new(); s.shader = load("res://shaders/sky.gdshader"); var sk := Sky.new(); sk.sky_material = s; sk.radiance_size = Sky.RADIANCE_SIZE_128; sk.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = sk; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.75; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 0.92; env.tonemap_white = 6.0
	env.fog_enabled = true; env.fog_density = 0.0004; env.fog_light_color = Color(0.72, 0.7, 0.66); env.fog_light_energy = 0.9; env.fog_sun_scatter = 0.12; env.fog_aerial_perspective = 0.35; env.fog_sky_affect = 0.0
	env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_bloom = 0.02; env.glow_hdr_threshold = 1.3
	env.ssao_enabled = q != "low"; env.ssao_radius = 1.3; env.ssao_intensity = 2.2; env.ssao_power = 1.4; env.ssil_enabled = q == "high"; env.ssil_intensity = 0.7
	env.adjustment_enabled = true; env.adjustment_saturation = 1.02; env.adjustment_contrast = 1.03
	var w := WorldEnvironment.new(); w.environment = env; add_child(w)

func hills() -> void:
	var mt: Material = load("res://materials/ground.tres"); var n := 36   # squares of 36 steps
	for b in range(0, Ter.NZ - 1, n):
		for a in range(0, Ter.NX - 1, n):
			var p := PackedVector3Array(); var nn := PackedVector3Array(); var ix := PackedInt32Array(); var na := mini(n, Ter.NX - 1 - a); var nb := mini(n, Ter.NZ - 1 - b)
			for j in nb + 1:
				for i in na + 1:
					var v := Ter.pt(a + i, b + j); p.append(v); var s := Ter.slope(v.x, v.z); nn.append(Vector3(-s.x, 1, -s.y).normalized())
					if i < na and j < nb: var k := j * (na + 1) + i; ix.append_array([k, k + 1, k + na + 1, k + 1, k + na + 2, k + na + 1])
			var r := []; r.resize(Mesh.ARRAY_MAX); r[Mesh.ARRAY_VERTEX] = p; r[Mesh.ARRAY_NORMAL] = nn; r[Mesh.ARRAY_INDEX] = ix
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r); m.surface_set_material(0, mt)
			var e := MeshInstance3D.new(); e.mesh = m; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(e)
	body(Ter.faces(0, 0, 0) if false else hill_faces(), 1)
	var u := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(16000, 16000); u.mesh = pm; var um := StandardMaterial3D.new(); um.albedo_color = Color(0.49, 0.478, 0.32); um.roughness = 1; u.material_override = um; u.position = Vector3(D.frame[0], -46, D.frame[1]); u.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(u)

func hill_faces() -> PackedVector3Array:
	var o := PackedVector3Array(); o.resize((Ter.NX - 1) * (Ter.NZ - 1) * 6); var k := 0
	for j in Ter.NZ - 1:
		for i in Ter.NX - 1:
			var a := Ter.pt(i, j); var b := Ter.pt(i + 1, j); var c := Ter.pt(i, j + 1); var d := Ter.pt(i + 1, j + 1)
			o[k] = a; o[k + 1] = b; o[k + 2] = c; o[k + 3] = b; o[k + 4] = d; o[k + 5] = c; k += 6
	return o

func body(f: PackedVector3Array, layer: int) -> void:
	var b := StaticBody3D.new(); b.collision_layer = layer; b.collision_mask = 0; var c := CollisionShape3D.new(); var s := ConcavePolygonShape3D.new(); s.backface_collision = true; s.set_faces(f); c.shape = s; b.add_child(c); add_child(b)

# ---------- streets: where bots walk, names, neighbourhoods
func net() -> void:
	var n: Array = D.nodes; var g := 0
	for i in range(0, n.size(), 2): nodes.append(Vector3(n[i], Ter.H(n[i], n[i + 1]), n[i + 1])); astar.add_point(g, nodes[g]); g += 1
	var e: Array = D.edges
	for i in range(0, e.size(), 2):
		var a := int(e[i]); var b := int(e[i + 1]); astar.connect_points(a, b)
		if not links.has(a): links[a] = b
		if not links.has(b): links[b] = a
	for i in D.main: main.append(int(i)); closest.add_point(int(i), Vector3(nodes[int(i)].x, 0, nodes[int(i)].z))
	for i in range(0, D.spots.size(), 2): spots.append(Vector2(D.spots[i], D.spots[i + 1]))
	for c: String in D.hoodGrid: hood_grid.append(("0123456789abcdefghijklmnopqrstuvwxyz").find(c))
	for r in D.roads:
		var pl := PackedVector2Array(); var bx := Rect2(r.p[0][0], r.p[0][1], 0, 0)
		for v in r.p: pl.append(Vector2(v[0], v[1])); bx = bx.expand(pl[-1])
		var rd := [pl, r.w + r.sw * 2 + 0.24, r, bx, road_n]; road_n += 1
		for x in range(floori(bx.position.x / 240), floori(bx.end.x / 240) + 1): for z in range(floori(bx.position.y / 240), floori(bx.end.y / 240) + 1): road_at.get_or_add(Vector2i(x, z), []).append(rd)
		if r.n == "": continue
		for i in range(1, r.p.size()):
			var a := Vector2(r.p[i - 1][0], r.p[i - 1][1]); var b := Vector2(r.p[i][0], r.p[i][1]); var s := [a, b, r.n]
			for x in range(floori((minf(a.x, b.x) - 60) / 120), floori((maxf(a.x, b.x) + 60) / 120) + 1):
				for z in range(floori((minf(a.y, b.y) - 60) / 120), floori((maxf(a.y, b.y) + 60) / 120) + 1): segs.get_or_add(Vector2i(x, z), []).append(s)

func near_roads(c: Vector2, r: float) -> Array:
	var o := {}; var b := Rect2(c, Vector2.ZERO).grow(r)
	for x in range(floori((c.x - r) / 240), floori((c.x + r) / 240) + 1):
		for z in range(floori((c.y - r) / 240), floori((c.y + r) / 240) + 1):
			for e in road_at.get(Vector2i(x, z), []): if b.intersects(e[3].grow(8)) and not o.has(e[4]): o[e[4]] = e
	return o.values()
func near_houses(c: Vector2, r: float) -> Array:
	var o := {}; var k := Phys.C
	for x in range(ph.ix(c.x - r), ph.ix(c.x + r) + 1):
		for z in range(ph.iz(c.y - r), ph.iz(c.y + r) + 1):
			var l = ph.cells[z * ph.nx + x]
			if l != null: for s: Phys.Solid in l: if s.house: o[s] = s.p
	return o.values()
func nearest(x: float, z: float) -> int: return closest.get_closest_point(Vector3(x, 0, z))
func path(a: int, b: int) -> PackedVector3Array: return astar.get_point_path(a, b)
func within(x: float, z: float, r: float) -> PackedInt32Array:
	var o := PackedInt32Array(); var r2 := r * r
	for i in main:
		var v := nodes[i]
		if (v.x - x) * (v.x - x) + (v.z - z) * (v.z - z) < r2: o.append(i)
	return o
func street(x: float, z: float) -> String:
	var m := 60.0; var o := ""; var p := Vector2(x, z)
	for s in segs.get(Vector2i(floori(x / 120), floori(z / 120)), []):
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1]))
		if d < m: m = d; o = s[2]
	return o
func hood_at(x: float, z: float) -> int:
	var f: Array = D.frame; var n := int(D.hoodN); var s: float = 2.0 * f[4] / n; var i := floori((x - f[0] + f[4]) / s); var j := floori((z - f[1] + f[4]) / s)
	return 0 if i < 0 or j < 0 or i >= n or j >= n else hood_grid[j * n + i]
func hood(x: float, z: float) -> String:
	var k := hood_at(x, z)
	return D.hoods[k - 1].n if k else ""
func free_at(x: float, z: float, m := 1.0) -> bool: return not ph.in_house(x, z, m)
func open_at(x: float, z: float, m := .3) -> bool: return free_at(x, z, m) or halls.clear_at(x, z, m)      # out of doors, or on the floor of an entrance hall

# ---------- shots and sight
var rq := PhysicsRayQueryParameters3D.new()
func ray(o: Vector3, d: Vector3, mx: float) -> Dictionary:
	rq.from = o; rq.to = o + d * mx; rq.collision_mask = 1; var h := get_world_3d().direct_space_state.intersect_ray(rq)
	if h.is_empty(): return h
	h.t = o.distance_to(h.position)
	if h.normal.dot(d) > 0: h.normal = -h.normal
	return h
func los(a: Vector3, b: Vector3) -> bool:
	rq.from = a; rq.to = b; rq.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_ray(rq).is_empty()

# ---------- blocks come and go
func rect(i: int, x: float, z: float) -> float:
	var cx := Ter.X0 + (i % ncx + 0.5) * CELL; var cz := Ter.Z0 + (i / ncx + 0.5) * CELL
	return Vector2(maxf(0, absf(cx - x) - CELL / 2), maxf(0, absf(cz - z) - CELL / 2)).length()

## returns how many blocks are still missing
func stream(x: float, z: float) -> int:
	for i in blocks.keys(): if rect(i, x, z) > reach + 90 and not also.any(func(e): return rect(i, e.x, e.y) < 200): drop(i)
	var left := 0; var l := []
	var a := int((x - Ter.X0) / CELL); var b := int((z - Ter.Z0) / CELL); var r := int(ceil(reach / CELL)) + 1
	for j in range(maxi(0, b - r), mini(ncz, b + r + 1)):
		for i in range(maxi(0, a - r), mini(ncx, a + r + 1)):
			var k := j * ncx + i
			if have.has(k) and not blocks.has(k):      # one that is being made counts as missing
				var d := rect(k, x, z)
				if d < reach: left += 1; if not wanted.has(k) and not making.has(k): l.append([d, k])
	for e: Vector2 in also:
		var a2 := int((e.x - Ter.X0) / CELL); var b2 := int((e.y - Ter.Z0) / CELL)
		for j in range(maxi(0, b2 - 1), mini(ncz, b2 + 2)):
			for i in range(maxi(0, a2 - 1), mini(ncx, a2 + 2)):
				var k := j * ncx + i; var d := rect(k, e.x, e.y)
				if d < 110 and have.has(k) and not blocks.has(k) and not wanted.has(k) and not making.has(k) and not l.any(func(q): return q[1] == k): l.append([d + 1, k])
	l.sort()
	for e in l:
		if wanted.size() >= 8: break
		ResourceLoader.load_threaded_request("res://city/cells/%d.scn" % e[1], "", false, ResourceLoader.CACHE_MODE_IGNORE); wanted[e[1]] = true
		if cut.has(e[1]): ResourceLoader.load_threaded_request("res://city/halls/%d.res" % e[1], "", false, ResourceLoader.CACHE_MODE_IGNORE)
	for k in making.keys():
		var e: Dictionary = making[k]
		if not WorkerThreadPool.is_task_completed(e.task): continue
		WorkerThreadPool.wait_for_task_completion(e.task); making.erase(k); place(k, e.n, e.doors); break   # one a frame
	for k in wanted.keys():
		var p := "res://city/cells/%d.scn" % k; var s := ResourceLoader.load_threaded_get_status(p)
		var p2 := "res://city/halls/%d.res" % k
		if s == ResourceLoader.THREAD_LOAD_IN_PROGRESS or (cut.has(k) and ResourceLoader.load_threaded_get_status(p2) == ResourceLoader.THREAD_LOAD_IN_PROGRESS): continue
		wanted.erase(k)
		if s == ResourceLoader.THREAD_LOAD_LOADED:
			var e := {scene = ResourceLoader.load_threaded_get(p), doors = ResourceLoader.load_threaded_get(p2) if cut.has(k) else null}
			e.ways = halls.ways(e.doors.get_meta("halls")) if e.doors else []; e.task = WorkerThreadPool.add_task(func(): make(e)); making[k] = e
	return left

## "gone" of a hall file: number of the solid shape, where its triangles start, 1 for an old stair head
## the slow part, away from the main thread: the block's things, and its triangles without what stood where stairs come out
static func make(e: Dictionary) -> void:
	var n: Node3D = e.scene.instantiate(); e.n = n; e.scene = null; Dress.make(n, e.ways)
	var g: PackedInt32Array = e.doors.get_meta("gone", PackedInt32Array()) if e.doors else PackedInt32Array()
	if g.is_empty(): return
	var l: PackedFloat32Array = n.get_meta("solid"); var l2 := PackedFloat32Array(); var gone := {}; var box := {}; var heat := {}; var i0 := 0; var k := 0; var from := 0
	for i in range(0, g.size(), 3): gone[g[i]] = g[i + 2]
	while i0 < l.size():
		var i1 := i0 + 4 + int(l[i0]) * 2
		if gone.has(k): l2.append_array(l.slice(from, i0)); from = i1; var q := Vector2(l[i0 + 4] + l[i0 + 8], l[i0 + 5] + l[i0 + 9]) / 2; (box if gone[k] else heat)[Vector2i((q * 4).round())] = q
		i0 = i1; k += 1
	l2.append_array(l.slice(from)); n.set_meta("solid", l2); n.set_meta("box", box); n.set_meta("heat", heat)
	var c: CollisionShape3D = n.get_node("Solid/Shape"); var f: PackedVector3Array = c.shape.get_faces(); var f2 := PackedVector3Array(); var at := 0; var starts := []
	for i in range(1, g.size(), 3): starts.append(g[i])
	starts.sort()
	for i in starts: f2.append_array(f.slice(at, i)); at = i + 30
	f2.append_array(f.slice(at)); var s := ConcavePolygonShape3D.new(); s.backface_collision = true; s.set_faces(f2); c.shape = s
func _exit_tree() -> void:
	for e in making.values(): WorkerThreadPool.wait_for_task_completion(e.task); e.n.free()

func place(k: int, n: Node3D, doors: Resource) -> void:
	var b := {"n": n, "near": {}}; b.solid = ph.add_list(n.get_meta("solid", PackedFloat32Array())); add_child(n); blocks[k] = b
	if doors:
		var w: Dictionary = doors.get_meta("walls"); b.halls = doors.get_meta("halls"); halls.dress(n, b.halls, clear(n))
		for m in w: n.get_node(m).mesh = w[m]
	whiten(n)
	for c in n.get_children():
		if c is MultiMeshInstance3D and c.name.trim_prefix("s_") in LOD:
			var m: MultiMesh = c.multimesh; var kind := c.name.trim_prefix("s_"); var a: PackedFloat32Array = stand.get(k, {}).get(kind, PackedFloat32Array())
			if a.size() != m.instance_count * 16: a = m.buffer if not m.use_colors else white(m.buffer, true)      # data/near.res is missing or old
			b.near[kind] = {"m": m, "a": a, "c": a.duplicate()}
	for c in far.get(k, []): c.visible = false
	near_at.x = 1e9; version += 1

## the hand-made round parts of the landmarks keep their colours in another scale than the baked walls (they have no height above the street, UV2): drawn like walls they shone four times too bright
static func mellow(n: Node3D) -> void:
	var d := {}
	for c in n.get_children():
		if not c is MeshInstance3D: continue
		for i in c.mesh.get_surface_count():
			var a: Material = c.mesh.surface_get_material(i)
			if not (a is ShaderMaterial and a.shader.resource_path.ends_with("surface.gdshader")) or c.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_TEX_UV2: continue
			if not d.has(a): d[a] = a.duplicate(); d[a].set_shader_parameter("K", 1.0)
			c.set_surface_override_material(i, d[a])

## the numbers of a MultiMesh with a white colour put in, or taken out again
static func white(a: PackedFloat32Array, out := false) -> PackedFloat32Array:
	var b := PackedFloat32Array(); var w := PackedFloat32Array([1, 1, 1, 1]); var st := 20 if out else 16
	for i in range(0, a.size(), st):
		b.append_array(a.slice(i, i + 12))
		if not out: b.append_array(w)
		b.append_array(a.slice(i + st - 4, i + st))
	return b

## Godot's simple renderer (OpenGL: old computers, and the cloud) reads rubbish as the colour of an instance that has only custom data: glowing trees, green lamps. White is written there
static func whiten(n: Node) -> void:
	if RenderingServer.get_current_rendering_method() != "gl_compatibility": return
	if n is MultiMeshInstance3D and n.multimesh and n.multimesh.use_custom_data and not n.multimesh.use_colors:
		var m: MultiMesh = n.multimesh; var a := m.buffer; var b := PackedFloat32Array(); var o := MultiMesh.new(); o.transform_format = MultiMesh.TRANSFORM_3D; o.use_colors = true; o.use_custom_data = true; o.mesh = m.mesh; o.instance_count = m.instance_count; o.visible_instance_count = m.visible_instance_count
		for i in range(0, a.size(), 16): b.append_array(a.slice(i, i + 12)); b.append_array([1.0, 1.0, 1.0, 1.0]); b.append_array(a.slice(i + 12, i + 16))
		if b.size(): o.buffer = b
		n.multimesh = o
	for c in n.get_children(): whiten(c)

## takes away what stood on a roof where the stairs come out. Returns the colours of the old stair heads
func clear(n: Node3D) -> Dictionary:
	var o := {}; var box: Dictionary = n.get_meta("box", {}); var heat: Dictionary = n.get_meta("heat", {})
	for e in [["box_plain", box], ["s_solar", heat]]:
		if e[1].is_empty() or not n.has_node(e[0]): continue
		var m: MultiMesh = n.get_node(e[0]).multimesh
		for i in m.instance_count:
			var t := m.get_instance_transform(i); var c: Vector2 = e[1].get(Vector2i(roundi(t.origin.x * 4), roundi(t.origin.z * 4)), Vector2(1e9, 0))
			if absf(c.x - t.origin.x) > .06 or absf(c.y - t.origin.z) > .06 or (e[1] == box and absf(t.basis.y.length() - 1.25) > .02): continue
			m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), t.origin))
			if e[1] == box: var k := m.get_instance_color(i); o[c] = Color(k.r * k.r * 4, k.g * k.g * 4, k.b * k.b * 4)
	return o

func drop(k: int) -> void:
	var b: Dictionary = blocks[k]; ph.remove_list(b.solid); if b.has("halls"): halls.undress(b.halls)
	b.n.queue_free(); blocks.erase(k)
	for c in far.get(k, []): c.visible = true
	for f in full.values():
		for e in f.on.keys(): if e.x == k: f.on.erase(e)
	near_at.x = 1e9; version += 1

## full models only near the camera
func near_models(p: Vector3, high: bool) -> void:
	if p.distance_to(near_at) < 4.0: return
	near_at = p; var R := 26.0 if q == "low" else 45.0; var R2 := R * R; var by := []
	if not high:
		for k in blocks: if rect(k, p.x, p.z) <= R: by.append(k)
	for kind in LOD:
		var f: Dictionary = full[kind]; var l := []; var on := {}; var new := {}
		for k in by:
			if not blocks[k].near.has(kind): continue
			var a: PackedFloat32Array = blocks[k].near[kind].a
			for i in range(0, a.size(), 16):
				var x := a[i + 3] - p.x; var z := a[i + 11] - p.z; var d := x * x + z * z
				if d < R2: l.append([d, k, i])
		if l.size() > 64: l.sort_custom(func(a, b): return a[0] < b[0]); l.resize(64)
		for w in l: on[Vector2i(w[1], w[2])] = true
		for e: Vector2i in f.on:
			if on.has(e): continue
			var h: Dictionary = blocks[e.x].near[kind]; var c: PackedFloat32Array = h.c; var a: PackedFloat32Array = h.a; new[e.x] = true
			for i in 12: c[e.y + i] = a[e.y + i]
			h.c = c
		for e: Vector2i in on:
			if f.on.has(e): continue
			var h: Dictionary = blocks[e.x].near[kind]; var c: PackedFloat32Array = h.c; new[e.x] = true
			for i in [0, 1, 2, 4, 5, 6, 8, 9, 10]: c[e.y + i] *= 1e-5
			h.c = c
		f.on = on
		if new.is_empty() and f.m.visible_instance_count == on.size(): continue
		for k in new: var h: Dictionary = blocks[k].near[kind]; h.m.buffer = white(h.c) if h.m.use_colors else h.c
		var o := PackedFloat32Array()
		for e: Vector2i in on: o.append_array(blocks[e.x].near[kind].a.slice(e.y, e.y + 16))
		o.resize(64 * 16); f.m.buffer = white(o) if f.m.use_colors else o; f.m.visible_instance_count = on.size()