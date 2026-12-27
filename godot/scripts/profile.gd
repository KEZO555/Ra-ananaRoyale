class_name Profile
## What the player has done so far, kept in user://profile.cfg on this computer: points, rank, numbers, colours of the weapon.
const RANKS := ["טוראי", "רב״ט", "סמל", "סמ״ר", "רס״ל", "רס״ר", "רס״מ", "סג״מ", "סגן", "סרן", "רס״ן", "סא״ל", "אל״ם", "תא״ל", "אלוף", "רא״ל"]
## name, rank that opens it, paint, second colour of the pattern, how strong
const SKINS := [["רגיל", 0, Color(.1, .1, .1), Color(.1, .1, .1), 0.0], ["חול", 1, Color(.42, .33, .2), Color(.3, .23, .14), 1.0], ["יער", 2, Color(.13, .17, .07), Color(.05, .06, .03), 1.0], ["אפור עירוני", 3, Color(.3, .31, .33), Color(.09, .1, .11), 1.0], ["שלג", 5, Color(.72, .74, .76), Color(.4, .43, .47), 1.0], ["אדום", 7, Color(.42, .025, .02), Color(.09, .01, .01), 1.0], ["כחול", 9, Color(.03, .12, .42), Color(.01, .03, .1), 1.0], ["סגול לילה", 11, Color(.2, .04, .33), Color(.03, .02, .07), 1.0], ["זהב", 13, Color(.78, .5, .12), Color(.55, .31, .05), 1.0], ["רעננה", 15, Color(.85, .38, .03), Color(.1, .25, .04), 1.0]]
const SUM := ["xp", "games", "wins", "kills", "dmg", "saves", "time"]
static var d := {"xp": 0, "games": 0, "wins": 0, "kills": 0, "dmg": 0, "saves": 0, "time": 0, "best": 0, "most": 0, "skin": 0}
static var last := {}      # the match that has just ended: its points, rank before and after

static func load_it() -> void:
	if OS.has_environment("RR_TEST"): return
	var c := ConfigFile.new()
	if c.load("user://profile.cfg") != OK: return
	for k in d: d[k] = int(c.get_value("p", k, 0))
	if d.skin < 0 or d.skin >= SKINS.size() or not opened(d.skin): d.skin = 0
static func save() -> void:
	if OS.has_environment("RR_TEST"): return
	var c := ConfigFile.new()
	for k in d: c.set_value("p", k, d[k])
	c.save("user://profile.cfg")

## points at which a rank begins: 400, 1200, 2400, ...
static func from(r: int) -> int: return r * (r + 1) * 200
static func rank(xp: int = -1) -> int:
	if xp < 0: xp = d.xp
	var r := 0
	while r < RANKS.size() - 1 and xp >= from(r + 1): r += 1
	return r
static func part() -> float: var r := rank(); return 1.0 if r == RANKS.size() - 1 else float(d.xp - from(r)) / (from(r + 1) - from(r))
static func opened(i: int) -> bool: return rank() >= SKINS[i][1]
static func choose(i: int) -> void: if opened(i): d.skin = i; save()

## m: place, of, kills, dmg, saves, time, win
static func add(m: Dictionary) -> void:
	var l := [["הישרדות", int(m.time / 60 * 20)], ["מקום %d מתוך %d" % [m.place, m.of], int(300.0 * (m.of - m.place) / maxi(1, m.of - 1))], ["חיסולים", m.kills * 60], ["נזק", int(m.dmg * .2)], ["עזרה לחברים", m.saves * 50], ["ניצחון", 500 if m.win else 0]]; var sum := 0
	for e in l: sum += e[1]
	var a := rank(); d.xp += sum; d.games += 1; d.wins += 1 if m.win else 0; d.kills += m.kills; d.dmg += int(m.dmg); d.saves += m.saves; d.time += int(m.time); d.most = maxi(d.most, m.kills); d.best = m.place if d.best == 0 else mini(d.best, m.place); var b := rank()
	last = {xp = sum, lines = l.filter(func(e): return e[1] > 0), a = a, b = b, open = SKINS.filter(func(s): return s[1] > a and s[1] <= b).map(func(s): return s[0])}; save()
