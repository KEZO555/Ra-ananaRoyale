class_name Game
extends Node3D
## The match: lobby, flight, parachute, closing circle, loot, scooters, shooting, the player's movement.
## Numbers are the ones of the browser version (src/main.js).
const NB := 99
const ZP := [[90.0, 100.0, 450.0], [60.0, 70.0, 200.0], [45.0, 50.0, 80.0], [35.0, 40.0, 0.0]]   # wait, close, radius
const R0 := 950.0
const FLY := 430.0
const VP := 68.0
const LN := {"ammo": "תחמושת", "med": "ערכת ריפוי", "plate": "פלטת שריון", "nade": "רימון רסס", "smoke": "רימון עשן", "flash": "רימון הלם", "scan": "סורק"}
const RS := 110.0

class Loot:
	var kind := ""
	var g: Node3D
	var pos := Vector3()
	var gun := {}
	var fresh := false
	var spot := -1
	var yaw := 0.0
	var node := -1
	var floor_y := 0.0
	var vid := ""            # cars and scooters: the same name on both computers
	var hp := 0.0            # cars: how much is left, which kind, the shape around it
	var n := 0
	var solid := []
	var body: StaticBody3D

var W := World.new()
var cam := Camera3D.new()
var vm := ViewModel.new()
var sfx := Sfx.new()
var fx := Fx.new()
var P := Player.new()
var gear := Gear.new()
var cars := Cars.new()
var zips := Zips.new()
var weather := Weather.new()
var net := Net.new()
var seat := {}            # sits in the friend's car
var zip_at := []         # the cable within reach
var look_t := 0.0        # the mouse was moved a moment ago
var squad := 0            # friends beside the player in this match
var trail := PackedVector3Array()      # where the player has walked, for the friends
var sight := 1.0          # how far everybody sees: less at night and in rain
var aid_s := 0.0
var aid_at: Person        # a wounded friend within reach
var spec: Person          # whom the picture follows after the player is out
var sq_t := 0.0
var downs := 0
var stage := Stage.new()
var hud: Hud
var menu: Menu
var state := "load"
var t := 0.0
var wall := 0.0           # time that never stops
var bots: Array[Bot] = []
var all: Array = []
var loot: Array[Loot] = []
var zone := {x = 0.0, z = 0.0, r = 1e5, nx = 0.0, nz = 0.0, nr = 0.0, i = 0, phase = "end", left = 0.0, dur = 1.0, ox = 0.0, oz = 0.0, orr = 0.0, tick = 0.0}
var diff := .85
var grace := 1e9
var dmg := 0.0
var left := 0
var over := false
var win := false
var tour := false
var stop_i := 0
var stops: Array = []
var hood := ""
var hood_t := 0.0
var supply: Loot
var mark_at = null
var near_gun = null
var pl := {}
var wait := 20.0
var drops := PackedInt32Array()
var keys := {}
var M := {l = false, r = false, lp = false, dx = 0.0, dy = 0.0}
var auto_run := false     # tests: no mouse, no window needed
var no_ads := false
var later := []           # [when, what]
var feed := []
var msg := ""
var P_hit := -9.0        # when the player last lost health
var big_s := ""
var big_t := 0.0
var map_on := false
var shop_on := false
var offers := []
var end_info := {}
var seed_ := 1
var plane: Node3D
var props := []
var chute := MeshInstance3D.new()
var flash := OmniLight3D.new()
var gas := MeshInstance3D.new()
var gas_m := ShaderMaterial.new()
var grade: ShaderMaterial
var gas_v := 0.0
var fov := 78.0
var foot := 0.0
var hunt_t := 20.0
var loot_t := 0.0
var gun_t := 0.0
var orbit := 2.2
var slow_ms := 0.0
var slow_n := 0
const EYE := Vector3(345, 0, 258)

func _ready() -> void:
	Config.load_it(); Profile.load_it(); process_mode = Node.PROCESS_MODE_ALWAYS
	if Config.full and not auto_run: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	net.G = self; gear.G = self; cars.G = self; zips.G = self; add_child(zips); hud = Hud.new(); hud.G = self; menu = Menu.new(); menu.G = self; add_child(W); cam.near = .06; cam.far = 7000; add_child(cam); cam.add_child(vm); cam.make_current(); vm.visible = false
	var cl := CanvasLayer.new(); add_child(cl); hud.setup(cl); menu.setup(cl); state = "load"; W.progress.connect(func(s, p): menu.loading(s, p))
	sfx.vol = Config.vol; add_child(sfx); add_child(fx); diff = Config.DIFF[Config.diff][1]
	await get_tree().process_frame
	await W.build(Config.q)
	add_child(weather); weather.setup(self); weather.make("day"); add_child(stage); stage.setup(self); stops = W.D.stops; hud.ready_map(); indoor = W.spots.size()
	for h in W.halls.list: W.spots.append(h.spot())
	attic = W.spots.size()
	for h in W.halls.list: if h.st: W.spots.append(h.loft()); lofts.append(h.H)
	for i in range(0, W.spots.size()): SG.get_or_add(Vector2i(floori(W.spots[i].x / 60), floori(W.spots[i].y / 60)), []).append(i)
	for i in W.main: if (i * 2654435761 & 0xffffffff) % 1000 < 36: var n := W.nodes[i]; NG.get_or_add(Vector2i(floori(n.x / RS), floori(n.z / RS)), []).append(i)
	plane = Node3D.new(); add_child(plane); var b := MeshInstance3D.new(); b.mesh = load("res://models/plane.res"); plane.add_child(b); plane.visible = false
	for p in JSON.parse_string(FileAccess.get_file_as_string("res://data/models.json")).props: var e := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = Vector3(3.8, .2, .08); e.mesh = m; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.1, .1, .1); e.material_override = mt; e.position = Vector3(p[0], p[1], p[2]); plane.add_child(e); props.append(e)
	chute.mesh = load("res://models/chute.res"); chute.visible = false; add_child(chute); flash.light_color = Color(1, .75, .4); flash.omni_range = 14; flash.light_energy = 0; add_child(flash)
	var cy := CylinderMesh.new(); cy.top_radius = 1; cy.bottom_radius = 1; cy.height = 1; cy.radial_segments = 160; cy.cap_top = false; cy.cap_bottom = false; gas_m.shader = load("res://shaders/zone.gdshader"); gas.mesh = cy; gas.material_override = gas_m; gas.visible = false; gas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; gas.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4)); add_child(gas)
	P.slots = [Guns.make("pistol"), null, null]; vm.arm(P.slot()); menu.loading("בונה את הרחובות הקרובים", .88)
	P.pos = eye0(); P.alive = false
	while W.stream(EYE.x, EYE.z): await get_tree().process_frame
	state = "menu"; menu.open("main"); hud.root.visible = false

func eye0() -> Vector3: return Vector3(EYE.x, Ter.H(EYE.x, EYE.z), EYE.z)
func after(s: float, f: Callable) -> void: later.append([wall + s, f])
func big(s: String, sec := 2.2) -> void: big_s = s; big_t = sec
static func damp(a: float, b: float, r: float, dt: float) -> float: return lerpf(a, b, 1 - exp(-r * dt))

# ---------- the closing circle
func next_zone() -> void:
	var z := zone
	if z.i >= ZP.size(): z.nr = 0.0; return
	var p: Array = ZP[z.i]; var m: float = z.r - p[2]; var a := randf() * TAU; var d := m * .75 * sqrt(randf()); var n := W.nodes[W.nearest(z.x + cos(a) * d, z.z + sin(a) * d)]; var k := Vector2(n.x - z.x, n.z - z.z).length(); var s := m / k if k > m else 1.0
	z.nx = z.x + (n.x - z.x) * s; z.nz = z.z + (n.z - z.z) * s; z.nr = p[2]; z.phase = "wait"; z.left = p[0]

func upd_zone(dt: float) -> void:
	var z := zone; z.left -= dt
	if net.guest: z.left = maxf(0, z.left)      # the host says when the next part begins
	elif z.phase == "wait" and z.left <= 0: z.phase = "move"; z.dur = ZP[z.i][1]; z.left = z.dur; z.ox = z.x; z.oz = z.z; z.orr = z.r; net.zone(true); alarm(); drop_supply()
	if z.phase == "move":
		var k := clampf(1 - z.left / z.dur, 0, 1); z.x = lerpf(z.ox, z.nx, k); z.z = lerpf(z.oz, z.nz, k); z.r = lerpf(z.orr, z.nr, k)
		if z.left <= 0 and not net.guest:
			z.i += 1
			if z.i < ZP.size(): next_zone()
			else: z.phase = "end"
			net.zone(true)
	var g := Ter.H(P.pos.x, P.pos.z) - 8; var r := maxf(.1, z.r); gas.position = Vector3(z.x, g + 85, z.z); gas.scale = Vector3(r, 170, r); gas_m.set_shader_parameter("r", z.r); gas_m.set_shader_parameter("g", g)
	z.tick += dt
	if z.tick > 1 and not net.guest:
		z.tick = 0.0; var d: float = 2 + z.i * 2.5
		for a: Person in all: if a.alive and a.mode == "" and Vector2(a.pos.x - z.x, a.pos.z - z.z).length() > z.r: damage(a, d, null, true)

func alarm() -> void: sfx.play("alarm", -4); big("האזור מצטמצם")

# ---------- things lying around
static var ring_mesh: Mesh
static var beam_mesh: Mesh
static var ring_mats := []
static var beam_mats := []
var SG := {}
var attic := 0            # and from this one on roofs with stairs, so high
var lofts := PackedFloat32Array()
var indoor := 0           # places from this number on are in entrance halls
var spot_left := {}
var spot_used := {}
var spot_n := {}
var NG := {}
var ride_n := {}
var ride_used := {}

func rings() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 40: var a := i * TAU / 40; var b := (i + 1) * TAU / 40; var p := Vector3(cos(a), 0, sin(a)); var q := Vector3(cos(b), 0, sin(b)); for v in [p * .34, p * .42, q * .42, p * .34, q * .42, q * .34]: st.add_vertex(v)
	ring_mesh = st.commit(); var c := CylinderMesh.new(); c.top_radius = .02; c.bottom_radius = .06; c.height = 2.2; c.radial_segments = 8; c.cap_top = false; c.cap_bottom = false; beam_mesh = c
	for r in Guns.RARE:
		for k in 2:
			var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.albedo_color = Color(r.c.r * 1.7, r.c.g * 1.7, r.c.b * 1.7, .3 if k else .85); m.disable_fog = true
			if k: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; beam_mats.append(m)
			else: ring_mats.append(m)

func add_loot(kind: String, p: Vector3, o := {}) -> Loot:
	if ring_mesh == null: rings()
	var l := Loot.new(); l.kind = kind; l.pos = p; l.g = Node3D.new(); l.gun = o.get("gun", {}); l.fresh = o.get("fresh", false); l.spot = o.get("spot", -1); l.yaw = o.get("yaw", randf() * 6); l.floor_y = o.get("floor", p.y)
	var m := MeshInstance3D.new(); l.g.add_child(m)
	if kind == "gun": m.mesh = Guns.mesh(l.gun.k, "body"); var n := MeshInstance3D.new(); n.mesh = Guns.mesh(l.gun.k, "mag"); m.add_child(n); m.rotation = Vector3(0, randf() * 6, PI / 2 * .94); m.position.y = .06; m.scale = Vector3.ONE * 1.15
	elif kind == "car": l.n = o.get("n", 0); m.rotation.y = l.yaw; cars.dress(l, m)
	else: m.mesh = Gear.mesh(kind); m.rotation.y = l.yaw
	if kind == "supply": var c := MeshInstance3D.new(); c.mesh = load("res://models/chute.res"); c.position.y = 3.4; c.name = "chute"; l.g.add_child(c)
	if kind in ["gun", "chest", "bench", "ride", "car"]:
		var r: int = l.gun.rar if kind == "gun" else {"chest": 4, "bench": 2, "ride": 1, "car": 1}[kind]
		var a := MeshInstance3D.new(); a.mesh = ring_mesh; a.material_override = ring_mats[r]; a.position.y = .04; a.scale = Vector3.ONE * {"gun": 1.0, "bench": 2.6, "chest": 2.1, "ride": 2.1, "car": 6.4}[kind]; var b := MeshInstance3D.new(); b.mesh = beam_mesh; b.material_override = beam_mats[r]; b.position.y = 1.1
		for e in [a, b]: e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; l.g.add_child(e)
	l.g.position = p; l.g.visible = false; add_child(l.g); loot.append(l); return l

func take_loot(l: Loot) -> void:
	if l.solid: cars.lift(l)
	l.g.queue_free(); loot.erase(l)
	if l.spot >= 0 and spot_left.has(l.spot): spot_left[l.spot].erase(l)
	if l == supply: supply = null

static func pick_kind(r: float) -> String: return "pistol" if r < .08 else "smg" if r < .29 else "rifle" if r < .54 else "shotgun" if r < .68 else "lmg" if r < .8 else "dmr" if r < .91 else "sniper" if r < .97 else "launcher"
static func pick_rare(r: float, b := 0) -> int: return mini(4, b + (0 if r < .46 else 1 if r < .74 else 2 if r < .9 else 3 if r < .98 else 4))

## what waits beside the way in of each building and in its entrance hall: the same dice for the whole match, laid out only near the player
func layout(i: int) -> void:
	var s := W.spots[i]; var r := RandomNumberGenerator.new(); r.seed = seed_ * 7919 + i * 31; r.randf(); var y := W.ph.ground(s.x, s.y, Ter.H(s.x, s.y) + .3 + (lofts[i - attic] if i >= attic else 0.0), .6); spot_left[i] = []
	var a := func(k: String, o := {}, d := 0.0, tt := 0.0) -> void:
		var x := s.x + cos(tt) * d; var z := s.y + sin(tt) * d
		if d > 0 and not W.open_at(x, z, .3): return
		o.spot = i; spot_left[i].append(add_loot(k, Vector3(x, W.ph.ground(x, z, y + .3, .6), z), o))
	var u := r.randf()
	if r.randf() < (.4 if i < indoor else .25): return
	if i >= attic:      # worth the climb: something for long distances, or a chest
		if u < .35: return
		if u < .6: a.call("chest")
		else: a.call("gun", {gun = Guns.make(["dmr", "dmr", "sniper", "lmg"][r.randi() % 4], pick_rare(r.randf(), 1)), fresh = true}); a.call("ammo", {}, .85, r.randf() * 6)
		spot_n[i] = spot_left[i].size(); return
	if i >= indoor and u > .27 and u < .4: u = .2      # more chests indoors
	if u < .09: a.call("bench", {yaw = 0.0})
	elif u < .27: a.call("chest")
	elif u < .72:
		a.call("gun", {gun = Guns.make(pick_kind(r.randf()), pick_rare(r.randf())), fresh = true}); a.call("ammo", {}, .85, r.randf() * 6)
		if r.randf() < .4: a.call(["med", "plate", "nade", "smoke", "flash", "scan"][r.randi() % 6], {}, .95, r.randf() * 6)
	else:
		a.call(["med", "plate", "plate", "nade", "smoke", "flash", "scan"][r.randi() % 7])
		if r.randf() < .5: a.call("ammo", {}, .8, r.randf() * 6)
	spot_n[i] = spot_left[i].size()

func upd_loot() -> void:
	var c := Vector2i(floori(P.pos.x / 60), floori(P.pos.z / 60)); var n := 0; var p := Vector2(P.pos.x, P.pos.z)
	for i in range(-3, 4):
		for j in range(-3, 4):
			for k in SG.get(c + Vector2i(i, j), []):
				if spot_left.has(k) or spot_used.has(k) or n >= 12 or p.distance_squared_to(W.spots[k]) > 16900: continue
				n += 1; layout(k)
	for k in spot_left.keys():
		var l: Array = spot_left[k]
		if p.distance_squared_to(W.spots[k]) > 32400:
			if l.size() < maxi(1, spot_n[k]): spot_used[k] = true
			for e in l.duplicate(): take_loot(e)
			spot_left.erase(k)
		elif l.is_empty(): spot_used[k] = true; spot_left.erase(k)

# ---------- scooters
func park(i: int) -> Loot:
	var n := W.nodes[i]; var e := W.nodes[W.links.get(i, i)]; var l := maxf(1e-3, Vector2(e.x - n.x, e.z - n.z).length()); var ux := (e.x - n.x) / l; var uz := (e.z - n.z) / l
	for o in [5.2, -5.2, 4.0, -4.0, 6.5, -6.5, 2.6]:
		var x: float = n.x - uz * o; var z: float = n.z + ux * o; var y := W.ph.ground(x, z, Ter.H(x, z) + .4, .3)
		if W.free_at(x, z, 1) and y < Ter.H(x, z) + .3:
			W.ph.resolve(Vector3(x, y, z), .5, 1.2, .2)
			if not W.ph.hit: return add_loot("ride", Vector3(x, y, z), {yaw = atan2(-ux, -uz)})
	return null

func upd_rides() -> void:
	var c := Vector2i(floori(P.pos.x / RS), floori(P.pos.z / RS))
	for i in range(-2, 3):
		for j in range(-2, 3):
			for k in NG.get(c + Vector2i(i, j), []):
				if ride_n.has(k) or ride_used.has(k) or Vector2(W.nodes[k].x - P.pos.x, W.nodes[k].z - P.pos.z).length() > 170: continue
				var l := cars.park(k, k) if k * 7919 % 5 < 2 else park(k)
				if l: l.node = k; l.vid = "n%d" % k; ride_n[k] = l
				else: ride_used[k] = true
	for k in ride_n.keys(): if Vector2(ride_n[k].pos.x - P.pos.x, ride_n[k].pos.z - P.pos.z).length() > 230: take_loot(ride_n[k]); ride_n.erase(k)

func mount(l: Loot) -> void:
	if l.vid == "": l.vid = net.number()
	net.send("mount", [l.vid, l.kind, l.n, l.pos])
	if l.node >= 0: ride_n.erase(l.node); ride_used[l.node] = true; l.node = -1
	loot.erase(l); for c in l.g.get_children(): c.visible = c.get_index() == 0
	var car := l.kind == "car"
	if car: cars.lift(l)
	l.g.visible = true; l.g.get_child(0).rotation = Vector3.ZERO; P.ride = {l = l, v = 0.0, yaw = l.yaw, lean = 0.0, car = car, steer = 0.0, cam = 3.0, still = 9.0, bang = 0.0, smoke = 0.0}; P.pos = W.ph.resolve(Vector3(l.pos.x, maxf(l.pos.y, Ter.H(l.pos.x, l.pos.z)), l.pos.z), .5, 1.9, .4); P.yaw = l.yaw; P.pitch = -.08; P.crouch = false; P.slide = 0; P.rl = 0; P.use = 0; P.auto = false; sfx.play("pick")
	if car: P.pos = l.pos; cars.enter()

func dismount() -> void:
	if P.ride.is_empty(): return
	var r := P.ride; P.ride = {}; sfx.ride(-1); var l: Loot = r.l; l.pos = P.pos; l.yaw = r.yaw; l.g.transform = Transform3D(Basis(), P.pos); l.g.get_child(0).rotation.y = r.yaw
	for c in l.g.get_children(): c.visible = true
	net.send("unmount", [l.vid, l.pos, l.yaw, l.hp]); loot.append(l); var w := -1.5 if r.car else .9
	if r.car: cars.leave(r.yaw); cars.stand(l)
	var p := W.ph.resolve(P.pos + Vector3(cos(r.yaw) * w, 0, -sin(r.yaw) * w), .36, 1.78, .5); P.pos = Vector3(p.x, W.ph.ground(p.x, p.z, P.pos.y, .8), p.z); P.vel = Vector3(-sin(r.yaw), 0, -cos(r.yaw)) * r.v * .4; P.on = true; P.lift = 0; vm.draw = .8

func drive(dt: float, f: float, r: float) -> void:
	if P.ride.car: cars.drive(dt, f, r); return
	var R := P.ride; var b: bool = keys.get(KEY_SPACE, false); var top := 17.0; var v: float = R.v; var ac := 0.0
	if not b: ac = (16.0 if v < 0 else 9 * (1 - maxf(0, v) / top) + 1.2) if f > 0 else (-17.0 if v > 0 else -5.0) if f < 0 else 0.0
	v += ac * dt
	if b: v -= signf(v) * minf(absf(v), 20 * dt)
	elif f == 0: v *= exp(-.7 * dt)
	v = clampf(v, -4, top); var turn := -r * (1.9 - absf(v) * .045) * clampf(absf(v) / 2.5, 0, 1) * (1.0 if v >= 0 else -1.0) * dt; R.yaw += turn; P.yaw += turn; R.lean = damp(R.lean, r * clampf(absf(v) / 12, 0, 1) * .13, 7, dt)
	var o := P.pos; var sx := -sin(R.yaw); var sz := -cos(R.yaw); P.pos.x += sx * v * dt; P.pos.z += sz * v * dt; var w := P.pos; P.pos = W.ph.resolve(P.pos, .5, 1.9, .3)
	if W.ph.hit:
		var go := (P.pos.x - o.x) * sx + (P.pos.z - o.z) * sz; var want := (w.x - o.x) * sx + (w.z - o.z) * sz
		if absf(want) > 1e-4 and go / want < .75:
			if absf(v) > 7: P.shake += .4; sfx.play("land", 2)
			v *= clampf(go / want, 0, 1) * .8
	var g := W.ph.ground(P.pos.x, P.pos.z, P.pos.y, .45)
	if P.pos.y > g + .06: P.vel.y -= 17 * dt; P.pos.y = maxf(g, P.pos.y + P.vel.y * dt)
	else: P.pos.y = maxf(damp(P.pos.y, g, 22, dt), g - .25); P.vel.y = 0
	P.on = true; P.vel.x = sx * v; P.vel.z = sz * v; var s := Ter.slope(P.pos.x, P.pos.z); var up := Vector3(-s.x, 1, -s.y).normalized(); var n: Node3D = R.l.g; n.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, R.yaw) * Basis(Vector3.BACK, -R.lean), P.pos)
	if absf(v) > 7:   # running into someone
		for a in bots:
			if a.alive and a.mode == "" and absf(a.pos.x - P.pos.x) < 1 and absf(a.pos.z - P.pos.z) < 1 and absf(a.pos.y - P.pos.y) < 1.5 and t - a.bump > 1: a.bump = t; var d := absf(v) * 5; hud.number(a.eye(), d); dmg += minf(d, a.hp + a.armor); damage(a, d, P); v *= .5; P.shake += .5
	R.v = v; sfx.ride(absf(v))

func open_chest(l: Loot) -> void:
	var c := l.pos; var sup := l.kind == "supply"; take_loot(l); sfx.play("chest"); money(300 if sup else 100)
	var put := func(k: String, i: int, o := {}) -> void:
		var a := atan2(P.pos.z - c.z, P.pos.x - c.x) + (i - 1) * .7; var x := c.x + cos(a) * .8; var z := c.z + sin(a) * .8
		if not W.open_at(x, z, .3): x = c.x; z = c.z
		add_loot(k, Vector3(x, W.ph.ground(x, z, c.y + .3, .6), z), o)
	put.call("gun", 1, {gun = Guns.make(["rifle", "lmg", "sniper", "dmr"][randi() % 4] if sup else pick_kind(randf()), 3 + randi() % 2 if sup else pick_rare(randf(), 1)), fresh = true}); put.call("ammo", 0); put.call("plate" if sup or randf() < .6 else "med", 2); put.call(["smoke", "flash", "scan", "nade"][randi() % 4], 4)
	if sup: put.call("med", 3); put.call("plate", -1)

func drop_supply() -> void:
	if zone.nr < 20: return
	var l := []
	for i in W.within(zone.nx, zone.nz, zone.nr * .7): if W.free_at(W.nodes[i].x, W.nodes[i].z, 1.5): l.append(i)
	if l.is_empty(): return
	supply_at(W.nodes[l.pick_random()])
func supply_at(n: Vector3) -> void:
	net.send("supply", [n]) if net.host else null
	if supply: take_loot(supply)
	supply = add_loot("supply", n + Vector3(0, 190, 0), {floor = n.y}); after(2.6, func(): if state == "play": big("משלוח אספקה בדרך"))
func money(n: int) -> void: P.money += n; if n > 0: sfx.play("buy", -8)

# ---------- walking tour
func go_to(i: int) -> void:
	stop_i = posmod(i, stops.size()); var s: Dictionary = stops[stop_i]; P.pos = W.ph.resolve(Vector3(s.x, Ter.H(s.x, s.z), s.z), .4, 1.8); P.pos.y = Ter.H(P.pos.x, P.pos.z); P.vel = Vector3.ZERO; P.on = true; P.crouch = false; P.slide = 0; P.lift = 0; P.jp = false; var dx: float = s.tx - P.pos.x; var dz: float = s.tz - P.pos.z; P.yaw = atan2(-dx, -dz); P.pitch = atan2(s.ty + Ter.H(s.tx, s.tz) - P.pos.y - 1.66, Vector2(dx, dz).length()); big(s.n, 2.6)
func start_tour(i := 0) -> void:
	if tour and state == "pause": resume(); go_to(i); return
	clear(); tour = true; weather.make("day" if Config.sky == "any" else Config.sky); all = [P]; zone.merge({x = 0.0, z = 0.0, r = 1e5, nr = 0.0, i = 0, phase = "end", left = 0.0}, true); reset(); P.mode = ""; plane.visible = false; chute.visible = false; play(); go_to(i)

# ---------- match
func clear() -> void:
	tour = false
	for b in bots: b.s.queue_free(); b.tgt = null; b.by = null
	bots.clear(); all = []; for l in loot.duplicate(): take_loot(l)
	spot_left.clear(); spot_used.clear(); ride_n.clear(); ride_used.clear()
	if not P.ride.is_empty(): P.ride.l.g.queue_free(); P.ride = {}
	sfx.ride(-1); seed_ = randi() % 1000000; supply = null; mark_at = null; near_gun = null
	for n in nades: n.m.queue_free()
	nades.clear(); seat = {}; W.also = []; gear.clear(); trail.clear(); zips.clear(); sfx.loop(sfx.cable, 0); spec = null; aid_at = null; downs = 0; later.clear(); t = 0; over = false; dmg = 0; grace = 1e9; hood = ""; feed.clear(); hud.medals.clear(); hud.hp_ = 100; hud.card = -99.0; shop(false); show_map(false)

func reset() -> void:
	var p := P.pos; P = Player.new(); P.pos = p; P.armor = 50; P.mode = "plane"; P.plates = 1; P.meds = 1; P.nades = 1; P.smokes = 1; P.flashes = 1; P.team = 1 if squad else 0; P.money = 300; P.slots = [Guns.make("pistol"), null, null]; P.res = {"קל": 60, "רובה": 0, "כבד": 0, "רימונים": 0}; vm.arm(P.slot()); cam.rotation = Vector3.ZERO

func play() -> void: state = "play"; menu.close(); hud.root.visible = true; lock()
func choose(i: int) -> void: Config.gun = Guns.KINDS[i]; Config.save(); sfx.play("tick"); menu.chosen()
func cover(x: float, z: float) -> float:
	var n := 0
	for i in 40: var a := i * 2.4; var r := R0 * sqrt((i + .5) / 40); n += 1 if W.hood_at(x + cos(a) * r, z + sin(a) * r) > 0 else 0
	return n / 40.0
func lobby() -> void:
	net.begin(); squad = maxi(1, Config.squad) if net.on else Config.squad; clear(); reset(); weather.make(Weather.pick()); var c: Array = W.D.centers.pick_random()
	while cover(c[0], c[1]) < .78: c = W.D.centers.pick_random()
	var n := W.nodes[W.nearest(c[0], c[1])]; zone.merge({x = n.x, z = n.z, r = R0, i = 0, tick = 0.0}, true); next_zone(); drops = W.within(zone.x, zone.z, R0 * .92)
	var a := randf() * TAU; var o := (randf() - .5) * 500; pl = {d = Vector3(cos(a), 0, sin(a)), x = n.x - sin(a) * o, z = n.z + cos(a) * o, t = 0.0}; wait = 20; net.start(); into_lobby()
func into_lobby() -> void: state = "lobby"; hud.root.visible = false; menu.lobby(); free_mouse()
## the guest: the same match as at the host's
func lobby_with(d: Dictionary) -> void:
	squad = clampi(d.squad, 1, 3); clear(); reset(); seed_ = d.seed; weather.make(d.sky if Weather.NAMES.has(d.sky) and d.sky != "any" else "day"); zone.merge(d.zone, true); pl = d.pl; wait = 20; into_lobby()
func add_bot() -> void:
	var i := bots.size(); var m := i % (squad + 1)
	if net.guest or (net.on and i == NB - 1):      # moved by the other computer
		var q := Puppet.new(self, i); bots.append(q); q.s.visible = false; q.team = 1 if i >= NB - squad else 2 + i / (squad + 1); q.mode = "plane"
		if i == NB - 1: q.human = true; q.is_p = true; q.name = net.other; q.k = "pistol"; q.gun = Guns.GUNS.pistol; q.s.arm("pistol"); q.armor = 50; q.safe = 1e9; q.idx = squad - 1; net.mate = q
		else: q.mode = "drop"
		return
	var b := Bot.new(self, i); bots.append(b)
	if i >= NB - squad: b.team = 1; b.lead = P; b.idx = i - NB + squad; b.mode = "plane"; b.pos = P.pos; b.s.visible = false; b.meds = 2; b.smokes = 1; b.armor = 50; b.skill = maxf(b.skill, 1.0); return
	if squad: b.team = 2 + i / (squad + 1)
	if m: b.lead = bots[i - m]; b.idx = m; b.drop(b.lead.pos.x + cos(m * 2.1) * 7, b.lead.pos.z + sin(m * 2.1) * 7, b.lead.pos.y + m * 4)
	else: var n := W.nodes[drops[randi() % drops.size()]]; b.drop(n.x, n.z, n.y + 230 + i * 15 + randf() * 160)
func fly(told := false) -> void:
	if net.guest and not told: return
	net.send("fly")
	while bots.size() < NB: add_bot()
	all = [P]; all.append_array(bots); left = all.size(); t = 0; zone.left = ZP[0][0] + 40; P.yaw = atan2(-pl.d.x, -pl.d.z); P.pitch = -.5; plane.visible = true; play(); hud.card = wall

## some of those still high in the air come down near the player: company from the first minute
func company(P: Person) -> void:
	var l := []
	for i in W.within(P.pos.x, P.pos.z, 260): if Vector2(W.nodes[i].x - P.pos.x, W.nodes[i].z - P.pos.z).length() > 60: l.append(i)
	if l.is_empty(): return
	var ld := bots.filter(func(b): return b.alive and b.lead == null and not b.friend(P)); var up := ld.filter(func(b): return b.mode == "drop") + ld.filter(func(b): return b.mode != "drop"); var n := 0
	for b: Bot in up:
		if n >= 9: break
		if b.pos.distance_to(P.pos) < 330 or b.pos.distance_to(self.P.pos) < 330 or net.close_to(b.pos, 330): continue
		var g := W.nodes[l.pick_random()]
		for o: Bot in bots:
			if o != b and (o.lead != b or not o.alive): continue
			o.drop(g.x + cos(o.idx * 2.1) * 6 * signi(o.idx), g.z + sin(o.idx * 2.1) * 6 * signi(o.idx), g.y + 75 + n * 14); o.path = PackedVector3Array(); o.pi_ = 0; o.tgt = null; o.zone = -1; n += 1

func chute_open() -> void:
	if net.guest: net.send("company")
	else: company(P)
func landed() -> void:
	var spot := func(d: float, k: float) -> Vector3:
		for i in 30:
			var a := P.yaw + (1.0 if i % 2 else -1.0) * (.3 + i * .12) + k; var r := d + i * .12; var x := P.pos.x - sin(a) * r; var z := P.pos.z - cos(a) * r; var y := W.ph.ground(x, z, P.pos.y, .6)
			if absf(y - P.pos.y) < 1.2 and (P.pos.y - Ter.H(P.pos.x, P.pos.z) > 2 or W.free_at(x, z, .5)): return Vector3(x, y, z)
		return P.pos
	add_loot("gun", spot.call(3.0, 0.0), {gun = Guns.make(Config.gun), fresh = true}); add_loot("chest", spot.call(4.5, 1.2)); var s: Vector3 = spot.call(4.5, -1.5)
	var share := func(e: Loot) -> void: e.vid = net.number(); net.send("put", [e.vid, e.kind, e.n, e.pos, e.yaw])
	if s.y - Ter.H(s.x, s.z) < 1: share.call(add_loot("ride", s, {yaw = P.yaw}))
	var l := []      # and a car in the street, for the whole team
	for i in W.within(P.pos.x, P.pos.z, 55): l.append([W.nodes[i].distance_to(P.pos), i])
	l.sort()
	for e in l.slice(0, 14):
		var c: Loot = cars.park(e[1], randi() % 100) if e[0] > 7 else null
		if c: share.call(c); break
	grace = t + 6

func lock() -> void: if not auto_run: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func free_mouse() -> void: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func pause() -> void:
	if state != "play" or over: return
	state = "pause"; hud.root.visible = false; shop(false); show_map(false); menu.open("pause"); free_mouse(); sfx.ride(-1); keys.clear(); M.l = false; M.r = false
func resume() -> void: state = "play"; hud.root.visible = true; menu.close(); lock()
func quit_match() -> void:
	if net.on: net.leave()
	clear(); plane.visible = false; chute.visible = false; gas.visible = false; P.alive = false; P.mode = ""; P.pos = eye0(); state = "menu"; hud.root.visible = false; sfx.air(0); menu.open("main"); free_mouse()

# ---------- keys and mouse
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if state == "play" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: M.dx += e.screen_relative.x; M.dy += e.screen_relative.y
	elif e is InputEventMouseButton and state == "play":
		if map_on:
			if e.pressed and e.button_index == MOUSE_BUTTON_LEFT: hud.click_map(e.position)
			return
		match e.button_index:
			MOUSE_BUTTON_LEFT: M.l = e.pressed; M.lp = M.lp or e.pressed
			MOUSE_BUTTON_RIGHT: M.r = e.pressed
			MOUSE_BUTTON_MIDDLE: if e.pressed: mark()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN: if e.pressed and not tour: for i in [1, 2]: var k: int = (P.cur + (i if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else 3 - i)) % 3; if P.slots[k] != null: swap(k); break
	elif e is InputEventKey and menu.typing():
		if e.pressed and not e.echo and menu.typed(e.keycode): get_viewport().set_input_as_handled()
	elif e is InputEventKey and not e.echo:
		var c: int = e.physical_keycode if e.physical_keycode else e.keycode
		if e.pressed:
			if menu.key(c): get_viewport().set_input_as_handled(); return
			keys[c] = true
			if c == KEY_N: sfx.toggle()
			press(c)
		else:
			keys[c] = false
			if c == KEY_SHIFT and t - P.sh_t > .45: P.lock_run = false   # held and let go: an ordinary sprint key
func _notification(n: int) -> void:
	if n == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "play" and not auto_run: pause()

func press(c: int) -> void:
	if state == "lobby":
		if c >= KEY_1 and c <= KEY_8: choose(c - KEY_1)
		elif c in [KEY_SPACE, KEY_ENTER]: fly()
		elif c == KEY_ESCAPE: quit_match()
		return
	if state != "play": return
	if c == KEY_M: show_map(not map_on); return
	if c == KEY_ESCAPE:
		if map_on: show_map(false)
		elif shop_on: shop(false)
		else: pause()
		return
	if not P.alive:
		if c == KEY_SPACE and spec and not over and not net.on: finish(false, P.by)
		return
	if P.down:
		if c == KEY_Z: mark()
		if c == KEY_X and net.guest: net.send("giveup")
		elif c == KEY_X: kill(P, P.downer, false, false)
		return
	if tour:
		if c == KEY_E: go_to(stop_i + 1)
		if c == KEY_Q: go_to(stop_i - 1)
	if P.mode == "car":
		if c in [KEY_E, KEY_F]: stand_up()
		if c == KEY_Z: mark()
		return
	if not P.ride.is_empty():
		if c in [KEY_E, KEY_F]: dismount()
		if c == KEY_Z: mark()
		return
	if c == KEY_SHIFT: P.lock_run = not P.lock_run; P.sh_t = t
	if c == KEY_X: P.auto = not P.auto; P.lock_run = P.auto
	if c in [KEY_C, KEY_CTRL]:
		P.crouch = not P.crouch
		if P.crouch and Vector2(P.vel.x, P.vel.z).length() > 5.4 and P.on: P.slide = .75; P.vel.x *= 1.45; P.vel.z *= 1.45; sfx.play("slide")
	if c == KEY_SPACE: P.jp = true
	if c == KEY_L: weather.toggle()
	if tour: return
	if shop_on:
		if c >= KEY_1 and c <= KEY_9: buy(c - KEY_1); return
		if c in [KEY_0, KEY_MINUS, KEY_EQUAL]: buy([KEY_0, KEY_MINUS, KEY_EQUAL].find(c) + 9); return
		if c in [KEY_E, KEY_F]: shop(false); return
	match c:
		KEY_1, KEY_2, KEY_3: swap(c - KEY_1)
		KEY_R: reload()
		KEY_E, KEY_F: pick()
		KEY_G: nade()
		KEY_B: next_throw()
		KEY_V: stab()
		KEY_Q: scan()
		KEY_J: order()
		KEY_H, KEY_4: use("meds")
		KEY_T, KEY_5: use("plates")
		KEY_Z: mark()

func show_map(v: bool) -> void:
	if v == map_on: return
	map_on = v; hud.fm.visible = v
	if state != "play": return
	if v: free_mouse()
	else: lock()
func mark() -> void:
	if mark_at != null: mark_at = null; return
	var h := W.ray(cam.global_position, -cam.global_basis.z, 900)
	if h: mark_at = h.position + Vector3(0, 1, 0)
func swap(i: int) -> void:
	if i == P.cur or P.slots[i] == null or P.mode != "": return
	P.cur = i; P.rl = 0; P.use = 0; vm.arm(P.slot()); sfx.play("tick")
func reload() -> void:
	var s := P.slot(); var g: Dictionary = Guns.GUNS[s.k]
	if P.rl > 0 or P.mode != "" or s.ammo >= Guns.mag_of(s) or P.res[g.ammo] <= 0: return
	P.rl = g.rel; P.use = 0; sfx.play("reload", 0, 1.9 / g.rel)
func use(k: String) -> void:
	if P.use > 0 or P.mode != "" or P.get(k) <= 0 or (k == "meds" and P.hp >= 100) or (k == "plates" and P.armor >= 150): return
	P.use_t = 2.0 if k == "meds" else 1.3; P.use = P.use_t; P.use_k = k; P.rl = 0; sfx.play("slide", -10)
func near() -> Loot:
	var b: Loot = null; var m := 2.4; var fx_ := -sin(P.yaw); var fz := -cos(P.yaw)
	for l in loot:
		if LN.has(l.kind): continue
		var dx := l.pos.x - P.pos.x; var dz := l.pos.z - P.pos.z
		if absf(dx) > 4 or absf(dz) > 4: continue
		var d := sqrt(dx * dx + dz * dz) - (dx * fx_ + dz * fz) * .25 - (1.0 if l.kind == "car" else 0.0)
		if d < m and absf(l.pos.y - P.pos.y) < 1.6 and W.halls.hall_y(l.pos) == W.halls.hall_y(P.pos): m = d; b = l      # not through a wall
	return b
func pick() -> void:
	if aid_at: return
	if not P.ride.is_empty(): dismount(); return
	var l := near()
	if l == null and lift_near(): sit_down(); return
	if l == null and zip_at and P.mode == "": start_zip(zip_at); return
	if l == null or P.mode != "": return
	if l.kind in ["ride", "car"]: mount(l); return
	if l.kind == "bench": shop(true); return
	if l.kind != "gun": open_chest(l); return
	var i := P.slots.find(null)
	if i < 0: i = P.cur
	var o = P.slots[i]; var n := l.gun; var a: String = Guns.GUNS[n.k].ammo; take_loot(l)
	if o != null: add_loot("gun", P.pos, {gun = o})
	P.slots[i] = n
	if l.fresh: P.res[a] += 5 if n.k == "launcher" else Guns.GUNS[n.k].mag * 2
	P.cur = i; P.rl = 0; vm.arm(n); sfx.play("pick")

# ---------- upgrade bench
func shop(v: bool) -> void:
	shop_on = v
	if v: make_offers()
func make_offers() -> void:
	var s := P.slot(); var g: Dictionary = Guns.GUNS[s.k]; offers = [["שדרוג ל%s, נזק +8%%" % Guns.RARE[s.rar + 1].n if s.rar < 4 else "הנשק בשיא", 300 * (1 + s.rar), s.rar < 4, func(): s.rar += 1; vm.arm(s)]]
	for e in Guns.EXTRAS: var ok: bool = Guns.fits(s.k, e); offers.append([Guns.EXTRAS[e].n + (", מותקן" if s.x.has(e) else "" if ok else ", לא מתאים"), 250, ok and not s.x.has(e), func(): s.x[e] = true; vm.arm(s)])
	offers.append_array([["תחמושת", 100, true, func(): P.res[g.ammo] += 5 if s.k == "launcher" else g.mag * 2], ["פלטת שריון", 200, P.plates < 5, func(): P.plates += 1], ["ערכת ריפוי", 100, P.meds < 5, func(): P.meds += 1], ["רימון רסס", 150, P.nades < 5, func(): P.nades += 1], ["סורק", 250, P.scans < 5, func(): P.scans += 1], ["רימון עשן והלם", 150, P.smokes < 5 or P.flashes < 5, func(): P.smokes = mini(5, P.smokes + 1); P.flashes = mini(5, P.flashes + 1)]])
	var gone := bots.filter(func(b): return not b.alive and b.friend(P))
	if gone: offers.append(["החזרת %s למשחק" % gone[0].name, 800, true, func(): bring_back(gone[0])])
func buy(i: int) -> void:
	if i >= offers.size(): return
	var o: Array = offers[i]
	if not o[2] or P.money < o[1]: sfx.play("no"); return
	P.money -= o[1]; o[3].call(); sfx.play("buy"); make_offers()

# ---------- grenades and shells
var nades := []
func lob(k: String, p: Vector3, v: Vector3, life: float, by: Person, dm := 155.0, shell := false, far := "") -> void:
	var n := far if far != "" else net.number()
	if far == "" and (by == P or net.close_to(p, 300)): net.send("lob", [n, k, p, v, life, net.id(by), dm, shell])
	var m := MeshInstance3D.new(); m.mesh = Gear.mesh(k); add_child(m); nades.append({m = m, p = p, v = v, t = life, by = by, d = dm, shell = shell, k = k, id = n, far = far != ""})
func nade() -> void:
	var b: String = Gear.BAG[P.thr]
	if P.get(b) <= 0: next_throw(); b = Gear.BAG[P.thr]
	if P.get(b) <= 0 or P.mode != "" or not P.ride.is_empty() or P.cut_ > 0: return
	var d := -cam.global_basis.z; P.set(b, P.get(b) - 1); lob(P.thr, P.eye() + d * .4, d * 17 + Vector3(0, 3.5, 0) + P.vel * .6, 2.6 if P.thr == "nade" else 1.7, P); sfx.play("throw")
	if P.get(b) <= 0: next_throw(false)
func next_throw(say := true) -> void:
	for i in 3:
		P.thr = Gear.THROW[(Gear.THROW.find(P.thr) + 1) % 3]
		if P.get(Gear.BAG[P.thr]) > 0: if say: sfx.play("tick"); big(LN[P.thr], .8)
		if P.get(Gear.BAG[P.thr]) > 0: return
	P.thr = "nade"
func scan() -> void:
	if P.scans <= 0 or P.mode != "" or gear.scan > 1: return
	P.scans -= 1; gear.scan = 14; sfx.play("ping", 2); big("סריקה", .9)
func stab() -> void:
	if P.cut_ > 0 or P.mode != "" or not P.ride.is_empty() or not P.climb.is_empty(): return
	P.cut_ = .6; P.rl = 0; P.use = 0; vm.stab(); sfx.play("knife")
	after(.14, func():
		if not P.up() or state != "play": return
		var e := cam.global_position; var d := -cam.global_basis.z; var b := {}
		for q in [Vector3.ZERO, cam.global_basis.x * .22, cam.global_basis.x * -.22, Vector3(0, -.25, 0)]:
			var v: Vector3 = (d + q).normalized(); var h := W.ray(e, v, 2.5); b = hit_bots(e, v, h.t if h else 2.5)
			if b: break
			if h and q == Vector3.ZERO: fx.impact(h.position, h.normal); sfx.play("tick", 4)
		if b.is_empty(): return
		var a: Bot = b.a; var n := 250.0 if Vector2(-sin(a.yaw), -cos(a.yaw)).dot(Vector2(d.x, d.z).normalized()) > .3 else 60.0; dmg += minf(n, a.hp + a.armor); damage(a, n, P); fx.blood(e + d * b.t); sfx.play("hit", 2, .8); P.hm_c = Color.WHITE if a.up() else Color("ff4a30"); P.hm_t = .28; hud.number(e + d * b.t, n, "" if a.up() else "k"))
func explode(n: Dictionary) -> void:
	var ghost: bool = n.get("ghost", false)      # went off on the other computer, which has counted the hits
	if not ghost and (n.by == P or net.close_to(n.p, 400)): net.send("boom", [n.get("id", ""), n.k, n.p, net.id(n.by), n.d])
	if n.k != "nade":
		if n.k == "smoke": gear.burst_smoke(n.p)
		else: gear.burst_flash(n.p, n.by)
		n.m.queue_free(); nades.erase(n); return
	fx.boom(n.p); sfx.at("boom", n.p, 6, 500); P.shake += clampf(1.4 - P.pos.distance_to(n.p) / 22, 0, 1.2); var c: Vector3 = n.p + Vector3(0, .35, 0)
	for a: Person in all.duplicate():
		if not a.alive or a.mode != "" or ghost: continue
		var e := a.eye() - Vector3(0, .4, 0); var q := e.distance_to(c)
		if q < 8.5 and W.los(c, e):
			var d: float = n.d * pow(1 - q / 8.5, 1.1) + 8
			if n.by is Bot: d *= .6 * diff if a.is_p else .45
			if a != P and n.by == P and not P.friend(a): dmg += minf(d, a.hp + a.armor); hud.number(e, d)
			damage(a, d, n.by)
	for l in loot.duplicate(): if l.kind == "car" and l.hp > 0 and l.pos.distance_to(n.p) < 7 and not ghost: after(.25, func(): if loot.has(l): cars.hurt(l, n.d * 3, n.by))
	n.m.queue_free(); nades.erase(n)
func upd_nades(dt: float) -> void:
	for n in nades.duplicate():
		if n.far and n.t < 0: n.m.queue_free(); nades.erase(n); continue
		n.t -= dt; n.v.y -= (9.0 if n.shell else 15.0) * dt; var l: float = n.v.length() * dt; var d: Vector3 = n.v.normalized(); var h := W.ray(n.p, d, l + .08) if l > 1e-4 else {}
		if n.shell:
			var b := hit_bots(n.p, d, l + .1)
			if n.far and (h or b): n.v = Vector3.ZERO; n.m.visible = false; continue
			if h or b: n.p += d * maxf(0, (b.t if b else h.t) - .1); explode(n); continue
			n.p += n.v * dt; fx.part(n.p, Vector3(0, .3, 0), .5, .08, .4, Color(.2, .18, .15, .35))
		elif h:
			n.p += d * maxf(0, h.t - .09); n.v += h.normal * -1.45 * n.v.dot(h.normal); n.v *= Vector3(.5, .62, .5)
			if l > .05: sfx.at("tick", n.p, -6, 40)
		else: n.p += n.v * dt
		var f := Ter.H(n.p.x, n.p.z) + .05
		if n.p.y < f: n.p.y = f; n.v.y = absf(n.v.y) * .3; var k := exp(-4.5 * dt); n.v.x *= k; n.v.z *= k
		n.m.position = n.p - Vector3(0, .08, 0); n.m.rotation.x += dt * 9 * minf(1, l * 20)
		if n.t < 0 and not n.far: explode(n)

# ---------- damage
func damage(a: Person, d: float, by: Person, gas_ := false, head := false) -> void:
	if not a.alive or a.mode != "" or tour or (by and by != a and by.friend(a)) or net.passed(a, d, by, gas_, head): return
	a.last_hit = t; a.by = by
	if a == P and not P.ride.is_empty() and P.ride.car and not gas_: P.ride.l.hp -= d; d *= .35      # the car takes most of it
	if not gas_ and a.armor > 0: var s := minf(a.armor, d * .75); a.armor -= s; d -= s
	a.hp -= d
	if a == P:
		P_hit = wall; P.hurt = minf(1, P.hurt + .28 + d / 90); P.shake += .14; sfx.play("hurt"); P.use = 0
		if by and by != P: P.dir = atan2(-(by.pos.x - P.pos.x), -(by.pos.z - P.pos.z)); P.dir_t = 1.3
	elif by and by != P and a.tgt == null: a.tgt = by; a.seen = t; a.react = .4
	elif by == P and a.tgt != P and randf() < .6: a.tgt = P; a.seen = t; a.react = .35
	if a is Bot and by and by != a and a.tgt == by and not a.vis: a.at_ = by.pos
	if a.hp <= 0:
		if net.guest: a.hp = 1; net.send("zero", [net.id(by), gas_, head])
		else: drop_down(a, by, gas_, head)
func drop_down(a: Person, by: Person, gas_: bool, head: bool) -> void:
	if not a.down and all.any(func(x): return x != a and x.up() and x.friend(a)): knock(a, by)
	else: kill(a, by, gas_, head)

func kill(a: Person, by: Person, gas_: bool, head: bool) -> void:
	if by == null or a.down: by = a.downer if a.downer else by
	if net.host: net.send("kill", [net.id(a), net.id(by), gas_, head])
	a.alive = false; a.down = false; a.hp = 0; var n := 0; var foes := 0; var mine := false; var stand := false
	for x: Person in all:
		if not x.alive: continue
		n += 1
		if x.friend(P): mine = true
		else: foes += 1
		if x.up() and x.friend(a): stand = true
	left = n
	if by and by != a: by.kills += 1; if not by.is_p: by.hp = minf(100, by.hp + 35)
	tell(a, by, "gas" if gas_ and by == null else "", head)
	if a != P:
		a.die((-sin(a.yaw)) * (by.pos.x - a.pos.x) - cos(a.yaw) * (by.pos.z - a.pos.z) < 0 if by else true)
		if a.pos.distance_to(P.pos) < 260:
			add_loot("gun", a.pos + Vector3(.6, 0, 0), {gun = Guns.make(a.k, [0, 0, 1, 2][randi() % 4])}); add_loot("ammo", a.pos + Vector3(-.6, 0, .3))
			if randf() < .5: add_loot("plate", a.pos + Vector3(0, 0, .8))
			if randf() < .25: add_loot("med", a.pos + Vector3(0, 0, -.8))
		if by == P: sfx.play("kill"); money(200); hud.medal("חיסלת את %s" % a.name, ["$200"] + (["פגיעה בראש"] if head else []) + (["%d מ׳" % roundi(a.pos.distance_to(P.pos))] if a.pos.distance_to(P.pos) > 50 else []), UI.RED)
	else: sfx.ride(-1); P.place = n + 1; if squad: big("הצוות ממשיך בלעדיך", 2.5)
	if not stand and not net.guest:      # nobody is left to help the wounded of this team
		for x: Person in all: if x.alive and x.down and x.friend(a): kill(x, x.downer, false, false); return
	if over: return
	if foes == 0 and mine: finish(true, null)
	elif not mine: P.place = teams() + 1 if squad else n + 1; finish(false, P.by)
## a line in the list on the right: b has taken out a, with what, how: gas, down or nothing
func tell(a: Person, b: Person, how: String, head: bool) -> void:
	var k := ""
	if b and b != a: k = P.slot().k if b == P else b.k
	feed.push_front({t = wall + 7, a = a, b = b if b != a else null, k = k, how = how, head = head}); if feed.size() > 5: feed.pop_back()
func teams() -> int:
	var o := {}
	for x: Person in all: if x.alive: o[x.team if x.team else x] = true
	return o.size()

# ---------- friends: wounded, helped up, brought back
func knock(a: Person, by: Person) -> void:
	if net.host: net.send("down", [net.id(a), net.id(by)])
	a.down = true; a.hp = 100; a.armor = 0; a.help = 0; a.downer = by; a.crouch = false; a.tgt = null; downs += 1
	tell(a, by, "down", false)
	if a == P: dismount(); zip_off(); P.climb = {}; P.use = 0; P.rl = 0; P.slide = 0; shop(false); M.l = false; big("נפצעת קשה", 2); sfx.play("hurt", 3)
	elif a.friend(P): big("%s צריך עזרה" % a.name, 1.6); sfx.play("alarm", -10)
	elif by == P: sfx.play("kill"); hud.medal("%s פצוע" % a.name, [])
func aid(o: Person, dt: float) -> void:
	o.aid_t = t; o.help += dt / 4
	if net.guest:
		aid_s += dt; if aid_s > .1: net.send("aid", [net.id(o), aid_s]); aid_s = 0
		return
	if o.help >= 1: up_again(o)
func up_again(o: Person) -> void:
	if net.host: net.send("up", [net.id(o)])
	if o == aid_at: P.saves += 1
	o.down = false; o.help = 0; o.hp = 50; o.downer = null; sfx.at("heal", o.pos, 0, 40)
	if o == P: big("חזרת לקרב", 1.5); vm.draw = 1; P.on = true
	elif o.friend(P): big("%s חזר לקרב" % o.name, 1.2)
func upd_squad(dt: float) -> void:
	sq_t -= dt; var look := sq_t < 0
	if look: sq_t = .6
	for a: Person in all.duplicate():
		if not a.alive or not a.down: continue
		if t - a.aid_t > .25: a.help = maxf(0, a.help - dt * .4); a.hp -= dt * 2.6
		if a.hp <= 0: kill(a, a.downer, false, false); continue
		if not look: continue
		var b: Bot = null; var m := 90.0
		for x in bots:
			if not x.up() or x.mode != "" or not x.friend(a) or (x.vis and x.tgt and x.pos.distance_to(x.tgt.pos) < 40 and x.pos.distance_to(a.pos) > 5): continue
			var d := x.pos.distance_to(a.pos) + (30 if x.help_to and x.help_to != a and x.help_to.down else 0)
			if d < m: m = d; b = x
		for x in bots: if x.help_to == a and x != b: x.help_to = null
		if b: b.help_to = a
func bring_back(b: Bot) -> void:
	big("%s בדרך" % b.name, 1.6)
	if net.guest: net.send("back", [net.id(b), P.pos + Vector3(4, 90, 4)])
	else: bring(b, P.pos + Vector3(4, 90, 4))
func bring(a: Person, p: Vector3) -> void:
	left += 1; net.send("again", [net.id(a), p])
	if a == P: back(p)
	else: a.again(p); if not a is Puppet: a.lead = P if P.alive else net.mate; a.s.arm(a.k)
## the player, brought back by the friend
func back(p: Vector3) -> void:
	P.alive = true; P.down = false; P.hp = 100; P.armor = 50; P.help = 0; P.mode = "fall"; P.pos = p; P.vel = Vector3(0, -8, 0); P.pitch = -.5; P.hurt = 0; P.on = false; P.climb = {}; P.zip = {}; P.jp = false; spec = null; cam.rotation = Vector3.ZERO; vm.arm(P.slot()); big("חזרת למשחק")
## stay here, or come along
func order() -> void:
	if net.guest: net.send("order"); return
	var l := bots.filter(func(b): return b.alive and b.friend(P) and not b is Puppet)
	if l.is_empty(): return
	var say := "הצוות אחרי %s" % (Config.name if Config.name != "" else "המארח") if l[0].stay else "הצוות מחכה כאן"; net.send("words", [say])
	var v: bool = not l[0].stay
	for b in l: b.stay = v; b.path = PackedVector3Array(); b.pi_ = 0; b.fol = 0
	big("הצוות מחכה כאן" if v else "הצוות אחריך", 1.2); sfx.play("tick")
func friend_near(b: Person, p: Vector3, r: float) -> bool: return all.any(func(x): return x.alive and b.friend(x) and x.pos.distance_to(p) < r)
func sees(a: Vector3, b: Vector3) -> bool: return W.los(a, b) and not gear.hidden(a, b)
## one of a team has seen somebody: those beside it turn there too
func shout(b: Bot, foe: Person) -> void:
	if b.friend(P): foe.spot_t = t
	for x in bots: if x != b and x.team == b.team and x.up() and x.mode == "" and x.tgt == null and not x.help_to and x.pos.distance_to(b.pos) < 45: x.tgt = foe; x.at_ = foe.pos; x.seen = t; x.react = .6; x.vis = false
func start_zip(e: Array) -> void:
	P.zip = Zips.ride(e); P.crouch = false; P.slide = 0; P.rl = 0; P.use = 0; P.vel = Vector3.ZERO; sfx.play("pick"); var i := 0
	for b in bots: if b.up() and not b is Puppet and b.friend(P) and b.mode == "" and not b.stay and b.pos.distance_to(P.pos) < 14: i += 1; after(i * .9, func(): if b.up() and b.mode == "" and b.zip.is_empty(): b.zip = Zips.ride(e))
func zip_off() -> void: P.zip = {}; sfx.loop(sfx.cable, 0)

func finish(w: bool, by: Person) -> void:
	if over: return
	over = true; win = w; shop(false); show_map(false); end_info = {t = t, by = by.name if by and by != P else ""}; if w: P.place = 1
	Profile.add({place = clampi(P.place, 1, (NB + 1) / (squad + 1)), of = (NB + 1) / (squad + 1), kills = P.kills, dmg = dmg, saves = P.saves, time = t, win = w})
	if w: big("ניצחון", 3.2); sfx.play("win")
	after(3.2 if w else 2.2, func():
		if not over or not state in ["play", "pause"]: return
		state = "end"; free_mouse(); hud.root.visible = false; gas.visible = false; sfx.air(0); menu.ended())

# ---------- shooting
func hit_bots(o: Vector3, d: Vector3, mx: float) -> Dictionary:
	var b := {}; var m := mx
	for a in bots:
		if not a.alive or P.friend(a) or a.mode == "car": continue
		var c := a.pos + Vector3(0, .9, 0) - o; var u := c.dot(d)
		if u < -1 or u - 1 > m or c.length_squared() - u * u > 1.4: continue
		for h in a.s.hits():
			var x: Vector3 = h[0] - o; var q := x.dot(d); var e: float = h[1] * h[1] - (x.length_squared() - q * q)
			if e > 0: var s := q - sqrt(e); if s > 0 and s < m: m = s; b = {a = a, t = s, head = h[2], mul = h[3]}
	return b

func fire() -> void:
	var s := P.slot(); var g: Dictionary = Guns.GUNS[s.k]; var x: Dictionary = s.x
	if P.cool > 0 or P.rl > 0 or P.use > 0 or P.cut_ > 0: return
	if s.ammo <= 0:
		if M.lp: sfx.play("empty"); reload()
		P.cool = .15; return
	s.ammo -= 1; P.cool = 60 / g.rpm
	if not x.has("supp"): P.loud = t
	var ads := vm.ads; var mv := Vector2(P.vel.x, P.vel.z).length(); var base: float = g.spread if g.has("pellets") else lerpf(g.get("hip", g.spread * 3.2), g.spread * .35, smoothstep(.5, 1, ads))
	var sp := base * (1 + mv * .1 * (1 - ads)) * (1.0 if P.on else 1.8) * (.75 if P.crouch else 1.0) * (1 + P.bloom); P.bloom = minf(1.6, P.bloom + .16); var C := cam.global_transform; var e := C.origin; var mz := C * Vector3(.115 * (1 - ads), -.1 * (1 - ads) - .04, -1.1 if g.has("scope") else -.75); var hits := {}; var tos := []
	if g.has("shell"): lob("nade", e - C.basis.z * .9, -C.basis.z * 62 + Vector3(0, 1.5, 0), 5, P, g.dmg * Guns.RARE[s.rar].m, true)
	else:
		for i in g.get("pellets", 1):
			var a := randf() * TAU; var r := sqrt(randf()) * sp; var d := (C.basis * Vector3(cos(a) * r, sin(a) * r, -1)).normalized(); var h := W.ray(e, d, 700); var b := hit_bots(e, d, h.t if h else 700.0); var u: float = b.t if b else h.t if h else 300.0; var to := e + d * u
			if i < 3: fx.tracer(mz, to); tos.append(to)
			if b:
				var fo: float = maxf(.45, 1 - (u - g.range) / g.range * .6) if u > g.range else 1.0; var dm: float = g.dmg * Guns.RARE[s.rar].m * fo * ((2.5 if g.has("scope") else 2.0) if b.head else b.mul); var o: Array = hits.get_or_add(b.a, [0.0, false, to]); o[0] += dm; o[1] = o[1] or b.head; fx.blood(to)
			elif h:
				fx.impact(to, h.normal)
				if h.collider.has_meta("car"): cars.hurt(h.collider.get_meta("car"), g.dmg, P)
	net.send("shot", [mz, tos, Guns.KINDS.find(s.k), x.has("supp")], false); var hd := false; var kl := false
	for a: Bot in hits: var o: Array = hits[a]; hd = hd or o[1]; dmg += minf(o[0], a.hp + a.armor); damage(a, o[0], P, false, o[1]); kl = kl or not a.up(); hud.number(o[2], o[0], ("h" if o[1] else "") if a.up() else "k")
	if hits: P.hm_c = Color("ff4a30") if kl else Color("ffd23f") if hd else Color.WHITE; P.hm_t = .28; if not kl: sfx.play("hit", 0, 1.4 if hd else 1.0)
	var rc: float = g.rec * (.7 if x.has("grip") else 1.0); var ad := lerpf(1, .72, ads) * (.8 if P.crouch else 1.0); P.rp += rc * ad * (.85 + randf() * .3); P.ry += rc * ad * (randf() - .47) * .7; vm.fire(clampf(g.rec * 42, .4, 1.6)); P.shake += g.rec * 1.5; sfx.play("shot_quiet" if x.has("supp") else "shot_" + s.k, -2)
	if not x.has("supp"): flash.position = mz; flash.light_energy = 5
	fx.shot(mz, -C.basis.z, P.vel, x.has("supp"))
	if not g.has("shell"): fx.case_(C * Vector3(.07, -.06, -.34), C.basis * Vector3(1.9 + randf() * .8, 1.7 + randf() * .6, .3) + P.vel, s.k == "shotgun", W.ph.ground(P.pos.x, P.pos.z, P.pos.y, .5))

# ---------- in the friend's car
func lift_near() -> bool: return net.on and net.mate and net.mate.alive and P.mode == "" and net.mate.veh != null and net.mate.veh.kind == "car" and net.mate.pos.distance_to(P.pos) < 4.2 and net.mate.vel.length() < 6
func sit_down() -> void: seat = {l = net.mate.veh, cam = 3.0}; P.mode = "car"; P.vel = Vector3.ZERO; P.yaw = net.mate.yaw; P.pitch = -.08; P.crouch = false; P.slide = 0; P.rl = 0; P.use = 0; shop(false); sfx.play("pick")
func stand_up() -> void:
	var l: Loot = seat.get("l"); var y: float = l.yaw if l else P.yaw; seat = {}; P.mode = ""; sfx.ride(-1); var p := W.ph.resolve(P.pos + Vector3(cos(y) * 1.6, 0, -sin(y) * 1.6), .36, 1.78, .5); P.pos = Vector3(p.x, W.ph.ground(p.x, p.z, P.pos.y, .8), p.z); P.vel = Vector3.ZERO; P.on = true; P.lift = 0; P.jp = false; vm.draw = .8
func ride_along(dt: float) -> void:
	var m := net.mate
	if not net.on or m == null or m.veh == null or m.veh != seat.get("l"): stand_up(); return
	P.pos = m.pos; P.vel = m.vel; P.jp = false; M.lp = false; vm.update(dt, true); P.shake = damp(P.shake, 0, 7, dt); P.hurt = damp(P.hurt, 0, 2.2, dt); cars.look(dt, seat); fov = damp(fov, 72 + m.vel.length() * .6, 14, dt); cam.fov = fov; sfx.ride(m.vel.length(), true); msg = "[E]יציאה"; enter()

# ---------- player movement
func enter() -> void:
	var h := W.hood(P.pos.x, P.pos.z)
	if h == hood: return
	hood = h
	if h != "" and P.mode == "" and t > hood_t: big(h); hood_t = t + 12

## a wall or a roof edge up to 2.4 m above the feet, straight ahead
func ledge() -> Dictionary:
	if W.ph.under(P.pos.x, P.pos.z, P.pos.y, 0) < 1e8: return {}      # indoors
	for d in [.75, 1.1]:
		var x: float = P.pos.x - sin(P.yaw) * d; var z: float = P.pos.z - cos(P.yaw) * d; var u := W.ph.ground(x, z, P.pos.y, 2.45); var h := u - P.pos.y
		if h > .62 and h < 2.45:
			if W.ph.ground(x, z, u + 2.2, 0) > u + .1: return {}
			return {from = P.pos, to = Vector3(x, u, z), t = 0.0, d = .3 + h * .16}
	return {}

func held(a: int, b: int) -> bool: return keys.get(a, false) or keys.get(b, false)

func upd_player(dt: float) -> void:
	var s := P.slot(); var g: Dictionary = Guns.GUNS[s.k]; var zoom := Guns.zoom_of(s); var sens := .0021 * Config.sens * (1 / lerpf(1, zoom, .75) if vm.ads > .5 else 1.0); P.yaw -= M.dx * sens; P.pitch = clampf(P.pitch - M.dy * sens, -1.54, 1.54); var mdx: float = M.dx; var mdy: float = M.dy; look_t = .1 if absf(mdx) + absf(mdy) > .5 else look_t - dt; M.dx = 0.0; M.dy = 0.0
	var rk := P.rp * (1 - exp(-22 * dt)); P.pitch = clampf(P.pitch + rk, -1.54, 1.54); P.rp -= rk; var rq := P.ry * (1 - exp(-22 * dt)); P.yaw += rq; P.ry -= rq
	var fw := held(KEY_W, KEY_UP); var bk := held(KEY_S, KEY_DOWN)
	if fw or bk: P.auto = false
	var f := (1.0 if P.auto or fw else 0.0) - (1.0 if bk else 0.0); var r := (1.0 if held(KEY_D, KEY_RIGHT) else 0.0) - (1.0 if held(KEY_A, KEY_LEFT) else 0.0); var l := maxf(1, sqrt(f * f + r * r)); f /= l; r /= l; var sy := sin(P.yaw); var cy := cos(P.yaw); var wx := -sy * f + cy * r; var wz := -cy * f - sy * r; msg = ""
	if P.mode == "plane":
		pl.t += dt; var k: float = -1240 + pl.t * VP; plane.position = Vector3(pl.x + pl.d.x * k, FLY, pl.z + pl.d.z * k); plane.rotation.y = atan2(-pl.d.x, -pl.d.z)
		for e in props: e.rotation.z += dt * 30
		P.pos = plane.position; cam.position = plane.position + Vector3(sy * cos(P.pitch), -sin(P.pitch), cy * cos(P.pitch)) * 34 + Vector3(0, 4, 0); cam.rotation = Vector3(P.pitch, P.yaw, 0); var L := W.lim; var can: bool = k > -1080 and P.pos.x > L.x0 and P.pos.x < L.x1 and P.pos.z > L.z0 and P.pos.z < L.z1; msg = "[רווח]קפיצה  [M]מפה" if can else "מתקרבים לרעננה"
		if (can and P.jp) or k > 1080: P.mode = "fall"; P.vel = Vector3(pl.d.x * 36, -6, pl.d.z * 36); P.pos.y = FLY - 8; P.pitch = -.9
		P.jp = false; fov = 78; cam.fov = 78; vm.update(dt, true); sfx.air(.12); enter(); return
	if plane.visible: pl.t += dt; plane.position += pl.d * VP * dt; if pl.t > 48: plane.visible = false
	if P.mode == "car": ride_along(dt); return
	if P.mode != "":
		var h := P.pos.y - W.ph.ground(P.pos.x, P.pos.z, P.pos.y, .5)
		if P.mode == "fall":
			P.vel.x = damp(P.vel.x, wx * 28, 1.3, dt); P.vel.z = damp(P.vel.z, wz * 28, 1.3, dt); P.vel.y = damp(P.vel.y, -lerpf(27, 52, clampf(-P.pitch / 1.2, 0, 1)), 1.5, dt); msg = "[רווח]פתיחת מצנח"
			if h < 66 or (P.jp and h > 9): P.mode = "chute"; sfx.play("chute", 2); P.shake += .5; chute_open()
		else: var q := 15.0 if f > 0 else 4.0 if f < 0 else 9.0; P.vel.x = damp(P.vel.x, -sy * q + cy * r * 7, 1.8, dt); P.vel.z = damp(P.vel.z, -cy * q - sy * r * 7, 1.8, dt); P.vel.y = damp(P.vel.y, -9.0 if f > 0 else -6.0, 3, dt); msg = "[W A S D]כיוון הצניחה"
		P.jp = false; P.pos = W.ph.resolve(P.pos + P.vel * dt, .45, 1.8); var g2 := W.ph.ground(P.pos.x, P.pos.z, P.pos.y, 1.2); sfx.air(clampf(P.vel.length() / 60, .03, .8))
		if P.pos.y <= g2 + .02: P.pos.y = g2; P.mode = ""; P.vel = Vector3(P.vel.x * .4, 0, P.vel.z * .4); P.on = true; P.lift = 0; P.shake += .35; sfx.play("land"); sfx.air(0); vm.draw = 1.4; landed(); hood = W.hood(P.pos.x, P.pos.z); hood_t = t + 12; big("נחתת ב" + hood if hood != "" else "נחתת")
		chute.visible = P.mode == "chute"; chute.position = P.pos + Vector3(0, 3.3, 0); chute.rotation.y = P.yaw; vm.update(dt, true)
		if P.mode != "": enter()
	elif P.down:
		var gr := W.ph.ground(P.pos.x, P.pos.z, P.pos.y, .4); P.vel.x = damp(P.vel.x, wx * .9, 6, dt); P.vel.z = damp(P.vel.z, wz * .9, 6, dt); P.pos = W.ph.resolve(P.pos + Vector3(P.vel.x, 0, P.vel.z) * dt, .36, .9, .4); P.vel.y = 0.0 if P.pos.y < gr + .05 else P.vel.y - 17 * dt; P.pos.y = maxf(gr, P.pos.y + P.vel.y * dt); P.eye_h = damp(P.eye_h, .5, 6, dt); P.lift = 0; P.jp = false; M.lp = false; vm.update(dt, true)
		msg = "עוזרים לך" if t - P.aid_t < .3 else "חבר בדרך אליך  [X]ויתור" if bots.any(func(b): return b.help_to == P and b.up()) else "[X]ויתור"
	elif not P.ride.is_empty(): drive(dt, f, r); P.eye_h = damp(P.eye_h, 1.25 if not P.ride.is_empty() and P.ride.car else 1.86, 9, dt); P.lift = 0; P.cool -= dt; vm.update(dt, true); M.lp = false; P.jp = false; enter()
	elif not P.zip.is_empty():
		var end := Zips.slide(P, dt); P.lift = 0; P.eye_h = damp(P.eye_h, 1.66, 9, dt); vm.update(dt, true); M.lp = false; sfx.loop(sfx.cable, .5); msg = "[רווח]לעזוב"
		if end or P.jp: var v := P.vel; zip_off(); P.vel = Vector3(v.x, 1.0, v.z) * (.25 if end else .8); P.on = false; vm.draw = .8
		P.jp = false
	elif not P.climb.is_empty():
		var c := P.climb; c.t += dt / c.d; var k := clampf(c.t, 0, 1); var w := smoothstep(.45, 1, k); P.pos = Vector3(lerpf(c.from.x, c.to.x, w), lerpf(c.from.y, c.to.y, smoothstep(0, .7, k)), lerpf(c.from.z, c.to.z, w)); P.vel = Vector3.ZERO; vm.update(dt, true)
		if k >= 1: P.climb = {}; P.on = true; P.lift = 0; vm.draw = .6
	else: walk(dt, s, g, f, r, wx, wz, mdx, mdy)
	P.shake = damp(P.shake, 0, 7, dt); P.hurt = damp(P.hurt, .35 if P.hp < 30 else 0.0, 2.2, dt); var k := minf(1.2, P.shake) * .022; var u := t * 47; cam.position = P.pos + Vector3(0, P.eye_h + P.lift, 0)
	if not P.ride.is_empty() and not P.ride.car: var b := .85 * clampf((P.eye_h - 1.5) / .36, 0, 1); cam.position += Vector3(sin(P.yaw) * b, 0, cos(P.yaw) * b)
	cam.rotation = Vector3(P.pitch + sin(u) * k, P.yaw + cos(u * 1.3) * k, sin(u * .7) * k * .7 + (.05 if P.slide > 0 else 0.0) - r * .008 * (4.0 if P.mode != "" else 1.0))
	var sc: bool = g.has("scope"); var z := (zoom if vm.ads > .86 else 1.0) if sc else lerpf(1, zoom, smoothstep(0, 1, vm.ads))
	if not P.ride.is_empty() and P.ride.car: cars.look(dt)
	var tf := (72 + absf(P.ride.v) * .6 if not P.ride.is_empty() and P.ride.car else 80 + absf(P.ride.v) * .7 if not P.ride.is_empty() else 92.0 if P.mode == "fall" else 82.0 if P.mode != "" else (32.0 if M.r else 78.0) if tour else 84.0 if vm.sprint > .5 else 78.0) / z; fov = tf if sc and vm.ads > .8 else damp(fov, tf, 14, dt); cam.fov = fov

func walk(dt: float, s: Dictionary, g: Dictionary, f: float, r: float, wx: float, wz: float, mdx: float, mdy: float) -> void:
	var ph := W.ph; P.cut_ -= dt; var ads: bool = not tour and M.r and P.rl <= 0 and P.use <= 0 and P.cut_ <= 0; aid_at = null
	if squad: for b in bots: if b.alive and b.down and b.friend(P) and b.pos.distance_squared_to(P.pos) < 5: aid_at = b
	if aid_at and held(KEY_E, KEY_F): aid(aid_at, dt); wx = 0; wz = 0; ads = false; P.cool = maxf(P.cool, .2)
	if f > 0: P.still = 0
	else: P.still += dt; if P.still > .35: P.lock_run = false
	var spr: bool = P.lock_run and f > 0 and not ads and not M.l and P.use <= 0 and P.rl <= 0
	if spr and P.crouch and P.slide <= 0: P.crouch = false
	P.slide -= dt; var mx: float = (2.4 if P.crouch else (13.0 if tour else 8.4) if spr else 2.9 if ads else 2.6 if P.use > 0 else 4.4) * (g.get("slow", 1.0) if not tour else 1.0)
	if P.slide > 0: var k := exp(-1.1 * dt); P.vel.x *= k; P.vel.z *= k
	else: var a := 13.0 if P.on else 2.2; P.vel.x = damp(P.vel.x, wx * mx, a, dt); P.vel.z = damp(P.vel.z, wz * mx, a, dt)
	if P.jp:
		var c := ledge() if f >= 0 else {}
		if c: P.climb = c; P.crouch = false; sfx.play("slide", -6)
		elif P.on: P.vel.y = 6.3; P.on = false; P.crouch = false; P.slide = 0
		elif P.pos.y - ph.ground(P.pos.x, P.pos.z, P.pos.y) > 6: P.mode = "chute"
		P.jp = false
	if P.climb.is_empty():
		P.vel.y -= 17 * dt; var vy := P.vel.y; P.pos = ph.resolve(P.pos + P.vel * dt, .36, 1.2 if P.crouch else 1.78, .55 if P.on else .3); var gr := ph.ground(P.pos.x, P.pos.z, P.pos.y, .58 if P.on else .35); var top := ph.under(P.pos.x, P.pos.z, P.pos.y, 1.2 if P.crouch else 1.75)
		if P.pos.y > top and top > gr: P.pos.y = top; P.vel.y = minf(0, P.vel.y)
		if P.pos.y <= gr + (.3 if P.on and vy <= 0 else 0.0):
			if not P.on and vy < -4: sfx.play("step0", 2); P.shake += .1; if vy < -14: damage(P, (-vy - 14) * 8, null)
			P.lift += P.pos.y - gr; P.pos.y = gr; P.vel.y = 0; P.on = true
		else: P.on = false; if P.pos.y - gr > 6: msg = "[רווח]פתיחת מצנח"
	P.lift = damp(P.lift, 0, 14, dt); var sp := Vector2(P.vel.x, P.vel.z).length()
	if P.on and sp > 1.2 and P.slide <= 0: foot += sp * dt; if foot > (2.5 if spr else 2.0): foot = 0; sfx.play("step%d" % (randi() % 4), -8 if spr else -14)
	P.eye_h = damp(P.eye_h, .85 if P.slide > 0 else 1.12 if P.crouch else 1.66, 12, dt); P.cool -= dt; P.bloom = damp(P.bloom, 0, 5, dt)
	if P.rl > 0: P.rl -= dt; if P.rl <= 0: P.rl = 0; var n: int = mini(Guns.mag_of(s) - s.ammo, P.res[g.ammo]); s.ammo += n; P.res[g.ammo] -= n
	if P.use > 0:
		P.use -= dt
		if P.use <= 0: P.use = 0; P.set(P.use_k, P.get(P.use_k) - 1); sfx.play("heal"); P.hp = 100.0 if P.use_k == "meds" else P.hp; P.armor = P.armor if P.use_k == "meds" else minf(150, P.armor + 50)
	if M.l and (g.auto or M.lp) and P.alive and not tour: fire()
	M.lp = false
	if s.ammo == 0 and P.rl <= 0 and P.cool <= 0: reload()
	if t - P.last_hit > 7 and P.hp < 60: P.hp = minf(60, P.hp + dt * 6)
	vm.update(dt, tour, ads, spr and sp > 4.8, sp if P.on else 0.0, mdx, mdy, 1 - P.rl / g.rel if P.rl > 0 else 0.0)
	for l in loot.duplicate():
		if not LN.has(l.kind) or absf(l.pos.x - P.pos.x) > 1.3 or absf(l.pos.z - P.pos.z) > 1.3 or absf(l.pos.y - P.pos.y) > 1.4: continue
		if l.kind == "ammo": for q in P.slots: if q != null: P.res[Guns.GUNS[q.k].ammo] += 2 if q.k == "launcher" else roundi(Guns.GUNS[q.k].mag * (1.2 if q == s else .6))
		if l.kind != "ammo":
			var k: String = Gear.BAG[l.kind]
			if P.get(k) >= 5: continue
			P.set(k, P.get(k) + 1)
		big("+ " + LN[l.kind], .9); take_loot(l); sfx.play("pick")
	enter(); var n := near() if not tour else null; var lift_ := n == null and lift_near(); zip_at = zips.at(P.pos) if not tour else []
	if shop_on and (n == null or n.kind != "bench"): shop(false)
	if shop_on or tour: msg = ""
	elif aid_at: msg = "[E]להחזיק: עזרה ל" + aid_at.name
	elif n: msg = "[E]%s, %s, %s" % [Guns.GUNS[n.gun.k].n, Guns.GUNS[n.gun.k].type, Guns.RARE[n.gun.rar].n] if n.kind == "gun" else "[E]" + {"ride": "עלייה על הקורקינט", "car": "כניסה למכונית", "bench": "עמדת שדרוג", "chest": "פתיחת הארגז", "supply": "משלוח אספקה"}[n.kind]
	elif lift_: msg = "[E]כניסה למכונית של " + net.mate.name
	elif zip_at: msg = "[E]אומגה"
	elif P.rl <= 0 and P.armor < 100 and P.plates > 0 and t - P.last_hit < 12: msg = "[T]פלטת שריון"
	elif P.hp < 45 and P.meds > 0: msg = "[H]ערכת ריפוי"

# ---------- loop
func step(dt: float) -> void:
	t += dt; upd_later()
	if not tour: upd_zone(dt)
	if not tour: zips.update(P.pos, dt)
	if squad and P.alive and P.mode == "" and P.on and P.ride.is_empty():
		var g := trail[-1].distance_to(P.pos) if trail.size() else 99.0
		if g > 8: trail.clear()
		if g > 1.4: trail.append(P.pos); if trail.size() > 160: trail = trail.slice(40)
	if P.alive: upd_player(dt)
	else:
		vm.visible = false; msg = ""
		if spec == null or not spec.alive:
			spec = null
			if t - P.last_hit > 2: for b in bots: if b.alive and b.friend(P): spec = b; break
		if spec and not over:      # looks over the shoulder of a friend
			P.hurt = 0; P.yaw -= M.dx * .0021 * Config.sens; P.pitch = clampf(P.pitch - M.dy * .0021 * Config.sens, -1.2, .5); M.dx = 0.0; M.dy = 0.0; P.pos = spec.pos; var o := spec.pos + Vector3(0, 1.9, 0); var d := Basis.from_euler(Vector3(P.pitch, P.yaw, 0)) * Vector3(.12, .06, 1).normalized(); var h := W.ray(o, d, 3.6); cam.position = o + d * ((h.t - .2) if h else 3.4); cam.rotation = Vector3(P.pitch, P.yaw, 0); cam.fov = 75; msg = ("צופים ב%s" if net.on else "צופים ב%s  [רווח]סיום") % spec.name
		else: cam.position.y = damp(cam.position.y, P.pos.y + .35, 4, dt); cam.rotation.z = damp(cam.rotation.z, .9, 3, dt); P.hurt = .8
	for b in bots: b.update(dt)
	upd_nades(dt); gear.update(dt); if squad and not net.guest: upd_squad(dt)
	net.update(dt)
	if supply and supply.pos.y > supply.floor_y: supply.pos.y = maxf(supply.floor_y, supply.pos.y - dt * 11); supply.g.position.y = supply.pos.y; supply.g.visible = true; if supply.pos.y == supply.floor_y: supply.g.get_node("chute").visible = false
	loot_t -= dt
	if loot_t < 0 and not tour:
		loot_t = .3
		if P.mode != "plane": upd_loot(); upd_rides()
		for l in loot: l.g.visible = l == supply or l.pos.distance_squared_to(cam.position) < (40000 if l.kind == "car" else 8100)
	gun_t -= dt
	if gun_t < 0:
		gun_t = .5; var m := 200.0; near_gun = null; var n := 0
		for x in P.slots: if x != null: n += 1
		if P.mode == "" and n < 2: for l in loot: if l.kind in ["gun", "chest"]: var d := Vector2(l.pos.x - P.pos.x, l.pos.z - P.pos.z).length() * (.6 if l.kind == "gun" else 1.0); if d < m: m = d; near_gun = l.pos + Vector3(0, 1.2, 0)
	hunt_t -= dt
	if hunt_t < 0 and not tour and not net.guest:   # someone nearby comes looking for the player now and then
		hunt_t = 9; hunt(P, grace); if net.on and net.mate: hunt(net.mate, net.mate.safe)
	gas.visible = not tour
func hunt(P: Person, grace: float) -> void:
	if P.up() and P.mode == "" and t > grace + 6:
		var n := 0
		for b in bots:
			var d := b.pos.distance_to(P.pos)
			if not (b.up() and b.lead == null and not b.friend(P) and b.mode == "" and b.tgt == null and d > 45 and d < (200 if n else 340) and n < 2): continue
			n += 1; b.rush = t + 25; var a := randf() * TAU; var r := 0.0 if W.halls.home(P.pos) and randf() < .5 else 18.0      # neither an entrance hall nor a roof is a hiding place
			b.go(P.pos.x + cos(a) * r, P.pos.z + sin(a) * r, P.pos.y if r == 0 else -1e9)

func upd_later() -> void:
	for e in later.duplicate(): if wall >= e[0]: later.erase(e); e[1].call()

func _process(d: float) -> void:
	if state == "load": menu.tick(); menu.load_q = move_toward(menu.load_q, menu.load_p, d * .5); return
	var dt := minf(.05, d); wall += dt; net.poll(d)
	if state == "play" or (state == "pause" and net.on): step(dt)      # two players: nobody stops the clock
	elif state == "lobby":
		for i in 2: if bots.size() < NB: add_bot()
		wait -= dt
		if wait <= 0 and not net.guest: fly()
	elif state in ["menu", "end"]: vm.visible = false; stage.update(dt)
	if state != "pause": fx.update(dt); flash.light_energy = damp(flash.light_energy, 0, 38, dt)
	city(); big_t -= dt; gas_v = damp(gas_v, 1.0 if state == "play" and P.mode == "" and Vector2(P.pos.x - zone.x, P.pos.z - zone.z).length() > zone.r else 0.0, 4, dt)
	var pl_ := state in ["play", "pause"]; grade.set_shader_parameter("hurt", clampf(P.hurt, 0, 1) if pl_ else 0.0); grade.set_shader_parameter("gas", gas_v if pl_ else 0.0); grade.set_shader_parameter("scope", 1.0 if pl_ and P.alive and P.mode == "" and Guns.GUNS[P.slot().k].has("scope") and vm.ads > .86 and P.ride.is_empty() else 0.0); grade.set_shader_parameter("blind", clampf((P.blind - t) / 2.2, 0, 1) if state == "play" and P.alive else 0.0); hud.update(dt); menu.tick()
	if state == "play" and d < .2 and not auto_run:   # keep it smooth: fewer pixels while frames are slow, more again when there is time to spare
		slow_ms = lerpf(d * 1000 if slow_ms == 0 else slow_ms, d * 1000, .04); slow_n += 1
		if slow_n > 50: slow_n = 0; var v := get_viewport(); v.scaling_3d_scale = clampf(v.scaling_3d_scale * (.88 if slow_ms > 24 else 1.08 if slow_ms < 13.5 else 1.0), .6, 1)

## the city around the camera
func city() -> void:
	if state == "lobby": return
	var air := state == "play" and P.mode != ""; var p := P.pos if state in ["play", "pause"] else eye0(); var h := cam.position.y - Ter.H(cam.position.x, cam.position.z)
	var lead := air or not P.ride.is_empty()
	W.also = [Vector2(net.mate.pos.x, net.mate.pos.z)] if net.host and net.mate and net.mate.live and net.mate.alive and net.mate.pos.y < 200 else []
	if not (air and (P.mode == "plane" or h > 390)): W.stream(p.x + (P.vel.x * 2 if lead else 0.0), p.z + (P.vel.z * 2 if lead else 0.0))
	W.grass.update(cam.position, h > 45); W.halls.update(cam.position, h > 45, get_process_delta_time()); W.near_models(cam.position, h > 70); weather.update(get_process_delta_time(), h > 70)
	W.sun.directional_shadow_max_distance = lerpf({"low": 120.0, "med": 220.0, "high": 420.0}[W.q], 1400, clampf((h - 60) / 250, 0, 1))
