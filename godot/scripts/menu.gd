class_name Menu
extends RefCounted
## Start screen, settings, keys, credits, pause, lobby, end. Works with the mouse or with the arrow keys and Enter.
## Behind the pages stands the Stage: the team in the street, or the weapon.
const KEYS := [["W A S D", "הליכה"], ["Shift", "ריצה: לחיצה נועלת, לחיצה נוספת משחררת"], ["X", "ריצה קדימה בלי ידיים"], ["C", "כריעה, ותוך כדי ריצה החלקה"], ["רווח", "קפיצה, טיפוס על קיר, מצנח"], ["קליק שמאלי", "ירי"], ["קליק ימני", "כיוון"], ["R", "טעינה"], ["1 2 3, גלגלת", "החלפת נשק"], ["E", "נשק, ארגז, שדרוג, נסיעה. להחזיק ליד חבר פצוע: עזרה"], ["H", "ערכת ריפוי"], ["T", "פלטת שריון"], ["G, B", "זריקת רימון, החלפה בין רסס, עשן והלם"], ["V", "סכין, מאחור חיסול מיידי"], ["Q", "סורק: מראה במפה מי קרוב"], ["L", "פנס על הנשק. בחושך רואים אותו מרחוק"], ["J", "הצוות: לחכות כאן או לבוא אחריי"], ["M", "מפה, ולחיצה עליה מסמנת מקום"], ["Z", "סימון המקום שמולך"], ["N", "השתקה"], ["Esc", "הפסקה"]]
const TIPS := ["סכין מאחור מחסלת בבת אחת", "מגג שיש אליו מדרגות אפשר לרדת באומגה", "פנס דולק בלילה מגלה אתכם מרחוק", "חבר פצוע קם אם מחזיקים E לידו", "עשן מסתיר גם מהבוטים", "במכונית אתם מוגנים יותר, עד שהיא מתפוצצת", "ארגז אספקה נוחת בכל פעם שהאזור מצטמצם"]
const CRED := "מפה: © תורמי OpenStreetMap, רישיון ODbL, openstreetmap.org/copyright

תמונות הרחוב שלפיהן נבנו החזיתות: Mapillary, הצלמים nadavs23 ו־trigSkarim, רישיון CC BY-SA 4.0, עובדו

Heights: produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. SRTM data courtesy of the U.S. Geological Survey.

חיילים ותנועות: Microsoft Rocketbox, © 2020 Microsoft, רישיון MIT

אקדח, רובה צלפים, ארגזים, ריהוט רחוב וחומרים: Poly Haven, CC0

אותיות: Noto Sans Hebrew, © 2022 The Noto Project Authors, רישיון SIL Open Font License 1.1

המשחק נבנה במנוע Godot, © Godot Engine contributors, רישיון MIT, godotengine.org/license"
const TITLE := {"set": "הגדרות", "keys": "מקשים", "cred": "קרדיטים", "tour": "סיור ברעננה", "net": "משחק עם חבר", "room": "משחק עם חבר", "prof": "דרגה וצבעי נשק", "pause": "הפסקה"}
const W0 := 500.0          # width of the column of lines
var G: Game
var root := Control.new()
var back_ := Back.new()    # everything drawn behind the lines
var body := VBoxContainer.new()
var top := Control.new()   # keeps the place of the name of the game or of the page
var scroll := ScrollContainer.new()
var lines := VBoxContainer.new()
var lob := Lobby.new()
var lob_map := MapView.new()
var cards: Array[Card] = []
var go_b: Row
var page := ""
var from := "main"
var items := []
var btns: Array[Row] = []
var cur := 0
var loaded_q := ""
var end_at := 0.0
var clock := 0.0
var seen := 0             # the state of the network this page shows
var opened_at := 0.0
var load_s := ""
var load_p := 0.0
var load_q := 0.0

## one line of the menu
class Row extends Button:
	var t := ""
	var note := ""
	var big := false
	var on := false
	var adj := false
	var closed := false
	var a := 0.0
	var born := 0.0
	var col := Color(0, 0, 0, 0)      # a sample of paint
	func _init(s := "", n := "") -> void:
		t = s; note = n; flat = true; focus_mode = Control.FOCUS_NONE; size_flags_horizontal = Control.SIZE_EXPAND_FILL; custom_minimum_size = Vector2(W0, 46)
		for k in ["normal", "hover", "pressed", "focus"]: add_theme_stylebox_override(k, StyleBoxEmpty.new())
	func _process(dt: float) -> void: a = lerpf(a, 1.0 if on else 0.0, 1 - exp(-16 * dt)); born += dt; queue_redraw()
	func _draw() -> void:
		var e := clampf(born / .22, 0, 1); e = 1 - pow(1 - e, 3); modulate.a = e; var w := size.x; var h := size.y; var x := w - 20 + (1 - e) * 46 - a * 12; var px := 31 if big else 25; var c := UI.PAPER.lerp(UI.INK, a); var y := h / 2 + px * .35
		if closed: c.a = .55 + a * .3
		if a > .01: UI.grad(self, Rect2(w * (1 - a), 1, w * a, h - 2), Color(UI.GOLD, .55 * a), Color(UI.GOLD, a)); draw_rect(Rect2(w - 5, 1, 5, h - 2), Color(UI.PAPER, a))
		else: draw_rect(Rect2(0, h - 1, w, 1), Color(UI.PAPER, .09))
		if col.a > 0: draw_rect(Rect2(x - 30, h / 2 - 12, 30, 24), col); draw_rect(Rect2(x - 30, h / 2 - 12, 30, 24), Color(UI.PAPER, .5), false, 1); x -= 44
		var f := UI.head if big or on else UI.bold; draw_string(f, Vector2(x - f.get_string_size(t, 0, -1, px).x, y), t, 0, -1, px, c)
		if note == "": return
		var nw := UI.semi.get_string_size(note, 0, -1, 18).x
		if adj:      # two arrows, the note between them
			for q in [[18.0, -1.0], [170.0, 1.0]]: var p := Vector2(q[0], h / 2); draw_colored_polygon([p + Vector2(q[1] * 6, 0), p + Vector2(-q[1] * 4, -6), p + Vector2(-q[1] * 4, 6)], Color(c, .9))
			draw_string(UI.semi, Vector2(94 - nw / 2, h / 2 + 6), note, 0, -1, 18, c)
		else: draw_string(UI.semi, Vector2(14, h / 2 + 6), note, 0, -1, 18, Color(c, .75 + a * .25))

## a weapon to choose before the flight
class Card extends Button:
	var k := ""
	var n := 0
	var on := false
	var a := 0.0
	func _init(q: String, i: int) -> void:
		k = q; n = i; flat = true; focus_mode = Control.FOCUS_NONE; custom_minimum_size = Vector2(226, 92); size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_vertical = Control.SIZE_EXPAND_FILL
		for s in ["normal", "hover", "pressed", "focus"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
	func _process(dt: float) -> void: a = lerpf(a, 1.0 if on else .3 if is_hovered() else 0.0, 1 - exp(-14 * dt)); queue_redraw()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size); draw_rect(r, Color(UI.PAPER, .045)); UI.fall(self, r, Color(UI.GOLD, 0), Color(UI.GOLD, .34 * a)); UI.fit(self, k, Rect2(18, 8, size.x - 36, size.y - 40), Color(1, 1, 1, .72 + a * .28)); draw_rect(Rect2(0, size.y - 3, size.x, 3), Color(UI.PAPER, .16).lerp(UI.GOLD, a))
		UI.txt(self, Vector2(size.x - 11, size.y - 12), Guns.GUNS[k].type, 17, UI.PAPER, 1); UI.txt(self, Vector2(11, size.y - 12), str(n), 14, UI.DIM, -1)

## the name of the game, sharp at every size
static func logo(c: CanvasItem, p: Vector2, px: int, al := 1.0) -> void:
	var w := UI.txt(c, p, "רעננה", px, Color(UI.PAPER, al), 1, UI.head); var s := int(px * .43); var f := UI.head; var word := "רויאל"; var sum := 0.0
	for i in 5: sum += f.get_string_size(word[i], 0, -1, s).x
	var gap := (w - 4 - sum) / 4; var x := p.x - 2; var y := p.y + s * 1.02
	for i in 5: x -= UI.txt(c, Vector2(x, y), word[i], s, Color(UI.GOLD, al), 1, f) + gap
	c.draw_rect(Rect2(p.x - w, p.y + px * .1, w, maxf(2, px * .022)), Color(UI.GOLD, al))

class Back extends Control:
	var M: Menu
	func _draw() -> void:
		var w := size.x; var h := size.y; var x := w - 76; var G := M.G
		if M.page == "load": wait(w, h); return
		if M.page == "lobby": return
		draw_polygon([Vector2(w - 900, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - 900, h)], [Color(UI.INK, 0), Color(UI.INK, .93), Color(UI.INK, .93), Color(UI.INK, 0)]); UI.fall(self, Rect2(0, 0, w, 130), Color(UI.INK, .55), Color(UI.INK, 0)); UI.fall(self, Rect2(0, h - 150, w, 150), Color(UI.INK, 0), Color(UI.INK, .8))
		var e := clampf((M.clock - M.opened_at) / .3, 0, 1); e = 1 - pow(1 - e, 3)
		if M.page == "main": Menu.logo(self, Vector2(x, 146), 112); person(w, h)
		elif M.page == "end": pass
		else: UI.txt(self, Vector2(x + (1 - e) * 40, 104), TITLE.get(M.page, ""), 58, Color(UI.PAPER, e), 1, UI.head); draw_rect(Rect2(x - W0 * e, 122, W0 * e, 2), UI.GOLD)
		var k := x
		for q in [["חצים", "בחירה"], ["Enter", "אישור"]] + ([["Esc", "חזרה"]] if not M.page in ["main", "end"] else []): k -= UI.key(self, Vector2(k, h - 34), q[0], 13) + 8; k -= UI.txt(self, Vector2(k, h - 34), q[1], 15, UI.DIM, 1, UI.semi) + 24
	## the player's card: rank and how far to the next
	func person(_w: float, h: float) -> void:
		var r := Profile.rank(); var p := Vector2(60, h - 96); UI.badge(self, r, p + Vector2(32, 14), 36); var x0 := p.x + 86; UI.txt(self, Vector2(x0, p.y + 10), Profile.RANKS[r], 34, UI.PAPER, -1, UI.head); UI.bar(self, Rect2(x0, p.y + 24, 270, 6), Profile.part(), UI.GOLD, Color(1, 1, 1, .18), 3)
		UI.txt(self, Vector2(x0, p.y + 52), "%d נקודות" % Profile.d.xp, 16, UI.DIM, -1, UI.semi); UI.txt(self, Vector2(x0 + 270, p.y + 52), "%d ניצחונות, %d חיסולים" % [Profile.d.wins, Profile.d.kills], 16, UI.DIM, 1, UI.semi)
	## while the city is being built: its real map, coming slowly closer
	func wait(w: float, h: float) -> void:
		draw_rect(Rect2(0, 0, w, h), UI.INK); var t := load("res://assets/pics/map_big.webp"); var z := w * (1.05 + M.clock * .012); draw_texture_rect(t, Rect2(Vector2(w, h) / 2 - Vector2(z, z) / 2, Vector2(z, z)), false, Color(.42, .45, .47)); UI.grad(self, Rect2(0, 0, w * .25, h), Color(UI.INK, .9), Color(UI.INK, 0)); UI.grad(self, Rect2(w * .3, 0, w * .7, h), Color(UI.INK, 0), Color(UI.INK, .95)); UI.fall(self, Rect2(0, h * .55, w, h * .45), Color(UI.INK, 0), UI.INK)
		Menu.logo(self, Vector2(w - 90, h * .4), 170); var y := h - 104; draw_rect(Rect2(90, y, w - 180, 3), Color(UI.PAPER, .16)); var q := (w - 180) * M.load_q; draw_rect(Rect2(w - 90 - q, y, q, 3), UI.GOLD); draw_circle(Vector2(w - 90 - q, y + 1.5), 5, UI.GOLD, true, -1, true)
		UI.txt(self, Vector2(w - 90, y + 36), M.load_s, 19, UI.PAPER, 1, UI.semi); UI.txt(self, Vector2(90, y + 36), "%d%%" % roundi(M.load_q * 100), 22, UI.GOLD, -1, UI.head); UI.txt(self, Vector2(w - 90, y - 22), TIPS[int(M.clock / 4) % TIPS.size()], 24, UI.PAPER, 1)

func label(l: Label, px: int, c := UI.PAPER, f: Font = null) -> Label: l.add_theme_font_override("font", f if f else UI.semi); l.add_theme_font_size_override("font_size", px); l.add_theme_color_override("font_color", c); return l

func setup(cl: CanvasLayer) -> void:
	loaded_q = Config.q; root.layout_direction = Control.LAYOUT_DIRECTION_LTR; root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(root); back_.M = self; back_.set_anchors_preset(Control.PRESET_FULL_RECT); back_.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(back_)
	body.layout_direction = Control.LAYOUT_DIRECTION_RTL; body.anchor_bottom = 1; body.offset_left = 76; body.offset_right = 76 + W0 + 14; body.offset_bottom = -70; body.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_theme_constant_override("separation", 0); root.add_child(body); top.mouse_filter = Control.MOUSE_FILTER_IGNORE; body.add_child(top)
	lines.add_theme_constant_override("separation", 3); lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(lines); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; body.add_child(scroll); make_lobby()
	var b := scroll.get_v_scroll_bar(); b.custom_minimum_size.x = 5
	for e in [["scroll", .08], ["grabber", .4], ["grabber_highlight", .6], ["grabber_pressed", .7]]: var s := StyleBoxFlat.new(); s.bg_color = Color(UI.PAPER, e[1]); s.content_margin_left = 2.5; s.content_margin_right = 2.5; b.add_theme_stylebox_override(e[0], s)

func loading(s: String, p: float) -> void: page = "load"; root.visible = true; load_s = s; load_p = p; body.visible = false; lob.visible = false; load_q = maxf(load_q, p - .12); back_.queue_redraw()
func close() -> void: G.net.search(false); root.visible = false; page = ""; G.stage.leave()

func pages(p: String) -> Array:
	var back := func(_d): open(from)
	match p:
		"main": return [["התחלת משחק", func(_d): G.lobby()], ["משחק עם חבר", func(_d): open("room" if G.net.peer else "net"), G.net.other], ["משחקים", func(d): Config.squad = posmod(Config.squad + d, 4); Config.save(); G.stage.team(); open("main", cur), Config.TEAM[Config.squad], true], ["שעה ומזג אוויר", func(d): var k := Weather.NAMES.keys(); Config.sky = k[posmod(k.find(Config.sky) + d, k.size())]; Config.save(); mood(); open("main", cur), Weather.NAMES[Config.sky], true], ["דרגה וצבעי נשק", func(_d): open("prof"), Profile.RANKS[Profile.rank()]], ["סיור ברעננה", func(_d): open("tour"), "בלי יריבים"], ["הגדרות", func(_d): open("set")], ["מקשים", func(_d): open("keys")], ["קרדיטים", func(_d): open("cred")], ["יציאה", func(_d): G.get_tree().quit()]]
		"pause": return [["המשך", func(_d): G.resume()]] + ([["מעבר למקום אחר", func(_d): open("tour")]] if G.tour else []) + [["הגדרות", func(_d): open("set")], ["מקשים", func(_d): open("keys")], ["יציאה לתפריט", func(_d): G.quit_match()]]
		"net":
			var o := [["חזרה", back], ["השם שלך", func(_d): write("name")], ["פתיחת חדר עם קוד", func(_d): Config.save(); open("room" if G.net.open_far() else "net", 0), "חבר מבית אחר"], ["פתיחת משחק ברשת הזאת", func(_d): Config.save(); open("room" if G.net.open_room() else "net", 0), "אותו Wi-Fi"]]
			for k in G.net.found: var f: Array = G.net.found[k]; o.append(["הצטרפות אל %s" % f[0], func(_d): enter(f[1]), "" if f[4] else "גרסה אחרת"])
			o.append_array([["קוד חדר", func(_d): write("addr")], ["הצטרפות עם הקוד", func(_d): enter(Config.addr)]]); return o
		"room":
			var N := G.net; var o := []
			if N.server: o = [["להתחיל לשחק" if N.link else "מחכים לחבר", func(_d): if N.link: G.lobby() else: G.sfx.play("no"), "רווח" if N.link else ""], ["משחקים", func(d): Config.squad = posmod(maxi(1, Config.squad) - 1 + d, 3) + 1; Config.save(); G.stage.team(); open("room", cur), Config.TEAM[maxi(1, Config.squad)], true], ["שעה ומזג אוויר", func(d): var k := Weather.NAMES.keys(); Config.sky = k[posmod(k.find(Config.sky) + d, k.size())]; Config.save(); mood(); open("room", cur), Weather.NAMES[Config.sky], true]]
			if N.server and N.far() and not N.link and N.far().code != "": o.append(["העתקת הקוד", func(_d): DisplayServer.clipboard_set(N.far().code); G.sfx.play("pick"); o_copied(), ""])
			o.append_array([["התפריט הראשי", func(_d): open("main"), "החדר נשאר פתוח" if N.server else "נשארים מחוברים"], ["סגירת המשחק" if N.server else "ניתוק", func(_d): N.leave(); open("net")]]); return o
		"prof":
			var o := [["חזרה", back]]
			for i in Profile.SKINS.size(): o.append([Profile.SKINS[i][0], func(_d): var ok := Profile.opened(i); Profile.choose(i); ViewModel.paint(); G.sfx.play("tick" if ok else "no"); if ok: open("prof", i + 1), "על הנשק" if Profile.d.skin == i else "פתוח" if Profile.opened(i) else "נפתח בדרגת %s" % Profile.RANKS[Profile.SKINS[i][1]]])
			return o
		"tour":
			var o := [["חזרה", back]]
			for i in G.stops.size(): o.append([G.stops[i].n, func(_d): G.start_tour(i)])
			return o
		"set":
			var o := [["גרפיקה", func(d): var k := Config.QN.keys(); Config.q = k[posmod(k.find(Config.q) + d, 3)]; saved(), Config.QN[Config.q], true]]
			if Config.q != loaded_q: o.append(["החלת הגרפיקה", func(_d): G.get_tree().reload_current_scene(), "המשחק יתחיל מחדש" if from == "pause" else "טעינה מחדש"])
			o.append_array([["רגישות עכבר", func(d): Config.sens = clampf(snappedf(Config.sens + d * .1, .1), .2, 3); saved(), "%.1f" % Config.sens, true], ["עוצמת קול", func(d): Config.vol = clampf(snappedf(Config.vol + d * .1, .1), 0, 1); G.sfx.volume(Config.vol); saved(), "%d%%" % roundi(Config.vol * 100), true], ["רמת הבוטים", func(d): Config.diff = posmod(Config.diff + d, 3); G.diff = Config.DIFF[Config.diff][1]; saved(), Config.DIFF[Config.diff][0], true], ["מסך מלא", func(_d): Config.full = not Config.full; DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Config.full else DisplayServer.WINDOW_MODE_WINDOWED); saved(), "פועל" if Config.full else "כבוי"], ["חזרה", back]])
			return o
		"end":
			if G.net.on and G.net.guest: return [["מחכים לסיבוב נוסף אצל %s" % G.net.other, func(_d): G.sfx.play("no")], ["לתפריט הראשי", func(_d): G.quit_match()]]
			return [["משחק נוסף", func(_d): G.lobby(), "רווח"], ["לתפריט הראשי", func(_d): G.quit_match()]]
	return [["חזרה", back]]
func o_copied() -> void: btns[cur].note = "הועתק"; btns[cur].queue_redraw()
func enter(a: String) -> void:
	Config.save(); G.net.join(a.strip_edges()); open("room" if G.net.peer else "net")

# ---------- words typed by hand: the name, and the address of the other computer
var edit: LineEdit
func typing() -> bool: return edit != null and is_instance_valid(edit) and edit.is_inside_tree() and edit.has_focus()
func write(k: String) -> void:
	for b in btns:
		var e = b.get_node_or_null(k)
		if e: edit = e; e.grab_focus(); e.edit(); e.caret_column = 99
func typed(c: int) -> bool:
	if c in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		var a := edit.name == "addr" and c != KEY_ESCAPE; edit.release_focus(); Config.save()
		if a: enter(Config.addr)
	elif c in [KEY_UP, KEY_DOWN]: edit.release_focus(); Config.save(); pick(cur + (1 if c == KEY_DOWN else -1))
	else: return false
	return true
func field(b: Row, k: String) -> void:
	var e := LineEdit.new(); e.name = k; e.text = Config.name if k == "name" else Config.addr; e.placeholder_text = "כתבו שם" if k == "name" else "482913"; e.max_length = 12 if k == "name" else 15; e.position = Vector2(W0 - 228, 5); e.size = Vector2(230, 36); e.focus_mode = Control.FOCUS_CLICK; e.alignment = HORIZONTAL_ALIGNMENT_CENTER; e.context_menu_enabled = false
	e.add_theme_font_override("font", UI.semi); e.add_theme_font_size_override("font_size", 19); e.add_theme_color_override("font_color", UI.PAPER); e.add_theme_color_override("font_placeholder_color", Color(UI.DIM, .6)); e.add_theme_color_override("caret_color", UI.GOLD)
	for q in [["normal", .25, 1], ["focus", 1.0, 2]]: var s := StyleBoxFlat.new(); s.bg_color = Color(UI.INK, .7); s.border_color = Color(UI.GOLD, q[1]); s.border_width_bottom = q[2]; e.add_theme_stylebox_override(q[0], s)
	e.text_changed.connect(func(v: String): if k == "name": Config.name = v.strip_edges() else: Config.addr = v.strip_edges()); e.focus_entered.connect(func(): edit = e); b.add_child(e)
## what the page about playing together says
func net_draw(c: Panel_, t: float) -> void:
	var N := G.net; var x := c.size.x; var ok := N.link != 0; var col := UI.GREEN if ok else UI.GOLD; var s := N.say
	if page == "net" and s == "": s = "מחפשים משחקים פתוחים ברשת" if N.found.is_empty() else "נמצא משחק ברשת"
	c.draw_circle(Vector2(x - 8, 14), 5 + (0.0 if ok else sin(t * 4) * 1.5), col, true, -1, true); UI.txt(c, Vector2(x - 26, 21), s, 21, UI.PAPER, 1, UI.bold)
	if page == "net": UI.txt(c, Vector2(x, 52), "מהבית: חדר עם קוד. באותו Wi-Fi: המשחק מופיע כאן לבד", 16, UI.DIM, 1, UI.semi)
	elif N.server and not ok and N.far():
		UI.txt(c, Vector2(x, 52), "הקוד לחבר: משחק עם חבר, קוד חדר", 16, UI.DIM, 1, UI.semi)
		if N.far().code != "": UI.txt(c, Vector2(x, 89), N.far().code, 38, UI.GOLD, 1, UI.head)
	elif N.server and not ok:
		var a := N.addresses(); UI.txt(c, Vector2(x, 52), "אצל החבר: משחק עם חבר, ולבחור את המשחק שלך", 16, UI.DIM, 1, UI.semi)
		if a: UI.txt(c, Vector2(x, 80), "לא מופיע? הכתובת כאן:", 16, UI.DIM, 1, UI.semi); UI.txt(c, Vector2(x - 176, 81), a[0], 20, UI.GOLD, 1, UI.head)
	elif ok: UI.txt(c, Vector2(x, 52), "באותו צוות. המארח מתחיל" if N.server else "אפשר לחכות גם בתפריט הראשי", 16, UI.DIM, 1, UI.semi)
	if ok and N.far() and N.far().delay > 0: UI.txt(c, Vector2(x, 80), "עיכוב: %d אלפיות שנייה" % roundi(N.far().delay), 16, UI.DIM, 1, UI.semi)

func saved() -> void: Config.save(); open("set", cur)
## the street behind the menu has the hour that was chosen
func mood() -> void: G.weather.make("dusk" if Config.sky == "any" else Config.sky)

func open(p: String, k := 0) -> void:
	if p in ["main", "pause"]: from = p
	G.net.search(p == "net"); seen = G.net.rev
	var same := page == p; page = p; root.visible = true; body.visible = true; lob.visible = false; items = pages(p); btns.clear(); top.custom_minimum_size.y = {"main": 262, "end": 70}.get(p, 146)
	if not same: opened_at = clock
	if G.state in ["menu", "end"]: G.stage.view({"prof": "gun", "tour": "city", "end": "hero"}.get(p, "team"))
	if p == "main" and not same: mood()
	var at := scroll.scroll_vertical if same else 0
	for c in lines.get_children(): lines.remove_child(c); c.queue_free()
	if p == "keys": keys_page()
	if p == "cred": var l := label(Label.new(), 15, UI.DIM); l.text = CRED; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(W0, 0); lines.add_child(l)
	if p == "end": end_page()
	if p in ["net", "room"]: lines.add_child(Panel_.new(net_draw, 96))
	if p == "prof": lines.add_child(Panel_.new(prof_draw, 236))
	for i in items.size():
		var it: Array = items[i]; var b := Row.new(it[0], it[2] if it.size() > 2 else ""); b.adj = it.size() > 3; b.big = i == 0 and (p in ["main", "pause", "end"] or (p == "room" and G.net.server)); b.born = 9.0 if same else -.025 * mini(i, 12)
		if b.big: b.custom_minimum_size.y = 62
		if p == "prof" and i: var s: Array = Profile.SKINS[i - 1]; b.col = Color(s[2].linear_to_srgb(), 1); b.closed = not Profile.opened(i - 1)
		if p == "net" and it[0] in ["השם שלך", "קוד חדר"]: field(b, "name" if it[0] == "השם שלך" else "addr")
		lines.add_child(b); btns.append(b); b.mouse_entered.connect(func(): if cur != i: G.sfx.play("tick", -16); pick(i)); b.pressed.connect(func(): cur = i; it[1].call(-1 if b.adj and b.get_local_mouse_position().x < 60 else 1))
	pick(mini(k, items.size() - 1)); 
	if same: btns[cur].a = 1
	scroll.scroll_vertical = at
func pick(i: int) -> void:
	cur = posmod(i, items.size())
	for n in btns.size(): btns[n].on = n == cur
	var b := btns[cur]; (func(): if is_instance_valid(b) and b.is_inside_tree() and scroll.is_ancestor_of(b): scroll.ensure_control_visible(b)).call_deferred()
## returns true when the key was for the menu
func key(c: int) -> bool:
	if page == "" or page == "lobby" or page == "load": return false
	match c:
		KEY_DOWN: pick(cur + 1); G.sfx.play("tick", -16)
		KEY_UP: pick(cur - 1); G.sfx.play("tick", -16)
		KEY_LEFT, KEY_RIGHT: if items[cur].size() > 3: items[cur][1].call(1 if c == KEY_LEFT else -1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: if page != "end" or G.wall > end_at: items[cur][1].call(1)
		KEY_ESCAPE:
			if page == "pause": G.resume()
			elif page == "room": open("main")
			elif page != "main" and page != "end": open(from)
		_: return false
	return true

## a part of a page that is drawn, not built
class Panel_ extends Control:
	var f: Callable
	var t := 0.0
	func _init(g: Callable, h: float) -> void: f = g; custom_minimum_size = Vector2(W0, h); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(dt: float) -> void: t += dt; queue_redraw()
	func _draw() -> void: f.call(self, t)

func keys_page() -> void:
	var h := 27.0; lines.add_child(Panel_.new(func(c: Panel_, _t):
		for i in KEYS.size(): var y := i * h; UI.key(c, Vector2(c.size.x, y + 19), KEYS[i][0], 14); UI.txt(c, Vector2(c.size.x - 116, y + 19), KEYS[i][1], 16, UI.PAPER, 1, UI.semi), KEYS.size() * h + 12))

## numbers in a row, thin lines between them
func numbers(c: Panel_, y: float, l: Array, px := 38) -> void:
	var w := c.size.x / l.size()
	for i in l.size(): var x := c.size.x - (i + .5) * w; UI.txt(c, Vector2(x, y), str(l[i][0]), px, UI.PAPER, 0, UI.head); UI.txt(c, Vector2(x, y + 21), l[i][1], 15, UI.DIM, 0, UI.semi); if i: c.draw_rect(Rect2(x + w / 2, y - 26, 1, 46), Color(UI.PAPER, .18))
## rank, and how far to the next one; the points of the last match run in
func rank_bar(c: Panel_, y: float, xp: float) -> void:
	var r := Profile.rank(int(xp)); var top_ := r == Profile.RANKS.size() - 1; var x := c.size.x; var L := x - 82; UI.badge(c, r, Vector2(x - 30, y + 16), 32); UI.txt(c, Vector2(x - 82, y + 6), Profile.RANKS[r], 32, UI.GOLD, 1, UI.head)
	UI.bar(c, Rect2(0, y + 20, L, 7), 1.0 if top_ else (xp - Profile.from(r)) / (Profile.from(r + 1) - Profile.from(r)), UI.GOLD, Color(1, 1, 1, .16), 3); UI.txt(c, Vector2(L, y + 48), "%d נקודות" % xp, 16, UI.DIM, 1, UI.semi); UI.txt(c, Vector2(0, y + 48), "הדרגה הגבוהה ביותר" if top_ else "עוד %d לדרגת %s" % [Profile.from(r + 1) - xp, Profile.RANKS[r + 1]], 16, UI.DIM, -1, UI.semi)
func prof_draw(c: Panel_, _t: float) -> void:
	var d := Profile.d; rank_bar(c, 24, d.xp); numbers(c, 126, [[d.games, "משחקים"], [d.wins, "ניצחונות"], [d.kills, "חיסולים"], [d.most, "שיא במשחק"]], 32); numbers(c, 192, [[d.best if d.best else "אין", "מקום הכי טוב"], [d.dmg, "נזק"], [d.saves, "חברים שהצלת"], ["%d:%02d" % [d.time / 3600, d.time / 60 % 60], "שעות משחק"]], 32)

func ended() -> void: end_at = G.wall + .7; from = "main"; page = ""; open("end")
func end_page() -> void:
	var L := Profile.last; var lines_: Array = L.lines if L else []; var up: bool = L and L.b > L.a; var H := 300.0 + lines_.size() * 27 + (116 if L else 0) + (34 if up else 0)
	lines.add_child(Panel_.new(func(c: Panel_, t: float):
		var e := clampf(t / .5, 0, 1); e = 1 - pow(1 - e, 3); var x := c.size.x; var tt := int(G.end_info.t); UI.txt(c, Vector2(x, 74), "רעננה שלך" if G.win else "המשחק נגמר", int(lerpf(112, 84, e)), Color(UI.GOLD if G.win else UI.PAPER, e), 1, UI.head)
		UI.txt(c, Vector2(x, 110), ("הצוות שלכם נשאר אחרון." if G.squad else "נשארת אחרי כולם.") if G.win else "הירי הגיע מ%s." % G.end_info.by if G.end_info.by != "" else "האזור הבטוח היה רחוק מדי.", 20, UI.DIM, 1, UI.semi); c.draw_rect(Rect2(x * (1 - e), 130, x * e, 2), UI.GOLD)
		numbers(c, 184, [["%d/%d" % [1 if G.win else G.P.place, (G.NB + 1) / (G.squad + 1)], "מקום"], [G.P.kills, "חיסולים"], [roundi(G.dmg), "נזק"], ["%d:%02d" % [tt / 60, tt % 60], "זמן"]], 42); var y := 248.0
		for i in lines_.size(): var a := clampf((t - .5 - i * .14) / .2, 0, 1); UI.txt(c, Vector2(x + (1 - a) * 30, y), lines_[i][0], 18, Color(UI.PAPER, a), 1, UI.semi); UI.txt(c, Vector2(0, y), "+%d" % lines_[i][1], 21, Color(UI.GOLD, a), -1, UI.head); y += 27
		if L: rank_bar(c, y + 14, Profile.d.xp - L.xp * (1 - smoothstep(.9, 2.6, t))); y += 90
		if up and t > 2.2: UI.txt(c, Vector2(x, y + 8), "עלית לדרגת %s!" % Profile.RANKS[L.b] + (" נפתח צבע נשק: " + ", ".join(L.open) if L.open else ""), 21, UI.GREEN, 1), H))

# ---------- lobby: the map and the choice of the first weapon
class Lobby extends Control:
	var M: Menu
	func _draw() -> void:
		var w := size.x; var h := size.y; var x := w - 40; var G := M.G; draw_rect(Rect2(0, 0, w, h), Color("0d1012")); UI.grad(self, Rect2(w - 640, 0, 640, h), Color(UI.INK, 0), UI.INK); UI.corners(self, Rect2(M.lob_map.position, M.lob_map.size).grow(7), 26, Color(UI.PAPER, .5))
		var s := maxf(0, G.wait); UI.txt(self, Vector2(x, 62), "הטיסה יוצאת בעוד", 19, UI.DIM, 1, UI.semi); var c := Vector2(w - 480, 82); draw_arc(c, 42, 0, TAU, 60, Color(UI.PAPER, .14), 5, true); draw_arc(c, 42, -PI / 2, -PI / 2 + TAU * s / 20, 60, UI.GOLD, 5, true); UI.txt(self, c + Vector2(0, 15), str(ceili(s)), 42, UI.PAPER, 0, UI.head)
		UI.txt(self, Vector2(x, 112), Config.TEAM[G.squad] + (" עם %s" % G.net.other if G.net.on else "") + ", " + Weather.NAMES[G.weather.kind], 44, UI.PAPER, 1, UI.head); var g: Dictionary = Guns.GUNS[Config.gun]; var y := 166.0
		UI.txt(self, Vector2(x, y + 24), g.n, 34, UI.GOLD, 1, UI.head); UI.txt(self, Vector2(x, y + 48), g.type, 17, UI.DIM, 1, UI.semi); UI.fit(self, Config.gun, Rect2(w - 520, y - 8, 230, 84))
		var i := 0
		for e in [["נזק", g.dmg * g.get("pellets", 1) / 120.0], ["קצב", g.rpm / 850.0], ["טווח", g.range / 500.0], ["דיוק", 1 - sqrt(g.spread / .05)]]: var o := Vector2(x - (i % 2) * 242, y + 84 + (i / 2) * 26); UI.txt(self, o, e[0], 15, UI.DIM, 1, UI.semi); UI.bar(self, Rect2(o.x - 222, o.y - 9, 172, 6), clampf(e[1], .04, 1), UI.PAPER, Color(1, 1, 1, .14), 3); i += 1
		UI.txt(self, Vector2(x, y + 144), "הנשק שיחכה בנחיתה", 16, UI.DIM, 1, UI.semi)
func make_lobby() -> void:
	lob.M = self; lob.set_anchors_preset(Control.PRESET_FULL_RECT); lob.visible = false; root.add_child(lob); lob.add_child(lob_map); var v := VBoxContainer.new(); v.layout_direction = Control.LAYOUT_DIRECTION_RTL; v.anchor_bottom = 1; v.offset_left = 40; v.offset_right = 524; v.offset_top = 324; v.offset_bottom = -30; v.add_theme_constant_override("separation", 10); lob.add_child(v)
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); g.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(g)
	for i in 8: var b := Card.new(Guns.KINDS[i], i + 1); b.pressed.connect(func(): G.choose(i)); g.add_child(b); cards.append(b)
	go_b = Row.new("קופצים עכשיו", "רווח"); go_b.big = true; go_b.on = true; go_b.custom_minimum_size.y = 60; go_b.pressed.connect(func(): G.fly()); v.add_child(go_b)
func lobby() -> void: G.net.search(false); go_b.t = "הקפיצה אצל %s" % G.net.other if G.net.guest else "קופצים עכשיו"; go_b.note = "" if G.net.guest else "רווח"; page = "lobby"; root.visible = true; body.visible = false; lob.visible = true; G.stage.leave(); lob_map.setup(G, true); chosen()
func chosen() -> void: for i in 8: cards[i].on = Guns.KINDS[i] == Config.gun
func tick() -> void:
	if not root.visible: return
	clock += G.get_process_delta_time(); back_.queue_redraw()
	if seen != G.net.rev and not typing():
		if page == "net" or page == "room": open("room" if G.net.peer else "net", cur)
		elif page == "main": open("main", cur)
		seen = G.net.rev
	if page != "lobby": return
	var s := minf(lob.size.y * .92, lob.size.x - 620); lob_map.size = Vector2(s, s); lob_map.position = Vector2((lob.size.x - 540 - s) / 2, (lob.size.y - s) / 2); lob_map.queue_redraw(); lob.queue_redraw()
