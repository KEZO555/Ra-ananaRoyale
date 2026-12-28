class_name UI
extends RefCounted
## The look of everything written on the screen: letters, colours, small signs, badges of the ranks.
const INK := Color("0a0c0e")
const PAPER := Color("eeebe2")
const DIM := Color("a3a69f")
const GOLD := Color("e9b44c")
const RED := Color("ef4b38")
const GREEN := Color("8ed672")
const BLUE := Color("7fbcf5")
static var head: Font      # titles and numbers: narrow and heavy
static var bold: Font
static var semi: Font
static var icons := {}

## the letters come with the game, so that every computer shows the same
static func fonts() -> void:
	if bold: return
	var sys := SystemFont.new(); sys.font_names = ["Segoe UI", "Arial Hebrew", "Arial", "sans-serif"]
	var he: FontFile = load("res://assets/font/hebrew.woff2"); var la: FontFile = load("res://assets/font/latin.woff2"); var ts := TextServerManager.get_primary_interface(); var w := ts.name_to_tag("wght"); var d := ts.name_to_tag("wdth"); var o := []
	for e in [[850, 66], [700, 80], [560, 84]]:
		var b := FontVariation.new(); b.base_font = he; b.variation_opentype = {w: e[0], d: e[1]}; var a := FontVariation.new(); a.base_font = la; a.variation_opentype = {w: e[0], d: e[1]}; a.fallbacks = [b, sys]; o.append(a)
	head = o[0]; bold = o[1]; semi = o[2]

static func icon(k: String) -> Texture2D:
	if not icons.has(k): icons[k] = load("res://assets/ui/%s.webp" % k)
	return icons[k]
## a picture as large as possible inside a box
static func fit(c: CanvasItem, k: String, r: Rect2, col := Color.WHITE) -> void:
	var t := icon(k); var z := t.get_size() * minf(r.size.x / t.get_size().x, r.size.y / t.get_size().y); c.draw_texture_rect(t, Rect2(r.get_center() - z / 2, z), false, col)

## text with a soft shadow. al: -1 begins at p, 0 around p, 1 ends at p. Gives its width
static func txt(c: CanvasItem, p: Vector2, s: String, px: int, col := PAPER, al := 0, f: Font = null) -> float:
	if f == null: f = bold
	var w := f.get_string_size(s, 0, -1, px).x; var q := p - Vector2(w * (.5 if al == 0 else 1.0 if al > 0 else 0.0), 0)
	c.draw_string_outline(f, q + Vector2(0, 1), s, 0, -1, px, 5 if px < 30 else 8, Color(0, 0, 0, .55 * col.a)); c.draw_string(f, q, s, 0, -1, px, col); return w
## a strip that fades from one colour to the other, from left to right
static func grad(c: CanvasItem, r: Rect2, a: Color, b: Color) -> void: c.draw_polygon([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], [a, b, b, a])
static func fall(c: CanvasItem, r: Rect2, a: Color, b: Color) -> void: c.draw_polygon([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], [a, a, b, b])
## a leaning bar; part of it filled from the right
static func bar(c: CanvasItem, r: Rect2, part: float, col: Color, back := Color(0, 0, 0, .5), lean := 4.0) -> void:
	for e in [[1.0, back], [clampf(part, 0, 1), col]]:
		var w: float = r.size.x * e[0]
		if w < 1: continue
		var x := r.end.x - w; c.draw_colored_polygon([Vector2(x + lean, r.position.y), Vector2(r.end.x + lean, r.position.y), Vector2(r.end.x, r.end.y), Vector2(x, r.end.y)], e[1])
## four corners instead of a frame
static func corners(c: CanvasItem, r: Rect2, n: float, col: Color, w := 2.0) -> void:
	for e in [[r.position, 1, 1], [Vector2(r.end.x, r.position.y), -1, 1], [r.end, -1, -1], [Vector2(r.position.x, r.end.y), 1, -1]]: c.draw_line(e[0], e[0] + Vector2(n * e[1], 0), col, w); c.draw_line(e[0], e[0] + Vector2(0, n * e[2]), col, w)
static func key(c: CanvasItem, p: Vector2, s: String, px: int) -> float:
	var w := maxf(px * 1.5, bold.get_string_size(s, 0, -1, px).x + px * .8); var r := Rect2(p.x - w, p.y - px * 1.1, w, px * 1.48); c.draw_rect(r, Color(PAPER, .94)); c.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 2), Vector2(w, 2)), Color(0, 0, 0, .35)); c.draw_string(bold, Vector2(p.x - w, p.y), s, HORIZONTAL_ALIGNMENT_CENTER, w, px, INK); return w

## small drawn signs, s: half the height
static func sign_(c: CanvasItem, k: String, p: Vector2, s: float, col: Color) -> void:
	var P := func(l: Array) -> PackedVector2Array:
		var o := PackedVector2Array()
		for i in range(0, l.size(), 2): o.append(p + Vector2(l[i], l[i + 1]) * s)
		return o
	match k:
		"med": c.draw_rect(Rect2(p - Vector2(.3, .9) * s, Vector2(.6, 1.8) * s), col); c.draw_rect(Rect2(p - Vector2(.9, .3) * s, Vector2(1.8, .6) * s), col)
		"plate": c.draw_colored_polygon(P.call([-.72, -.7, -.3, -.95, .3, -.95, .72, -.7, .72, .25, 0, .98, -.72, .25]), col); c.draw_colored_polygon(P.call([-.4, -.45, .4, -.45, .4, .1, 0, .5, -.4, .1]), Color(0, 0, 0, .5))
		"nade", "smoke", "flash":
			if k == "nade": c.draw_circle(p + Vector2(0, .28) * s, .66 * s, col, true, -1, true)
			else: c.draw_rect(Rect2(p + Vector2(-.42, -.38) * s, Vector2(.84, 1.34) * s), col)
			c.draw_rect(Rect2(p + Vector2(-.24, -.72) * s, Vector2(.48, .3) * s), col); c.draw_line(p + Vector2(.2, -.78) * s, p + Vector2(.82, -.3) * s, col, .16 * s, true)
			if k == "smoke": for y in [0.0, .34]: c.draw_rect(Rect2(p + Vector2(-.42, y) * s, Vector2(.84, .13) * s), Color(0, 0, 0, .55))
			if k == "flash": c.draw_colored_polygon(P.call([.12, -.26, -.26, .36, -.02, .36, -.12, .86, .28, .2, .04, .2]), Color(0, 0, 0, .6))
		"scan": for r in [.95, .6]: c.draw_arc(p + Vector2(0, .4) * s, r * s, -PI * .82, -PI * .18, 16, col, .16 * s, true)
		"skull":
			c.draw_circle(p - Vector2(0, .2) * s, .72 * s, col, true, -1, true); c.draw_rect(Rect2(p + Vector2(-.4, .3) * s, Vector2(.8, .6) * s), col)
			for x in [-.3, .3]: c.draw_circle(p + Vector2(x, -.12) * s, .2 * s, Color(0, 0, 0, .75))
			for x in [-.14, .14]: c.draw_line(p + Vector2(x, .5) * s, p + Vector2(x, .92) * s, Color(0, 0, 0, .6), .1 * s)
		"head": c.draw_arc(p, .72 * s, 0, TAU, 24, col, .16 * s, true); c.draw_circle(p, .2 * s, col); for v in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: c.draw_line(p + v * .5 * s, p + v * s, col, .16 * s)
		"man": c.draw_circle(p - Vector2(0, .5) * s, .36 * s, col, true, -1, true); c.draw_colored_polygon(P.call([-.62, .95, -.62, .3, -.34, .02, .34, .02, .62, .3, .62, .95]), col)
		"team": for x in [-.62, .62]: sign_(c, "man", p + Vector2(x, .12) * s, s * .7, Color(col, col.a * .6)); 
		"down": c.draw_colored_polygon(P.call([-.7, -.3, .7, -.3, 0, .75]), col)
		"mark": c.draw_colored_polygon(P.call([0, -.9, .6, 0, 0, .9, -.6, 0]), col)
		"box": c.draw_rect(Rect2(p - Vector2(.75, .5) * s, Vector2(1.5, 1.1) * s), col); c.draw_line(p + Vector2(-.75, -.05) * s, p + Vector2(.75, -.05) * s, Color(0, 0, 0, .6), .16 * s)
		"gas": c.draw_arc(p, .8 * s, 0, TAU, 28, col, .18 * s, true); c.draw_line(p, p + Vector2(0, -.5) * s, col, .18 * s, true); c.draw_line(p, p + Vector2(.36, .1) * s, col, .18 * s, true)
	if k == "team": sign_(c, "man", p, s, col)

## the badge of a rank: angles, then bars, then diamonds, then stars
static func badge(c: CanvasItem, r: int, p: Vector2, s: float, col := GOLD) -> void:
	c.draw_colored_polygon([p + Vector2(-s * .86, -s), p + Vector2(s * .86, -s), p + Vector2(s * .86, s * .55), p + Vector2(0, s * 1.12), p + Vector2(-s * .86, s * .55)], Color(.055, .065, .07, .92)); c.draw_polyline([p + Vector2(-s * .86, -s), p + Vector2(s * .86, -s), p + Vector2(s * .86, s * .55), p + Vector2(0, s * 1.12), p + Vector2(-s * .86, s * .55), p + Vector2(-s * .86, -s)], Color(col, .75), maxf(1.2, s * .055), true)
	var q := p - Vector2(0, s * .06)
	if r == 0: c.draw_line(q - Vector2(s * .3, 0), q + Vector2(s * .3, 0), Color(col, .7), s * .13, true); return
	if r <= 6:
		var n := mini(r, 3); var y0 := -(n - 1) * .17
		for i in n: var y := (y0 + i * .34) * s; c.draw_polyline([q + Vector2(-s * .5, y - s * .16), q + Vector2(0, y + s * .16), q + Vector2(s * .5, y - s * .16)], col, s * .15, true)
		for i in maxi(0, r - 3): c.draw_circle(q + Vector2((i - (r - 4) * .5) * .3 * s, -s * .72), s * .08, col, true, -1, true)
		return
	var g := (r - 7) / 3; var m := (r - 7) % 3 + 1
	for i in m:
		var o := q + Vector2((i - (m - 1) * .5) * s * .5, 0)
		match g:
			0: c.draw_rect(Rect2(o - Vector2(s * .13, s * .5), Vector2(s * .26, s)), col)
			1: c.draw_colored_polygon([o - Vector2(0, s * .5), o + Vector2(s * .22, 0), o + Vector2(0, s * .5), o - Vector2(s * .22, 0)], col)
			_:
				var l := PackedVector2Array()
				for j in 10: l.append(o + Vector2(0, -s * (.3 if j % 2 == 0 else .13)).rotated(j * PI / 5))
				c.draw_colored_polygon(l, col)
