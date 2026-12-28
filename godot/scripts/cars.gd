class_name Cars
extends RefCounted
## Cars one can drive. Parked ones are things on the ground like the scooters (Game.Loot, kind "car") with a solid shape around them.
## The player sees the car from behind; friends nearby get in too. It keeps out part of the bullets, until it blows up.
const HP := 700.0
const TOP := 27.0
const PAINT := [Color(.72, .73, .74), Color(.86, .86, .84), Color(.11, .12, .14), Color(.33, .36, .4), Color(.42, .09, .08), Color(.1, .2, .38), Color(.5, .47, .4)]
const TALL := [1.42, 1.64, 1.84]
var G: Game

func dress(l: Game.Loot, m: Node3D) -> void:
	l.hp = HP; var c: Color = PAINT[l.n % PAINT.size()]; var e := MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = load("res://models/car%d.res" % (l.n % 3)); mm.instance_count = 1; mm.set_instance_transform(0, Transform3D()); mm.set_instance_custom_data(0, Color(sqrt(c.r), sqrt(c.g), sqrt(c.b))); e.multimesh = mm; m.add_child(e); World.whiten(e)
	var b := StaticBody3D.new(); b.collision_mask = 0; var s := CollisionShape3D.new(); var x := BoxShape3D.new(); var h: float = TALL[l.n % 3]; x.size = Vector3(1.75, h - .2, 4.3); s.shape = x; s.position.y = .2 + (h - .2) / 2; b.add_child(s); b.set_meta("car", l); m.add_child(b); l.body = b; stand(l)
func stand(l: Game.Loot) -> void:
	var f := Vector2(-sin(l.yaw), -cos(l.yaw)); var r := Vector2(-f.y, f.x); var p := Vector2(l.pos.x, l.pos.z); var o := PackedFloat32Array([4, 0, TALL[l.n % 3], 0])
	for q in [f * 2.1 + r * .85, f * 2.1 - r * .85, f * -2.1 - r * .85, f * -2.1 + r * .85]: o.append(p.x + q.x); o.append(p.y + q.y)
	l.solid = G.W.ph.add_list(o); l.body.collision_layer = 1
func lift(l: Game.Loot) -> void: G.W.ph.remove_list(l.solid); l.solid = []; l.body.collision_layer = 0

## room for a car at a point of a street, beside the kerb or where there is any
func park(i: int, n: int) -> Game.Loot:
	var W := G.W; var a := W.nodes[i]; var b := W.nodes[W.links.get(i, i)]; var l := Vector2(b.x - a.x, b.z - a.z).length()
	if l < .5: return null
	var u := Vector3(b.x - a.x, 0, b.z - a.z) / l
	for o in [3.0, -3.0, 2.3, -2.3, 3.8, -3.8]:
		var p := Vector3(a.x - u.z * o, 0, a.z + u.x * o); p.y = W.ph.ground(p.x, p.z, Ter.H(p.x, p.z) + .3, .2); var free := true
		for s in [1.4, 0.0, -1.4]:
			var q: Vector3 = p + u * s
			if not W.free_at(q.x, q.z, 1.1): free = false; break
			W.ph.resolve(q, 1.05, 1.4, .25)
			if W.ph.hit: free = false; break
		if free: return G.add_loot("car", p, {yaw = atan2(-u.x, -u.z) + (PI if o > 0 else 0.0), n = n})
	return null

func enter() -> void:
	var i := 0
	for b in G.bots:
		if b.up() and not b is Puppet and b.friend(G.P) and b.mode == "" and b.pos.distance_to(G.P.pos) < 18 and not b.stay: b.board(true)
func leave(yaw: float) -> void:
	var i := 0
	for b in G.bots:
		if b.mode != "car" or b is Puppet: continue
		b.board(false); var s := [Vector3(-1.5, 0, -.6), Vector3(1.5, 0, .9), Vector3(-1.5, 0, .9)][i % 3] as Vector3; var p := G.W.ph.resolve(G.P.pos + Basis(Vector3.UP, yaw) * s, .36, 1.75); p.y = G.W.ph.ground(p.x, p.z, G.P.pos.y, .8); b.pos = p; b.fol = 1.5; b.place(); i += 1

func drive(dt: float, f: float, r: float) -> void:
	var P := G.P; var W := G.W; var R := P.ride; var l: Game.Loot = R.l; var v: float = R.v; var hand: bool = G.keys.get(KEY_SPACE, false); var ac := 0.0
	if f > 0: ac = 20.0 if v < 0 else 10.5 * (1 - v / TOP) + .6
	elif f < 0: ac = -19.0 if v > 0 else -6.0
	v += ac * dt
	if hand: v -= signf(v) * minf(absf(v), 13 * dt)
	elif f == 0: v *= exp(-.35 * dt)
	v = clampf(v, -8, TOP); R.steer = Game.damp(R.steer, r, 7, dt); var w: float = -R.steer * clampf(absf(v) / 5, 0, 1) * (1.75 if hand else 1.45) / (1 + absf(v) * .045) * signf(v) * dt; R.yaw += w; P.yaw += w; R.lean = Game.damp(R.lean, R.steer * clampf(absf(v) / 16, 0, 1) * -.05, 6, dt)
	R.still = 0.0 if G.look_t > 0 else R.still + dt
	if R.still > 1.2 and absf(v) > 3: P.yaw += Person.turn(P.yaw, R.yaw if v > 0 else P.yaw) * (1 - exp(-2.2 * dt)); P.pitch = Game.damp(P.pitch, -.14, 2, dt)
	var d := Vector3(-sin(R.yaw), 0, -cos(R.yaw)); var side := Vector3(-d.z, 0, d.x); var o := P.pos; P.pos += d * v * dt; var push := []
	for s in [1.3, -1.3]: var q: Vector3 = P.pos + d * s; q.y = maxf(P.pos.y, Ter.H(q.x, q.z)); var e := W.ph.resolve(q, .92, 1.4, .4) - q; e.y = 0; push.append(e)
	var a: Vector3 = push[0]; var b: Vector3 = push[1]; var m := a if a.length() > b.length() else b
	if m.length() > 1e-4:
		P.pos += m; R.yaw -= clampf((a - b).dot(side) / 2.6 * .7, -.06, .06); var go := (P.pos - o).dot(d); var want := v * dt
		if absf(want) > 1e-4 and go / want < .8:
			var k := clampf(go / want, 0, 1); var lost := absf(v) * (1 - k)
			if lost > 6 and G.t - R.bang > .4: R.bang = G.t; P.shake += minf(1.2, lost * .06); G.sfx.play("land", 4, .8); G.sfx.play("boom", -16, 1.8); l.hp -= lost * 7; if lost > 17: G.damage(P, (lost - 15) * 2.5, null)
			v *= k * .7
	P.pos.x = clampf(P.pos.x, W.lim.x0, W.lim.x1); P.pos.z = clampf(P.pos.z, W.lim.z0, W.lim.z1)
	var g := W.ph.ground(P.pos.x, P.pos.z, P.pos.y, .5)
	if P.pos.y > g + .08: P.vel.y -= 17 * dt; P.pos.y = maxf(g, P.pos.y + P.vel.y * dt)
	else: P.pos.y = maxf(Game.damp(P.pos.y, g, 18, dt), g - .3); P.vel.y = 0
	P.on = true; P.vel.x = d.x * v; P.vel.z = d.z * v; var s := Ter.slope(P.pos.x, P.pos.z); l.g.transform = Transform3D(Basis(Quaternion(Vector3.UP, Vector3(-s.x, 1, -s.y).normalized())) * Basis(Vector3.UP, R.yaw) * Basis(Vector3.BACK, R.lean), P.pos); l.pos = P.pos; l.yaw = R.yaw
	if absf(v) > 4:      # whoever stands in the way
		for x in G.bots:
			if not x.alive or x.mode != "" or G.t - x.bump < .8: continue
			var q := x.pos - P.pos
			if absf(q.y) > 1.6 or absf(q.dot(side)) > 1.25 or absf(q.dot(d)) > 2.6: continue
			x.bump = G.t
			if x.friend(P): x.pos += side * signf(q.dot(side)) * 1.2; continue
			var n := absf(v) * 8; G.hud.number(x.eye(), n); G.dmg += minf(n, x.hp + x.armor); G.damage(x, n, P); x.vel = d * v * .8; P.shake += .4; G.sfx.play("land", 3); v *= .88
	R.v = v; G.sfx.ride(absf(v), true); R.smoke -= dt
	if l.hp < HP * .4 and R.smoke < 0: R.smoke = .07; var q := l.hp / HP; G.fx.part(P.pos + d * 1.7 + Vector3(0, 1, 0), Vector3(Fx.r(), 1.6, Fx.r()) + d * v * .3, 1.5, .35, 1.6, Color(.12, .11, .1, .5 if q > .2 else .75), -.4, 1.5)
	if l.hp <= 0: blow(l, P.by)

## behind the car, never inside a wall
func look(dt: float, R := G.P.ride) -> void:
	var P := G.P; var c: Vector3 = P.pos + Vector3(0, TALL[R.l.n % 3] + .55, 0); var b := Basis.from_euler(Vector3(P.pitch, P.yaw, 0)); var d := (b * Vector3(0, .16, 1)).normalized(); var h := G.W.ray(c, d, 7.0); var far: float = (h.t - .3) if h else 6.6; R.cam = far if far < R.cam else Game.damp(R.cam, far, 4, dt); G.cam.position = c + d * R.cam; G.cam.rotation = Vector3(P.pitch, P.yaw, 0)
	var k := minf(1.2, P.shake) * .02; G.cam.rotation += Vector3(sin(G.t * 47), cos(G.t * 61), 0) * k

func hurt(l: Game.Loot, d: float, by: Person) -> void:
	if l.hp <= 0: return
	l.hp -= d
	if l.hp <= 0 and (G.P.ride.is_empty() or G.P.ride.l != l): blow(l, by)
func blow(l: Game.Loot, by: Person) -> void:
	l.hp = -1; var p := l.pos + Vector3(0, .5, 0); var in_: bool = not G.P.ride.is_empty() and G.P.ride.l == l
	G.net.send("blow", [l.vid])
	if in_: G.dismount(); G.damage(G.P, 70, by if by != G.P else null)
	if G.loot.has(l): G.take_loot(l)
	G.explode({m = Node3D.new(), p = p, by = by, d = 150.0, shell = false, k = "nade"})
	for i in 26: G.fx.part(p + Vector3(Fx.r() * 2, 0, Fx.r() * 2), Vector3(Fx.r(), 2 + randf() * 2, Fx.r()), 3 + randf() * 3, 1, 2.6, Color(.05, .045, .04, .55), -.5, 1.2)
