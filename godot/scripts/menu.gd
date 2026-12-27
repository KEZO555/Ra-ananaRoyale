class_name Menu
extends RefCounted
## Start screen, settings, keys, credits, pause, lobby, end. Works with the mouse or with the arrow keys and Enter.
const KEYS := [["W A S D", "הליכה"], ["Shift", "ריצה: לחיצה נועלת, לחיצה נוספת משחררת"], ["X", "ריצה קדימה בלי ידיים"], ["C", "כריעה, ותוך כדי ריצה החלקה"], ["רווח", "קפיצה, טיפוס על קיר, מצנח"], ["קליק שמאלי", "ירי"], ["קליק ימני", "כיוון"], ["R", "טעינה"], ["1 2 3, גלגלת", "החלפת נשק"], ["E", "נשק, ארגז, שדרוג, נסיעה. להחזיק ליד חבר פצוע: עזרה"], ["H", "ערכת ריפוי"], ["T", "פלטת שריון"], ["G, B", "זריקת רימון, החלפה בין רסס, עשן והלם"], ["V", "סכין, מאחור חיסול מיידי"], ["Q", "סורק: מראה במפה מי קרוב"], ["L", "פנס על הנשק. בחושך רואים אותו מרחוק"], ["J", "הצוות: לחכות כאן או לבוא אחריי"], ["M", "מפה, ולחיצה עליה מסמנת מקום"], ["Z", "סימון המקום שמולך"], ["N", "השתקה"], ["Esc", "הפסקה"]]
const CRED := "מפה: © תורמי OpenStreetMap, רישיון ODbL, openstreetmap.org/copyright

תמונות הרחוב שלפיהן נבנו החזיתות: Mapillary, הצלמים nadavs23 ו־trigSkarim, רישיון CC BY-SA 4.0, עובדו

Heights: produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. SRTM data courtesy of the U.S. Geological Survey.

חיילים ותנועות: Microsoft Rocketbox, © 2020 Microsoft, רישיון MIT

אקדח, רובה צלפים, ארגזים, ריהוט רחוב וחומרים: Poly Haven, CC0

המשחק נבנה במנוע Godot, © Godot Engine contributors, רישיון MIT, godotengine.org/license"
var G: Game
var root := Control.new()
var side := Side.new()
var logo := TextureRect.new()
var sub := Label.new()
var body := VBoxContainer.new()
var scroll := ScrollContainer.new()
var lines := VBoxContainer.new()
var hint := Label.new()
var bar := ProgressBar.new()
var lob := Control.new()
var lob_map := MapView.new()
var lob_n := Label.new()
var lob_w := Label.new()
var cards := []
var page := ""
var from := "main"
var items := []
var btns: Array[Button] = []
var cur := 0
var loaded_q := ""
var end_at := 0.0

class Side extends Control:
	var solid := false
	func _draw() -> void:
		var a := Color(.047, .055, .035, .95); var b := Color(.047, .055, .035, .8); var c := Color(.047, .055, .035, 0); var w := size.x; var h := size.y
		for q in [[w, w * .45, a, b], [w * .45, 0.0, b, c]]: draw_polygon([Vector2(q[0], 0), Vector2(q[0], h), Vector2(q[1], h), Vector2(q[1], 0)], [q[2], q[2], q[3], q[3]])

static func flat(c: Color, bar_c := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.border_color = bar_c; s.border_width_right = 6; s.content_margin_left = 22; s.content_margin_right = 26; s.content_margin_top = 8; s.content_margin_bottom = 8; return s
func label(l: Label, px: int, c := Color("f3efe3"), f: Font = Hud.semi) -> Label: l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", px); l.add_theme_color_override("font_color", c); return l
func button(t: String, note := "") -> Button:
	var b := Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.text_direction = Control.TEXT_DIRECTION_RTL; b.custom_minimum_size = Vector2(470, 50); b.focus_mode = Control.FOCUS_NONE; b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; b.add_theme_font_override("font", Hud.bold); b.add_theme_font_size_override("font_size", 23)
	if note != "": var l := label(Label.new(), 16); l.text = note; l.set_anchors_preset(Control.PRESET_FULL_RECT); l.offset_left = 22; l.offset_right = -26; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.name = "note"; b.add_child(l)
	paint(b, false); return b
func paint(b: Button, on: bool) -> void:
	var c := Hud.GOLD if on else Color(.047, .055, .035, .78); var ink := Color("0f110c") if on else Color("f3efe3")
	for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, flat(c, Hud.GOLD))
	for s in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(s, ink)
	if b.has_node("note"): b.get_node("note").add_theme_color_override("font_color", ink)

func setup(cl: CanvasLayer) -> void:
	loaded_q = Config.q; root.layout_direction = Control.LAYOUT_DIRECTION_LTR; root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(root); var bg := ColorRect.new(); bg.name = "bg"; bg.color = Color("14150f"); bg.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(bg)
	root.add_child(side); side.anchor_left = 1; side.anchor_right = 1; side.anchor_bottom = 1; side.offset_left = -860; side.offset_right = 0; side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.layout_direction = Control.LAYOUT_DIRECTION_RTL; body.set_anchors_preset(Control.PRESET_FULL_RECT); body.offset_left = 60; body.offset_right = -56; body.offset_top = 66; body.offset_bottom = -40; body.add_theme_constant_override("separation", 12); body.mouse_filter = Control.MOUSE_FILTER_IGNORE; side.add_child(body)
	logo.texture = load("res://assets/ui/logo.webp"); logo.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT; var z := logo.texture.get_size(); logo.custom_minimum_size = Vector2(600, 600 * z.y / z.x); logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; body.add_child(logo)
	label(sub, 20).text = "באטל רויאל על המפה של רעננה"; body.add_child(sub); lines.add_theme_constant_override("separation", 9); lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(lines); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; body.add_child(scroll)
	bar.custom_minimum_size = Vector2(470, 6); bar.show_percentage = false; bar.max_value = 1; bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; bar.add_theme_stylebox_override("background", flat2(Color(1, 1, 1, .13))); bar.add_theme_stylebox_override("fill", flat2(Hud.GOLD)); body.add_child(bar); label(hint, 15, Color(.95, .94, .89, .75)).text = "עכבר או חצים לבחירה, Enter לאישור"; body.add_child(hint); make_lobby()
static func flat2(c: Color) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; return s

func loading(s: String, p: float) -> void: page = "load"; root.visible = true; sub.text = s; bar.value = p; hint.visible = false; bar.visible = true; scroll.visible = false; lob.visible = false
func close() -> void: root.visible = false; page = ""

func pages(p: String) -> Array:
	var back := func(_d): open(from)
	match p:
		"main": return [["התחלת משחק", func(_d): G.lobby()], ["משחקים", func(d): Config.squad = posmod(Config.squad + d, 4); Config.save(); open("main", cur), Config.TEAM[Config.squad], true], ["שעה ומזג אוויר", func(d): var k := Weather.NAMES.keys(); Config.sky = k[posmod(k.find(Config.sky) + d, k.size())]; Config.save(); open("main", cur), Weather.NAMES[Config.sky], true], ["דרגה וצבעי נשק", func(_d): open("prof"), Profile.RANKS[Profile.rank()]], ["סיור ברעננה", func(_d): open("tour"), "בלי יריבים"], ["הגדרות", func(_d): open("set")], ["מקשים", func(_d): open("keys")], ["קרדיטים", func(_d): open("cred")], ["יציאה", func(_d): G.get_tree().quit()]]
		"pause": return [["המשך", func(_d): G.resume()]] + ([["מעבר למקום אחר", func(_d): open("tour")]] if G.tour else []) + [["הגדרות", func(_d): open("set")], ["מקשים", func(_d): open("keys")], ["יציאה לתפריט", func(_d): G.quit_match()]]
		"prof":
			var o := [["חזרה", back]]
			for i in Profile.SKINS.size(): o.append(["צבע %s" % Profile.SKINS[i][0], func(_d): var ok := Profile.opened(i); Profile.choose(i); ViewModel.paint(); G.sfx.play("tick"); if ok: open("prof", i + 1), "על הנשק" if Profile.d.skin == i else "פתוח" if Profile.opened(i) else "נפתח בדרגת %s" % Profile.RANKS[Profile.SKINS[i][1]]])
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
		"end": return [["משחק נוסף", func(_d): G.lobby(), "רווח"], ["לתפריט הראשי", func(_d): G.quit_match()]]
	return [["חזרה", back]]
func saved() -> void: Config.save(); open("set", cur)

func open(p: String, k := 0) -> void:
	if p in ["main", "pause"]: from = p
	page = p; root.visible = true; root.get_node("bg").visible = false; side.visible = true; lob.visible = false; bar.visible = false; scroll.visible = true; hint.visible = true; logo.visible = p in ["main", "pause"]; sub.visible = p == "main"; sub.text = "באטל רויאל על המפה של רעננה"; items = pages(p); btns.clear()
	for c in lines.get_children(): lines.remove_child(c); c.queue_free()
	if p == "keys": keys_page()
	if p == "cred": var l := label(Label.new(), 15); l.text = CRED; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(640, 0); l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; lines.add_child(l)
	if p == "end": end_page()
	if p == "prof": prof_page()
	for i in items.size():
		var it: Array = items[i]; var adj := it.size() > 3; var b := button(it[0], ("‹ %s ›" % it[2] if adj else it[2]) if it.size() > 2 else ""); lines.add_child(b); btns.append(b); b.mouse_entered.connect(func(): pick(i)); b.pressed.connect(func(): cur = i; it[1].call(-1 if adj and b.get_local_mouse_position().x > 95 and b.get_local_mouse_position().x < 190 else 1))
	pick(mini(k, items.size() - 1)); scroll.scroll_vertical = 0
func pick(i: int) -> void:
	cur = posmod(i, items.size())
	for n in btns.size(): paint(btns[n], n == cur)
	var b := btns[cur]; (func(): if is_instance_valid(b) and b.is_inside_tree() and scroll.is_ancestor_of(b): scroll.ensure_control_visible(b)).call_deferred()
## returns true when the key was for the menu
func key(c: int) -> bool:
	if page == "" or page == "lobby" or page == "load": return false
	match c:
		KEY_DOWN: pick(cur + 1)
		KEY_UP: pick(cur - 1)
		KEY_LEFT, KEY_RIGHT: if items[cur].size() > 3: items[cur][1].call(1 if c == KEY_LEFT else -1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: if page != "end" or G.wall > end_at: items[cur][1].call(1)
		KEY_ESCAPE:
			if page == "pause": G.resume()
			elif page != "main" and page != "end": open(from)
		_: return false
	return true

func keys_page() -> void:
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 26); g.add_theme_constant_override("v_separation", 5)
	for k in KEYS: var a := label(Label.new(), 17, Color("ffd28a"), Hud.bold); a.text = k[0]; a.custom_minimum_size.x = 120; g.add_child(a); var b := label(Label.new(), 17); b.text = k[1]; g.add_child(b)
	lines.add_child(g)

## a row of numbers in boxes
func boxes(l: Array, px := 36) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12); lines.add_child(h)
	for e in l:
		var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", flat(Color(.047, .055, .035, .78), Hud.GOLD)); var v := VBoxContainer.new(); var n := label(Label.new(), px, Color("f3efe3"), Hud.bold); n.text = str(e[0]); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; var m := label(Label.new(), 15); m.text = e[1]; v.add_child(n); v.add_child(m); p.add_child(v); h.add_child(p)
## rank, and how far to the next one
func rank_bar() -> void:
	var r := Profile.rank(); var a := label(Label.new(), 30, Hud.GOLD, Hud.bold); a.text = "דרגה: " + Profile.RANKS[r]; lines.add_child(a); var b := ProgressBar.new(); b.custom_minimum_size = Vector2(470, 9); b.show_percentage = false; b.max_value = 1; b.value = Profile.part(); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; b.add_theme_stylebox_override("background", flat2(Color(1, 1, 1, .13))); b.add_theme_stylebox_override("fill", flat2(Hud.GOLD)); lines.add_child(b)
	var c := label(Label.new(), 15); c.text = "%d נקודות. הדרגה הגבוהה ביותר" % Profile.d.xp if r == Profile.RANKS.size() - 1 else "%d נקודות. עוד %d לדרגת %s" % [Profile.d.xp, Profile.from(r + 1) - Profile.d.xp, Profile.RANKS[r + 1]]; lines.add_child(c)
func prof_page() -> void:
	var d := Profile.d; rank_bar(); boxes([[d.games, "משחקים"], [d.wins, "ניצחונות"], [d.kills, "חיסולים"], [d.most, "שיא במשחק"], [d.best if d.best else "אין", "מקום הכי טוב"]], 28); boxes([[d.dmg, "נזק"], [d.saves, "חברים שהצלת"], ["%d:%02d" % [d.time / 3600, d.time / 60 % 60], "שעות משחק"]], 28)

func ended() -> void: end_at = G.wall + .7; from = "main"; open("end")
func end_page() -> void:
	var a := label(Label.new(), 76, Color("f3efe3"), Hud.bold); a.text = "רעננה שלך" if G.win else "המשחק נגמר"; lines.add_child(a); var b := label(Label.new(), 20); b.text = ("הצוות שלכם נשאר אחרון." if G.squad else "נשארת אחרי כולם.") if G.win else "הירי הגיע מ%s." % G.end_info.by if G.end_info.by != "" else "האזור הבטוח היה רחוק מדי."; lines.add_child(b)
	var t := int(G.end_info.t); boxes([[1 if G.win else G.P.place, "מקום מתוך %d" % ((G.NB + 1) / (G.squad + 1))], [G.P.kills, "חיסולים"], [roundi(G.dmg), "נזק"], ["%d:%02d" % [t / 60, t % 60], "זמן"]])
	var L := Profile.last
	if L: var x := label(Label.new(), 19, Color("ffd28a")); x.text = "+%d נקודות: " % L.xp + ", ".join(L.lines.map(func(e): return "%s %d" % e)); x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; x.custom_minimum_size.x = 640; x.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; lines.add_child(x)
	if L and L.b > L.a: var y := label(Label.new(), 22, Color("7be36a"), Hud.bold); y.text = "עלית לדרגת %s!" % Profile.RANKS[L.b] + (" נפתח צבע נשק: " + ", ".join(L.open) if L.open else ""); lines.add_child(y)
	rank_bar()
	var sp := Control.new(); sp.custom_minimum_size.y = 20; lines.add_child(sp)

# ---------- lobby: the map and the choice of the first weapon
func make_lobby() -> void:
	lob.set_anchors_preset(Control.PRESET_FULL_RECT); lob.visible = false; root.add_child(lob); lob.add_child(lob_map); var p := ColorRect.new(); p.color = Color("0f110c"); p.anchor_left = 1; p.anchor_right = 1; p.anchor_bottom = 1; p.offset_left = -500; p.offset_right = 0; lob.add_child(p)
	var v := VBoxContainer.new(); v.layout_direction = Control.LAYOUT_DIRECTION_RTL; v.set_anchors_preset(Control.PRESET_FULL_RECT); v.offset_left = 28; v.offset_right = -28; v.offset_top = 30; v.offset_bottom = -24; v.add_theme_constant_override("separation", 10); p.add_child(v); var a := label(Label.new(), 18); a.text = "הטיסה יוצאת בעוד"; v.add_child(a); label(lob_n, 74, Hud.GOLD, Hud.bold); lob_n.add_theme_constant_override("line_spacing", -20); v.add_child(lob_n); var c := label(Label.new(), 18); c.text = "בחרו נשק. הוא יחכה לכם בנחיתה"; v.add_child(label(lob_w, 18, Color("ffd28a"))); v.add_child(c)
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); g.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(g)
	for i in 8:
		var k: String = Guns.KINDS[i]; var b := Button.new(); b.custom_minimum_size = Vector2(218, 100); b.focus_mode = Control.FOCUS_NONE; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.size_flags_vertical = Control.SIZE_EXPAND_FILL; var t := TextureRect.new(); t.texture = load("res://assets/ui/%s.webp" % k); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.set_anchors_preset(Control.PRESET_FULL_RECT); t.offset_left = 14; t.offset_right = -14; t.offset_top = 8; t.offset_bottom = -32; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(t)
		for e in [[Guns.GUNS[k].type, HORIZONTAL_ALIGNMENT_LEFT], [str(i + 1), HORIZONTAL_ALIGNMENT_RIGHT]]: var l := label(Label.new(), 15, Color("f3efe3"), Hud.bold); l.text = e[0]; l.horizontal_alignment = e[1]; l.anchor_right = 1; l.anchor_top = 1; l.anchor_bottom = 1; l.offset_left = 10; l.offset_right = -10; l.offset_top = -29; l.offset_bottom = -6; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(l)
		b.pressed.connect(func(): G.choose(i)); g.add_child(b); cards.append(b)
	var f := button("קופצים", "רווח"); f.custom_minimum_size.x = 444; paint(f, true); f.pressed.connect(func(): G.fly()); v.add_child(f)
func lobby() -> void: page = "lobby"; root.visible = true; root.get_node("bg").visible = true; side.visible = false; lob.visible = true; lob_map.setup(G, true); lob_w.text = "מזג האוויר היום: " + Weather.NAMES[G.weather.kind]; chosen()
func chosen() -> void:
	for i in 8: var on: bool = Guns.KINDS[i] == Config.gun; for s in ["normal", "hover", "pressed"]: var b := flat2(Color("4a3d1d") if on else Color("34372b") if s == "hover" else Color("22251c")); b.border_width_bottom = 4; b.border_color = Hud.GOLD if on else Color("6c6a5c"); cards[i].add_theme_stylebox_override(s, b)
func tick() -> void:
	if page != "lobby": return
	lob_n.text = str(maxi(0, ceili(G.wait))); var s := minf(lob.size.y * .96, lob.size.x - 540); lob_map.size = Vector2(s, s); lob_map.position = Vector2((lob.size.x - 500 - s) / 2, (lob.size.y - s) / 2); lob_map.queue_redraw()
