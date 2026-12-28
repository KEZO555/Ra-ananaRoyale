class_name Gear
extends RefCounted
## What is thrown and carried besides weapons: smoke, flash, the scanner, the knife. Own simple models, made here.
const THROW := ["nade", "smoke", "flash"]
const BAG := {"nade": "nades", "smoke": "smokes", "flash": "flashes", "scan": "scans", "med": "meds", "plate": "plates"}
const SMOKE_R := 4.6
const SMOKE_T := 15.0
const SCAN_R := 130.0
var G: Game
var clouds := []          # {p, t: how long it has been burning}
var scan := 0.0           # time left of the player's scan
static var cache := {}

static func mat(c: Color, rough := .5, metal := .3, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal
	if glow > 0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	return m
static func cyl(r0: float, r1: float, h: float, n := 14) -> CylinderMesh: var c := CylinderMesh.new(); c.bottom_radius = r0; c.top_radius = r1; c.height = h; c.radial_segments = n; c.rings = 1; return c
static func cube(x: float, y: float, z: float) -> BoxMesh: var b := BoxMesh.new(); b.size = Vector3(x, y, z); return b
## [mesh, material, place, turn]
static func join(l: Array) -> ArrayMesh:
	var o := ArrayMesh.new()
	for e in l: var s := SurfaceTool.new(); s.append_from(e[0], 0, Transform3D(Basis.from_euler(e[3]) if e.size() > 3 else Basis(), e[2])); s.set_material(e[1]); s.commit(o)
	return o
static func mesh(k: String) -> Mesh:
	if cache.has(k): return cache[k]
	var o: Mesh; var dark := mat(Color(.09, .09, .1)); var steel := mat(Color(.55, .56, .58), .3, .85)
	match k:
		"smoke": o = join([[cyl(.05, .05, .16), mat(Color(.33, .37, .3), .6), Vector3(0, .08, 0)], [cyl(.051, .051, .03), mat(Color(.85, .85, .82), .6), Vector3(0, .1, 0)], [cyl(.03, .024, .04), dark, Vector3(0, .18, 0)], [cube(.014, .1, .02), steel, Vector3(.045, .15, 0), Vector3(0, 0, .25)]])
		"flash": o = join([[cyl(.042, .042, .15, 6), mat(Color(.2, .22, .25), .35, .7), Vector3(0, .075, 0)], [cyl(.044, .044, .022, 6), mat(Color(.9, .75, .2), .5), Vector3(0, .045, 0)], [cyl(.026, .022, .04), dark, Vector3(0, .17, 0)], [cube(.014, .1, .02), steel, Vector3(.04, .14, 0), Vector3(0, 0, .25)]])
		"scan": o = join([[cube(.26, .05, .18), dark, Vector3(0, .03, 0)], [cube(.2, .006, .12), mat(Color(.2, .85, .6), .3, 0, 1.6), Vector3(0, .058, 0)], [cyl(.008, .005, .22, 6), steel, Vector3(.1, .16, -.07)]])
		"knife":      # held like a weapon: the grip near the origin, the blade forward
			o = join([[cube(.026, .032, .12), dark, Vector3(.034, -.035, .09)], [cube(.05, .014, .012), steel, Vector3(.034, -.035, .024)], [cube(.006, .034, .2), steel, Vector3(.034, -.033, -.08)], [cube(.006, .024, .045), steel, Vector3(.034, -.028, -.2), Vector3(.22, 0, 0)]])
		_: o = load("res://models/p_%s.res" % k)
	cache[k] = o; return o

func clear() -> void: clouds.clear(); scan = 0

## smoke rises, and hides
func update(dt: float) -> void:
	scan = maxf(0, scan - dt)
	for c in clouds.duplicate():
		c.t += dt; c.puff -= dt
		if c.t > SMOKE_T: clouds.erase(c); continue
		if c.puff < 0 and c.t < SMOKE_T - 3.5:
			var first: bool = c.t < 1.2; c.puff = .03 if first else .1; var a := randf() * TAU; var r := SMOKE_R * sqrt(randf()) * .75; var g := .5 + randf() * .14
			if c.p.distance_to(G.cam.global_position) < 260: G.fx.part(c.p + Vector3(cos(a) * r * (.2 if first else 1.0), .5 + randf() * 2.6, sin(a) * r * (.2 if first else 1.0)), Vector3(cos(a), .15, sin(a)) * (3.0 if first else .25), 4.6, 3.6, 2.4, Color(g, g, g * 1.02, 1.0), -.02, 1.6)
## how much of the way between two places lies in smoke, in metres
func smoke(a: Vector3, b: Vector3) -> float:
	var s := 0.0
	for c in clouds:
		if c.t < .7 or c.t > SMOKE_T - 1.5: continue
		var d := b - a; var l := d.length()
		if l < .01: continue
		d /= l; var o: Vector3 = c.p + Vector3(0, 1.2, 0) - a; var u := clampf(o.dot(d), 0, l); var q := (o - d * u).length()
		if q < SMOKE_R: var h := sqrt(SMOKE_R * SMOKE_R - q * q); s += maxf(0, minf(l, o.dot(d) + h) - maxf(0, o.dot(d) - h))
	return s
func hidden(a: Vector3, b: Vector3) -> bool: return not clouds.is_empty() and smoke(a, b) > 1.6

func burst_smoke(p: Vector3) -> void: clouds.append({p = p, t = 0.0, puff = 0.0}); G.sfx.at("hiss", p, 0, 90)
func burst_flash(p: Vector3, by: Person) -> void:
	G.fx.part(p, Vector3.ZERO, .12, 5, 3, Color(8, 8, 7, 1), 0, 1); G.sfx.at("bang", p, 2, 260)
	for a: Person in G.all:
		if not a.alive or a.mode != "" or (by != a and by.friend(a)): continue
		var e := a.eye(); var d := e.distance_to(p)
		if d > 20 or not G.W.los(p + Vector3(0, .25, 0), e): continue
		var f := Vector3(-sin(a.yaw), 0, -cos(a.yaw)); var v := p - e; v.y = 0; var k := (1.0 if d < 3 or f.dot(v.normalized()) > .2 else .35) * clampf(1.25 - d / 20, 0, 1)
		if a is Puppet: continue      # its own computer knows
		a.blind = maxf(a.blind, G.t + 4.2 * k)
		if by == G.P and not a.is_p and k > .3: G.P.hm_c = Color.WHITE; G.P.hm_t = .28
