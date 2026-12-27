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
	lobby(); fly(); P.mode = ""; plane.visible = false; await place(420, 285)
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
	quit_match(); start_tour(12); await frames(40); ok("tour", tour and state == "play" and P.alive, stops[12].n); await shot("tour"); go_to(6); await frames(40); await shot("tour2"); quit_match(); ok("menu", state == "menu")

func t_menu() -> void:
	for p in ["set", "keys", "cred", "tour"]: menu.open(p); await frames(4); await shot("m_" + p); ok(p, menu.btns.size() > 0)
	menu.open("main"); menu.key(KEY_DOWN); menu.key(KEY_ENTER); ok("keys work", menu.page == "tour"); menu.key(KEY_ESCAPE); ok("back", menu.page == "main"); await shot("m_main"); lobby(); await frames(5); await shot("m_lobby"); fly(); await frames(5); pause(); ok("pause", state == "pause"); await shot("m_pause"); menu.key(KEY_ESCAPE); ok("resume", state == "play")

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
	timed("loot layout", 20, func(_i): upd_loot(); upd_rides())
	print("loot ", loot.size())
func t_sights() -> void:
	await arena(); var b := bots[0]; P.yaw = -PI / 2 - .25; P.pitch = 0; M.r = true
	for k in ["rifle", "sniper", "pistol"]:
		P.slots = [Guns.make(k), null, null]
		vm.arm(P.slot()); b.pos = P.pos + Vector3(-sin(P.yaw), 0, -cos(P.yaw)) * 18; b.pos.y = Ter.H(b.pos.x, b.pos.z); b.think = 99; b.path = PackedVector3Array(); b.wait = 99; await run(1.0); await shot("sight_" + k)
	M.r = false; await place(420, 285); zone.x = P.pos.x; zone.z = P.pos.z + 40; zone.r = 100.0; P.yaw = -PI / 2 - .25; await run(.3); await shot("inside"); P.yaw += PI; zone.x += 160; await run(.4); await shot("outside"); print("wall ", gas.visible, gas.position, gas.scale)
