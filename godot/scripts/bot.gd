class_name Bot
extends Person
## One opponent: walks the streets, looks for people, fights, keeps inside the circle.
const NAMES := "אורי,נועם,איתי,עומר,יונתן,דניאל,גיא,רועי,שיר,מאיה,טל,עדי,ליאור,נטע,אלון,בר,ים,שחר,עידו,יובל,רוני,אסף,דור,הדר,גל,ניר,תום,אביב,סתיו,לירן,אמיר,יעל,רון,מיכל,איתמר,תמר,עמית,הילה,יואב,שני,אריאל,קרן,בן,מור,אייל,ענת,דני,רותם,נדב,לי,גלעד,אורן,דנה,שקד,ארז,חן,עופר,נגה,ליאם,צליל,אגם,אדם,איה,איילת,אלה,אריק,גפן,דרור,הראל,זהר,זיו,חגי,טליה,יאיר,יהלי,יעלה,ירדן,כרמל,לביא,ליה,מאור,מיקה,מתן,נגב,נורית,נווה,סהר,סיון,עלמה,עמרי,עפרי,פלג,צור,קשת,רביב,רז,רימון,שגיא,שירה,תבור"
static var names := NAMES.split(",")
var G: Game
var s := Soldier.new()
var k := "rifle"
var gun: Dictionary
var ammo := 0
var path := PackedVector3Array()
var pi_ := 0            # next point of the path
var off := 0.0
var t0 := 0             # points before this one and from t1 on lead through a door
var t1 := 0
var think := 0.0
var cool := 0.0
var burst := 0
var strafe := 1.0
var st := 0.0
var stuck := 0.0
var jam := 0
var last := Vector3()
var skill := 1.0
var zone := 0.0
var acc := 0.0
var vis := false
var wait := 1.0
var rush := 0.0
var rl := 0.0
var ft := 0.0
var trod := -9.0
var bump := -9.0
var gone := 0.0

func _init(g: Game, i: int) -> void:
	G = g; name = names[i % names.size()]; G.add_child(s); s.setup(i); yaw = randf() * 6; armor = 50.0 if randf() < 0.5 else 0.0; think = randf() * .3; skill = .65 + randf() * .6
	k = ["pistol", "smg", "rifle", "smg", "rifle", "shotgun", "lmg", "dmr"][randi() % 8]; gun = Guns.GUNS[k]; ammo = gun.mag; s.arm(k)

func drop(x: float, z: float, y: float) -> void: pos = Vector3(x, y, z); mode = "drop"
## y: how high the place is, when it is not on the ground
func go(x: float, z: float, y := -1e9) -> void:
	var H := G.W.halls; var gr := Ter.H(x, z); var to := Vector3(x, maxf(y, gr), z); var a := H.home(pos); var b := H.home(to); pi_ = 0; off = (randf() - .5) * 5; t0 = 0
	var top := b != null and b.st != null and to.y - gr > 1
	if a and a == b:
		path = PackedVector3Array()
		if not top: path = a.down(pos)
		elif not a.over(pos): path = a.climb(pos); path.append_array(a.past(to))
		path.append(to); t0 = path.size(); t1 = t0; return
	var p := G.W.path(G.W.nearest(pos.x, pos.z), G.W.nearest(x, z)); path = PackedVector3Array()
	if a: var o := a.way(); o.reverse(); path = a.down(pos); path.append_array(o); t0 = path.size()
	path.append_array(p); t1 = path.size()
	if b:
		path.append_array(b.way())
		if top: path.append_array(b.up()); path.append_array(b.past(to))
		path.append(to)
## somewhere to look around: now and then an entrance hall whose door can be reached from the street
func wander(x: float, z: float) -> void:
	if randf() < .35:
		var l := G.W.halls.around(x, z, 20)
		if l.size():
			var h: Halls.Hall = l.pick_random(); var d := h.way()[0]; var n := G.W.nodes[G.W.nearest(d.x, d.z)]
			if n.distance_to(d) < 40 and G.W.los(n + Vector3(0, .7, 0), d + Vector3(0, .7, 0)): 
				if h.st and randf() < .35: var r := h.post(); go(r.x, r.y, Ter.H(r.x, r.y) + h.H); wait = 12 + randf() * 25; return      # keeps watch from the roof
				var q := h.spot(); go(q.x, q.y); return
	go(x, z)
func place() -> void: s.position = pos; s.rotation.y = yaw

func update(dt: float) -> void:
	var W := G.W; var D := pos.distance_to(G.cam.global_position); var far := D > 250
	if far and alive:   # ten times a second is enough
		acc += dt
		if acc < .1: return
		dt = minf(.15, acc); acc = 0
	if not alive:
		if s.visible: s.pose(dt, 0)
		gone -= dt
		if gone < 0: s.visible = false
		return
	if mode == "drop":
		var g := W.ph.ground(pos.x, pos.z, pos.y, 1); pos.y -= dt * (30.0 if pos.y - g > 70 else 6.5); s.chute.visible = pos.y - g < 72 and pos.y > g + .5
		if pos.y <= g: pos.y = g; mode = ""; s.chute.visible = false
		place(); s.visible = D < 520
		if D < 260: s.pose(dt, 0, 0, false, false, 0, true, 0, D)
		return
	think -= dt
	if think < 0: think = .22 + randf() * .16; sense()
	var mx := 0.0; var mz := 0.0; var sp := 0.0; var aim := false; var T := tgt
	if T and T.alive:
		var e := T.eye(); var me := eye(); var dx := e.x - me.x; var dz := e.z - me.z; var d := maxf(.01, sqrt(dx * dx + dz * dz)); var ty := atan2(-dx, -dz); yaw += clampf(turn(yaw, ty), -dt * 5.5, dt * 5.5); pitch = Soldier.damp(pitch, atan2(e.y - .25 - me.y, d), 9, dt); aim = true; st -= dt
		if st < 0: st = .5 + randf() * 1.3; strafe = [-1.0, 1.0, 0.0][randi() % 3]; crouch = d > 18 and randf() < .35
		var ideal := 9.0 if k == "shotgun" else 70.0 if k == "sniper" else 45.0 if k == "dmr" else 24.0; var f := .8 if d > ideal * 1.5 else -.6 if d < ideal * .5 else 0.0; var c := dx / d; var z := dz / d; mx = c * f - z * strafe * .8; mz = z * f + c * strafe * .8; sp = 1.3 if crouch else 2.6
		if vis:
			react -= dt
			if react < 0 and absf(turn(yaw, ty)) < .2: shoot(dt, T, d)
		elif G.t - seen > 2.5: tgt = null; go(T.pos.x, T.pos.z, T.pos.y)
	else:
		crouch = false; var z := G.zone; var dc := Vector2(pos.x - z.x, pos.z - z.z).length(); var dn := Vector2(pos.x - z.nx, pos.z - z.nz).length(); var out: bool = dc > z.r - 6; var nout: bool = dn > z.nr * .85; var zi: float = z.i + (.5 if out else 0.0)
		if (out or nout) and zone != zi: zone = zi; var a := randf() * TAU; var q: float = z.nr * .6 * sqrt(randf()); go(z.nx + cos(a) * q, z.nz + sin(a) * q)
		elif pi_ >= path.size():
			wait -= dt
			if wait < 0: wait = randf() * 5; var a := randf() * TAU; var q: float = minf(z.nr * .8, 130) * sqrt(randf()); var n: bool = z.nr > 90; wander((pos.x if n else z.nx) + cos(a) * q, (pos.z if n else z.nz) + sin(a) * q)
		if pi_ < path.size():
			var n := path[pi_]; var tx := n.x; var tz := n.z
			var door := pi_ < t0 or pi_ >= t1
			if pi_ + 1 < path.size() and not door: var nx := path[pi_ + 1]; var L := maxf(.01, Vector2(nx.x - n.x, nx.z - n.z).length()); tx -= (nx.z - n.z) / L * off; tz += (nx.x - n.x) / L * off
			var dx := tx - pos.x; var dz := tz - pos.z; var d := sqrt(dx * dx + dz * dz)
			if d < (.45 if door else 2.2): pi_ += 1
			else: mx = dx / d; mz = dz / d; sp = 3.0 if door else 6.6 if out or (nout and z.r < 600) or G.t < rush else 4.6; yaw += clampf(turn(yaw, atan2(-dx, -dz)), -dt * 5, dt * 5)
		pitch = Soldier.damp(pitch, 0, 5, dt)
		if ammo < gun.mag and rl <= 0: rl = gun.rel
	if rl > 0:
		rl -= dt
		if rl <= 0: rl = 0; ammo = gun.mag
	vel.x = Soldier.damp(vel.x, mx * sp, 8, dt); vel.z = Soldier.damp(vel.z, mz * sp, 8, dt); pos.x += vel.x * dt; pos.z += vel.z * dt
	for o: Person in G.all:
		var ax := pos.x - o.pos.x
		if ax > .8 or ax < -.8 or o == self or not o.alive or o.mode != "": continue
		var az := pos.z - o.pos.z; var q := ax * ax + az * az
		if q < .6 and absf(pos.y - o.pos.y) < 1.6:
			var l := sqrt(q)
			if l < .01: pos.x += randf() - .5; pos.z += randf() - .5
			else: var f := (.775 - l) / l * .5; pos.x += ax * f; pos.z += az * f
	pos = W.ph.resolve(pos, .36, 1.75); var g := W.ph.ground(pos.x, pos.z, pos.y)
	if pos.y > g + .05: vel.y -= 17 * dt; pos.y = maxf(g, pos.y + vel.y * dt)
	else: pos.y = Soldier.damp(pos.y, g, 18, dt); vel.y = 0
	var v := Vector2(vel.x, vel.z).length()
	if not far:   # footsteps the player can hear
		ft += v * dt
		if ft > 2.1:
			ft = 0; var d := pos.distance_to(G.P.pos)
			if not crouch and v > 1.5 and d < 34: trod = G.t; if d < 30: G.sfx.at("step%d" % (randi() % 4), pos, (2.0 if v > 5 else -3.0), 34)
	stuck += dt
	if stuck > 1.1:
		if sp > 2.9 and pos.distance_to(last) < .7:
			jam += 1
			if jam > 4 and D > 45: pos = W.nodes[W.nearest(pos.x, pos.z)]; path = PackedVector3Array(); pi_ = 0; zone = -1; jam = 0
			if not (pi_ < t0 or pi_ >= t1): off = (randf() - .5) * 7
			pos.x += (randf() - .5) * .8; pos.z += (randf() - .5) * .8
			if path.size() - pi_ > 1 and pi_ >= t0 and pi_ < t1 and randf() < .5: pi_ += 1
		elif sp > 2.9: jam = 0
		last = pos; stuck = 0
	place(); s.visible = D < 520
	if D < 200 and (D < 12 or G.cam.is_position_in_frustum(pos + Vector3(0, 1, 0)) or G.cam.is_position_in_frustum(pos + Vector3(0, 1, 0) + G.cam.global_basis.x * (-2.0 if (pos - G.cam.position).dot(G.cam.global_basis.x) > 0 else 2.0))): s.pose(dt, v, turn(yaw, atan2(-vel.x, -vel.z)), crouch, aim, pitch, false, 1 - rl / gun.rel if rl > 0 else 0.0, D)

func sense() -> void:
	var me := eye()
	if tgt and tgt.alive:
		var e := tgt.eye()
		if e.distance_to(me) < 110 and G.W.los(me, e): vis = true; seen = G.t; return
		vis = false
	var z0: bool = G.zone.i == 0; var b: Person = null; var m := 120.0 if k == "sniper" else 95.0 if k == "dmr" else 72.0; var near := 30.0 if z0 else 48.0
	for o: Person in G.all:
		if o == self or not o.alive or o.mode != "": continue
		var dx := o.pos.x - me.x; var dz := o.pos.z - me.z; var d := sqrt(dx * dx + dz * dz)
		if d > m or (not o.is_p and d > near) or (o.is_p and G.t < G.grace): continue
		if absf(turn(yaw, atan2(-dx, -dz))) > 1.25 and d > 7 and G.t - o.loud >= 1.2 and by != o: continue
		if G.W.los(me, o.eye()): m = d; b = o
	if b:
		if b != tgt: react = (.35 + randf() * .5 + m * .006) / skill
		tgt = b; vis = true; seen = G.t
	elif not tgt or not tgt.alive: tgt = null

func shoot(dt: float, T: Person, d: float) -> void:
	cool -= dt
	if cool > 0 or rl > 0: return
	if ammo <= 0: rl = gun.rel; return
	ammo -= 1; loud = G.t; s.kick = 1; burst += 1; cool = 60 / gun.rpm * (1.0 if gun.auto else 1.5)
	if burst > 4 + randf() * 5: burst = 0; cool += .35 + randf() * .7
	var me := eye(); var e := T.eye(); var dr := Vector3(e.x - me.x, e.y - .3 - me.y, e.z - me.z).normalized(); var mz := me + dr * .8 - Vector3(0, .12, 0); var mv := Vector2(T.vel.x, T.vel.z).length()
	var p := (.5 - d / 190) * skill * (.5 if mv > 5 else .72 if mv > 2 else 1.0) * (.85 if T.crouch else 1.0)
	if k == "sniper": p = .42
	if k == "shotgun": p *= 1.5 if d < 14 else .25
	var hit := randf() < clampf(p, .04, .8); var end := e if hit else e + Vector3((randf() - .5) * 2.6, (randf() - .3) * 1.7, (randf() - .5) * 2.6); var q := (end - mz).normalized()
	if G.cam.global_position.distance_to(mz) < 260:
		G.fx.muzzle(mz); G.sfx.at("shot_" + k, mz, 0, 320); var h := G.W.ray(mz, q, d + 1 if hit else 200.0); var to: Vector3 = h.position if h else mz + q * (d if hit else 180.0)
		if randf() < .7: G.fx.tracer(mz, to)
		if h and not hit: G.fx.impact(to, h.normal)
		if T == G.P and not hit: G.sfx.play("whiz", -6)
	if hit: G.damage(T, (55 * clampf(1.4 - d / 16, .1, 1) if k == "shotgun" else gun.dmg) * (.5 * G.diff if T == G.P else .15) * (1.5 if randf() < .1 else 1.0), self)

func die(front: bool) -> void: s.die(front); s.chute.visible = false; gone = 14; tgt = null
