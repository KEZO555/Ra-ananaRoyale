class_name Puppet
extends Bot
## Somebody who is moved by the other computer: the friend who plays along, and for the guest every bot.
## Stands in G.bots like the others, so that shooting, helping up, the map and the names treat it the same way.
var at := Vector3()       # the last place that came, and how old it is
var ty := 0.0
var tp := 0.0
var age := 0.0
var live := false         # something has come
var human := false
var rd := []              # riding: turn, lean, speed
var veh: Game.Loot
var part := 0.0           # how far the reloading is
var lit := false
var lamp: SpotLight3D
var on_zip := false

func got(p: Vector3, v: Vector3, y: float, pt: float, m: String, g: String) -> void:
	if not live or p.distance_to(pos) > 25: pos = p; yaw = y
	if mode != "" and m == "" and safe > 1e8: safe = G.t + 6
	at = p; vel = v; ty = y; tp = pt; mode = m; age = 0; live = true
	if g != k: k = g; gun = Guns.GUNS[k]; s.arm(k)
func bot_state(p: Vector3, v: Vector3, y: float, pt: float, m: String, f: int, g: String, h: int, r: float) -> void:
	got(p, v, y, pt, m, g); crouch = f & 8; aim_ = f & 16; s.chute.visible = f & 64; on_zip = f & 128; part = r
	if f & 32: spot_t = G.t
	hp = h
func state(p: Vector3, v: Vector3, y: float, pt: float, m: String, f: int, g: String, h: float, a: float, r: float, ride: Array) -> void:
	got(p, v, y, pt, m, g); crouch = f & 1 or f & 32; aim_ = f & 4; lit = f & 8; on_zip = f & 16; part = r; rd = ride if ride.size() == 3 else []; s.chute.visible = m == "chute"
	if not down and not f & 2: hp = h; armor = a

func update(dt: float) -> void:
	var D := pos.distance_to(G.cam.global_position); age += dt
	if lamp: lamp.visible = lit and alive
	if not alive:
		if s.visible: s.pose(dt, 0)
		gone -= dt
		if gone < 0: s.visible = false
		return
	if not live: s.visible = false; return
	if human and lit and lamp == null: lamp = SpotLight3D.new(); lamp.light_color = Color(1, .96, .86); lamp.light_energy = 6; lamp.spot_range = 42; lamp.spot_angle = 25; lamp.position = Vector3(.15, 1.35, -.45); s.add_child(lamp)
	var u := 1 - exp(-16 * dt)
	if mode == "car" and (human or G.net.guest): pos = G.P.pos if human else G.net.mate.pos; s.visible = false; return      # in the car of the one who drives
	if mode == "plane": pos = at; s.visible = false; return
	pos = pos.lerp(at + vel * minf(age, .25 if human else .5), u); yaw += turn(yaw, ty) * u; pitch = lerpf(pitch, tp, u); s.low = down
	if veh:
		if rd: var q: float = veh.yaw + turn(veh.yaw, rd[0]) * u; var n := Ter.slope(pos.x, pos.z); veh.yaw = q; veh.pos = pos; veh.g.transform = Transform3D(Basis(Quaternion(Vector3.UP, Vector3(-n.x, 1, -n.y).normalized())) * Basis(Vector3.UP, q) * Basis(Vector3.BACK, rd[1] if veh.kind == "car" else -rd[1]), pos); veh.g.visible = D < 600
		if veh.kind == "car": s.visible = false; return
	place(); s.visible = D < 520
	if veh: s.position.y += .2
	var v := 0.0 if veh else Vector2(vel.x, vel.z).length(); var air := mode in ["fall", "chute", "drop"] or on_zip
	if not air and not down and D < 34 and not veh:      # footsteps
		ft += v * dt
		if ft > 2.1:
			ft = 0
			if not crouch and v > 1.5:
				if not friend(G.P): trod = G.t
				if D < 30: G.sfx.at("step%d" % (randi() % 4), pos, (2.0 if v > 5 else -3.0) - (8 if friend(G.P) else 0), 34)
	if D < 260 and (D < 12 or G.cam.is_position_in_frustum(pos + Vector3(0, 1, 0)) or G.cam.is_position_in_frustum(pos + Vector3(0, 1, 0) + G.cam.global_basis.x * (-2.0 if (pos - G.cam.position).dot(G.cam.global_basis.x) > 0 else 2.0))):
		if air: s.pose(dt, 0, 0, false, false, 0, true, 0, D)
		else: s.pose(dt, v, turn(yaw, atan2(-vel.x, -vel.z)), crouch or down, aim_ and not down, pitch, false, part, D)

## the friend has fired
func shot(mz: Vector3, to: Array, g: String, quiet: bool) -> void:
	if not quiet: loud = G.t
	s.kick = 1
	if G.cam.global_position.distance_to(mz) > 260: return
	if not quiet: G.fx.muzzle(mz)
	G.sfx.at("shot_quiet" if quiet else "shot_" + g, mz, 0, 320)
	for e in to.slice(0, 3): if e is Vector3: G.fx.tracer(mz, e); G.fx.impact(e, (mz - e).normalized())

func sit(l: Game.Loot) -> void:
	if veh: veh.g.queue_free()
	veh = l; G.loot.erase(l); if l.solid: G.cars.lift(l)
	for c in l.g.get_children(): c.visible = c.get_index() == 0
	l.g.visible = true; l.g.get_child(0).rotation = Vector3.ZERO
func get_off(p: Vector3, y: float, h: float) -> void:
	var l := veh; veh = null; rd = []; l.pos = p; l.yaw = y; l.hp = h; l.node = -1; l.g.transform = Transform3D(Basis(), p); l.g.get_child(0).rotation.y = y
	for c in l.g.get_children(): c.visible = true
	G.loot.append(l); if l.kind == "car": G.cars.stand(l)

func die(front: bool) -> void:
	super(front); if veh: get_off(pos, veh.yaw, veh.hp)
func again(p: Vector3) -> void:
	alive = true; down = false; hp = 100; armor = 50; help = 0; s.rise(); pos = p; at = p; mode = "fall" if human else "drop"; safe = 1e9
func board(_v: bool) -> void: pass
