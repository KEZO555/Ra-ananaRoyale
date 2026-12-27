class_name Hud
extends RefCounted
## Everything drawn over the picture during a match.
static var bold: Font
static var semi: Font
const GOLD := Color("f0b440")
var G: Game
var root := Screen.new()
var fm := ColorRect.new()      # the big map
var fm_map := MapView.new()
var mini := MapView.new()
var mv := SubViewport.new()       # the radar is drawn into a small picture, 20 times a second
var mini_t := 0.0
var areas := []
var blds := []
var nums := []
var teams := 0

class Rim extends Control:
	func _draw() -> void: draw_arc(size / 2, size.x / 2 + 2, 0, TAU, 96, Color(0, 0, 0, .45), 5, true); draw_arc(size / 2, size.x / 2, 0, TAU, 96, Color(.95, .94, .89, .75), 2.5, true)

static func fonts() -> void:
	if bold: return
	for w in [700, 600]: var f := SystemFont.new(); f.font_names = ["Segoe UI", "Arial Hebrew", "Arial", "Noto Sans Hebrew", "sans-serif"]; f.font_weight = w; bold = f if w == 700 else bold; semi = f

func setup(cl: CanvasLayer) -> void:
	fonts(); var gr := ColorRect.new(); gr.set_anchors_preset(Control.PRESET_FULL_RECT); gr.mouse_filter = Control.MOUSE_FILTER_IGNORE; G.grade = ShaderMaterial.new(); G.grade.shader = load("res://shaders/grade.gdshader"); gr.material = G.grade; cl.add_child(gr)
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR; fm.layout_direction = Control.LAYOUT_DIRECTION_LTR; root.G = G; root.H = self; root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.visible = false; cl.add_child(root)
	mv.size = Vector2i(440, 440); mv.disable_3d = true; mv.transparent_bg = false; mv.msaa_2d = Viewport.MSAA_4X; mv.render_target_update_mode = SubViewport.UPDATE_DISABLED; root.add_child(mv); mini.size = Vector2(440, 440); mini.S = 440; mv.add_child(mini)
	var rd := TextureRect.new(); rd.texture = mv.get_texture(); rd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; rd.position = Vector2(22, 20); rd.size = Vector2(220, 220); rd.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/round.gdshader"); rd.material = m; root.add_child(rd); var rim := Rim.new(); rim.position = rd.position; rim.size = rd.size; root.add_child(rim)
	fm.color = Color(.043, .047, .035, .9); fm.set_anchors_preset(Control.PRESET_FULL_RECT); fm.visible = false; fm.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(fm); fm.add_child(fm_map)

func ready_map() -> void:
	mini.setup(G, false); fm_map.setup(G, true)
	for a in G.W.D.areas: var p := pts(a.p); if Geometry2D.triangulate_polygon(p).size(): areas.append([p, bounds(p), a.k])
	for b in G.W.D.blds: var p := pts(b.p); if Geometry2D.triangulate_polygon(p).size(): var q := p.duplicate(); q.append(p[0]); blds.append([p, bounds(p), b.H, q])
static func pts(l: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in l: o.append(Vector2(v[0], v[1]))
	return o
static func bounds(p: PackedVector2Array) -> Rect2:
	var r := Rect2(p[0], Vector2.ZERO)
	for v in p: r = r.expand(v)
	return r

## a click on the big map marks the place
func click_map(p: Vector2) -> void:
	var f: Array = G.W.D.frame; var q: Vector2 = ((p - fm_map.global_position) / fm_map.size - Vector2(.5, .5)) * 2 * f[4] + Vector2(f[0], f[1]); var a = G.mark_at
	G.mark_at = null if a != null and Vector2(a.x, a.z).distance_to(q) < 60 else Vector3(q.x, Ter.H(q.x, q.y) + 2, q.y)
func number(p: Vector3, n: float, c := "") -> void: nums.append({p = p, t = .9, s = str(roundi(n)), c = c, ox = (randf() - .5) * 50}); if nums.size() > 16: nums.pop_front()

func update(dt: float) -> void:
	if not root.visible: return
	var P := G.P; P.hm_t -= dt; P.dir_t -= dt
	for n in nums: n.t -= dt
	nums = nums.filter(func(n): return n.t > 0); root.queue_redraw(); mini_t -= dt
	if mini_t <= 0: mini_t = .05; teams = G.teams() if G.squad and Engine.get_process_frames() % 4 == 0 or teams == 0 else teams; mini.queue_redraw(); mv.render_target_update_mode = SubViewport.UPDATE_ONCE
	if fm.visible: var s := root.size.y * .94; fm_map.size = Vector2(s, s); fm_map.position = (root.size - fm_map.size) / 2; fm_map.queue_redraw()

class Screen extends Control:
	var G: Game
	var H: Hud
	var icons := {}
	func txt(p: Vector2, s: String, px: int, c := Color.WHITE, al := 0, f: Font = Hud.bold) -> float:
		var w := f.get_string_size(s, 0, -1, px).x; var q := p - Vector2(w * (.5 if al == 0 else 1.0 if al > 0 else 0.0), 0); draw_string_outline(f, q, s, 0, -1, px, maxi(4, px / 6), Color(0, 0, 0, .8 * c.a)); draw_string(f, q, s, 0, -1, px, c); return w
	func icon(k: String) -> Texture2D:
		if not icons.has(k): icons[k] = load("res://assets/ui/%s.webp" % k)
		return icons[k]
	func key(p: Vector2, s: String, px: int) -> float: var w := maxf(px * 1.45, Hud.bold.get_string_size(s, 0, -1, px).x + px * .9); draw_style_box(box(Color("f3efe3")), Rect2(p.x - w, p.y - px * 1.08, w, px * 1.42)); draw_string(Hud.bold, Vector2(p.x - w, p.y), s, HORIZONTAL_ALIGNMENT_CENTER, w, px, Color("14150f")); return w
	var boxes := {}
	func box(c: Color, r := 3) -> StyleBoxFlat:
		if not boxes.has(c): var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(r); boxes[c] = b
		return boxes[c]
	## "[E]open  [M]map", from right to left around the middle
	func message(y: float, m: String, right := -1.0, px := 20) -> void:
		if m == "": return
		var it := []
		for s in m.split("["): if s != "": it.append([s.get_slice("]", 0), s.get_slice("]", 1).strip_edges()] if "]" in s else ["", s])
		var w := 0.0
		for e in it: w += Hud.bold.get_string_size(e[1], 0, -1, 20).x + (maxf(25, Hud.bold.get_string_size(e[0], 0, -1, 17).x + 15.3) + 10 if e[0] != "" else 0.0) + 26
		var x := size.x / 2 + (w - 26) / 2 if right < 0 else right
		for e in it:
			if e[0] != "": x -= key(Vector2(x, y), e[0], 17) + 10
			x -= txt(Vector2(x, y), e[1], px, Color.WHITE, 1) + 26
	func at(p: Vector3): return null if G.cam.is_position_behind(p) else G.cam.unproject_position(p)
	func pin(p, s: String, c: Color) -> void:
		if p == null: return
		var q = at(p)
		if q == null or q.x < -60 or q.x > size.x + 60 or q.y < -60 or q.y > size.y + 60: return
		txt(q - Vector2(0, 24), s, 20, c); txt(q - Vector2(0, 4), "%d מ׳" % roundi(Vector2(p.x - G.P.pos.x, p.z - G.P.pos.z).length()), 16, c)

	func _draw() -> void:
		var P := G.P; var W := G.W; var w := size.x; var h := size.y; var m := size / 2; var air := P.mode != ""; var s := P.slot(); var g: Dictionary = Guns.GUNS[s.k]
		if air: for n in W.D.hoods: var p := Vector3(n.c[0], Ter.H(n.c[0], n.c[1]) + 45, n.c[1]); var d := p.distance_to(G.cam.position); var q = at(p) if d < 2300 else null; if q != null: txt(q, n.n, 21, Color(1, 1, 1, clampf(1.5 - d / 1800, .35, 1)))
		if not G.tour:
			pin(G.mark_at, "◆", Color("ffd23f")); pin(G.supply.pos + Vector3(0, 3, 0) if G.supply else null, "▣", Color("ff8a5c")); pin(G.near_gun if not air else null, "▼", Color.WHITE)
			for n in H.nums: var q = at(n.p + Vector3(0, (.9 - n.t) * .9, 0)); if q != null: txt(q + Vector2(n.ox, 0), n.s, 29 if n.c == "h" else 24, Color({"h": "ffd23f", "k": "ff6a4a"}.get(n.c, "ffffff"), clampf(n.t / .3, 0, 1)))
		txt(Vector2(132, 266), G.hood, 19); var st := W.street(P.pos.x, P.pos.z); if st != G.hood: txt(Vector2(132, 289), st, 16, Color.WHITE, 0, Hud.semi)
		compass(m.x)
		if not G.tour: fight(P, s, g, air, m)
		if not P.ride.is_empty(): txt(Vector2(m.x + 4, h - 58), "%d" % roundi(absf(P.ride.v) * 3.6), 44, Color.WHITE, 1); txt(Vector2(m.x + 12, h - 58), "קמ״ש", 20, Color.WHITE, -1); message(h - 24, "[E]יציאה  [רווח]בלם יד" if P.ride.car else "[E]ירידה")
		if not P.ride.is_empty() and P.ride.car: var q := clampf(P.ride.l.hp / Cars.HP, 0, 1); draw_rect(Rect2(m.x - 80, h - 122, 160, 6), Color(0, 0, 0, .6)); draw_rect(Rect2(m.x + 80 - 160 * q, h - 122, 160 * q, 6), Color("ff6a4a") if q < .4 else Color("d8d3c2"))
		message(h * .66, G.msg)
		if G.big_t > 0: txt(Vector2(m.x, h * .22), G.big_s, 38, Color(1, 1, 1, clampf(G.big_t / .4, 0, 1)))
		if G.tour: var y := h - 96; for l in ["[E]המקום הבא  [Q]הקודם", "[Shift]ריצה מהירה  [קליק ימני]זום", "[M]מפה  [Esc]רשימת המקומות"]: message(y, l, w - 28, 17); y += 34
		if G.shop_on: shop()

	func fight(P: Player, s: Dictionary, g: Dictionary, air: bool, m: Vector2) -> void:
		var w := size.x; var h := size.y; var z := G.zone; var d := Vector2(P.pos.x - z.x, P.pos.z - z.z).length(); var sec := int(maxf(0, z.left)); var tm := "%d:%02d" % [sec / 60, sec % 60]
		if d > z.r and not air: txt(Vector2(132, 313), "מחוץ לאזור הבטוח, %d מ׳" % roundi(d - z.r), 16, Color("ff6a4a"))
		elif z.phase != "end": txt(Vector2(132, 313), ("האזור מצטמצם בעוד " if z.phase == "wait" else "האזור נסגר ") + tm, 16, Color("ffd28a"))
		var x := w - 24
		for e in ([["נותרו", G.left], ["צוותים", H.teams], ["חיסולים", P.kills]] if G.squad else [["נותרו", G.left], ["חיסולים", P.kills]]): draw_rect(Rect2(x - 82, 16, 82, 58), Color(.06, .067, .047, .72)); draw_rect(Rect2(x - 3, 16, 3, 58), Hud.GOLD); txt(Vector2(x - 42, 45), str(e[1]), 30); txt(Vector2(x - 42, 66), e[0], 14, Color.WHITE, 0, Hud.semi); x -= 92
		var y := 92.0
		for f in G.feed:
			if f[0] < G.wall: continue
			var fw := Hud.semi.get_string_size(f[1], 0, -1, 15).x; draw_rect(Rect2(w - 44 - fw, y, fw + 20, 25), Color(.06, .067, .047, .69))
			if f[2]: draw_rect(Rect2(w - 27, y, 3, 25), Hud.GOLD)
			txt(Vector2(w - 34, y + 18), f[1], 15, Color("ffd28a") if f[2] else Color.WHITE, 1, Hud.semi); y += 28
		# health, armour, things carried
		txt(Vector2(24, h - 92), "$%d" % P.money, 22, Color("ffd76a"), -1)
		for i in 3: draw_rect(Rect2(344 - (i + 1) * 108 + 4, h - 84, 104, 9), Color(0, 0, 0, .66)); var a := clampf((P.armor - i * 50) / 50, 0, 1) * 104; draw_rect(Rect2(344 - i * 108 - a, h - 84, a, 9), Color("5fb4ff"))
		draw_rect(Rect2(24, h - 70, 320, 24), Color(0, 0, 0, .66)); var hw := 320 * P.hp / 100; draw_rect(Rect2(344 - hw, h - 70, hw, 24), Color("ff4a30") if P.hp < 35 else Color("d8d3c2")); txt(Vector2(184, h - 52), str(ceili(P.hp)), 18); var ix := 344.0
		for e in [["ריפוי", P.meds, "H"], ["פלטות", P.plates, "T"], [{"nade": "רסס", "smoke": "עשן", "flash": "הלם"}[P.thr], P.get(Gear.BAG[P.thr]), "G"], ["סורק", P.scans, "Q"]]: ix -= txt(Vector2(ix, h - 20), e[0], 13, Color.WHITE, 1, Hud.semi) + 5; ix -= txt(Vector2(ix, h - 20), str(e[1]), 18, Color.WHITE, 1) + 5; ix -= key(Vector2(ix, h - 21), e[2], 10) + 9
		friends(P)
		if P.down: draw_rect(Rect2(m.x - 130, h * .6, 260, 10), Color(0, 0, 0, .7)); draw_rect(Rect2(m.x + 130 - 260 * P.hp / 100, h * .6, 260 * P.hp / 100, 10), Color("ff4a30")); draw_rect(Rect2(m.x + 130 - 260 * P.help, h * .6 + 14, 260 * P.help, 6), Color("7be36a")); return
		if not P.alive: return
		if G.aid_at and G.aid_at.help > 0: draw_rect(Rect2(m.x - 90, h * .6, 180, 8), Color(0, 0, 0, .7)); draw_rect(Rect2(m.x + 90 - 180 * G.aid_at.help, h * .6, 180 * G.aid_at.help, 8), Color("7be36a"))
		if air: return
		# weapons
		var y0 := h - 22.0
		for i in 3:
			var r := Rect2(w - 26 - (3 - i) * 104 + 6, y0 - 46, 98, 46); var q = P.slots[i]; var on := i == P.cur; draw_rect(r, Color(.165, .173, .133, .85) if on else Color(.06, .067, .047, .6)); draw_rect(Rect2(r.position + Vector2(0, 43), Vector2(98, 3)), Guns.RARE[q.rar].c if q != null else Color("555555"))
			if on: draw_rect(r, Color(.95, .94, .89, .53), false, 1)
			if q != null: var t := icon(q.k); var k := minf(80 / t.get_size().x, 32 / t.get_size().y); var z2 := t.get_size() * k; draw_texture_rect(t, Rect2(r.get_center() - z2 / 2, z2), false, Color(1, 1, 1, 1 if on else .7))
			txt(r.position + Vector2(5, 15), str(i + 1), 12, Color(1, 1, 1, .8), -1)
		var xs := ", ".join(s.x.keys().map(func(k): return Guns.EXTRAS[k].n)); txt(Vector2(w - 26, h - 80), xs, 13, Color(1, 1, 1, .85), 1, Hud.semi); txt(Vector2(w - 26, h - 99), "%s, %s" % [g.n, g.type], 17, Guns.RARE[s.rar].c, 1); var rw := txt(Vector2(w - 26, h - 126), "/ %d" % P.res[g.ammo], 28, Color(1, 1, 1, .85), 1, Hud.semi); txt(Vector2(w - 36 - rw, h - 126), str(s.ammo), 58, Color("ff6a4a") if s.ammo * 5 < Guns.mag_of(s) else Color.WHITE, 1)
		# crosshair: the gap is the real spread
		if G.vm.ads < .6 and P.rl <= 0 and not g.has("scope") and P.ride.is_empty():
			var sp: float = (g.spread if g.has("pellets") else g.get("hip", g.spread * 3.2)) * h * .62 * (1 + Vector2(P.vel.x, P.vel.z).length() * .1) * (1 + P.bloom) * (1.0 if P.on else 1.8) * (.75 if P.crouch else 1.0) + 3
			for v in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]: draw_line(m + v * (sp - 1), m + v * (sp + 11), Color(0, 0, 0, .5), 4); draw_line(m + v * sp, m + v * (sp + 10), Color.WHITE, 2)
		if P.hm_t > 0: var c := Color(P.hm_c, clampf(P.hm_t / .15, 0, 1)); for v in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(m + v * 6, m + v * 16, c, 3, true)
		if P.dir_t > 0: var a := -Person.turn(P.yaw, P.dir) - PI / 2; draw_arc(m, 185, a - .32, a + .32, 24, Color(1, .23, .14, clampf(P.dir_t, 0, 1)), 8, true)
		for b in G.bots: if G.t - b.trod < .9 and not b.friend(P) and b.pos.distance_squared_to(P.pos) < 1600: steps(P, b, m)
		if P.rl > 0 or P.use > 0: var k: float = 1 - P.rl / g.rel if P.rl > 0 else 1 - P.use / P.use_t; draw_rect(Rect2(m.x - 90, h * .6, 180, 6), Color(0, 0, 0, .7)); draw_rect(Rect2(m.x + 90 - 180 * k, h * .6, 180 * k, 6), Color("ffd28a"))

	const MATE := Color("7be36a")
	## names over the friends, and their health on the left
	func friends(P: Player) -> void:
		if G.squad == 0: return
		var y := size.y - 122.0
		for b in G.bots:
			if not b.friend(P): continue
			var c := Color("8a8a80") if not b.alive else Color("ff6a4a") if b.down else MATE; draw_rect(Rect2(24, y - 15, 150, 21), Color(.06, .067, .047, .6)); var w := 150 * clampf(b.hp / 100, 0, 1); draw_rect(Rect2(174 - w, y + 3, w, 3), c); txt(Vector2(168, y), b.name, 15, c, 1, Hud.semi)
			if b.down: txt(Vector2(30, y), "פצוע", 13, c, -1, Hud.semi)
			elif not b.alive: txt(Vector2(30, y), "בחוץ", 13, c, -1, Hud.semi)
			elif b.stay: txt(Vector2(30, y), "מחכה", 13, c, -1, Hud.semi)
			y -= 26
			if not b.alive or b.mode in ["car", "plane"]: continue
			var d := b.pos.distance_to(G.cam.global_position); var q = at(b.pos + Vector3(0, .9 if b.down else 2.15, 0))
			if q == null: continue
			txt(q, ("✚ " if b.down else "") + b.name, 15, Color(c, clampf(d / 6, .35, .95))); if d > 40: txt(q + Vector2(0, 16), "%d מ׳" % d, 12, Color(c, .8), 0, Hud.semi)

	## enemies on foot nearby: a pair of footprints on a ring, in the direction they come from; bigger and redder when close
	func steps(P: Player, b: Bot, m: Vector2) -> void:
		var age := G.t - b.trod
		if not b.alive or age > .9: return
		var dx := b.pos.x - P.pos.x; var dz := b.pos.z - P.pos.z; var d := sqrt(dx * dx + dz * dz)
		if d > 36: return
		var a := -Person.turn(P.yaw, atan2(-dx, -dz)); var k := 1 - d / 36; var s := (1 + k * .8) * .5; var c := Color("ff4a30") if d < 14 else Color("ffd23f"); c.a = (1 - age / .9) * (.45 + k * .55); var T := Transform2D(a, Vector2.ONE, 0, m) * Transform2D(0, Vector2(s, s), 0, Vector2(0, -125)); draw_set_transform_matrix(T)
		for e in [-1, 1]:
			for q in [[Color(.07, .08, .05, .8 * c.a), 1.6], [c, 0.0]]: draw_set_transform_matrix(T * Transform2D(0, Vector2(1, 1.6), 0, Vector2(e * 8, e * 5 - 3))); draw_circle(Vector2.ZERO, 5 + q[1], q[0]); draw_set_transform_matrix(T * Transform2D(0, Vector2(1, 1.2), 0, Vector2(e * 8, e * 5 + 10))); draw_circle(Vector2.ZERO, 3.6 + q[1], q[0])
		draw_set_transform_matrix(Transform2D(a - PI / 2, m)); draw_arc(Vector2.ZERO, 137, -.13 * s * 2, .13 * s * 2, 14, c, 3, true); draw_set_transform_matrix(Transform2D())

	func compass(cx: float) -> void:
		var hd := fposmod(-G.P.yaw * 180 / PI, 360); var N := {0: "צפון", 45: "צפ־מז", 90: "מזרח", 135: "דר־מז", 180: "דרום", 225: "דר־מע", 270: "מערב", 315: "צפ־מע"}
		for a in range(0, 360, 15):
			var d := fposmod(a - hd + 180, 360) - 180
			if absf(d) > 72: continue
			var c := Color(1, 1, 1, 1 - absf(d) / 76); var x := cx + d * 2.8; draw_rect(Rect2(x - 1, 14, 2, 8 if N.has(a) else 5), c); txt(Vector2(x, 37 if N.has(a) else 33), N.get(a, str(a)), 16 if N.has(a) else 12, c)
		draw_rect(Rect2(cx - 1.5, 12, 3, 12), Color("ffb02e"))

	func shop() -> void:
		var n: int = G.offers.size(); var r := Rect2(size.x / 2 - 260, size.y / 2 - (n * 36 + 100) / 2, 520, n * 36 + 100); draw_rect(r, Color(.06, .067, .047, .95)); draw_rect(Rect2(r.position, Vector2(520, 4)), Hud.GOLD); var y := r.position.y + 42; txt(Vector2(r.end.x - 22, y), "שדרוג " + Guns.GUNS[G.P.slot().k].n, 23, Color.WHITE, 1); txt(Vector2(r.position.x + 22, y), "$%d" % G.P.money, 23, Color("ffd76a"), -1); y += 14
		for i in n: var o: Array = G.offers[i]; var c := Color(1, 1, 1, 1.0 if o[2] and G.P.money >= o[1] else .38); draw_rect(Rect2(r.position.x + 22, y, 476, 1), Color(1, 1, 1, .13)); y += 36; key(Vector2(r.end.x - 26, y - 11), "1234567890-="[i], 15); txt(Vector2(r.end.x - 66, y - 10), o[0], 18, c, 1, Hud.semi); txt(Vector2(r.position.x + 26, y - 10), "$%d" % o[1], 18, Color(Color("ffd76a"), c.a), -1, Hud.semi)
		txt(Vector2(r.end.x - 22, r.end.y - 14), "מספר לקנייה, E לסגירה", 14, Color(1, 1, 1, .75), 1, Hud.semi)
