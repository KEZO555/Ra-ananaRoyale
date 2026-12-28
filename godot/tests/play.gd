extends Game
## Plays by itself.  tests/run.sh 70 play <folder> <what>;  what: shots, land, match, guns, ride, fps, menu
var out := ""
var fast := 1
func _ready() -> void:
	auto_run = true; var a := OS.get_cmdline_user_args(); out = a[0]; seed(int(OS.get_environment("RR_SEED")) if OS.has_environment("RR_SEED") else 7); var t0 := Time.get_ticks_msec(); await super(); print("ready in ", Time.get_ticks_msec() - t0, " ms"); await call("t_" + a[1]); get_tree().quit()
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func shot(n: String) -> void: await frames(3); get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], .9)
func ok(n: String, v: bool, more = "") -> void: print("ok   " if v else "FAIL ", n, "  ", more)
## runs the match quicker than real time, without drawing between steps
func run(sec: float, until := Callable()) -> float:
	var s := 0.0; var k := 0
	while s < sec and state == "play":
		step(.033); wall += .033; fx.update(.033); s += .033; k += 1
		if k % 30 == 0: await get_tree().process_frame
		if until.is_valid() and until.call(): break
	return s
func land() -> void:
	lobby(); fly(); await frames(2); await run(60, func(): return pl.t * VP > 1240)
	P.jp = true; await run(90, func(): return P.mode == ""); await frames(30)

func t_shots() -> void:
	await frames(20); await shot("1menu"); lobby(); await frames(40); await shot("2lobby"); fly(); await frames(40); await run(8); await shot("3plane"); await run(14); P.jp = true; await run(3); await frames(60); await shot("4fall")
	await run(60, func(): return P.mode == "chute"); await run(4); await frames(80); await shot("5chute"); await run(60, func(): return P.mode == ""); await frames(60); await shot("6land")
	var g: Loot = null
	for l in loot: if l.kind == "gun": g = l
	P.pos = g.pos; await frames(3); pick(); await frames(60); await shot("7gun"); show_map(true); await frames(5); await shot("8map"); show_map(false); shop(true); await frames(3); await shot("9shop"); shop(false)

func t_match() -> void:
	await land(); ok("landed", P.mode == "" and P.alive, hood); P.hp = 1e9; var worst := 0; var t0 := Time.get_ticks_msec(); var log := []
	while state == "play" and t < 760 and Time.get_ticks_msec() - t0 < 150000:
		await run(20); var out_n := 0;
		for b in bots: if b.alive and b.mode == "" and Vector2(b.pos.x - zone.x, b.pos.z - zone.z).length() > zone.r + 3: out_n += 1
		log.append("%d:%d" % [int(t), left])
		if P.alive and left > 1: var q := Vector2(zone.nx, zone.nz) if zone.nr > 0 else Vector2(zone.x, zone.z); var n := W.nodes[W.nearest(q.x, q.y)]; P.pos = n; P.hp = 1e9
		worst = maxi(worst, out_n)
	print(" ".join(log)); ok("match ends", state == "end" or over, "win %s place %d time %d, %d ms real" % [win, P.place, int(t), Time.get_ticks_msec() - t0])

func place(x: float, z: float) -> void: P.pos = Vector3(x, Ter.H(x, z), z); P.vel = Vector3.ZERO; await stream_all(x, z)
func stream_all(x: float, z: float) -> void: while W.stream(x, z): await get_tree().process_frame
func arena() -> void:
	lobby(); fly(); hud.card = -99.0; P.mode = ""; plane.visible = false; await place(420, 285)
	for b in bots: b.mode = ""; b.pos = Vector3(-2500, 0, -1500); b.s.chute.visible = false
	zone.r = 5000.0; zone.nr = 4000.0; zone.left = 1e4; grace = 1e9; await frames(3)

## every weapon hits a soldier standing 12 m away on the open road
func t_guns() -> void:
	await arena(); var b := bots[0]; var d := Vector3(); var best := 0.0
	for i in 72: var v := Vector3(sin(i * TAU / 72), 0, cos(i * TAU / 72)); var h := W.ray(P.eye(), v, 60); var l: float = h.t if h else 60.0; if l > best: best = l; d = v
	for k in Guns.KINDS:
		P.slots = [Guns.make(k), null, null]; P.res[Guns.GUNS[k].ammo] = 200; vm.arm(P.slot()); P.cool = 0; P.rl = 0; b.pos = P.pos + d * 12; b.pos.y = Ter.H(b.pos.x, b.pos.z); b.hp = 1000; b.armor = 0; b.alive = true; b.think = 99; b.tgt = null; b.path = PackedVector3Array(); b.wait = 99; b.zone = zone.i; b.place(); var v := b.pos + Vector3(0, 1.15, 0) - P.eye(); P.yaw = atan2(-v.x, -v.z); P.pitch = atan2(v.y, Vector2(v.x, v.z).length()); P.rp = 0; P.ry = 0; M.r = true
		await run(1.0); b.tgt = null; b.vel = Vector3.ZERO; b.pos = P.pos + d * 12; b.pos.y = Ter.H(b.pos.x, b.pos.z); await run(.2); var a0: int = P.slot().ammo; var aim := b.pos.distance_to(P.pos); var ch := hit_bots(cam.global_position, -cam.global_basis.z, 60); var wl := W.ray(cam.global_position, -cam.global_basis.z, 60); print("     ", k, " bot at ", aim, " centre hits ", ch.get("t", -1), " wall ", wl.get("t", -1), " ads ", vm.ads); M.l = true; M.lp = true; await run(.7); M.l = false; await run(.4); var hurt_ := 1000 - b.hp; M.r = false
		P.slot().ammo = 1; reload(); await run(Guns.GUNS[k].rel + .3); ok(k, hurt_ > 10 and P.slot().ammo == Guns.mag_of(P.slot()), "shots %d, damage %d" % [a0 - P.slot().ammo if false else a0, int(hurt_)])
	P.nades = 1; b.hp = 100; b.pos = P.pos + d * 14; var at := b.pos; nade(); await run(3.5, func(): b.pos = at; return false);  # held in place, or it walks out of the blast
	ok("grenade", not b.alive or b.hp < 100, "%d" % int(b.hp))
	P.money = 5000; P.slots = [Guns.make("rifle"), null, null]; make_offers(); for i in 9: buy(i)
	ok("bench", P.slot().rar == 1 and P.slot().x.size() == 4 and P.plates == 2, "$%d" % P.money)
	P.hp = 30; use("meds"); await run(2.3); ok("bandage", P.hp == 100); P.armor = 0; use("plates"); await run(1.6); ok("plate", P.armor == 50)
	add_loot("gun", P.pos, {gun = Guns.make("sniper", 2)}); pick(); ok("pick", P.slots[1] != null and P.slot().k == "sniper"); await shot("guns"); add_loot("chest", P.pos); for l in loot.duplicate(): if l.kind == "ride": take_loot(l)
	P.pos += Vector3(.01, 0, 0); pick(); ok("chest", loot.size() > 2)
	b.alive = true; b.s.dead = 0; b.hp = 100; b.pos = P.pos + d * 12; grace = 0; P.hp = 100; P.armor = 0; b.think = 0; b.yaw = atan2(d.x, d.z); await run(25, func(): return not P.alive); ok("bot shoots back", P.hp < 100, "hp %d" % int(P.hp)); P.hp = 0; if P.alive: damage(P, 5, b)
	await run(6); await frames(30); ok("end screen", state == "end" and menu.page == "end"); await shot("end"); lobby(); ok("again", state == "lobby" and P.alive)

func t_ride() -> void:
	await arena(); await run(1.0); var n := 0; for l in loot: if l.kind == "ride": n += 1
	ok("scooters near", n > 0, n); var l := add_loot("ride", P.pos, {yaw = 1.2}); mount(l); keys[KEY_W] = true; var p := P.pos; var top := 0.0
	for i in 12: await run(.5); top = maxf(top, P.ride.v)
	ok("drives", top > 8 and P.pos.distance_to(p) > 15, "%.0f km/h" % (top * 3.6)); await frames(8); await shot("ride"); keys[KEY_W] = false; keys[KEY_SPACE] = true; await run(2); keys[KEY_SPACE] = false; ok("brakes", absf(P.ride.v) < .5); dismount(); ok("off", P.ride.is_empty())
	await place(420, 285); P.yaw = PI / 2; press(KEY_SHIFT); keys[KEY_W] = true; await run(1.5); var v := Vector2(P.vel.x, P.vel.z).length(); ok("sprint lock", v > 7, "%.1f m/s" % v); press(KEY_C); ok("slide", P.slide > 0); keys[KEY_W] = false; await run(1); P.crouch = false; var y := P.pos.y; P.jp = true; await run(.25); ok("jump", P.pos.y > y + .4); await run(1)
	quit_match(); start_tour(12); await frames(40); ok("tour", tour and state == "play" and P.alive and absf(cam.position.y - P.eye().y) < .3 and absf(cam.rotation.z) < .05, stops[12].n); await shot("tour"); go_to(6); await frames(40); await shot("tour2"); quit_match(); ok("menu", state == "menu")

func t_menu() -> void:
	for p in ["set", "keys", "cred", "tour"]: menu.open(p); await frames(4); await shot("m_" + p); ok(p, menu.btns.size() > 0)
	menu.open("main")
	while menu.items[menu.cur][0] != "סיור ברעננה": menu.key(KEY_DOWN)
	menu.key(KEY_ENTER); ok("keys work", menu.page == "tour"); menu.key(KEY_ESCAPE); ok("back", menu.page == "main"); await shot("m_main"); lobby(); await frames(5); await shot("m_lobby"); fly(); await frames(5); pause(); ok("pause", state == "pause"); await shot("m_pause"); menu.key(KEY_ESCAPE); ok("resume", state == "play")

## time per frame in the game itself
func t_fps() -> void:
	lobby(); fly(); await measure("plane"); await land(); await measure("landed"); P.hp = 1e9; await arena(); P.hp = 1e9; await measure("Ahuza")
	for i in 16: var b := bots[i]; b.pos = P.pos + Vector3(sin(i) * 25, 0, cos(i) * 25); b.pos = W.nodes[W.nearest(b.pos.x, b.pos.z)]; b.zone = zone.i
	grace = 0; await frames(60); await measure("fight of 16"); for i in range(16, 60): var b := bots[i]; b.pos = W.nodes[W.within(P.pos.x, P.pos.z, 150)[i * 3 % 60]]; b.zone = zone.i
	await measure("60 people near")
func measure(n: String) -> void:
	var v := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(v, true); await frames(30); var l := []; var c := 0.0; var g := 0.0; var pr := 0.0
	for i in 200:
		var a := Time.get_ticks_usec(); P.yaw += .012; await get_tree().process_frame; l.append((Time.get_ticks_usec() - a) / 1000.0)
		c += RenderingServer.viewport_get_measured_render_time_cpu(v); g += RenderingServer.viewport_get_measured_render_time_gpu(v); pr += Performance.get_monitor(Performance.TIME_PROCESS) * 1000
	var s := 0.0
	for x in l: s += x
	l.sort(); print("%s: average %.1f ms, slowest 5%% from %.1f, worst %.1f | game %.1f, draw cpu %.1f, gpu %.1f, calls %d, triangles %.1f M" % [n, s / 200, l[190], l[-1], pr / 200, c / 200, g / 200, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
## what each part costs: switched on and off in turn, because the clock of a laptop changes all the time
func t_crowd() -> void:
	await crowd(); var v := get_viewport(); RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)

	var parts := {"screen": func(on): hud.root.visible = on, "soldiers": func(on): for b in bots: b.s.visible = on, "shadows": func(on): W.sun.shadow_enabled = on, "grass": func(on): W.grass.visible = on, "script": func(on): set_process(on)}
	for n in parts:
		var q := [[], []]
		for i in 8:
			parts[n].call(i % 2 == 1); await frames(4)
			for k in 22: var a := Time.get_ticks_usec(); P.yaw += .012; await get_tree().process_frame; q[i % 2].append((Time.get_ticks_usec() - a) / 1000.0)
		parts[n].call(true)
		for e in q: e.sort()
		print("%s: with %.1f ms, without %.1f ms (middle), slowest 5%% %.1f" % [n, q[1][44], q[0][44], q[1][83]])
	print("gpu %.1f ms, draw cpu %.1f ms" % [RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid()), RenderingServer.viewport_get_measured_render_time_cpu(v.get_viewport_rid())])
func timed(n: String, c: int, f: Callable) -> void:
	f.call(0); var l := []
	for i in c:
		var a := Time.get_ticks_usec(); f.call(i); l.append((Time.get_ticks_usec() - a) / 1000.0)
	l.sort(); var s := 0.0
	for x in l: s += x
	print("%s: average %.3f ms, middle %.3f, worst %.3f" % [n, s / c, l[c / 2], l[-1]])
func crowd() -> void:
	await arena(); P.hp = 1e9; var near_ := W.within(P.pos.x, P.pos.z, 150)
	for i in 60: var b := bots[i]; b.pos = W.nodes[near_[i * 3 % near_.size()]]; b.zone = zone.i
	await run(1)
func t_prof() -> void:
	await crowd()
	timed("pose", 60, func(i): bots[i].s.pose(.016, 4.0, 0, false, true))
	timed("sense", 60, func(i): bots[i].sense())
	timed("resolve", 60, func(i): W.ph.resolve(bots[i].pos, .36, 1.75))
	timed("ground", 60, func(i): W.ph.ground(bots[i].pos.x, bots[i].pos.z, bots[i].pos.y))
	timed("bot update", 60, func(i): bots[i].update(.016))
	timed("player", 40, func(_i): upd_player(.016))
	timed("weapon view", 40, func(_i): vm.update(.016, false, false, false, 0.0, 0.0, 0.0, 0.0))
	timed("near loot", 40, func(_i): near())
	timed("street+hood", 40, func(_i): W.street(P.pos.x, P.pos.z); W.hood(P.pos.x, P.pos.z))
	timed("city", 40, func(_i): city())
	var hl := W.halls.around(P.pos.x, P.pos.z, 120).filter(func(h): return h.plug != null and h.room == null)
	timed("hall made (beside the game)", 20, func(i): hl[i].made = Halls.Room.new(hl[i]).out())
	for i in 20: W.halls.on[hl[i]] = true
	timed("hall placed", 19, func(i): if hl[i + 1].made: W.halls.show_room(hl[i + 1]))
	timed("halls", 40, func(_i): W.halls.tick = 0; W.halls.update(P.pos, false, .016))
	var bl: int = W.blocks.keys().filter(func(k): return W.blocks[k].has("halls"))[0]; var tmp := Node3D.new(); add_child(tmp); timed("door frames of a block", 5, func(_i): W.halls.dress(tmp, W.blocks[bl].halls))
	var bk: int = -1
	for k in W.blocks: if W.blocks[k].has("halls"): if bk < 0 or W.blocks[k].solid.size() > W.blocks[bk].solid.size(): bk = k
	var ps: PackedScene = load("res://city/cells/%d.scn" % bk); var dr: Resource = load("res://city/halls/%d.res" % bk); var es := []
	timed("block made (beside the game)", 9, func(_i): var e := {scene = ps, doors = dr}; World.make(e); es.append(e))
	timed("block placed", 5, func(_i): W.drop(bk); W.place(bk, es.pop_back().n, dr))
	timed("  of it, clearing", 5, func(_i): W.clear(es[0].n)); timed("  of it, frames", 5, func(_i): W.halls.dress(tmp, W.blocks[bk].halls)); timed("  of it, shapes", 5, func(_i): W.ph.remove_list(W.ph.add_list(es[0].n.get_meta("solid"))))
	for e in es: e.n.free()
	timed("loot layout", 20, func(_i): upd_loot(); upd_rides())
	print("loot ", loot.size())
func t_sights() -> void:
	await arena(); var b := bots[0]; P.yaw = -PI / 2 - .25; P.pitch = 0; M.r = true
	for k in ["rifle", "sniper", "pistol"]:
		P.slots = [Guns.make(k), null, null]
		vm.arm(P.slot()); b.pos = P.pos + Vector3(-sin(P.yaw), 0, -cos(P.yaw)) * 18; b.pos.y = Ter.H(b.pos.x, b.pos.z); b.think = 99; b.path = PackedVector3Array(); b.wait = 99; await run(1.0); await shot("sight_" + k)
	M.r = false; await place(420, 285); zone.x = P.pos.x; zone.z = P.pos.z + 40; zone.r = 100.0; P.yaw = -PI / 2 - .25; await run(.3); await shot("inside"); P.yaw += PI; zone.x += 160; await run(.4); await shot("outside"); print("wall ", gas.visible, gas.position, gas.scale)

## entrance halls: walks into some on foot, looks for holes in them, sends a bot in
func t_halls() -> void:
	await arena(); var R := RandomNumberGenerator.new(); R.seed = 5; var H := W.halls; var bad := {}; var n := 0; var seen := [0, 0, 0, 0]; var t0_ := Time.get_ticks_msec(); var area := [Vector2(420, 285), Vector2(-900, -400), Vector2(900, -300), Vector2(-300, 500), Vector2(-1800, 200)]
	ok("halls", H.list.size() > 5000, H.list.size())
	for c in area:
		await place(c.x, c.y); var l := H.around(c.x, c.y, 120).filter(func(h): return h.plug != null); ok("near %d %d" % [c.x, c.y], l.size() > 5, l.size())
		for q in 24:
			if l.is_empty() or Time.get_ticks_msec() - t0_ > 45000: break
			var h: Halls.Hall = l.pop_at(R.randi() % l.size()); H.now(h); n += 1; seen[h.kind] += 1; var w := h.way(); P.pos = w[0]; P.vel = Vector3.ZERO; P.on = true; P.crouch = false; var name_ := "%d kind %d door %.0f %.0f" % [h.i, h.kind, h.door().x, h.door().y]
			var d := w[2] - w[0]; P.yaw = atan2(-d.x, -d.z); P.pitch = 0; keys[KEY_W] = true; await run(1.0); keys[KEY_W] = false; await run(.15)
			if not h.inside(P.pos.x, P.pos.z, .2): bad[name_] = "not inside, %s" % (P.pos - w[2]); continue
			if absf(P.pos.y - Ter.H(P.pos.x, P.pos.z)) > .2: bad[name_] = "stands at %.2f" % (P.pos.y - Ter.H(P.pos.x, P.pos.z)); continue
			for a in 8:      # runs and jumps against every wall
				P.pos = h.mid(); P.pos.y = W.ph.ground(P.pos.x, P.pos.z, P.pos.y + .3); P.vel = Vector3.ZERO; P.on = true; P.yaw = a * TAU / 8 + .2; keys[KEY_W] = true; P.jp = true; await run(.6); keys[KEY_W] = false
				if not h.inside(P.pos.x, P.pos.z, -.3) and (P.pos - w[1]).dot(w[0] - w[1]) < 0: bad[name_] = "came through a wall, along %.1f of %.1f to %.1f, in %.1f" % [(P.pos - w[1]).dot(Vector3(h.u.x, 0, h.u.y)) + h.c, h.r0, h.r1, (w[1] - P.pos).dot(Vector3(h.n.x, 0, h.n.y))]; break
				if P.pos.y - Ter.H(P.pos.x, P.pos.z) > h.hc - 1.5: bad[name_] = "head in the ceiling"; break
			var m := h.mid() + Vector3(0, 1.5, 0); var mx := maxf(h.D, h.r1 - h.r0) + 1.5; var cu := Vector3(h.u.x, 0, h.u.y); var cn := Vector3(h.n.x, 0, h.n.y)
			for v in [cu, -cu, -cn, Vector3.UP]: var r_ := W.ray(m, v, 60); if r_.is_empty() or r_.t > mx: bad[name_] = "a bullet leaves through %s" % v
			var o := h.on(h.c, -.6, 1.5)
			if not W.los(o, h.on(h.c, 2.2, 1.5)): bad[name_] = "cannot see out"
	for k in bad: print("     ", k, ": ", bad[k])
	ok("walked in", n > 40 and bad.size() <= n * .04, "%d halls %s, %d bad" % [n, seen, bad.size()])
	await place(420, 285); var b := bots[0]; var got := 0; var tried := 0; b.tgt = null; grace = 1e9
	for h: Halls.Hall in H.around(420, 285, 150):
		var w := h.way(); var s := W.nodes[W.nearest(w[0].x, w[0].z)]
		if tried >= 12 or h.plug == null or s.distance_to(w[0]) > 40 or not W.los(s + Vector3(0, .7, 0), w[0] + Vector3(0, .7, 0)): continue
		tried += 1; b.pos = s; b.vel = Vector3.ZERO; b.tgt = null; b.wait = 99; b.alive = true; b.mode = ""; b.zone = zone.i; b.stuck = 0; var q := h.spot(); P.pos = w[0] + (w[0] - w[1]) * 8; P.pos.y = Ter.H(P.pos.x, P.pos.z); b.go(q.x, q.y); await run(14, func(): return h.inside(b.pos.x, b.pos.z, .3))
		var in_ := h.inside(b.pos.x, b.pos.z, .3); b.go(s.x, s.z); await run(6, func(): return b.pos.distance_to(s) < 3 or b.pos.distance_to(h.on(h.c, 0)) > 4)
		if in_ and not h.inside(b.pos.x, b.pos.z): got += 1
	ok("bots go in and out", got >= tried * .75 and tried > 3, "%d of %d" % [got, tried])
	var gl := 0; spot_left.clear(); await run(2.0); for l in loot: if l.spot >= indoor: gl += 1
	ok("loot indoors", gl > 3, gl)
	for h: Halls.Hall in H.on.keys():
		if h.task >= 0: WorkerThreadPool.wait_for_task_completion(h.task); h.task = -1      # still being made
		H.forget(h)
	ok("rooms put away", H.on.is_empty(), H.on.size())
## pictures of one hall of each kind: from the street, from the door, from the back
func t_hallpics() -> void:
	await arena(); var done := {}; vm.visible = false; hud.root.visible = false
	for c in [Vector2(420, 285), Vector2(-900, -400), Vector2(900, -300)]:
		await place(c.x, c.y)
		for h: Halls.Hall in W.halls.around(c.x, c.y, 130):
			if h.plug == null or done.has(h.kind) or h.D < 4.5 or h.r1 - h.r0 < 4.5: continue
			done[h.kind] = true; W.halls.now(h); set_process(false); P.pos = h.on(h.c, 5); W.halls.tick = 0; W.halls.update(P.pos, false, .2)
			for v in [["a", h.on(h.c + 1.5, 6.5, 1.7), h.on(h.c, -1, 1.3)], ["b", h.on(h.c, -.3, 1.65), h.on((h.r0 + h.r1) / 2, -h.D, 1.0)], ["c", h.on(h.r0 + .6, -h.D + .1, 1.9), h.on(h.r1, -.6, .9)]]: cam.position = v[1]; cam.look_at(v[2]); cam.fov = 78; await shot("hall%d%s" % [h.kind, v[0]])
			set_process(true); await frames(1)
	ok("pictures", done.size() == 4, done.keys())

## stairs: walks up to the roof and down again on foot, runs against the low wall, sends bots up
func follow(l: PackedVector3Array, sec: float) -> bool:
	keys[KEY_W] = true; var ok_ := true
	for e in l:
		var s := 0.0
		while Vector2(e.x - P.pos.x, e.z - P.pos.z).length() > .3 and s < sec: var d := e - P.pos; P.yaw = atan2(-d.x, -d.z); s += await run(.033)
		if s >= sec: ok_ = false; break
	keys[KEY_W] = false; await run(.1); return ok_
func t_stairs() -> void:
	await arena(); var R := RandomNumberGenerator.new(); R.seed = 3; var H := W.halls; var bad := {}; var n := 0; var seen := [0, 0, 0, 0]; var t0_ := Time.get_ticks_msec(); var all := H.list.filter(func(h): return h.st != null); var hole := 0
	for h: Halls.Hall in all: for s: Phys.Solid in W.ph.near(h.corner(1, 1).x, h.corner(1, 1).y): if s.lid and s.house and s.p.size() == h.p.size() + 8 and Ter.tris(s.p).is_empty(): hole += 1
	ok("stairs", all.size() > 2000, all.size()); ok("roof shapes", hole == 0, hole)
	var pub := all.filter(func(h): return h.kind == 3)
	for c in [Vector2(420, 285), Vector2(-900, -400), Vector2(-300, 500), Vector2(900, -300), pub[0].door(), pub[pub.size() / 2].door(), pub[-1].door()]:
		await place(c.x, c.y); var l := H.around(c.x, c.y, 170).filter(func(h): return h.plug != null and h.st != null and (n < 32 or h.kind == 3))
		for q in 8:
			if l.is_empty() or Time.get_ticks_msec() - t0_ > 45000: break
			var h: Halls.Hall = l.pop_at(R.randi() % l.size()); H.now(h); n += 1; seen[h.kind] += 1; var name_ := "%d kind %d H %.1f door %.0f %.0f" % [h.i, h.kind, h.H, h.door().x, h.door().y]; var w := h.way(); P.hp = 100; P.pos = w[0]; P.vel = Vector3.ZERO; P.on = true; P.crouch = false
			var l1 := w.duplicate(); l1.append_array(h.up())
			if not await follow(l1, 5): bad[name_] = "stuck going up at %.1f, x %.1f d %.1f" % [P.pos.y - Ter.H(P.pos.x, P.pos.z), (Vector2(P.pos.x, P.pos.z) - h.corner(0, 0)).dot(h.st.u), (Vector2(P.pos.x, P.pos.z) - h.corner(0, 0)).dot(h.st.n)]; continue
			if not h.over(P.pos): bad[name_] = "not on the roof, %.1f" % (P.pos.y - Ter.H(P.pos.x, P.pos.z)); continue
			var r := P.pos
			for a in 6:      # the low wall holds; so does the stair head
				P.pos = r; P.vel = Vector3.ZERO; P.on = true; P.yaw = a * TAU / 6 + .3; keys[KEY_W] = true; await run(2.5); keys[KEY_W] = false
				if not h.over(P.pos) and not h.shaft(P.pos.x, P.pos.z): bad[name_] = "fell off the roof"; break
			var e := h.on(h.c, -1.2, h.H + 1.66); var f := h.on(h.c, 14, h.H - 6)
			var lo := h.on(h.c, -1.2, h.H + .6)
			if W.ray(lo, Vector3(h.n.x, 0, h.n.y), 3).is_empty(): bad[name_] = "the low wall stops no bullet"
			var over_ := W.ray(e, (f - e).normalized(), 3); if over_ and over_.t < 2: bad[name_] = "cannot see down, %.1f" % over_.t
			var mid := h.sp(.7, 2.5, h.st.r * .5 + 1); var v := W.ray(mid, Vector3.UP, 60); if v.is_empty() or v.t > 2 * h.st.r + .5: bad[name_] = "a bullet goes up through the stairs"
			P.pos = r; P.vel = Vector3.ZERO; P.on = true; var l2 := h.down(r); l2.append(w[2]); l2.append(w[0])
			if not await follow(l2, 5): bad[name_] = "stuck going down at %.1f" % (P.pos.y - Ter.H(P.pos.x, P.pos.z)); continue
			if absf(P.pos.y - Ter.H(P.pos.x, P.pos.z)) > .4 or P.hp < 100: bad[name_] = "came out at %.1f, health %d" % [P.pos.y - Ter.H(P.pos.x, P.pos.z), P.hp]
	for k in bad: print("     ", k, ": ", bad[k])
	ok("up and down", n > 25 and bad.is_empty(), "%d buildings %s, %d bad" % [n, seen, bad.size()])
	var gl := 0; spot_left.clear(); spot_used.clear(); var c := all[0] as Halls.Hall
	for h: Halls.Hall in all: if h.door().distance_to(Vector2(420, 285)) < c.door().distance_to(Vector2(420, 285)): c = h
	await place(c.door().x, c.door().y); await run(3); for l in loot: if l.spot >= attic: gl += 1; if absf(l.pos.y - Ter.H(l.pos.x, l.pos.z) - lofts[l.spot - attic]) > .3: gl -= 1000
	ok("loot on roofs", gl > 1, gl)
func t_roofbots() -> void:
	await arena(); var H := W.halls; var b := bots[0]; var up := 0; var dn := 0; var tried := 0; var t0_ := Time.get_ticks_msec()
	for h: Halls.Hall in H.around(420, 285, 170):
		var w := h.way(); var s := W.nodes[W.nearest(w[0].x, w[0].z)]
		if tried >= 10 or Time.get_ticks_msec() - t0_ > 45000 or h.st == null or h.plug == null or s.distance_to(w[0]) > 40 or not W.los(s + Vector3(0, .7, 0), w[0] + Vector3(0, .7, 0)): continue
		tried += 1; b.pos = s; b.vel = Vector3.ZERO; b.tgt = null; b.alive = true; b.mode = ""; b.zone = zone.i; b.stuck = 0; b.jam = 0; b.wait = 999; var q := h.post(); P.pos = w[0] + (w[0] - w[1]) * 8; P.pos.y = Ter.H(P.pos.x, P.pos.z)
		b.go(q.x, q.y, Ter.H(q.x, q.y) + h.H); await run(75, func(): return h.over(b.pos) and Vector2(b.pos.x, b.pos.z).distance_to(q) < 1)
		if h.over(b.pos): up += 1
		else: print("     up: ", h.i, " H ", h.H, " at ", b.pos.y - Ter.H(b.pos.x, b.pos.z), " point ", b.pi_, " of ", b.path.size()); continue
		b.go(s.x, s.z); await run(75, func(): return b.pos.distance_to(s) < 3)
		if b.pos.distance_to(s) < 6: dn += 1
		else: print("     down: ", h.i, " H ", h.H, " at ", b.pos.y - Ter.H(b.pos.x, b.pos.z), " point ", b.pi_, " of ", b.path.size())
	ok("bots go up", tried > 3 and up >= tried * .9, "%d of %d" % [up, tried]); ok("bots come down", dn >= up * .9, "%d of %d" % [dn, up])
func t_stairpics() -> void:
	RenderingServer.render_loop_enabled = false      # only the last frames before a picture are drawn; needs --fixed-fps 60
	await arena(); vm.visible = false; hud.root.visible = false; var done := {}
	for h: Halls.Hall in W.halls.around(420, 285, 170):
		if h.plug == null or h.st == null or done.has(h.kind) or h.H < 9: continue
		done[h.kind] = true; W.halls.now(h); set_process(false); var R := h.st.r
		var l := [["1room", h.on(h.c, -.6, 1.65), h.sp(1.6, 5, 1.2)], ["2flight", h.sp(1.9, 4.5, 1.65), h.sp(.5, 1.5, 1.6)], ["3turn", h.sp(.6, .7, R + 1.65), h.sp(2.2, 4, 2 * R + .6)], ["4out", h.sp(2, 3.0, h.H - .5 * R + 1.65), h.sp(2, 6, h.H + 1.3)], ["5head", h.sp(5, 6.6, h.H + 1.65), h.sp(1.3, 4, h.H + 1)], ["6view", h.on(h.c, -1.1, h.H + 1.66), h.on(h.c + 4, 14, h.H * .5)]]
		if h.kind == 0: l = [l[0], l[4]]
		for v in l: P.pos = v[1]; cam.position = v[1]; cam.look_at(v[2]); cam.fov = 78; W.halls.tick = 0; W.halls.update(cam.position, false, .2); W.near_models(cam.position, false); await frames(2); RenderingServer.render_loop_enabled = true; await shot("st%d_%s" % [h.kind, v[0]]); RenderingServer.render_loop_enabled = false
		set_process(true); await frames(1)
	ok("pictures", done.size() > 1, done.keys())

# ---------- gear, friends, wounded
## a soldier that stands still where it is put
func dummy(i: int, p: Vector3) -> Bot:
	var b := bots[i]; b.alive = true; b.down = false; b.mode = ""; b.s.rise(); b.pos = p; b.vel = Vector3.ZERO; b.hp = 100; b.armor = 0; b.think = 999; b.tgt = null; b.vis = false; b.path = PackedVector3Array(); b.pi_ = 0; b.wait = 999; b.zone = zone.i; b.cov_t = -9; b.cov_n = 1e9; b.blind = 0; b.help_to = null; b.fol = 1e9; b.last_hit = -99; b.last = p; b.place(); return b
func open_dir() -> Vector3:
	var best := 0.0; var d := Vector3.FORWARD
	for i in 72: var v := Vector3(sin(i * TAU / 72), 0, cos(i * TAU / 72)); var h := W.ray(P.eye(), v, 60); var l: float = h.t if h else 60.0; if l > best: best = l; d = v
	return d
func face(q: Vector3) -> void: var v := q - P.eye(); P.yaw = atan2(-v.x, -v.z); P.pitch = atan2(v.y, Vector2(v.x, v.z).length()); P.rp = 0; P.ry = 0
func t_gear() -> void:
	await arena(); var d := open_dir(); var b := dummy(0, W.ph.resolve(P.pos + d * 1.6, .3, 1.7)); b.yaw = atan2(d.x, d.z); face(b.pos + Vector3(0, 1.2, 0)); await run(.2); face(b.pos + Vector3(0, 1.2, 0)); press(KEY_V); await run(.5)
	ok("knife from the front", b.alive and absf(b.hp - 40) < 1, b.hp); await run(.4); b = dummy(0, W.ph.resolve(P.pos + d * 1.6, .3, 1.7)); b.yaw = atan2(-d.x, -d.z); face(b.pos + Vector3(0, 1.2, 0)); press(KEY_V); await run(.8); ok("knife from behind", not b.alive)
	P.smokes = 2; P.flashes = 1; P.nades = 1; P.thr = "nade"; press(KEY_B); ok("next grenade", P.thr == "smoke", P.thr); b = dummy(1, P.pos + d * 24); b.pos.y = Ter.H(b.pos.x, b.pos.z); ok("sees before", sees(P.eye(), b.eye())); var sm := P.smokes; press(KEY_G); await run(.1); ok("thrown", nades.size() == 1 and P.smokes == sm - 1); nades[0].p = P.pos + d * 12 + Vector3(0, .5, 0); nades[0].v = Vector3.ZERO; await run(4.5)
	ok("smoke hides", gear.clouds.size() == 1 and not sees(P.eye(), b.eye()), "%.1f m" % gear.smoke(P.eye(), b.eye())); b.think = 0; b.yaw = atan2(d.x, d.z); grace = 0; await run(1); ok("bot does not see through", b.tgt == null); b.think = 999; await run(14); ok("smoke goes", gear.clouds.is_empty() and sees(P.eye(), b.eye()))
	P.thr = "flash"; b = dummy(1, P.pos + d * 14); b.yaw = atan2(d.x, d.z); face(b.pos + Vector3(0, 2.0, 0)); press(KEY_G); await run(2.2); ok("flash blinds", b.blind > t + .5, "%.1f s" % (b.blind - t)); lob("flash", P.eye() + d * 3, Vector3.ZERO, .1, b); await run(.3); ok("blinds the player", P.blind > t + 1, "%.1f s" % (P.blind - t)); await run(5)
	P.scans = 1; press(KEY_Q); ok("scanner", gear.scan > 10 and P.scans == 0); hud.mini.queue_redraw(); await frames(3)
	b = dummy(1, P.pos + d * 18); b.pos.y = Ter.H(b.pos.x, b.pos.z); P.hp = 100; P.armor = 0; b.nades = 1; b.throw_at(P.pos, "nade"); await run(2.8); ok("bot grenade lands", P.hp < 100, "hp %.0f" % P.hp); P.hp = 1e9
	var hid := 0; var n := 0      # cover: from places in the street
	for i in W.within(420, 285, 150):
		if i % 5 or n >= 25: continue
		b = dummy(2, W.nodes[i]); var e := b.pos + Vector3(cos(i) * 22, 1.6, sin(i) * 22); if not W.los(b.eye(), e): continue
		n += 1; if b.hide_from(e): hid += 1; if W.los(b.cov + Vector3(0, 1, 0), e): hid -= 100
	ok("finds cover", hid > n * .3, "%d of %d" % [hid, n]); b.cov_t = -9
	var hp_ := P.pos
	for i in W.within(420, 285, 150):
		var nx: Vector3 = W.nodes[W.links[i]]; b = dummy(3, W.nodes[i]); P.pos = b.pos + (nx - b.pos).normalized() * 14; P.pos.y = Ter.H(P.pos.x, P.pos.z)
		if W.los(P.eye(), b.eye()) and b.hide_from(P.eye()): hp_ = P.pos; break
	d = (b.pos - P.pos).normalized(); b.cov_t = -9; b.think = 0; b.cov_n = 0; b.cool = 0; b.yaw = atan2(d.x, d.z); b.meds = 2; P.hp = 1e9; var saw := false; grace = 0; b.hp = 90
	for i in 40: await run(.5); damage(b, 0.0 if b.hp < 50 else 25.0, P); saw = saw or b.cov_t > t; if saw and b.hp > 65 and b.meds < 2: break
	ok("hurt bot hides and bandages", saw and b.meds < 2, "meds %d hp %.0f hid %s" % [b.meds, b.hp, saw])

func t_squad() -> void:
	Config.squad = 3; lobby(); await run(.1); ok("teams", squad == 3); fly(); var m := bots.filter(func(b): return b.friend(P)); ok("three friends", m.size() == 3 and teams() == 25, teams()); await run(60, func(): return pl.t * VP > 1240); P.jp = true; await run(90, func(): return P.mode == ""); await run(12)
	var far_ := 0.0; for b in m: far_ = maxf(far_, b.pos.distance_to(P.pos))
	ok("they land beside the player", far_ < 40 and m.all(func(b): return b.mode == ""), "%.0f m" % far_)
	await arena(); Config.squad = 3; await arena(); m = bots.filter(func(b): return b.friend(P)); for b in m: b.pos = P.pos + Vector3(3, 0, 3); b.place()
	keys[KEY_W] = true; P.yaw = -PI / 2; P.lock_run = true; await run(14); keys[KEY_W] = false; await run(6); far_ = 0; for b in m: far_ = maxf(far_, b.pos.distance_to(P.pos))
	for b in m: print("     mate ", b.pos.distance_to(P.pos), " path ", b.pi_, "/", b.path.size(), " tgt ", b.tgt != null, " jam ", b.jam)
	ok("they come along", far_ < 15, "%.0f m" % far_); press(KEY_J); ok("wait here", m[0].stay); var w: Vector3 = m[0].pos; keys[KEY_W] = true; await run(5); keys[KEY_W] = false; ok("and stay", m[0].pos.distance_to(w) < 4, "%.1f m" % m[0].pos.distance_to(w)); press(KEY_J)
	var h0: float = m[0].hp; damage(m[0], 50, P); ok("no harm to friends", m[0].hp == h0); await run(4)
	P.armor = 0; P.hp = 10; damage(P, 50, bots[0]); ok("wounded, not out", P.down and P.alive and not over); var hp0 := P.hp; await run(20, func(): return not P.down); ok("helped up", P.up() and P.hp >= 40, "hp %.0f" % P.hp)
	var a: Bot = m[1]; a.armor = 0; a.hp = 5; damage(a, 50, bots[0]); for q in [m[0], m[2]]: q.stay = true; q.pos = P.pos + Vector3(-60, 0, 0); q.think = 999; q.blind = 1e9
	ok("friend down", a.down); P.pos = a.pos + Vector3(.8, 0, 0); keys[KEY_E] = true; await run(5); keys[KEY_E] = false; ok("player helps", a.up(), "help %.1f" % a.help)
	kill(a, bots[0], false, false); ok("friend out", not a.alive and not over); P.money = 5000; make_offers(); buy(offers.size() - 1); ok("bought back", a.alive and a.mode == "drop"); await run(25, func(): return a.mode == ""); ok("lands again", a.mode == "" and a.pos.distance_to(P.pos) < 60)
	var e := bots[0]; var e2 := bots[1]; ok("enemy teams", e.friend(e2) and not e.friend(bots[4])); for i in 4: bots[i].blind = 0; bots[i].alive = true; bots[i].down = false; bots[i].mode = ""; bots[i].hp = 50; bots[i].armor = 0
	damage(e, 500, P); ok("enemy wounded first", e.down and e.alive); for i in [1, 2, 3]: damage(bots[i], 500, P)
	ok("whole team out", not e.alive and not bots[3].alive); kill(P, bots[5], false, false); await run(3); ok("looks on", not over and spec != null and spec.friend(P)); await frames(4)
	for b in bots: if b.alive and not b.friend(P): b.down = false; kill(b, m[0], false, false)
	ok("team wins", over and win and P.place == 1)

func t_cars() -> void:
	Config.squad = 3; await arena(); await run(1.0); var n := 0; for l in loot: if l.kind == "car": n += 1
	ok("cars near", n > 0, n); var l: Loot = null
	for e in loot: if e.kind == "car" and (l == null or e.pos.distance_to(P.pos) < l.pos.distance_to(P.pos)): l = e
	var side := Vector3(cos(l.yaw), 0, -sin(l.yaw)); var q := l.pos + side * 3; q.y += 1; var h := W.ray(q, -side, 6); ok("stops bullets", not h.is_empty() and h.collider.has_meta("car"), h.get("t", -1)); P.pos = W.ph.resolve(l.pos + side * .3, .36, 1.75); ok("stops people", P.pos.distance_to(l.pos) > .8, "%.1f" % P.pos.distance_to(l.pos))
	P.pos = l.pos + side * 1.6; P.yaw = atan2(side.x, side.z); var m := bots.filter(func(b): return b.friend(P)); for b in m: b.mode = ""; b.pos = P.pos + side * 2; b.stay = false
	await run(.1); ok("prompt", "מכונית" in msg, msg); press(KEY_E); ok("gets in", not P.ride.is_empty() and P.ride.car); ok("friends too", m.all(func(b): return b.mode == "car"))
	var best := 0.0; var a0: float = P.ride.yaw      # looks for the longest way out
	for i in 24: var v := Vector3(-sin(a0 + i * TAU / 24), 0, -cos(a0 + i * TAU / 24)); var r := W.ray(P.pos + Vector3(0, .8, 0), v, 200); var t_: float = r.t if r else 200.0; if t_ > best: best = t_; P.ride.yaw = a0 + i * TAU / 24
	P.yaw = P.ride.yaw; var p := P.pos; keys[KEY_W] = true; var top := 0.0; var inside := 0
	for i in 60: await run(.1); top = maxf(top, P.ride.v); if W.ph.in_house(P.pos.x, P.pos.z, -.2 if false else 0.0): inside += 1
	ok("drives", top > 10 and P.pos.distance_to(p) > 20, "%.0f km/h, %.0f m" % [top * 3.6, P.pos.distance_to(p)]); ok("not through houses", inside == 0, inside); ok("camera outside walls", not W.ph.in_house(cam.position.x, cam.position.z) or cam.position.y > P.pos.y + 3)
	keys[KEY_W] = false; keys[KEY_SPACE] = true; await run(3); keys[KEY_SPACE] = false; ok("brakes", absf(P.ride.v) < .5)
	# against walls from many sides
	R_.seed = 4; var bad := 0
	for i in 14: P.hp = 100; P.ride.l.hp = Cars.HP; P.pos = W.nodes[W.within(420, 285, 150)[i * 7]]; P.ride.yaw = R_.randf() * TAU; P.ride.v = 0; keys[KEY_W] = true; keys[KEY_A] = i % 3 == 1; await run(3.0); if W.ph.in_house(P.pos.x, P.pos.z) or P.pos.y < Ter.H(P.pos.x, P.pos.z) - .4: bad += 1
	keys[KEY_W] = false; keys[KEY_A] = false; ok("stays out of walls", bad == 0, bad); var hp0: float = P.ride.l.hp; P.hp = 100; P.armor = 0; damage(P, 40, bots[0]); ok("car takes the bullets", P.hp > 80 and P.ride.l.hp < hp0, "hp %.0f" % P.hp)
	P.ride.v = 0; await run(.5); press(KEY_E); ok("gets out", P.ride.is_empty() and m.all(func(b): return b.mode == "")); await run(1); var c: Loot = null
	for e in loot: if e.kind == "car" and e.pos.distance_to(P.pos) < 4: c = e
	ok("car stands there", c != null and c.solid.size() == 1 and W.free_at(P.pos.x, P.pos.z, 0)); var b := dummy(0, P.pos + Vector3(30, 0, 0)); c.pos = c.pos; mount(c); var fr := 0.0
	for i in W.within(P.pos.x, P.pos.z, 120):      # a free stretch of street
		var u := W.nodes[W.links[i]] - W.nodes[i]; var y := atan2(-u.x, -u.z); var r := W.ray(W.nodes[i] + Vector3(0, .8, 0), Vector3(-sin(y), 0, -cos(y)), 60); var l_: float = r.t if r else 60.0
		if l_ > fr: fr = l_; P.pos = W.nodes[i]; P.ride.yaw = y
	P.ride.v = 15.0; b.pos = P.pos + Vector3(-sin(P.ride.yaw), 0, -cos(P.ride.yaw)) * 4; await run(.4); ok("runs people over", b.hp < 60 or b.down, b.hp)
	P.hp = 100; P.armor = 100; P.ride.l.hp = 1; damage(P, 10, bots[4]); await run(.3); ok("blows up", P.ride.is_empty() and not loot.has(c), "hp %.0f" % P.hp)
var R_ := RandomNumberGenerator.new()

func t_zip() -> void:
	Config.squad = 3; await arena(); var n := 0; var bad := {}; var ridden := 0; var t0_ := Time.get_ticks_msec()
	for c in [Vector2(420, 285), Vector2(-900, -400), Vector2(-300, 500), Vector2(900, -300)]:
		await place(c.x, c.y); zips.clear()
		for i in 60: zips.tick = 0; zips.update(P.pos, .1)
		n += zips.list.size(); print("     at ", c, ": ", zips.list.size(), " cables ", zips.list.map(func(z): return roundi(z.a.distance_to(z.b))))
		for z in zips.list.slice(0, 5):
			for e in [[z.a, z.b, z.o], [z.b, z.a, z.h]]:
				if Time.get_ticks_msec() - t0_ > 40000: break
				if not zips.list.has(z): continue      # its houses were put away meanwhile
				P.hp = 100; P.pos = e[0] - Vector3(0, Zips.UP - .05, 0); P.vel = Vector3.ZERO; P.on = true; await run(.2); ridden += 1
				if not zips.list.has(z): ridden -= 1; continue
				if zip_at.is_empty(): bad["no prompt at %s, %.1f, down %s climb %s ride %s zip %s mode %s in list %s here %s" % [e[0], P.pos.y - e[0].y, P.down, P.climb, P.ride.is_empty(), P.zip.is_empty(), P.mode, zips.list.has(z), P.pos]] = 1; continue
				press(KEY_E)
				if P.zip.is_empty(): bad["E picks something else: " + msg] = 1; continue
				await run(12, func(): return P.zip.is_empty()); await run(.8); var y := P.pos.y - Ter.H(P.pos.x, P.pos.z)
				if not e[2].over(P.pos) and not e[2].shaft(P.pos.x, P.pos.z): bad["ends at %.1f, roof %.1f" % [y, e[2].H]] = 1
	for k in bad: print("     ", k)
	ok("cables", n > 6, n); ok("ride both ways", ridden > 8 and bad.is_empty(), "%d rides, %d bad" % [ridden, bad.size()])
	var z: Dictionary = zips.list[0]; P.pos = z.a - Vector3(0, Zips.UP, 0); var m := bots.filter(func(b): return b.friend(P)); for b in m: b.pos = P.pos; b.stay = false; b.mode = ""
	await run(.1); start_zip([z.a, z.b]); await run(14); ok("friends follow", m.all(func(b): return b.pos.distance_to(P.pos) < 25 and absf(b.pos.y - P.pos.y) < 3), m.map(func(b): return roundi(b.pos.distance_to(P.pos))))
	start_zip([z.b, z.a]); await run(1.5); press(KEY_SPACE); await run(.2); ok("lets go", P.zip.is_empty())

## one picture of the running game after a moment without drawing; needs --fixed-fps 60, and no particles older than a few frames
func snap(n: String, sec := .4) -> void:
	RenderingServer.render_loop_enabled = false; await frames(int(sec * 60)); RenderingServer.render_loop_enabled = true; await frames(4); get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], .9); RenderingServer.render_loop_enabled = false
func t_newpics() -> void:
	RenderingServer.render_loop_enabled = false; Config.squad = 3; await arena(); P.hp = 100; var m := bots.filter(func(b): return b.friend(P)); await run(1.2); var d := open_dir(); P.yaw = atan2(-d.x, -d.z); P.pitch = -.1; var r := Vector3(-d.z, 0, d.x)
	dummy(NB - 1, P.pos + d * 3.4 + r * .4); m[2].yaw = atan2(d.x, d.z) + .9; m[2].down = true; await snap("n1down", .8); m[2].down = false; for b in m: b.pos = P.pos - d * 5; b.board(false); b.stay = true
	for i in 3: vm.cut_ = 0; press(KEY_V); await snap("n2knife%d" % i, .1 + i * .1); await run(1)
	burst(P.pos + d * 14); await run(3.0); await snap("n3smoke", .1); gear.clouds.clear(); await run(5)
	var e: Loot = null
	for i in W.within(P.pos.x, P.pos.z, 90): e = cars.park(i, 3); if e: break
	P.pos = e.pos + Vector3(cos(e.yaw), 0, -sin(e.yaw)) * 4.8; P.yaw = e.yaw + PI / 2 + .3; P.pos.y = Ter.H(P.pos.x, P.pos.z); await snap("n4car", .6); mount(e); await run(1); await snap("n5drive", .1); keys[KEY_W] = true; await run(1.5); await snap("n6drive", .1); keys[KEY_W] = false; P.ride.v = 0; dismount(); await run(.3); show_map(true); gear.scan = 9; await snap("n7map", .1); show_map(false)
	ok("pictures", true)
func burst(p: Vector3) -> void: gear.burst_smoke(p)

func t_weather() -> void:
	await arena(); var want := {"day": [0.0, 1.0], "dusk": [.5, .9], "night": [1.0, .6], "rain": [.3, .72]}
	for k in want: weather.make(k); await run(.6); ok(k, sight == want[k][1] and weather.rain.visible == (k == "rain"), sight)
	await run(1.5); var c := cam.position; var hit := 0
	for i in 60: await frames(1)
	for x in range(-10, 11): for z in range(-10, 11):
		var a := floori(c.x / .75) + x; var b := floori(c.z / .75) + z; var h := W.ray(Vector3((a + .5) * .75, c.y + 60, (b + .5) * .75), Vector3.DOWN, 90); var y: float = h.position.y if h else -500.0
		if absf(weather.tops[posmod(b, 32) * 32 + posmod(a, 32)] - y) < .1: hit += 1
	ok("rain knows the roofs", hit > 420, "%d of 441" % hit); ok("rain is heard", sfx.rain.playing); weather.make("night"); await frames(40); ok("rain stops", not sfx.rain.playing and not weather.rain.visible); ok("lamps found", weather.at.size() > 40, weather.at.size())
	var d := open_dir(); var b := dummy(0, P.pos + d * 52); b.pos.y = Ter.H(b.pos.x, b.pos.z); b.yaw = atan2(d.x, d.z); b.k = "rifle"; grace = 0; var clear_ := sees(b.eye(), P.eye()); b.think = 0; b.sense(); var a := b.tgt == P; press(KEY_L); await frames(4); b.tgt = null; b.pos = P.pos + d * 52; b.sense(); ok("dark hides, the light gives away", clear_ and not a and b.tgt == P, "%s %s %s" % [clear_, a, b.tgt == P])
	Config.sky = "any"; var o := {}
	for i in 300: var k := Weather.pick(); o[k] = o.get(k, 0) + 1
	ok("all kinds come", o.size() == 4, o); Config.sky = "night"; lobby(); ok("the chosen one", weather.kind == "night")
func t_rank() -> void:
	ok("start", Profile.rank() == 0 and not Profile.opened(1)); ok("steps", Profile.rank(399) == 0 and Profile.rank(400) == 1 and Profile.rank(1200) == 2 and Profile.rank(10000000) == 15); Profile.choose(3); ok("closed colours stay closed", Profile.d.skin == 0)
	Config.squad = 3; await arena(); P.kills = 4; dmg = 520; P.saves = 1; P.place = 6; finish(false, bots[0]); await run(4, func(): return menu.page == "end"); ok("points", Profile.d.xp == Profile.last.xp and Profile.d.xp > 500 and Profile.d.games == 1, Profile.last); ok("rank up", Profile.last.b == 1 and Profile.last.open == ["חול"])
	menu.open("prof", 2); menu.key(KEY_ENTER); ok("chosen in the menu", Profile.d.skin == 1 and menu.page == "prof"); menu.pick(9); menu.key(KEY_ENTER); ok("closed one refused", Profile.d.skin == 1); vm.arm(Guns.make("rifle")); await frames(2); var n := 0
	for m in ViewModel.vmats.values(): if m is ShaderMaterial and m.get_shader_parameter("paint").a == 1: n += 1
	ok("the weapon is painted", n > 0, n); menu.open("main"); ok("menu", menu.btns.size() == 10, menu.btns.size())
func t_skypics() -> void:
	RenderingServer.render_loop_enabled = false; Config.squad = 0; await arena(); P.hp = 100; var d := open_dir(); P.yaw = atan2(-d.x, -d.z); P.pitch = .03; weather.make("dusk"); await snap("w_dusk", 1.2); weather.make("rain"); await snap("w_rain", 1.2); weather.make("night"); await snap("w_night", 1.5); weather.toggle(); P.yaw += 1.2; await snap("w_torch", 1); weather.make("day"); P.yaw = -2.2; P.slots[0] = Guns.make("rifle"); Profile.d.skin = 5; vm.arm(P.slot()); await snap("w_red", 1.2); Profile.d.skin = 9; ViewModel.paint(); P.slots[0] = Guns.make("smg"); vm.arm(P.slot()); await snap("w_raanana", 1); ok("pictures", true)
func t_menupics() -> void:
	RenderingServer.render_loop_enabled = false; weather.make("dusk"); Config.squad = 3; Config.sky = "dusk"; Profile.d.merge({xp = 9000, games = 14, wins = 2, kills = 41, dmg = 8800, saves = 6, time = 7000, best = 1, most = 9, skin = 2}, true); menu.page = ""; menu.open("main"); stage.team(); await snap("k_main", 1.5); ViewModel.paint(); menu.open("prof", 3); await snap("k_prof", 2); menu.open("set"); await snap("k_set", 2); menu.open("keys"); await snap("k_keys", 1)
	menu.loading("מצייר את העיר מרחוק", .6); menu.load_q = .5; await snap("k_load", .2); ok("pictures", true)
func t_endpics() -> void:
	RenderingServer.render_loop_enabled = false; Config.squad = 3; Profile.d.xp = 9000; await arena(); P.kills = 4; dmg = 520; P.saves = 1; P.place = 6; finish(false, bots[0]); await run(4, func(): return menu.page == "end"); await snap("k_end", 3.5); Config.sky = "rain"; lobby(); await snap("k_lobby", .5); ok("pictures", true)
func t_hudpics() -> void:
	RenderingServer.render_loop_enabled = false; Config.squad = 3; lobby(); fly(); await run(1.5); await snap("h_fly", 1.8); Config.squad = 3; await arena(); var m := bots.filter(func(b): return b.friend(P)); var d := open_dir(); P.yaw = atan2(-d.x, -d.z); P.pitch = -.04; var r := Vector3(-d.z, 0, d.x)
	for i in 3: dummy(NB - 3 + i, P.pos + d * (6 + i * 3) + r * (i * 2.4 - 3)).yaw = P.yaw
	m[1].hp = 55; P.kills = 3; P.armor = 120; P.hp = 78; P.scans = 1; P.slots = [Guns.make("rifle", 3), Guns.make("sniper", 1), Guns.make("pistol")]; P.res["רובה"] = 140; vm.arm(P.slot()); P.slot().ammo = 27; await run(1.5); mark_at = P.pos + d * 90 + r * 20; bots[3].loud = t; tell(bots[2], bots[1], "", true); tell(bots[4], P, "", false); tell(bots[5], bots[6], "gas", false); tell(m[0], bots[8], "down", false); hud.medal("חיסלת את %s" % bots[4].name, ["$200", "פגיעה בראש", "82 מ׳"], UI.RED); P.hm_t = .3; P.dir = P.yaw + 1.2; P.dir_t = 1.2; hud.number(P.pos + d * 12 + Vector3(0, 1.8, 0), 54, "h"); big("האזור מצטמצם"); await snap("h_fight", .25)
	P.hp = 22; P.slot().ammo = 4; big_t = 0; await snap("h_low", 2.8); P.money = 850; shop(true); set_process(false); hud.root.queue_redraw(); await snap("h_shop", .02); set_process(true); shop(false); show_map(true); await snap("h_map", .3); ok("pictures", true)

func t_fxpics() -> void:
	RenderingServer.render_loop_enabled = false; await arena(); var d := open_dir(); P.yaw = atan2(-d.x, -d.z); P.pitch = -.03; P.slots[0] = Guns.make("rifle"); P.cur = 0; vm.arm(P.slot()); Profile.d.skin = 0; await run(1.2); M.l = true; await run(.32); await snap("f_shot", .02); await snap("f_shot2", .09); M.l = false
	fx.boom(P.pos + d * 14); await snap("f_boom1", .04); await snap("f_boom2", .15); await snap("f_boom3", .7); ok("pictures", true)

## streets all over the city from eye height, the screen hidden: how does it look? RR_FROM=0..1 takes half of them
const PLACES := [[Vector2(420, 285), 0], [Vector2(80, 215), 0], [Vector2(-700, -250), 0], [Vector2(-1500, 100), 0], [Vector2(1000, -300), 0], [Vector2(-200, -900), 0], [Vector2(700, 800), 0], [Vector2(-1000, 700), 0], [Vector2(1300, -1500), 0], [Vector2(300, -100), 0], [Vector2(-2300, -600), 0], [Vector2(0, 0), 0]]
func t_citypics() -> void:
	RenderingServer.render_loop_enabled = false; await arena(); vm.scale = Vector3.ONE * .001; hud.root.visible = false; var k := int(OS.get_environment("RR_FROM"))
	for i in range(k * 6, k * 6 + 6):
		var c: Vector2 = PLACES[i][0]; var n := W.nearest(c.x, c.y); await place(W.nodes[n].x, W.nodes[n].z); var o: Vector3 = W.nodes[W.links[n]] - W.nodes[n]; P.yaw = atan2(-o.x, -o.z) + .3; P.pitch = .03; await frames(30); hud.root.visible = false; print("at ", i, " ", P.pos, " ", W.street(P.pos.x, P.pos.z)); await snap("c%d" % i, .2)
	ok("pictures", true)

## the hand-made buildings on Ahuza
func t_landpics() -> void:
	RenderingServer.render_loop_enabled = false; await arena(); vm.scale = Vector3.ONE * .001; var l := [[Vector2(400, 284), Vector2(372, 305)], [Vector2(330, 262), Vector2(300, 228)], [Vector2(310, 262), Vector2(292, 285)], [Vector2(520, 312), Vector2(480, 335)], [Vector2(560, 322), Vector2(590, 300)], [Vector2(-20, 190), Vector2(-60, 160)]]
	for i in l.size():
		var c: Vector2 = l[i][0]; await place(c.x, c.y); var d: Vector2 = l[i][1] - c; P.yaw = atan2(-d.x, -d.y); P.pitch = .16; await frames(30); hud.root.visible = false; await snap("l%d" % i, .2)
	ok("pictures", true)

## what scripts/dress.gd adds: a sign, a traffic light and a wall from close, the wall also at night; how long it takes
func t_dresspics() -> void:
	RenderingServer.render_loop_enabled = false; await arena(); vm.scale = Vector3.ONE * .001; await place(110, 215); var i := 0; var worst := 0.0; var all := 0.0; var near := P.pos
	for b in W.blocks.values():
		var c := Node3D.new(); for k in ["plain", "mark", "name0", "name1", "name2", "num"]: if b.n.has_node(k): c.add_child(b.n.get_node(k).duplicate())
		var t0 := Time.get_ticks_usec(); Dress.make(c, []); var ms := (Time.get_ticks_usec() - t0) / 1000.0; worst = maxf(worst, ms); all += ms; c.free()
	print("dress  blocks ", W.blocks.size(), " mean ms ", all / W.blocks.size(), " worst ", worst)
	for k in ["d_sign", "d_light", "d_pane"]:
		var best := Transform3D(Basis(), Vector3(1e6, 0, 0)); var n := 0
		for b in W.blocks.values():
			var e: MultiMeshInstance3D = b.n.get_node_or_null(k); if e == null: continue
			n += e.multimesh.instance_count
			for j in e.multimesh.instance_count: var q := e.multimesh.get_instance_transform(j); if q.origin.distance_to(near) < best.origin.distance_to(near) and q.origin.y - Ter.H(q.origin.x, q.origin.z) < 2.6: best = q
		print("dress  ", k, " ", n, " nearest ", best.origin); var z := best.basis.z.normalized(); var x := best.basis.x.normalized(); P.pos = best.origin + z * 5.5 + x * 1.5; P.pos.y = Ter.H(P.pos.x, P.pos.z); var d := best.origin - P.pos; P.yaw = atan2(-d.x, -d.z); P.pitch = .1; await frames(12); hud.root.visible = false; await snap("d%d" % i, .2); i += 1
	weather.make("night"); await frames(30); hud.root.visible = false; await snap("d3", .2); weather.make("rain"); await place(80, 215); await frames(30); hud.root.visible = false; await snap("d4", .2); ok("pictures", true)

## the places the menu could be filmed at
func t_stagepics() -> void:
	RenderingServer.render_loop_enabled = false; print(W.D.stops.map(func(s): return [s.n, roundi(s.x), roundi(s.z)])); Config.squad = 3; menu.root.visible = false; weather.make("dusk")
	for i in Stage.SPOTS.size(): stage.shot = ""; stage.place(i); stage.view("team"); W.stream(stage.at.x, stage.at.z); await snap("s%d" % i, .6)
	ok("pictures", true)

## how long the change to full models near the player takes (trees, cars, street furniture), over 60 steps along the streets
func t_models() -> void:
	RenderingServer.render_loop_enabled = false; await arena(); await place(110, 215); var worst := 0.0; var all := 0.0; var n := 0
	for i in 60:
		var t0 := Time.get_ticks_usec(); W.near_models(Vector3(110 + sin(i * .2) * 60, 0, 215 + cos(i * .3) * 40), false); var ms := (Time.get_ticks_usec() - t0) / 1000.0; all += ms; worst = maxf(worst, ms)
	for k in W.full: n += W.full[k].m.visible_instance_count
	print("dress  near models mean ms ", all / 60, " worst ", worst, " shown ", n); ok("models near the player", n > 0 and all / 60 < 8)

# ---------- two copies of the game, connected: tests/net.sh. RR_ROLE is host or guest; they wait for each other with small files
func flag(n: String, v = "1") -> void: var f := FileAccess.open(out + "/net_" + n, FileAccess.WRITE); f.store_string(var_to_str(v)); f.close()
func has_flag(n: String) -> bool: return FileAccess.file_exists(out + "/net_" + n)
## waits in real time, the game goes on by itself
func till(f: Callable, sec := 20.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000:
		if f.call(): return true
		await get_tree().process_frame
	return false
func rest(sec: float) -> void: await till(func(): return false, sec)
func meet(n: String, v = "1") -> Variant:      # both arrive here, and each hears what the other says
	var me_ := "h" if OS.get_environment("RR_ROLE") == "host" else "g"; var he := "g" if me_ == "h" else "h"; flag(n + "_" + me_, v); await till(func(): return has_flag(n + "_" + he), 60); await rest(.05); return str_to_var(FileAccess.get_file_as_string(out + "/net_" + n + "_" + he))
func still(b: Bot, p: Vector3) -> void: b.mode = ""; b.s.chute.visible = false; b.pos = p; b.pos.y = Ter.H(p.x, p.z); b.hp = 100; b.armor = 0; b.think = 1e9; b.tgt = null; b.path = PackedVector3Array(); b.wait = 1e9; b.zone = zone.i; b.vel = Vector3.ZERO; b.stay = true; b.place()
func aim_at(p: Vector3) -> void: var v := p - P.eye(); P.yaw = atan2(-v.x, -v.z); P.pitch = atan2(v.y, Vector2(v.x, v.z).length()); P.rp = 0; P.ry = 0

## with RR_RELAY both halves go through the room server instead (server/tests/local.mjs)
var code_ := ""
func opens() -> void:
	if not Net.relay(): net.open_room(); await meet("open"); return
	net.open_far(); await till(func(): return net.far() == null or net.far().code != ""); await meet("open", net.far().code if net.far() else "")
func joins() -> void: code_ = str(await meet("open")); net.join(code_ if Net.relay() else "127.0.0.1")
func t_net() -> void:
	var H := OS.get_environment("RR_ROLE") == "host"; Config.name = "דנה" if H else "יואב"; Config.squad = 2; Engine.max_fps = 60
	# finding each other
	if Net.relay():
		if H: await opens(); menu.open("room"); ok("room has a code", net.far() and Net.is_code(net.far().code) != "", net.far().code)
		else:
			net.join("000000"); ok("no such room", await till(func(): return net.peer == null, 14) and net.say.begins_with("אין חדר"), net.say); code_ = await meet("open"); menu.open("net"); menu.enter(code_.insert(3, " "))
	elif H: ok("room opens", net.open_room()); menu.open("room"); await meet("open")
	else:
		net.join("abc"); ok("wrong address is refused", net.peer == null and net.say != ""); await meet("open"); menu.open("net"); ok("room is found", await till(func(): return net.found.size() == 1), net.found.values())
		if net.found: menu.enter(net.found.values()[0][1])
	ok("connected", await till(func(): return net.link != 0), net.say); ok("name", net.other == ("יואב" if H else "דנה"), net.other); await rest(.2); ok("page", menu.page == "room", menu.items.map(func(e): return e[0]))
	await meet("ready")
	if H: menu.items[0][1].call(1)
	ok("both in the lobby", await till(func(): return state == "lobby")); var o: Dictionary = await meet("seed", {seed = seed_, x = zone.nx, sky = weather.kind, squad = squad}); ok("same match", o.seed == seed_ and absf(o.x - zone.nx) < .01 and o.sky == weather.kind and o.squad == squad, o)
	if H: await rest(1); press(KEY_SPACE)
	else: press(KEY_SPACE); ok("only the host starts", state == "lobby")
	ok("both fly", await till(func(): return state == "play")); ok("everybody is there", bots.size() == NB and net.mate != null and net.mate.friend(P) and net.mate.name == net.other, bots.size())
	ok("same names", str(await meet("names", bots.slice(0, NB - 1).map(func(b): return b.name + str(b.team)))) == str(bots.slice(0, NB - 1).map(func(b): return b.name + str(b.team))))
	# out of the plane together
	await till(func(): return pl.t * VP > 1240 - (0 if H else 40), 40); P.jp = true; ok("falls", await till(func(): return P.mode == "fall", 5)); ok("the friend falls too", await till(func(): return net.mate.mode == "fall", 8)); P.pitch = -1.2; ok("lands", await till(func(): return P.mode == "", 60), hood); ok("the friend lands", await till(func(): return net.mate.mode == "", 30))
	await meet("down"); if not H: await place(net.mate.pos.x + 3, net.mate.pos.z + 1)
	# an empty stage for the rest
	if H: for b in bots: if not b is Puppet: still(b, Vector3(-2500 + b.num * 3, 0, -1500))
	await meet("stage"); await place(420 if H else 423, 285); grace = 1e9; net.mate.safe = 1e9; zone.r = 5000.0; zone.nr = 4000.0; zone.left = 1e4; await rest(1.5); var q: Vector3 = await meet("pos", P.pos); ok("the friend stands where he stands", q.distance_to(net.mate.pos) < .3, q.distance_to(net.mate.pos))
	# walking and jumping, seen by the other
	if H:
		await meet("walk"); var p0 := net.mate.pos; var top := 0.0; var t0 := Time.get_ticks_msec(); var worst := 0.0; var last := net.mate.pos
		while Time.get_ticks_msec() - t0 < 3500: await get_tree().process_frame; top = maxf(top, net.mate.pos.y - Ter.H(net.mate.pos.x, net.mate.pos.z)); worst = maxf(worst, net.mate.pos.distance_to(last)); last = net.mate.pos
		ok("seen walking", net.mate.pos.distance_to(p0) > 5, net.mate.pos.distance_to(p0)); ok("seen jumping", top > .5, top); ok("moves smoothly", worst < .6, worst); ok("speed is known", net.mate.vel.length() < .5, net.mate.vel.length())
	else: P.yaw = PI / 2; await meet("walk"); keys[KEY_W] = true; await rest(1.5); P.jp = true; await rest(1); keys[KEY_W] = false; await rest(1)
	q = await meet("pos2", P.pos); ok("still in the same place", q.distance_to(net.mate.pos) < .3, q.distance_to(net.mate.pos))
	# the guest shoots a bot
	var d := Vector3(1, 0, 0); var best := 0.0
	if not H: for i in 72: var v := Vector3(sin(i * TAU / 72), 0, cos(i * TAU / 72)); var h := W.ray(P.eye(), v, 60); var l: float = h.t if h else 60.0; if l > best and absf(Ter.H(P.pos.x + v.x * 12, P.pos.z + v.z * 12) - P.pos.y) < .6: best = l; d = v
	q = await meet("target", P.pos + d * 12); var b := bots[0]; b.hp = 100
	if H: still(b, q); await rest(1); b.pos = q; b.pos.y = Ter.H(q.x, q.z); await meet("shoot"); ok("bot is hit by the guest", await till(func(): return b.hp < 100 or not b.alive, 10), b.hp); ok("bot dies", await till(func(): b.tgt = null; b.cov_t = -9; b.pos = Vector3(q.x, b.pos.y, q.z); return not b.alive, 20), b.hp); ok("kill is the guest's", net.mate.kills == 1, net.mate.kills); ok("the shots are heard", t - net.mate.loud < 12)
	else:
		await meet("shoot"); ok("the bot is seen", await till(func(): return b.pos.distance_to(P.pos + d * 12) < 1.5), b.pos.distance_to(P.pos + d * 12)); P.slots = [Guns.make("rifle"), null, null]; vm.arm(P.slot()); P.res["רובה"] = 200; var m0 := P.money
		for i in 14: aim_at(b.s.hits()[1][0]); M.l = true; M.lp = true; await rest(.35); M.l = false; if not b.alive: break; await rest(.15)
		ok("bot falls here too", not b.alive and P.kills == 1, P.kills); ok("money", P.money == m0 + 200, P.money - m0)
	ok("left", (await meet("left", left)) == left, left)
	# a bot hurts the guest; wounded, helped up by the host
	if H: damage(net.mate, 40, bots[4]); await meet("hurt"); ok("health is known", await till(func(): return net.mate.hp < 100 or net.mate.armor < 50), [net.mate.hp, net.mate.armor]); damage(net.mate, 500, bots[4]); ok("the guest falls", await till(func(): return net.mate.down)); await rest(1); await meet("fell"); P.pos = net.mate.pos + Vector3(1, 0, 0); await rest(.4); keys[KEY_E] = true; ok("helped up", await till(func(): return not net.mate.down, 12)); keys[KEY_E] = false
	else: ok("hurt", await till(func(): return P.hp < 100 or P.armor < 50), [P.hp, P.armor]); await meet("hurt"); ok("wounded", await till(func(): return P.down)); await rest(1); ok("bleeds", P.hp < 100 and P.hp > 50, P.hp); await meet("fell"); ok("up again", await till(func(): return not P.down, 15)); ok("with some health", P.hp >= 45 and P.hp <= 60, P.hp)
	# the other way round
	await meet("swap")
	if H: P.hp = 100; P.armor = 0; damage(P, 500, bots[4]); ok("host wounded", P.down); await meet("fell2"); ok("the guest helps", await till(func(): return not P.down, 15), P.help); ok("alive", P.alive and P.hp >= 45)
	else: ok("the host is down", await till(func(): return net.mate.down)); await meet("fell2"); P.pos = net.mate.pos + Vector3(1, 0, 0); await rest(.3); keys[KEY_E] = true; ok("stands", await till(func(): return not net.mate.down, 12)); keys[KEY_E] = false; ok("counted", P.saves == 1, P.saves)
	# grenades
	q = await meet("nade", P.pos + d * 12); b = bots[1]
	if H: still(b, q); await rest(.6); await meet("throw"); ok("grenade hurts", await till(func(): return b.hp < 100 or not b.alive, 8), b.hp); lob("smoke", P.pos + Vector3(0, 1, 0), Vector3(0, 1, 0), .3, P); await meet("smoke")
	else: await meet("throw"); await rest(.3); lob("nade", b.pos + Vector3(1, .6, 0), Vector3.ZERO, .4, P); ok("smoke is seen", await till(func(): return gear.clouds.size() > 0)); await meet("smoke")
	ok("no grenade left over", await till(func(): return nades.is_empty(), 6), nades.size())
	await meet("bye")

## the second half, on an empty stage from the start
func t_net2() -> void:
	var H := OS.get_environment("RR_ROLE") == "host"; Config.name = "דנה" if H else "יואב"; Config.squad = 2; Engine.max_fps = 60; var q := Vector3()
	if H: await opens()
	else: await joins()
	await till(func(): return net.link != 0); await meet("ready"); if H: lobby(); await rest(.5); fly()
	ok("both fly", await till(func(): return state == "play")); await meet("fly"); P.mode = ""; plane.visible = false; chute.visible = false
	if H: for b in bots: if not b is Puppet: still(b, Vector3(-2500 + b.num * 3, 0, -1500))
	await place(420 if H else 423, 285); grace = 1e9; net.mate.safe = 1e9; zone.r = 5000.0; zone.nr = 4000.0; zone.left = 1e4; net.zone(true); await meet("stage")
	# a car for two
	await meet("car"); P.hp = 100
	if H:
		var l: Loot = null; await rest(.5)
		var far_ := 0.0; var bi := -1
		for i in W.within(420, 285, 100):
			l = cars.park(i, 3)
			if l == null: continue
			var fw := Vector3(-sin(l.yaw), 0, -cos(l.yaw)); var h := W.ray(l.pos + fw * 2.6 + Vector3(0, 1.1, 0), fw, 30); var f: float = h.t if h else 30.0; if f > far_: far_ = f; bi = i
			take_loot(l)
		l = cars.park(bi, 3)
		P.pos = l.pos + Vector3(2, 0, 0); mount(l); await meet("in"); await meet("sits"); ok("the guest sits in", await till(func(): return net.mate.mode == "car")); var p0 := P.pos; keys[KEY_W] = true; await rest(1.6); keys[KEY_W] = false; keys[KEY_SPACE] = true; await rest(1.6); keys[KEY_SPACE] = false; ok("drove", P.pos.distance_to(p0) > 4, P.pos.distance_to(p0)); await meet("drove", P.pos); await meet("out"); dismount(); await meet("off", l.vid); ok("the guest drives it", await till(func(): return net.mate.veh != null and net.mate.veh.vid == l.vid)); await meet("ride2"); ok("and leaves it", await till(func(): return net.mate.veh == null and loot.has(l)))
	else:
		await meet("in"); ok("the friend is in a car", await till(func(): return net.mate.veh != null and net.mate.veh.kind == "car")); await rest(.4); P.pos = net.mate.pos + Vector3(2.5, 0, 0); await rest(.4); ok("a seat is offered", msg.contains("כניסה למכונית"), msg); press(KEY_E); ok("sits", P.mode == "car", P.mode); await meet("sits"); q = await meet("drove"); await rest(.4); ok("came along", P.pos.distance_to(q) < 1.5, P.pos.distance_to(q)); await shot("net_car"); press(KEY_E); ok("gets out", P.mode == ""); await meet("out"); var v: String = await meet("off"); await rest(.4); var l := net.vehicle(v); ok("the same car", l != null and l.kind == "car"); if l: mount(l)
		await rest(1); await meet("ride2"); dismount()
	# one opens the menu: nothing stops
	await meet("pause"); if not H: pause(); var t1 := t; await rest(1); ok("no stop", state == "pause" and t > t1 + .7, t - t1); resume()
	# the host is out, the guest buys the way back
	await meet("out2")
	if H:
		for x in bots: if x.friend(P) and not x is Puppet: kill(x, null, false, false)
		P.down = true; P.downer = bots[4]; kill(P, bots[4], false, false); ok("out", not P.alive and not over); ok("looks at the friend", await till(func(): return spec == net.mate, 8)); await meet("bench"); ok("back", await till(func(): return P.alive and P.mode == "fall", 8), P.mode); await meet("back")
	else: ok("the host is out", await till(func(): return not net.mate.alive)); ok("the match goes on", not over and state == "play"); await meet("bench"); P.money = 2000; make_offers(); var i := offers.size() - 1; ok("way back is offered", offers[i][0].contains("החזרת")); var g := bots.filter(func(x): return x == net.mate); bring_back(g[0]); ok("the friend is back", await till(func(): return net.mate.alive and net.mate.mode in ["fall", "chute"], 8), net.mate.mode); await meet("back")
	# circle and crate
	await meet("zone"); if H: next_zone(); zone.left = 1.0
	ok("the circle moves", await till(func(): return zone.phase == "move", 10)); ok("crate", await till(func(): return supply != null, 6)); var z: Dictionary = await meet("zone2", zone.duplicate()); ok("same circle", absf(z.nx - zone.nx) < .1 and absf(z.left - zone.left) < 1.5, z.left - zone.left)
	# last fight: everybody else goes, both win
	await meet("win"); if H: for x in bots: if x.alive and not x.friend(P): x.down = true; x.downer = net.mate; kill(x, net.mate, false, false)
	ok("won", await till(func(): return over and win, 8)); ok("end page", await till(func(): return state == "end" and menu.page == "end", 10), menu.items.map(func(e): return e[0])); await shot("net_end_" + ("h" if H else "g"))
	# again, and one leaves
	await meet("again"); if H: menu.items[0][1].call(1)
	ok("a new match", await till(func(): return state == "lobby", 8)); await meet("again2"); if H: fly()
	ok("flies again", await till(func(): return state == "play", 8)); await rest(1); await meet("leave"); if not H: quit_match(); ok("in the menu", state == "menu" and net.peer == null)
	if H: ok("the host plays on", await till(func(): return not net.on, 10) and state == "play" and not over, net.say); quit_match(); ok("the room is still open", net.server and net.link == 0)
	await meet("left2"); if not H: net.join(code_ if Net.relay() else "127.0.0.1")
	ok("connected again", await till(func(): return net.link != 0)); await meet("third"); if H: lobby(); await rest(.5); fly(); await rest(1); net.leave()
	if not H: await till(func(): return state == "play", 20); ok("the host is gone", await till(func(): return state == "menu", 12), net.say); ok("page says so", menu.page == "net" and net.say == "החיבור נותק", menu.page)
	else: await rest(.5); ok("host alone", not net.on)
	await meet("bye")

## a whole match for two, eight times as fast: both keep inside the circle, nobody can hurt them
func t_netmatch() -> void:
	var H := OS.get_environment("RR_ROLE") == "host"; Config.name = "דנה" if H else "יואב"; Config.squad = 1; var n := 0; var far := 0.0; var lost_ := 0; var seen := 0; var log := []
	if H: await opens()
	else: await joins()
	await till(func(): return net.link != 0); await meet("ready"); if H: lobby(); await rest(.5); fly()
	await till(func(): return state == "play"); await meet("go"); Engine.time_scale = 6; Engine.max_fps = 150; P.jp = false; var t0 := Time.get_ticks_msec(); var next := 0.0; var bytes := 0.0
	while state == "play" and Time.get_ticks_msec() - t0 < 150000:
		await get_tree().process_frame
		if P.mode == "plane" and pl.t * VP > 1240: P.jp = true
		P.hp = 100; P.armor = 100; P.down = false if H else P.down; n += 1
		if P.mode == "" and t > next: next = t + 20; log.append("%d:%d" % [int(t), left]); var c := Vector2(zone.nx, zone.nz) if zone.nr > 0 else Vector2(zone.x, zone.z); var w := W.nodes[W.nearest(c.x + (4 if H else -4), c.y)]; P.pos = w
		if net.mate and P.mode == "" and net.mate.mode == "" and zone.nr < 100: for b in bots: if b.alive and b != net.mate and b.pos.distance_to(P.pos) < 80: seen += 1; if b.s.visible: lost_ += 1
		bytes += peer_bytes()
	print(" ".join(log)); print("     frames ", n, " a frame ms ", (Time.get_ticks_msec() - t0) / float(maxi(1, n)), " sent KB a game second ", bytes / 1024 / maxf(1, t)); Engine.time_scale = 1
	ok("match ends", over, "win %s place %d time %d kills %d" % [win, P.place, int(t), P.kills]); ok("bots were near and seen", seen > 0 and lost_ > 0, seen); var o: Dictionary = await meet("end", {win = win, left = left, t = t}); ok("same end for both", o.win == win and o.left == left, [o, win, left, t])
func peer_bytes() -> float: return 0.0 if net.peer == null or net.link == 0 else float(net.far().pop_sent()) if net.far() else net.peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)

## the fields for the name and the address: letters go into them, not to the game
func t_type() -> void:
	var hit := func(c: int, u := "") -> void:
		var e := InputEventKey.new(); e.keycode = c; e.physical_keycode = c; e.pressed = true; e.unicode = u.unicode_at(0) if u != "" else 0; Input.parse_input_event(e); await frames(2)
	menu.open("net"); await frames(3); Config.name = ""; Config.addr = ""; var on_ := sfx.on; menu.key(KEY_DOWN); await hit.call(KEY_ENTER); ok("field is open", menu.typing()); await hit.call(KEY_N, "נ"); await hit.call(KEY_A, "ע"); await hit.call(KEY_ENTER); ok("name", Config.name == "נע" and not menu.typing(), Config.name); ok("N does not mute", sfx.on == on_)
	menu.write("addr"); for c in "127.0.0.1": await hit.call(KEY_0, c)
	ok("address", Config.addr == "127.0.0.1", Config.addr); await hit.call(KEY_ENTER); ok("tries", net.peer != null and menu.page == "room", net.say); ok("nobody there", await till(func(): return net.peer == null, 10) and menu.page == "net", net.say)
	await hit.call(KEY_ESCAPE); ok("back", menu.page == "main"); ok("no search left on", net.ask == null)

## the room server is not there, or goes away while the room is open (RR_RELAY: a server that runs; the test kills it with RR_KILL)
func t_norelay() -> void:
	ok("codes", Net.is_code("482 913") == "482913" and Net.is_code("48291") == "" and Net.is_code("+82913") == "" and Net.is_code("127.0.0.1") == "")
	if OS.has_environment("RR_KILL"):
		net.open_far(); ok("opens", await till(func(): return net.far() != null and net.far().code != ""), net.say); menu.open("room"); await frames(3); ok("copy line", menu.items.any(func(e): return e[0] == "העתקת הקוד"), menu.items.size()); OS.kill(int(OS.get_environment("RR_KILL")))
		ok("server gone", await till(func(): return net.peer == null, 40), net.say); await frames(5); ok("back on the page", menu.page == "net" and net.say.begins_with("החיבור לשרת נותק"), menu.page)
	menu.open("net"); net.open_far(); var s := net.say; ok("no server", await till(func(): return net.peer == null, 20) and not net.server, [s, net.say])
	net.join("123456"); ok("no server for the guest", await till(func(): return net.peer == null, 20), net.say)

## pictures: the pages, the lobby and the friend, seen by the host (the guest runs without a window)
func t_netpics() -> void:
	var H := OS.get_environment("RR_ROLE") == "host"; Config.name = "דנה" if H else "יואב"; Config.squad = 1; var d := Vector3(sin(2.2), 0, cos(2.2))
	RenderingServer.render_loop_enabled = false      # nothing is drawn while waiting (no GPU particles here)
	if H:
		menu.open("net"); await rest(.7); await see("net1"); await opens(); menu.open("room"); await rest(.7); print("code ", code_ if not net.far() else net.far().code); await see("net2"); await meet("seen2"); await till(func(): return net.link != 0, 60); await rest(3); await see("net3"); await meet("ready"); lobby(); await rest(.5); fly()
	else: code_ = str(await meet("open")); await meet("seen2"); net.join(code_ if Net.relay() else "127.0.0.1"); await till(func(): return net.link != 0, 60); await meet("ready")
	await till(func(): return state == "play", 90); P.mode = ""; plane.visible = false; zone.r = 5000.0; zone.nr = 4000.0; zone.left = 1e4; hud.card = -99.0; grace = 1e9
	if H: net.zone(true); net.mate.safe = 1e9; for b in bots: if not b is Puppet: still(b, Vector3(-2500 + b.num * 3, 0, -1500))
	await place(420, 285); if not H: P.pos += Vector3(-4, 0, -3); P.yaw = 2.0; weather.on = true
	await meet("there")
	if H: await rest(3); aim_at(net.mate.pos + Vector3(0, 1.2, 0)); await rest(2); await see("net5"); await meet("one")
	else: keys[KEY_W] = false; await meet("one")
	if not H: var l := add_loot("ride", P.pos, {yaw = 1.0}); mount(l)
	await meet("two"); if H: await rest(3); aim_at(net.mate.pos + Vector3(0, 1.2, 0)); await rest(1); await see("net6")
	await meet("bye")
func see(n: String) -> void: RenderingServer.render_loop_enabled = true; await shot(n); RenderingServer.render_loop_enabled = false
