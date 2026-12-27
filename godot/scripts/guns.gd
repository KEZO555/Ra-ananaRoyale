class_name Guns
## The numbers of the weapons. mag: rounds, rec: recoil per shot, spread: radians, range: metres before the damage drops
const GUNS := {
	"rifle": {n = "נץ 556", type = "רובה סער", dmg = 27.0, rpm = 680.0, mag = 30, spread = .0065, rec = .0125, range = 170.0, auto = true, zoom = 1.5, rel = 2.2, ammo = "רובה", sight = .112},
	"smg": {n = "צרעה", type = "תת־מקלע", dmg = 19.0, rpm = 850.0, mag = 32, spread = .015, rec = .0085, range = 70.0, auto = true, zoom = 1.3, rel = 1.9, ammo = "קל", sight = .112},
	"shotgun": {n = "רעם 12", type = "שוטגאן", dmg = 13.0, rpm = 72.0, mag = 6, spread = .045, rec = .05, range = 32.0, auto = false, pellets = 9, zoom = 1.15, rel = 2.8, ammo = "כבד", sight = .066},
	"lmg": {n = "פטיש 75", type = "מקלע", dmg = 26.0, rpm = 610.0, mag = 75, spread = .0085, rec = .0135, range = 150.0, auto = true, zoom = 1.4, rel = 4.2, ammo = "רובה", sight = .118, slow = .86},
	"dmr": {n = "חץ 12", type = "רובה קלעים", dmg = 52.0, rpm = 200.0, mag = 12, spread = .0022, hip = .03, rec = .03, range = 300.0, auto = false, zoom = 2.8, rel = 2.4, ammo = "רובה", sight = .118},
	"sniper": {n = "אופק 338", type = "צלפים", dmg = 98.0, rpm = 42.0, mag = 5, spread = .0004, hip = .06, rec = .07, range = 500.0, auto = false, zoom = 5.5, rel = 3.0, ammo = "כבד", sight = .12, scope = true},
	"pistol": {n = "סער 9", type = "אקדח", dmg = 24.0, rpm = 380.0, mag = 15, spread = .011, rec = .017, range = 60.0, auto = false, zoom = 1.2, rel = 1.4, ammo = "קל", sight = .078},
	"launcher": {n = "גל 40", type = "משגר רימונים", dmg = 120.0, rpm = 62.0, mag = 5, spread = .006, rec = .045, range = 200.0, auto = false, zoom = 1.3, rel = 3.2, ammo = "רימונים", sight = .15, shell = true}}
const KINDS := ["rifle", "smg", "shotgun", "lmg", "dmr", "sniper", "pistol", "launcher"]
const RARE := [{n = "רגיל", c = Color("c9ced1"), m = 1.0}, {n = "משופר", c = Color("6fce5a"), m = 1.08}, {n = "נדיר", c = Color("4aa3ff"), m = 1.16}, {n = "אפי", c = Color("c071ff"), m = 1.24}, {n = "אגדי", c = Color("ffb02e"), m = 1.32}]
## What can be added to a weapon; a weapon of quality 1-4 is found with the first 1-4 of them
const EXTRAS := {"scope": {n = "כוונת מגדילה", no = ["sniper", "launcher", "pistol"]}, "mag": {n = "מחסנית גדולה", no = ["launcher"]}, "grip": {n = "ידית אחיזה", no = ["pistol", "launcher"]}, "supp": {n = "משתיק קול", no = ["launcher", "shotgun"]}}
static var hold := {}   # where the muzzle and the left hand are

static func fits(k: String, x: String) -> bool: return not k in EXTRAS[x].no
static func make(k: String, rar := 0) -> Dictionary:
	var x := {}
	for e in EXTRAS.keys().slice(0, rar): if fits(k, e): x[e] = true
	var s := {k = k, rar = rar, x = x}; s.ammo = mag_of(s); return s
static func mag_of(s: Dictionary) -> int: return roundi(GUNS[s.k].mag * (1.5 if s.x.has("mag") else 1.0))
static func zoom_of(s: Dictionary) -> float: return GUNS[s.k].zoom * (1.55 if s.x.has("scope") else 1.0)
static func info(k: String) -> Dictionary:
	if hold.is_empty(): hold = JSON.parse_string(FileAccess.get_file_as_string("res://data/models.json")).guns
	return hold[k]
static func left(k: String) -> Vector3: var l: Array = info(k).lh; return Vector3(l[0], l[1], l[2])
static func mesh(k: String, part: String) -> Mesh: return load("res://models/gun_%s_%s.res" % [k, part])
