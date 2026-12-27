class_name MapView
extends Control
## The map: the whole city, or a round piece around the player that turns with them.
const HUES := [Color8(198, 150, 70), Color8(92, 140, 96), Color8(86, 126, 168), Color8(168, 96, 84), Color8(142, 112, 164), Color8(96, 152, 150), Color8(178, 134, 110), Color8(128, 140, 72)]
var G: Game
var whole := true
var S := 1500.0
var piece: Piece
var big_tex: Texture2D

## a sharp piece of 520 m around the player, drawn again after every 90 m
class Piece extends Node2D:
	var G: Game
	var at := Vector2(1e9, 0)
	var view: SubViewport
	const L := 520.0
	const P := 1040.0
	func ask(p: Vector2) -> void:
		if absf(p.x - at.x) < 90 and absf(p.y - at.y) < 90: return
		at = p.round(); queue_redraw(); view.render_target_update_mode = SubViewport.UPDATE_ONCE
	func _draw() -> void:
		if at.x > 1e8: return
		var D: Dictionary = G.W.D; var s := P / L; var o := at - Vector2(L, L) / 2; var f: Array = D.frame; var n := int(D.hoodN); var c: float = 2.0 * f[4] / n; draw_rect(Rect2(0, 0, P, P), Color("3a3e31")); draw_set_transform(-o * s, 0, Vector2(s, s))
		for j in range(floori((o.y - f[1] + f[4]) / c), floori((o.y + L - f[1] + f[4]) / c) + 1):
			for i in range(floori((o.x - f[0] + f[4]) / c), floori((o.x + L - f[0] + f[4]) / c) + 1):
				var x: float = f[0] - f[4] + i * c; var z: float = f[1] - f[4] + j * c; var h := G.W.hood_at(x + c / 2, z + c / 2)
				if h: var k: Color = HUES[int(D.hoods[h - 1].get("hue", 0)) % 8]; draw_rect(Rect2(x, z, c + .5, c + .5), Color(k, .32))
		var box := Rect2(o, Vector2(L, L))
		for a in G.hud.areas: if box.intersects(a[1]): draw_colored_polygon(a[0], Color("6b7a4a") if a[2] == "pitch" else Color("58663b"))
		var R := G.W.near_roads(at, L * .5)
		for ps in 2:
			for r in R: var w: float = r[2].w + (0 if ps else 3); var k := (Color("e2c27a") if r[2].m or r[2].fast else Color("c8c4b4") if r[2].big else Color("8d8a7c")) if ps else Color("24261f"); draw_polyline(r[0], k, w); draw_circle(r[0][0], w / 2, k); draw_circle(r[0][-1], w / 2, k)
		for b in G.hud.blds: if box.intersects(b[1]): draw_colored_polygon(b[0], Color("a59d8b") if b[2] > 9 else Color("8b8372")); draw_polyline(b[3], Color("23251f"), .6)
		for l in D.lines: if absf(l[0] - at.x) < L and absf(l[1] - at.y) < L: draw_line(Vector2(l[0], l[1]), Vector2(l[2], l[3]), Color(1, .96, .85, .67), 2.5)

func _init() -> void: clip_contents = true; mouse_filter = MOUSE_FILTER_IGNORE; texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
func setup(g: Game, w: bool) -> void:
	G = g; whole = w; big_tex = load("res://assets/pics/map_big.webp")
	if not w: var v := SubViewport.new(); v.size = Vector2i(1040, 1040); v.disable_3d = true; v.msaa_2d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(v); piece = Piece.new(); piece.G = g; piece.view = v; v.add_child(piece)

func _draw() -> void:
	if G == null or G.W.D.is_empty(): return
	var P := G.P; var D: Dictionary = G.W.D; var f: Array = D.frame; var fit := size.x / S; var air := P.mode != ""; var c := Vector2(f[0], f[1]) if whole else Vector2(P.pos.x, P.pos.z); var k: float = S / (2 * f[4]) if whole else .42 if air else 1.7; var rot := 0.0 if whole else P.yaw
	var T := Transform2D(rot, Vector2(fit, fit), 0, size / 2); draw_set_transform_matrix(T); var at := func(x: float, z: float) -> Vector2: return (Vector2(x, z) - c) * k
	if whole or k < .8: var h: float = f[4] * k; var m: Vector2 = at.call(f[0], f[1]); draw_texture_rect(big_tex, Rect2(m - Vector2(h, h), Vector2(h, h) * 2), false)
	else: piece.ask(c); var h := Piece.L * k; draw_texture_rect(piece.view.get_texture(), Rect2(at.call(piece.at.x, piece.at.y) - Vector2(h, h) / 2, Vector2(h, h)), false)
	var z := G.zone
	if not G.tour:
		var W := S * 1.6; var o: Vector2 = at.call(z.x, z.z); var r: float = z.r * k; draw_arc(o, r + W / 2, 0, TAU, 128, Color(.24, .07, .04, .34) if whole else Color(.47, .12, .06, .38), W); draw_arc(o, r, 0, TAU, 128, Color("ffb02e"), 5, true)
		if z.nr > 0: draw_arc(at.call(z.nx, z.nz), z.nr * k, 0, TAU, 96, Color.WHITE, 3.5, true)
	var dot := func(x: float, y: float, r: float, col: Color) -> void: var p: Vector2 = at.call(x, y); draw_circle(p, r + 1.5, Color("12140e")); draw_circle(p, r, col)
	var sq := func(x: float, y: float, r: float, col: Color) -> void: draw_set_transform_matrix(T * Transform2D(-rot, at.call(x, y))); draw_rect(Rect2(-r - 1.5, -r - 1.5, 2 * r + 3, 2 * r + 3), Color("12140e")); draw_rect(Rect2(-r, -r, 2 * r, 2 * r), col); draw_set_transform_matrix(T)
	if not whole:
		var far := S * .5 / k
		for q in G.zips.list: draw_line(at.call(q.a.x, q.a.z), at.call(q.b.x, q.b.z), Color(1, 1, 1, .8), 2.5, true)
		for l in G.loot:
			if absf(l.pos.x - c.x) > far or absf(l.pos.z - c.y) > far: continue
			if l.kind == "chest": sq.call(l.pos.x, l.pos.z, 5.5, Color("ffd23f"))
			elif l.kind == "bench": sq.call(l.pos.x, l.pos.z, 5.5, Color("5fb4ff"))
			elif l.kind == "car": sq.call(l.pos.x, l.pos.z, 7, Color("7be36a"))
			elif l.kind == "ride": dot.call(l.pos.x, l.pos.z, 6, Color("7be36a"))
	if G.supply: sq.call(G.supply.pos.x, G.supply.pos.z, 9 if whole else 8, Color("ff8a5c"))
	if G.mark_at != null: dot.call(G.mark_at.x, G.mark_at.z, 9, Color("ffd23f"))
	var sc := G.gear.scan > 0; var r2 := Gear.SCAN_R
	if sc and G.state != "lobby": var u := fmod(14 - G.gear.scan, 2.0) / 2; draw_arc(at.call(P.pos.x, P.pos.z), r2 * u * k, 0, TAU, 64, Color(.35, 1, .75, 1 - u), 4, true)
	for b in G.bots:
		if not b.alive: continue
		if b.friend(P):
			if G.squad and b.mode != "plane" and G.state != "lobby": dot.call(b.pos.x, b.pos.z, 7, Color("ff6a4a") if b.down else Color("7be36a"))
			continue
		var d := Vector2(b.pos.x - P.pos.x, b.pos.z - P.pos.z).length()
		if (G.t - b.loud < 1.5 and d < 150) or G.t - b.spot_t < 2.5 or (sc and d < r2 and b.mode == ""): dot.call(b.pos.x, b.pos.z, 7, Color("ff4a30"))
	if not G.pl.is_empty() and (P.mode == "plane" or G.state == "lobby"): var q := G.pl; draw_dashed_line(at.call(q.x - q.d.x * 1080, q.z - q.d.z * 1080), at.call(q.x + q.d.x * 1080, q.z + q.d.z * 1080), Color("ffe9b0"), 5, 16)
	for h in D.hoods:   # names stay upright
		var p: Vector2 = at.call(h.c[0], h.c[1])
		if not whole and p.length() > S * .46: continue
		draw_set_transform_matrix(T * Transform2D(-rot, p)); var px := int(S * .0165) if whole else 23; var w := Hud.bold.get_string_size(h.n, 0, -1, px).x; draw_string_outline(Hud.bold, Vector2(-w / 2, px * .35), h.n, 0, -1, px, 6, Color(.07, .08, .05, .88)); draw_string(Hud.bold, Vector2(-w / 2, px * .35), h.n, 0, -1, px)
	if G.state != "lobby": draw_set_transform_matrix(T * Transform2D(-P.yaw, at.call(P.pos.x, P.pos.z))); draw_colored_polygon([Vector2(0, -21), Vector2(16, 17), Vector2(0, 9), Vector2(-16, 17)], Color("14150f")); draw_colored_polygon([Vector2(0, -17), Vector2(12, 13), Vector2(0, 6), Vector2(-12, 13)], Color.WHITE)
