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
var lead: Person         # whom this one follows
var help_to: Person      # a wounded friend to go to
var num := 0             # place in G.bots
var aim_ := false
var idx := 0             # which of the followers
var stay := false        # told to wait here
var goal_ := Vector3(1e9, 0, 0)      # where chase() is going, and since when
var goal_t := -99.0
var lost := 0            # tries from the same spot without getting on
var try_at := Vector3(1e9, 0, 0)
var fol := 0.0           # when to look again where the leader is
var at_ := Vector3()     # where the opponent was last seen
var cov := Vector3()     # a place behind something
var cov_t := -9.0        # until when it is used
var cov_n := 0.0         # not before this again
var heal := -2.0        # above -1: a bandage is being put on
var meds := 1
var nades := 1
var smokes := 0
var flashes := 0
var thr := 0.0           # not before this another throw
var cut_ := 0.0          # the knife

func _init(g: Game, i: int) -> void:
	G = g; num = i; name = names[i % names.size()]; G.add_child(s); s.setup(i); yaw = randf() * 6; armor = 50.0 if randf() < 0.5 else 0.0; think = randf() * .3; skill = .65 + randf() * .6
	k = ["pistol", "smg", "rifle", "smg", "rifle", "shotgun", "lmg", "dmr"][randi() % 8]; gun = Guns.GUNS[k]; ammo = gun.mag; s.arm(k); meds = randi() % 3; nades = randi() % 3; smokes = randi() % 2; flashes = randi() % 2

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
func flat(q: Vector3) -> float: return Vector2(q.x - pos.x, q.z - pos.z).length()
## straight there when nothing is in the way, else along the streets
func direct(a: Vector3, q: Vector3) -> bool: return absf(q.y - a.y) < 2.2 and Vector2(q.x - a.x, q.z - a.z).length() < 40 and G.W.los(a + Vector3(0, .6, 0), q + Vector3(0, .6, 0)) and G.W.los(a + Vector3(0, 1.4, 0), q + Vector3(0, 1.4, 0))
## after somebody who moves. A way that still leads there is walked to its end: a new one every second starts at the nearest corner, behind, and one runs to and fro
func chase(q: Vector3, every: float) -> void:
	if fol > 0: return
	fol = every
	if pi_ < path.size() and goal_.distance_to(q) < 8 and G.t - goal_t < 9 and not direct(pos, q): return
	goal_ = q; goal_t = G.t; lost = lost + 1 if pos.distance_to(try_at) < 1.5 else 0; try_at = pos
	if lost > 4 and G.trail.size() > 9 and friend(G.P):      # no way at all: beside the player again, but never before their eyes
		var c: Vector3 = G.trail[-9]
		if not G.cam.is_position_in_frustum(c + Vector3(0, 1, 0)) and not G.cam.is_position_in_frustum(pos + Vector3(0, 1, 0)): pos = c; vel = Vector3.ZERO; path = PackedVector3Array(); pi_ = 0; lost = 0; return
	if direct(pos, q) or G.W.halls.home(q) or G.W.halls.home(pos): near_go(q); return
	if friend(G.P) and crumbs(pos, PackedVector3Array()): return
	near_go(q)
	if path.is_empty(): return
	if direct(path[-1], q): path.append(q)
	elif friend(G.P): crumbs(path[-1], path)
## the streets end at the gardens: from there on in the footsteps of the player, beginning with the last one seen from a
func crumbs(a: Vector3, before: PackedVector3Array) -> bool:
	var T: PackedVector3Array = G.trail; var i := T.size() - 1
	while i >= 0:
		if direct(a, T[i]):
			var k := before.size(); path = before.duplicate(); path.append_array(T.slice(i))
			if k == 0: pi_ = 0; t0 = path.size(); t1 = t0; off = 0
			return true
		i -= 3
	return false
func near_go(q: Vector3) -> void:
	if direct(pos, q): path = PackedVector3Array([q]); pi_ = 0; t0 = 1; t1 = 1; off = 0
	else: go(q.x, q.z, q.y)

## a place a few steps away that cannot be seen from there
func hide_from(e: Vector3) -> bool:
	cov_n = G.t + 5; var b := 1e9; var W := G.W; var a0 := randf() * TAU
	for i in 14:
		var a := a0 + i * TAU / 14; var r := 3.0 + (i * 5 % 7) * 1.1; var x := pos.x + cos(a) * r; var z := pos.z + sin(a) * r
		if not W.open_at(x, z, .45): continue
		var y := W.ph.ground(x, z, pos.y)
		if absf(y - pos.y) > 1.2: continue
		var q := Vector3(x, y, z); var c := r + maxf(0, 8 - q.distance_to(e))
		if c > b or W.los(q + Vector3(0, 1, 0), e) or not W.los(pos + Vector3(0, .6, 0), q + Vector3(0, .6, 0)): continue
		b = c; cov = q
	if b > 1e8: return false
	cov_t = G.t + 7; return true

func throw_at(q: Vector3, kind: String) -> void:
	var o := eye(); var d := q - o; var r := maxf(3, Vector2(d.x, d.z).length() * .86); var g := 15.0; var v := sqrt(g * r * r / maxf(1.0, r - d.y)); var u := Vector3(d.x, 0, d.z).normalized()
	G.lob(kind, o + u * .4, (u + Vector3.UP) * v * .7071, 2.6 if kind == "nade" else 1.7, self); thr = G.t + 7 + randf() * 6; s.kick = 1; G.sfx.at("throw", pos, -4, 40)

func board(v: bool) -> void:      # the leader's car
	mode = "car" if v else ""; s.visible = not v; tgt = null; path = PackedVector3Array(); pi_ = 0; vel = Vector3.ZERO

func update(dt: float) -> void:
	var W := G.W; var D := pos.distance_to(G.cam.global_position); var far := D > 250 and not G.net.close_to(pos, 250)
	if far and alive:   # ten times a second is enough
		acc += dt
		if acc < .1: return
		dt = minf(.15, acc); acc = 0
	if not alive:
		if s.visible: s.pose(dt, 0)
		gone -= dt
		if gone < 0: s.visible = false
		return
	if mode == "car": pos = G.P.pos; s.visible = false; return
	if not zip.is_empty():      # after the player along the cable, both arms up
		if down or Zips.slide(self, dt): zip = {}; vel = Vector3.ZERO; fol = .5; path = PackedVector3Array(); pi_ = 0
		yaw = atan2(-vel.x, -vel.z) if vel.length() > 1 else yaw; place(); s.visible = D < 520; s.pose(dt, 0, 0, false, false, 0, true, 0, D); return
	if mode == "plane":      # sits in the plane with the player, jumps right after
		pos = G.P.pos; s.visible = false
		if G.P.mode == "plane": return
		var a := idx * 2.1 + .8; mode = "drop"; pos = G.P.pos + Vector3(cos(a) * 14, -4 - idx * 3, sin(a) * 14)
	if mode == "drop":
		var g := W.ph.ground(pos.x, pos.z, pos.y, 1); var fast := pos.y - g > 70
		if lead == G.P and G.P.mode in ["fall", "chute"]:      # stays close to the player in the air
			var a := idx * 2.1 + .8; var to := G.P.pos + Vector3(cos(a), 0, sin(a)) * 9; var v := Vector2(to.x - pos.x, to.z - pos.z).limit_length((40.0 if fast else 14.0) * dt); pos.x += v.x; pos.z += v.y; yaw = G.P.yaw
			pos.y = move_toward(pos.y, to.y - idx * 2, 60 * dt) if G.P.mode == "fall" else pos.y - 6.5 * dt
		else: pos.y -= dt * (30.0 if fast else 6.5)
		s.chute.visible = pos.y - g < 72 and pos.y > g + .5
		if pos.y <= g: pos.y = g; mode = ""; s.chute.visible = false; vel = Vector3.ZERO
		place(); s.visible = D < 520
		if D < 260: s.pose(dt, 0, 0, false, false, 0, true, 0, D)
		return
	s.low = down
	if down:      # crawls nowhere, waits for help
		vel = Vector3.ZERO; tgt = null; pos.y = Soldier.damp(pos.y, W.ph.ground(pos.x, pos.z, pos.y), 18, dt); place(); s.visible = D < 520
		if D < 200: s.pose(dt, 0, 0, true, false, 0, false, 0, D)
		return
	if lead and not lead.alive:      # the next one leads
		lead = null
		for o: Person in G.all: if o != self and o.alive and friend(o) and (o is Bot and o.lead == null or o.is_p): lead = o; break
	think -= dt
	if think < 0: think = .22 + randf() * .16; sense()
	var mx := 0.0; var mz := 0.0; var sp := 0.0; var aim := false; var T := tgt; var dazed := G.t < blind; cut_ -= dt; heal -= dt
	var hurt := G.t - last_hit < 1.2; var mate := lead != null and lead.is_p
	if cov_t > G.t and not dazed:      # to the cover, and behind it: reload, bandage
		var dx := cov.x - pos.x; var dz := cov.z - pos.z; var d := sqrt(dx * dx + dz * dz)
		if d > .45: mx = dx / d; mz = dz / d; sp = 6.2; crouch = false; yaw += clampf(turn(yaw, atan2(-dx, -dz)), -dt * 8, dt * 8)
		else:
			crouch = true; var v := at_ - pos; yaw += clampf(turn(yaw, atan2(-v.x, -v.z)), -dt * 5, dt * 5); aim = T != null
			if ammo < gun.mag * .6 and rl <= 0: rl = gun.rel
			if hp < 65 and meds > 0 and heal < -1: heal = 2.6
			if heal > -1 and heal <= 0: meds -= 1; hp = minf(100, hp + 60); heal = -2
			if rl <= 0 and heal < -1 and (hp > 60 or meds <= 0) and cov_t - G.t < 5: cov_t = -9; if T: near_go(at_)
			if vis and T and T.up(): var e := T.eye(); shoot(dt, T, eye().distance_to(e))
	elif dazed: sp = 1.5; mx = sin(G.t * 3 + off); mz = cos(G.t * 2.3 + off); aim = false      # stumbles, sees nothing
	elif T and T.alive and not (help_to and not vis):
		if vis: at_ = T.pos
		var me := eye(); var e := T.eye() if vis else at_ + Vector3(0, 1.4, 0); var dx := e.x - me.x; var dz := e.z - me.z; var d := maxf(.01, sqrt(dx * dx + dz * dz)); var ty := atan2(-dx, -dz); yaw += clampf(turn(yaw, ty), -dt * 5.5, dt * 5.5); pitch = Soldier.damp(pitch, atan2(e.y - .25 - me.y, d), 9, dt); aim = true; st -= dt
		if st < 0: st = .5 + randf() * 1.3; strafe = [-1.0, 1.0, 0.0][randi() % 3]; crouch = d > 18 and randf() < .35
		var ideal := 9.0 if k == "shotgun" else 70.0 if k == "sniper" else 45.0 if k == "dmr" else 24.0; var f := .8 if d > ideal * 1.5 else -.6 if d < ideal * .5 else 0.0; var c := dx / d; var z := dz / d; mx = c * f - z * strafe * .8; mz = z * f + c * strafe * .8; sp = 1.3 if crouch else 2.6
		if W.halls.home(pos): mx = c * maxf(f, 0) * .5; mz = z * maxf(f, 0) * .5      # no dancing in a small room or at the edge of a roof
		if vis:
			react -= dt
			if d < 2.2 and absf(e.y - me.y) < 1.5 and cut_ < 0 and react < 0: cut_ = 1.1; s.kick = 1.5; G.sfx.at("slide", pos, 2, 40); G.damage(T, 45 * (.6 * G.diff if T.is_p else .6), self)
			elif react < 0 and absf(turn(yaw, ty)) < .2: shoot(dt, T, d)
			if flashes > 0 and G.t > thr and d < 17 and d > 6 and randf() < dt * .25: flashes -= 1; throw_at(at_, "flash")
			if G.t > cov_n and d > 6 and ((hurt and hp < 60) or (rl > 0 and d < 60)):
				if hide_from(e): if smokes > 0 and hp < 45 and G.t > thr and D < 260: smokes -= 1; throw_at(pos + Vector3(c, 0, z) * 4, "smoke")
		else:
			var q := flat(at_)
			if nades > 0 and G.t > thr and q > 9 and q < 32 and G.t - seen > .6 and randf() < dt * .7 and not G.friend_near(self, at_, 9): nades -= 1; throw_at(at_, "nade")
			if G.t - seen > (1.2 if q > 14 else 2.0): 
				tgt = null; var side := Vector3(-dz, 0, dx) / d * (12.0 if randf() < .5 else -12.0)      # goes to look, now and then from the side
				if randf() < .4 and q > 16 and W.open_at(at_.x + side.x, at_.z + side.z, .5): near_go(Vector3(at_.x + side.x, Ter.H(at_.x + side.x, at_.z + side.z), at_.z + side.z))
				else: near_go(at_)
	else:
		crouch = false; var z := G.zone; var dc := Vector2(pos.x - z.x, pos.z - z.z).length(); var dn := Vector2(pos.x - z.nx, pos.z - z.nz).length(); var out: bool = dc > z.r - 6; var nout: bool = dn > z.nr * .85; var zi: float = z.i + (.5 if out else 0.0); var quick := false; var still := false
		if help_to and (not help_to.down or not help_to.alive): help_to = null; path = PackedVector3Array(); pi_ = 0
		fol -= dt
		if help_to:
			quick = true; var q := flat(help_to.pos)
			if q < 1.5 and absf(help_to.pos.y - pos.y) < 1.5: still = true; crouch = true; G.aid(help_to, dt)
			else:
				if pi_ >= path.size(): fol = minf(fol, .3)
				chase(help_to.pos, 1.0)
			if help_to.is_p and smokes > 0 and q < 16 and G.t - help_to.last_hit < 9: smokes -= 1; throw_at(help_to.pos, "smoke")
		elif lead and lead.alive and lead.mode in ["", "car", "zip"] and not (stay and mate) and not (out and not mate):
			var q := flat(lead.pos); quick = q > (11.0 if mate else 22.0); var keep := 5.0 if mate else 9.0
			if mate and q > 110 and not G.cam.is_position_in_frustum(pos + Vector3(0, 1, 0)): catch_up()
			if fol < 0 and (q > keep * 1.6 or absf(lead.pos.y - pos.y) > 2):
				var a := idx * 2.1 + lead.yaw + 2.2; var x := lead.pos.x + cos(a) * keep * .6; var zz := lead.pos.z + sin(a) * keep * .6
				if W.halls.home(lead.pos) or not W.open_at(x, zz, .5): x = lead.pos.x + cos(a); zz = lead.pos.z + sin(a)
				chase(Vector3(x, W.ph.ground(x, zz, lead.pos.y) if absf(lead.pos.y - Ter.H(lead.pos.x, lead.pos.z)) > 1.5 else Ter.H(x, zz), zz), 1.0 if q < 40 else 2.5)
			elif q <= keep * 1.6 and pi_ >= path.size(): still = true; if mate: yaw += clampf(turn(yaw, lead.yaw + (idx - 1) * 1.1), -dt * 2, dt * 2)
		elif stay and mate: still = true
		elif (out or nout) and zone != zi: zone = zi; var a := randf() * TAU; var q: float = z.nr * .6 * sqrt(randf()); go(z.nx + cos(a) * q, z.nz + sin(a) * q)
		elif pi_ >= path.size():
			wait -= dt
			if wait < 0: wait = randf() * 5; var a := randf() * TAU; var q: float = minf(z.nr * .8, 130) * sqrt(randf()); var n: bool = z.nr > 90; wander((pos.x if n else z.nx) + cos(a) * q, (pos.z if n else z.nz) + sin(a) * q)
		if hp < 70 and meds > 0 and not quick and G.t - last_hit > 4 and not still:      # a quiet moment
			if heal < -1: heal = 2.6
			still = true
		if heal > -1 and heal <= 0: meds -= 1; hp = minf(100, hp + 60); heal = -2
		if pi_ < path.size() and not still:
			var n := path[pi_]; var tx := n.x; var tz := n.z
			var door := pi_ < t0 or pi_ >= t1
			if pi_ + 1 < path.size() and not door: var nx := path[pi_ + 1]; var L := maxf(.01, Vector2(nx.x - n.x, nx.z - n.z).length()); var o := off if absf(off) > .01 else 0.0; tx -= (nx.z - n.z) / L * o; tz += (nx.x - n.x) / L * o
			var dx := tx - pos.x; var dz := tz - pos.z; var d := sqrt(dx * dx + dz * dz)
			if d < (.45 if door else 2.2): pi_ += 1
			else: mx = dx / d; mz = dz / d; sp = (3.8 if mate and quick else 3.0) if door and path.size() > 1 else (8.2 if mate else 6.6) if quick or out or (nout and z.r < 600) or G.t < rush else 4.6; yaw += clampf(turn(yaw, atan2(-dx, -dz)), -dt * 5, dt * 5)
		pitch = Soldier.damp(pitch, 0, 5, dt)
		if ammo < gun.mag and rl <= 0: rl = gun.rel
	if rl > 0:
		rl -= dt
		if rl <= 0: rl = 0; ammo = gun.mag
	aim_ = aim; vel.x = Soldier.damp(vel.x, mx * sp, 8, dt); vel.z = Soldier.damp(vel.z, mz * sp, 8, dt); pos.x += vel.x * dt; pos.z += vel.z * dt
	for o: Person in G.all:
		var ax := pos.x - o.pos.x
		if ax > .8 or ax < -.8 or o == self or not o.alive or o.mode != "": continue
		var az := pos.z - o.pos.z; var q := ax * ax + az * az
		if q < .6 and absf(pos.y - o.pos.y) < 1.6:
			var l := sqrt(q)
			if l < .01: pos.x += randf() - .5; pos.z += randf() - .5
			else: var f := (.775 - l) / l * .5; pos.x += ax * f; pos.z += az * f
	pos = W.ph.resolve(pos, .36, 1.75); var g := W.ph.ground(pos.x, pos.z, pos.y)
	if pos.y > g + 6 and not W.halls.home(pos): mode = "drop"; vel = Vector3.ZERO; return      # off a high roof: with the parachute
	if pos.y > g + .05: vel.y -= 17 * dt; pos.y = maxf(g, pos.y + vel.y * dt)
	else: pos.y = Soldier.damp(pos.y, g, 18, dt); vel.y = 0
	var v := Vector2(vel.x, vel.z).length()
	if not far:   # footsteps the player can hear
		ft += v * dt
		if ft > 2.1:
			ft = 0; var d := pos.distance_to(G.P.pos)
			if not crouch and v > 1.5 and d < 34:
				if not friend(G.P): trod = G.t
				if d < 30: G.sfx.at("step%d" % (randi() % 4), pos, (2.0 if v > 5 else -3.0) - (8 if mate else 0), 34)
	stuck += dt
	if stuck > 1.1:
		if sp > 2.9 and pos.distance_to(last) < .7:
			jam += 1
			if cov_t > G.t: cov_t = -9; cov_n = G.t + 8
			if jam > 4 and D > 45 and not G.net.close_to(pos, 45): pos = W.nodes[W.nearest(pos.x, pos.z)]; path = PackedVector3Array(); pi_ = 0; zone = -1; jam = 0
			elif jam > 2 and mate: jam = 0; go(lead.pos.x, lead.pos.z, lead.pos.y); fol = 4
			if not (pi_ < t0 or pi_ >= t1) and not mate: off = (randf() - .5) * 7
			pos.x += (randf() - .5) * .8; pos.z += (randf() - .5) * .8
			if path.size() - pi_ > 1 and pi_ >= t0 and pi_ < t1 and randf() < .5: pi_ += 1
		elif sp > 2.9: jam = 0
		last = pos; stuck = 0
	place(); s.visible = D < 520
	if D < 200 and (D < 12 or G.cam.is_position_in_frustum(pos + Vector3(0, 1, 0)) or G.cam.is_position_in_frustum(pos + Vector3(0, 1, 0) + G.cam.global_basis.x * (-2.0 if (pos - G.cam.position).dot(G.cam.global_basis.x) > 0 else 2.0))): s.pose(dt, v, turn(yaw, atan2(-vel.x, -vel.z)), crouch, aim, pitch, false, 1 - rl / gun.rel if rl > 0 else 0.0, D)

## a friend left far behind comes back along the street behind the player
func catch_up() -> void:
	var l := G.W.within(lead.pos.x, lead.pos.z, 60)
	for i in 6:
		if l.is_empty(): return
		var n := G.W.nodes[l[randi() % l.size()]]
		if n.distance_to(lead.pos) > 25 and not G.cam.is_position_in_frustum(n + Vector3(0, 1, 0)): pos = n; path = PackedVector3Array(); pi_ = 0; fol = 0; vel = Vector3.ZERO; return

func sense() -> void:
	if G.t < blind: vis = false; tgt = null; return
	var me := eye()
	if tgt and tgt.up():
		var e := tgt.eye()
		if e.distance_to(me) < 110 and G.sees(me, e): vis = true; seen = G.t; at_ = tgt.pos; return
		vis = false
	var z0: bool = G.zone.i == 0; var b: Person = null; var m := 120.0 if k == "sniper" else 95.0 if k == "dmr" else 72.0; var near := 30.0 if z0 else 48.0; var mate := friend(G.P)
	if mate: near = 80.0
	m *= G.sight
	for o: Person in G.all:
		if o == self or not o.alive or o.mode != "" or friend(o): continue
		var dx := o.pos.x - me.x; var dz := o.pos.z - me.z; var d := sqrt(dx * dx + dz * dz)
		if o.is_p and G.sight < 1 and (G.weather.torch.visible if o == G.P else (o as Puppet).lit): d /= 1.45      # a light in the dark is seen from far
		if o.down: d *= 2.5      # those still standing first
		if d > m or (not o.is_p and d > near) or (o.is_p and G.t < (G.grace if o == G.P else o.safe)): continue
		if absf(turn(yaw, atan2(-dx, -dz))) > 1.25 and d > 7 and G.t - o.loud >= 1.2 and by != o: continue
		if G.sees(me, o.eye()): m = d; b = o
	if b:
		if b != tgt: react = (.35 + randf() * .5 + m * .006) / skill
		if tgt == null and team > 0: G.shout(self, b)
		tgt = b; vis = true; seen = G.t; at_ = b.pos
	elif not tgt or not tgt.up(): tgt = null

func shoot(dt: float, T: Person, d: float) -> void:
	cool -= dt
	if cool > 0 or rl > 0: return
	if ammo <= 0: rl = gun.rel; return
	ammo -= 1; loud = G.t; s.kick = 1; burst += 1; cool = 60 / gun.rpm * (1.0 if gun.auto else 1.5)
	if burst > 4 + randf() * 5: burst = 0; cool += .35 + randf() * .7
	var me := eye(); var e := T.eye(); var dr := Vector3(e.x - me.x, e.y - .3 - me.y, e.z - me.z).normalized(); var mz := me + dr * .8 - Vector3(0, .12, 0); var mv := Vector2(T.vel.x, T.vel.z).length()
	var p := (.5 - d / 190) * skill * (.5 if mv > 5 else .72 if mv > 2 else 1.0) * (.75 if mv > 12 else 1.0) * (.85 if T.crouch else 1.0)
	if k == "sniper": p = .42
	if k == "shotgun": p *= 1.5 if d < 14 else .25
	var hit := randf() < clampf(p, .04, .8); var end := e if hit else e + Vector3((randf() - .5) * 2.6, (randf() - .3) * 1.7, (randf() - .5) * 2.6); var q := (end - mz).normalized()
	show_shot(mz, q, d, hit, T); if G.net.close_to(mz, 260): G.net.send("bshot", [num, mz, q, d, hit, G.net.id(T)], false)
	if hit: G.damage(T, (55 * clampf(1.4 - d / 16, .1, 1) if k == "shotgun" else gun.dmg) * (.5 * G.diff if T.is_p else .4 if friend(G.P) else .15) * (1.5 if randf() < .1 else 1.0), self)
func show_shot(mz: Vector3, q: Vector3, d: float, hit: bool, T: Person) -> void:
	if G.cam.global_position.distance_to(mz) < 260:
		G.fx.muzzle(mz); G.sfx.at("shot_" + k, mz, 0, 320); var h := G.W.ray(mz, q, d + 1 if hit else 200.0); var to: Vector3 = h.position if h else mz + q * (d if hit else 180.0)
		if randf() < .7: G.fx.tracer(mz, to)
		if h and not hit: G.fx.impact(to, h.normal)
		if T == G.P and not hit: G.sfx.play("whiz", -6)

func die(front: bool) -> void: s.die(front); s.chute.visible = false; gone = 14; tgt = null; help_to = null; zip = {}
## back in the match, by parachute
func again(p: Vector3) -> void:
	alive = true; down = false; hp = 100; armor = 50; ammo = gun.mag; rl = 0; meds = 1; nades = 1; smokes = 1; stay = false; cov_t = -9; blind = 0; tgt = null; path = PackedVector3Array(); pi_ = 0; s.rise(); drop(p.x, p.z, p.y); place()
