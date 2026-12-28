class_name Hud
extends RefCounted
## Everything drawn over the picture during a match.
static var bold: Font
static var semi: Font
const GOLD := UI.GOLD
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
var shown := ""           # the title in the middle, and since when
var shown_at := 0.0
var medals := []          # what the player has just done: {t, s, d, n}
var card := -99.0         # since when the lines at the start of a match are being written
var hp_ := 100.0          # the health a moment ago: what was lost stays pale for a while
var pulse := 0.0

class Rim extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size); var k := size.x * .06; draw_polyline([Vector2(k, 0), Vector2(size.x - k, 0), Vector2(size.x, k), Vector2(size.x, size.y - k), Vector2(size.x - k, size.y), Vector2(k, size.y), Vector2(0, size.y - k), Vector2(0, k), Vector2(k, 0)], Color(UI.PAPER, .3), 1.2, true)
		draw_colored_polygon([Vector2(r.size.x / 2 - 7, -3), Vector2(r.size.x / 2 + 7, -3), Vector2(r.size.x / 2, 6)], UI.GOLD)

static func fonts() -> void: UI.fonts(); bold = UI.bold; semi = UI.semi

func setup(cl: CanvasLayer) -> void:
	fonts(); var gr := ColorRect.new(); gr.set_anchors_preset(Control.PRESET_FULL_RECT); gr.mouse_filter = Control.MOUSE_FILTER_IGNORE; G.grade = ShaderMaterial.new(); G.grade.shader = load("res://shaders/grade.gdshader"); gr.material = G.grade; cl.add_child(gr)
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR; fm.layout_direction = Control.LAYOUT_DIRECTION_LTR; root.G = G; root.H = self; root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.visible = false; cl.add_child(root)
	mv.size = Vector2i(440, 440); mv.disable_3d = true; mv.transparent_bg = false; mv.msaa_2d = Viewport.MSAA_4X; mv.render_target_update_mode = SubViewport.UPDATE_DISABLED; root.add_child(mv); mini.size = Vector2(440, 440); mini.S = 440; mv.add_child(mini)
	var rd := TextureRect.new(); rd.texture = mv.get_texture(); rd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; rd.position = Vector2(30, 30); rd.size = Vector2(216, 216); rd.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/round.gdshader"); rd.material = m; root.add_child(rd); var rim := Rim.new(); rim.position = rd.position; rim.size = rd.size; root.add_child(rim)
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

## a word under the crosshair about somebody the player has hit
func medal(s: String, d: Array, col := UI.PAPER) -> void: medals.push_front({t = G.wall, s = s, d = d, c = col}); if medals.size() > 3: medals.pop_back()

func update(dt: float) -> void:
	if not root.visible: return
	pulse += dt
	if hp_ < G.P.hp or G.wall - G.P_hit > .5: hp_ = maxf(G.P.hp, hp_ - dt * 45)
	var P := G.P; P.hm_t -= dt; P.dir_t -= dt
	for n in nums: n.t -= dt
	nums = nums.filter(func(n): return n.t > 0); root.queue_redraw(); mini_t -= dt
	if mini_t <= 0: mini_t = .05; teams = G.teams() if G.squad and Engine.get_process_frames() % 4 == 0 or teams == 0 else teams; mini.queue_redraw(); mv.render_target_update_mode = SubViewport.UPDATE_ONCE
	if fm.visible: var s := root.size.y * .94; fm_map.size = Vector2(s, s); fm_map.position = (root.size - fm_map.size) / 2; fm_map.queue_redraw()

class Screen extends Control:
	var G: Game
	var H: Hud
	const RIM := 38.0      # distance from the edge
	func txt(p: Vector2, s: String, px: int, c := UI.PAPER, al := 0, f: Font = null) -> float: return UI.txt(self, p, s, px, c, al, f)
	## "[E]open  [M]map", from right to left around the middle
	func message(y: float, m: String, right := -1.0, px := 19) -> void:
		if m == "": return
		var it := []
		for s in m.split("["): if s != "": it.append([s.get_slice("]", 0), s.get_slice("]", 1).strip_edges()] if "]" in s else ["", s])
		var w := 0.0; var kp := px - 3
		for e in it: w += UI.bold.get_string_size(e[1], 0, -1, px).x + (maxf(kp * 1.5, UI.bold.get_string_size(e[0], 0, -1, kp).x + kp * .8) + 10 if e[0] != "" else 0.0) + 26
		var x := size.x / 2 + (w - 26) / 2 if right < 0 else right
		if right < 0: var r := Rect2(size.x / 2 - w / 2 - 50, y - 27, w / 2 + 50, 39); UI.grad(self, r, Color(UI.INK, 0), Color(UI.INK, .62)); UI.grad(self, Rect2(size.x / 2, r.position.y, r.size.x, 39), Color(UI.INK, .62), Color(UI.INK, 0))
		for e in it:
			if e[0] != "": x -= UI.key(self, Vector2(x, y), e[0], kp) + 10
			x -= txt(Vector2(x, y), e[1], px, UI.PAPER, 1) + 26
	func at(p: Vector3): return null if G.cam.is_position_behind(p) else G.cam.unproject_position(p)
	func pin(p, k: String, c: Color) -> void:
		if p == null: return
		var q = at(p)
		if q == null or q.x < -60 or q.x > size.x + 60 or q.y < -60 or q.y > size.y + 60: return
		UI.sign_(self, k, q - Vector2(0, 31) + Vector2(0, 1.5), 9.5, Color(0, 0, 0, .5)); UI.sign_(self, k, q - Vector2(0, 31), 8.5, c); txt(q - Vector2(0, 8), "%d מ׳" % roundi(Vector2(p.x - G.P.pos.x, p.z - G.P.pos.z).length()), 14, c)

	func _draw() -> void:
		var P := G.P; var W := G.W; var w := size.x; var h := size.y; var m := size / 2; var air := P.mode != ""; var s := P.slot(); var g: Dictionary = Guns.GUNS[s.k]
		UI.fall(self, Rect2(0, h - 210, w, 210), Color(0, 0, 0, 0), Color(0, 0, 0, .42)); UI.fall(self, Rect2(0, 0, w, 120), Color(0, 0, 0, .3), Color(0, 0, 0, 0))
		if air: for n in W.D.hoods: var p := Vector3(n.c[0], Ter.H(n.c[0], n.c[1]) + 45, n.c[1]); var d := p.distance_to(G.cam.position); var q = at(p) if d < 2300 else null; if q != null: txt(q, n.n, 21, Color(UI.PAPER, clampf(1.5 - d / 1800, .35, 1)))
		if not G.tour:
			pin(G.mark_at, "mark", UI.GOLD); pin(G.supply.pos + Vector3(0, 3, 0) if G.supply else null, "box", Color("ff9a6c")); pin(G.near_gun if not air else null, "down", UI.PAPER)
			for n in H.nums: var q = at(n.p + Vector3(0, (.9 - n.t) * .9, 0)); if q != null: var z := 1 + maxf(0, n.t - .78) * 5; txt(q + Vector2(n.ox, 0), n.s, int((30 if n.c == "h" else 25) * z), Color({"h": UI.GOLD, "k": UI.RED}.get(n.c, UI.PAPER), clampf(n.t / .3, 0, 1)), 0, UI.head)
		place(P, air); compass(P, m.x)
		if not G.tour: fight(P, s, g, air, m)
		if not P.ride.is_empty(): txt(Vector2(m.x + 4, h - 62), "%d" % roundi(absf(P.ride.v) * 3.6), 56, UI.PAPER, 1, UI.head); txt(Vector2(m.x + 14, h - 62), "קמ״ש", 18, UI.DIM, -1); message(h - 26, "[E]יציאה  [רווח]בלם יד" if P.ride.car else "[E]ירידה")
		if not P.ride.is_empty() and P.ride.car: var q := clampf(P.ride.l.hp / Cars.HP, 0, 1); UI.bar(self, Rect2(m.x - 80, h - 128, 160, 6), q, UI.RED if q < .4 else UI.PAPER)
		message(h * .66, G.msg); title(m, h)
		if G.tour: var y := h - 96; for l in ["[E]המקום הבא  [Q]הקודם", "[Shift]ריצה מהירה  [קליק ימני]זום", "[M]מפה  [Esc]רשימת המקומות"]: message(y, l, w - 28, 17); y += 34
		if G.shop_on: shop()
		opening(w, h)

	## big words in the middle: they arrive large and settle, a line opens under them
	func title(m: Vector2, h: float) -> void:
		if G.big_t <= 0 or G.big_s == "": H.shown = ""; return
		if H.shown != G.big_s: H.shown = G.big_s; H.shown_at = G.wall
		var a := clampf((G.wall - H.shown_at) / .22, 0, 1); var e := 1 - pow(1 - a, 3); var al := minf(a, clampf(G.big_t / .35, 0, 1)); var px := int(lerpf(66, 50, e)); var y := h * .235; var w := txt(Vector2(m.x, y), G.big_s, px, Color(UI.PAPER, al), 0, UI.head) * .5 + 30
		for d in [-1.0, 1.0]: var x: float = m.x + d * w * e; draw_polygon([Vector2(m.x, y + 14), Vector2(x, y + 15), Vector2(m.x, y + 16.5)], [Color(UI.GOLD, al), Color(UI.GOLD, 0), Color(UI.GOLD, al)])

	## the first seconds of a flight: dark bars like in the cinema, and where and when we are, letter by letter
	func opening(w: float, h: float) -> void:
		var u := G.wall - H.card
		if u > 9 or u < 0 or G.P.mode != "plane": return
		var b := h * .085 * (1 - smoothstep(6.5, 7.6, u)); draw_rect(Rect2(0, 0, w, b), Color.BLACK); draw_rect(Rect2(0, h - b, w, b), Color.BLACK)
		var al := 1 - smoothstep(7.6, 8.6, u); var y := h - 250.0; var n := int(u * 24)
		for l in [["רעננה, ישראל", 40, UI.head, UI.PAPER], [{"day": "13:20. צהריים", "dusk": "18:05. שקיעה", "night": "22:40. לילה", "rain": "16:10. גשם"}[G.weather.kind], 22, UI.bold, UI.GOLD], ["%d לוחמים. רק %s." % [G.NB + 1, "צוות אחד יישאר" if G.squad else "אחד יישאר"], 20, UI.semi, UI.PAPER]]:
			if n > 0: txt(Vector2(w - 64, y), l[0].left(n), l[1], Color(l[3], al), 1, l[2])
			n -= l[0].length() + 6; y += 36

	## neighbourhood, street, and the time left, under the radar
	func place(P: Player, air: bool) -> void:
		var x0 := 30.0; var x1 := 246.0; var y := 272.0; UI.fall(self, Rect2(x0, 250, x1 - x0, 88), Color(UI.INK, .62), Color(UI.INK, .3))
		if not G.tour:
			var z := G.zone; var d := Vector2(P.pos.x - z.x, P.pos.z - z.z).length(); var sec := int(maxf(0, z.left)); var tm := "%d:%02d" % [sec / 60, sec % 60]; var out: bool = d > z.r and not air
			if out: var k := .65 + .35 * sin(H.pulse * 7); UI.sign_(self, "gas", Vector2(x1 - 8, y - 6), 8, Color(UI.RED, k)); txt(Vector2(x1 - 22, y), "מחוץ לאזור הבטוח", 16, Color(UI.RED, k), 1); txt(Vector2(x0, y), "%d מ׳" % roundi(d - z.r), 17, UI.RED, -1, UI.head)
			elif z.phase != "end": var mv: bool = z.phase == "move"; var c := UI.RED if mv else UI.GOLD; UI.sign_(self, "gas", Vector2(x1 - 8, y - 6), 8, c); txt(Vector2(x1 - 22, y), "האזור נסגר" if mv else "האזור מצטמצם", 16, UI.PAPER, 1, UI.semi); txt(Vector2(x0, y), tm, 20, c, -1, UI.head); UI.bar(self, Rect2(x0, y + 8, x1 - x0, 3), clampf(z.left / maxf(1, z.get("dur", 90.0) if mv else G.ZP[mini(z.i, G.ZP.size() - 1)][0]), 0, 1), c, Color(1, 1, 1, .18), 0)
			if out or z.phase != "end": y += 38
		txt(Vector2(x1, y), G.hood, 21, UI.PAPER, 1); var st := G.W.street(P.pos.x, P.pos.z); if st != G.hood: txt(Vector2(x1, y + 21), st, 16, UI.DIM, 1, UI.semi)

	func fight(P: Player, s: Dictionary, g: Dictionary, air: bool, m: Vector2) -> void:
		var w := size.x; var h := size.y; var x := w - RIM
		for e in ([["man", G.left, "נותרו"], ["team", H.teams, "צוותים"], ["skull", P.kills, "חיסולים"]] if G.squad else [["man", G.left, "נותרו"], ["skull", P.kills, "חיסולים"]]):
			var c := UI.GOLD if e[0] == "skull" and P.kills else UI.PAPER; var tw := txt(Vector2(x, 60), str(e[1]), 36, c, 1, UI.head); UI.sign_(self, e[0], Vector2(x - tw - 17, 48), 9, c); txt(Vector2(x, 78), e[2], 13, UI.DIM, 1, UI.semi); x -= maxf(tw + 34, 52) + 22; 
			if e[0] != "skull": draw_rect(Rect2(x + 10, 34, 1, 42), Color(UI.PAPER, .2))
		feed(w); if G.wall - H.card > 7: vitals(P, h)
		else: return
		friends(P); medals(m, h)
		if P.down: txt(Vector2(m.x, h * .57), "מחכים לעזרה", 24, UI.PAPER, 0, UI.head); UI.bar(self, Rect2(m.x - 130, h * .59, 260, 9), P.hp / 100, UI.RED); UI.bar(self, Rect2(m.x - 130, h * .59 + 13, 260, 5), P.help, UI.GREEN); return
		if not P.alive: return
		if G.aid_at and G.aid_at.help > 0: UI.bar(self, Rect2(m.x - 90, h * .6, 180, 8), G.aid_at.help, UI.GREEN)
		if air: return
		arms(P, s, g, w, h)
		# crosshair: the gap is the real spread
		if G.vm.ads < .6 and P.rl <= 0 and not g.has("scope") and P.ride.is_empty():
			var sp: float = (g.spread if g.has("pellets") else g.get("hip", g.spread * 3.2)) * h * .62 * (1 + Vector2(P.vel.x, P.vel.z).length() * .1) * (1 + P.bloom) * (1.0 if P.on else 1.8) * (.75 if P.crouch else 1.0) + 3; var al := 1 - G.vm.ads / .6
			for v in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]: draw_line(m + v * (sp - 1), m + v * (sp + 10), Color(0, 0, 0, .45 * al), 3.6); draw_line(m + v * sp, m + v * (sp + 9), Color(UI.PAPER, .95 * al), 1.8)
			draw_circle(m, 1.5, Color(UI.PAPER, .9 * al))
		if P.hm_t > 0: var c := Color(P.hm_c, clampf(P.hm_t / .15, 0, 1)); var k := 7 + clampf(P.hm_t, 0, .3) * 22; for v in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(m + v * k, m + v * (k + 9), Color(0, 0, 0, c.a * .5), 4.5, true); draw_line(m + v * k, m + v * (k + 9), c, 2.4, true)
		if P.dir_t > 0:      # where the shot came from
			var a := -Person.turn(P.yaw, P.dir) - PI / 2; var al := clampf(P.dir_t, 0, 1); var o := PackedVector2Array(); var c := PackedColorArray()
			for i in 17: var u := (i - 8) / 8.0; o.append(m + Vector2.from_angle(a + u * .34) * 170); c.append(Color(UI.RED, al * (1 - absf(u))))
			for i in 17: var u := (8 - i) / 8.0; o.append(m + Vector2.from_angle(a + u * .34) * (172 + 26 * (1 - u * u))); c.append(Color(UI.RED, 0))
			draw_polygon(o, c); draw_arc(m, 170, a - .2, a + .2, 20, Color(UI.RED, al), 3, true)
		for b in G.bots: if G.t - b.trod < .9 and not b.friend(P) and b.pos.distance_squared_to(P.pos) < 1600: steps(P, b, m)
		if P.rl > 0 or P.use > 0: var k: float = 1 - P.rl / g.rel if P.rl > 0 else 1 - P.use / P.use_t; txt(Vector2(m.x, h * .59), "טעינה" if P.rl > 0 else "ריפוי" if P.use_k == "meds" else "החלפת פלטה", 15, UI.PAPER, 0, UI.semi); UI.bar(self, Rect2(m.x - 80, h * .6, 160, 5), k, UI.GOLD)
		elif s.ammo * 5 < Guns.mag_of(s) and P.ride.is_empty() and G.msg == "": if P.res[g.ammo] > 0: message(h * .6, "[R]טעינה", -1, 16)
		else: if s.ammo == 0: txt(Vector2(m.x, h * .6), "אין תחמושת", 17, UI.RED)

	func feed(w: float) -> void:
		var y := 108.0
		for f in G.feed:
			var left: float = f.t - G.wall
			if left < 0: continue
			var al := clampf(left / .5, 0, 1); var x := w - RIM; var into := clampf((7 - left) / .18, 0, 1); x += (1 - into) * 40; al *= into
			var col := func(p: Person) -> Color: return Color(UI.GOLD if p == G.P else UI.GREEN if G.squad and p.friend(G.P) else UI.PAPER, al)
			var n := (UI.semi.get_string_size(f.b.name, 0, -1, 17).x if f.b else 0.0) + UI.semi.get_string_size(f.a.name, 0, -1, 17).x + 76 + (22 if f.head else 0); UI.grad(self, Rect2(x - n - 30, y - 1, n + 42, 27), Color(UI.INK, 0), Color(UI.INK, .6 * al))
			if f.b == G.P or f.a == G.P: draw_rect(Rect2(w - RIM + 9, y - 1, 3, 27), Color(UI.GOLD, al))
			if f.b: x -= txt(Vector2(x, y + 18), f.b.name, 17, col.call(f.b), 1, UI.semi) + 8
			if f.how == "gas" or f.k == "": UI.sign_(self, "gas" if f.how == "gas" else "down" if f.how == "down" else "skull", Vector2(x - 20, y + 12), 8, Color(UI.PAPER, al)); x -= 48
			else: UI.fit(self, f.k, Rect2(x - 46, y + 3, 44, 19), Color(1, 1, 1, al)); x -= 54
			if f.how == "down" and f.k != "": UI.sign_(self, "down", Vector2(x - 6, y + 13), 7, Color(UI.RED, al)); x -= 20
			elif f.head: UI.sign_(self, "head", Vector2(x - 6, y + 12), 8, Color(UI.RED, al)); x -= 22
			txt(Vector2(x, y + 18), f.a.name, 17, col.call(f.a), 1, UI.semi); y += 31

	## health, armour, money, things carried: bottom left
	func vitals(P: Player, h: float) -> void:
		var x := RIM; var y := h - 58.0; var L := 300.0; var low := P.hp < 35; var c := Color(UI.RED, .75 + .25 * sin(H.pulse * 8)) if low else UI.PAPER; var r := Profile.rank()
		UI.badge(self, r, Vector2(x + 24, y - 6), 25); x += 62
		for i in 3: UI.bar(self, Rect2(x + L - (i + 1) * 101 + 1, y - 19, 97, 7), (P.armor - i * 50) / 50.0, UI.BLUE, Color(0, 0, 0, .5), 3)
		UI.bar(self, Rect2(x, y - 7, L, 13), H.hp_ / 100, Color(UI.RED, .55)); var k := L * clampf(P.hp / 100, 0, 1); if k > 1: draw_colored_polygon([Vector2(x + L - k + 4, y - 7), Vector2(x + L + 4, y - 7), Vector2(x + L, y + 6), Vector2(x + L - k, y + 6)], c)
		txt(Vector2(x + L, y + 32), str(ceili(P.hp)), 27, c, 1, UI.head); txt(Vector2(x, y + 30), "$%d" % P.money, 20, UI.GOLD, -1, UI.head); x += L + 26
		for e in [["med", P.meds, "H"], ["plate", P.plates, "T"], [P.thr, P.get(Gear.BAG[P.thr]), "G"], ["scan", P.scans, "Q"]]:
			var on: bool = e[1] > 0; var q := Rect2(x, y - 21, 46, 46); draw_rect(q, Color(UI.INK, .5)); draw_rect(Rect2(x, y + 23, 46, 2), Color(UI.PAPER, .6 if on else .15)); UI.sign_(self, e[0], q.get_center() - Vector2(0, 2), 12, Color(UI.PAPER, 1.0 if on else .3))
			if on: txt(Vector2(x + 42, y + 19), str(e[1]), 16, UI.PAPER, 1, UI.head)
			txt(Vector2(x + 23, y + 40), e[2], 12, UI.DIM, 0, UI.bold); x += 52

	func arms(P: Player, s: Dictionary, g: Dictionary, w: float, h: float) -> void:
		var x := w - RIM; var y := h - 84.0; var full: int = Guns.mag_of(s); var low: bool = s.ammo * 5 < full; var rc: Color = Guns.RARE[s.rar].c
		var rw := txt(Vector2(x, y), str(P.res[g.ammo]), 30, UI.DIM, 1, UI.head); draw_line(Vector2(x - rw - 9, y - 22), Vector2(x - rw - 15, y + 2), Color(UI.PAPER, .4), 2, true); var aw := txt(Vector2(x - rw - 24, y), str(s.ammo), 70, UI.RED if low else UI.PAPER, 1, UI.head)
		UI.fit(self, s.k, Rect2(x - rw - aw - 190, y - 56, 150, 58)); var nw := txt(Vector2(x, y - 62), g.n, 18, UI.PAPER, 1); draw_rect(Rect2(x - 26, y - 56, 26, 3), rc); var xs := ", ".join(s.x.keys().map(func(k): return Guns.EXTRAS[k].n)); if xs != "": txt(Vector2(x - nw - 12, y - 62), xs, 13, UI.DIM, 1, UI.semi)
		var n := mini(full, 50); var t := 200.0 / n; for i in n: draw_rect(Rect2(x - (i + 1) * t + 1, y + 9, maxf(1, t - 1.4), 6), Color(UI.RED if low else UI.PAPER, .9) if i < roundi(float(s.ammo) / full * n) else Color(1, 1, 1, .16))
		for i in 3:
			var r := Rect2(x - (3 - i) * 92 + 6, y + 26, 86, 36); var q = P.slots[i]; var on := i == P.cur; draw_rect(r, Color(UI.PAPER, .16) if on else Color(UI.INK, .5))
			if q != null: draw_rect(Rect2(r.position + Vector2(0, 34), Vector2(86, 2)), Guns.RARE[q.rar].c); UI.fit(self, q.k, r.grow_individual(-16, -5, -8, -7), Color(1, 1, 1, 1.0 if on else .55))
			txt(r.position + Vector2(5, 14), str(i + 1), 12, UI.PAPER if on else UI.DIM, -1)

	func medals(m: Vector2, h: float) -> void:
		var y := h * .735
		for e in H.medals:
			var u: float = G.wall - e.t
			if u > 2.6 or u < 0: continue
			var a := clampf(u / .16, 0, 1); var al := a * (1 - smoothstep(2.1, 2.6, u)); var px := int(lerpf(38, 27, 1 - pow(1 - a, 3))); txt(Vector2(m.x, y), e.s, px, Color(e.c, al), 0, UI.head)
			if e.d.size(): txt(Vector2(m.x, y + 22), "   ".join(e.d), 16, Color(UI.GOLD, al)); y += 20
			y += 34

	const MATE := UI.GREEN
	## names over the friends, and their health on the left
	func friends(P: Player) -> void:
		if G.squad == 0: return
		var y := size.y - 116.0; var x := RIM
		for b in G.bots:
			if not b.friend(P): continue
			var c := Color("8a8a80") if not b.alive else UI.RED if b.down else MATE; UI.grad(self, Rect2(x, y - 17, 190, 24), Color(UI.INK, .6), Color(UI.INK, 0)); draw_rect(Rect2(x, y - 17, 3, 24), c); var tw := txt(Vector2(x + 12, y), b.name, 16, UI.PAPER if b.alive else Color(UI.DIM, .7), -1, UI.semi); UI.bar(self, Rect2(x + 80, y - 9, 84, 6), b.hp / 100 if b.alive else 0.0, c, Color(0, 0, 0, .5), 2); tw = tw
			var note := "" if b.alive and not b.down and not b.stay else "בחוץ" if not b.alive else "פצוע" if b.down else "מחכה"
			if note != "": txt(Vector2(x + 174, y), note, 13, c, -1, UI.semi)
			y -= 30
			if not b.alive or b.mode in ["car", "plane"]: continue
			var d := b.pos.distance_to(G.cam.global_position); var q = at(b.pos + Vector3(0, .9 if b.down else 2.15, 0))
			if q == null: continue
			var al := clampf(d / 6, .35, .95); if b.down: UI.sign_(self, "med", q - Vector2(0, 26), 9 + sin(H.pulse * 6), Color(c, al))
			else: UI.sign_(self, "down", q - Vector2(0, -8), 5, Color(c, al))
			txt(q, b.name, 15, Color(c, al)); if d > 40: txt(q + Vector2(0, 27), "%d מ׳" % d, 12, Color(c, .8), 0, UI.semi)

	## enemies on foot nearby: a pair of footprints on a ring, in the direction they come from; bigger and redder when close
	func steps(P: Player, b: Bot, m: Vector2) -> void:
		var age := G.t - b.trod
		if not b.alive or age > .9: return
		var dx := b.pos.x - P.pos.x; var dz := b.pos.z - P.pos.z; var d := sqrt(dx * dx + dz * dz)
		if d > 36: return
		var a := -Person.turn(P.yaw, atan2(-dx, -dz)); var k := 1 - d / 36; var s := (1 + k * .8) * .5; var c := UI.RED if d < 14 else UI.GOLD; c.a = (1 - age / .9) * (.45 + k * .55); var T := Transform2D(a, Vector2.ONE, 0, m) * Transform2D(0, Vector2(s, s), 0, Vector2(0, -125)); draw_set_transform_matrix(T)
		for e in [-1, 1]:
			for q in [[Color(.07, .08, .05, .8 * c.a), 1.6], [c, 0.0]]: draw_set_transform_matrix(T * Transform2D(0, Vector2(1, 1.6), 0, Vector2(e * 8, e * 5 - 3))); draw_circle(Vector2.ZERO, 5 + q[1], q[0]); draw_set_transform_matrix(T * Transform2D(0, Vector2(1, 1.2), 0, Vector2(e * 8, e * 5 + 10))); draw_circle(Vector2.ZERO, 3.6 + q[1], q[0])
		draw_set_transform_matrix(Transform2D(a - PI / 2, m)); draw_arc(Vector2.ZERO, 137, -.13 * s * 2, .13 * s * 2, 14, c, 3, true); draw_set_transform_matrix(Transform2D())

	## directions, and on them the friends, the mark, the crate and whoever shoots nearby
	func compass(P: Player, cx: float) -> void:
		var hd := fposmod(-P.yaw * 180 / PI, 360); var N := {0: "צפון", 45: "צפ־מז", 90: "מזרח", 135: "דר־מז", 180: "דרום", 225: "דר־מע", 270: "מערב", 315: "צפ־מע"}; var Z := 3.6; var R := 78.0
		UI.grad(self, Rect2(cx - R * Z, 46, R * Z, 1), Color(UI.PAPER, 0), Color(UI.PAPER, .5)); UI.grad(self, Rect2(cx, 46, R * Z, 1), Color(UI.PAPER, .5), Color(UI.PAPER, 0))
		for a in range(0, 360, 15):
			var d := fposmod(a - hd + 180, 360) - 180
			if absf(d) > R: continue
			var c := Color(UI.PAPER, 1 - absf(d) / R); var x := cx + d * Z; draw_rect(Rect2(x - .75, 39 if N.has(a) else 42, 1.5, 7 if N.has(a) else 4), c)
			if N.has(a): txt(Vector2(x, 34), N[a], 18 if a % 90 == 0 else 14, c, 0, UI.head if a % 90 == 0 else UI.semi)
			elif absf(d) > 12: txt(Vector2(x, 36), str(a), 12, Color(c, c.a * .6), 0, UI.semi)
		draw_colored_polygon([Vector2(cx - 6, 57), Vector2(cx + 6, 57), Vector2(cx, 49)], UI.GOLD); txt(Vector2(cx, 74), "%d°" % (roundi(hd) % 360), 15, UI.PAPER, 0, UI.head)
		var dot := func(p: Vector3, k: String, c: Color, s: float): var d := fposmod(rad_to_deg(atan2(p.x - P.pos.x, -(p.z - P.pos.z))) - hd + 180, 360) - 180; UI.sign_(self, k, Vector2(cx + clampf(d, -R + 6, R - 6) * Z, 47), s, Color(c, .95 if absf(d) < R - 6 else .5))
		if G.tour: return
		for b in G.bots:
			if G.squad and b.alive and b.friend(P): dot.call(b.pos, "mark", UI.RED if b.down else UI.GREEN, 5.0)
			elif b.alive and G.t - b.loud < 1.2 and b.pos.distance_squared_to(P.pos) < 22500: dot.call(b.pos, "mark", UI.RED, 6.0)
		if G.supply: dot.call(G.supply.pos, "box", Color("ff9a6c"), 7.0)
		if G.mark_at != null: dot.call(G.mark_at, "mark", UI.GOLD, 7.0)

	func shop() -> void:
		var n: int = G.offers.size(); var r := Rect2(size.x / 2 - 270, size.y / 2 - (n * 40 + 118) / 2, 540, n * 40 + 118); draw_rect(r, Color(UI.INK, .93)); draw_rect(Rect2(r.position, Vector2(540, 3)), UI.GOLD); UI.corners(self, r.grow(6), 16, Color(UI.PAPER, .4), 1.5); var y := r.position.y + 48; UI.fit(self, G.P.slot().k, Rect2(r.position.x + 130, y - 34, 130, 44)); txt(Vector2(r.end.x - 24, y), "שדרוג " + Guns.GUNS[G.P.slot().k].n, 28, UI.PAPER, 1, UI.head); txt(Vector2(r.position.x + 24, y), "$%d" % G.P.money, 28, UI.GOLD, -1, UI.head); y += 18
		for i in n: var o: Array = G.offers[i]; var al := 1.0 if o[2] and G.P.money >= o[1] else .35; draw_rect(Rect2(r.position.x + 24, y, 492, 1), Color(1, 1, 1, .12)); y += 40; UI.key(self, Vector2(r.end.x - 26, y - 13), "1234567890-="[i], 15); txt(Vector2(r.end.x - 66, y - 12), o[0], 19, Color(UI.PAPER, al), 1, UI.semi); txt(Vector2(r.position.x + 26, y - 12), "$%d" % o[1], 20, Color(UI.GOLD, al), -1, UI.head)
		txt(Vector2(r.end.x - 24, r.end.y - 16), "מספר לקנייה, E לסגירה", 15, UI.DIM, 1, UI.semi)
