class_name Config
## Settings of this computer, kept in user://settings.cfg
const DIFF := [["קל", .55], ["רגיל", .85], ["קשה", 1.25]]
const TEAM := ["לבד", "זוג", "שלישייה", "רביעייה"]
const QN := {"low": "נמוכה", "med": "בינונית", "high": "גבוהה"}
static var q := ""
static var sens := 1.0
static var vol := .8
static var diff := 1
static var gun := "rifle"
static var full := false
static var squad := 3      # friends beside the player
static var name := ""      # how the friend sees this player, and the address last joined
static var addr := ""
static var sky := "any"    # hour and weather, see Weather
static func load_it() -> void:
	var c := ConfigFile.new(); c.load("user://settings.cfg"); var strong := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	q = c.get_value("a", "q", "high" if strong else "med"); sens = c.get_value("a", "sens", 1.0); vol = c.get_value("a", "vol", .8); diff = c.get_value("a", "diff", 1); gun = c.get_value("a", "gun", "rifle"); full = c.get_value("a", "full", false); squad = clampi(c.get_value("a", "squad", 3), 0, 3); sky = c.get_value("a", "sky", "any")
	name = str(c.get_value("a", "name", "")); addr = str(c.get_value("a", "addr", ""))
	if not Weather.NAMES.has(sky): sky = "any"
	if OS.has_environment("RR_TEST"): squad = int(OS.get_environment("RR_SQUAD")); sky = OS.get_environment("RR_SKY") if OS.has_environment("RR_SKY") else "day"
	if not QN.has(q): q = "med"
	if OS.has_environment("RR_Q"): q = OS.get_environment("RR_Q")
static func save() -> void:
	if OS.has_environment("RR_TEST"): return
	var c := ConfigFile.new()
	for k in ["q", "sens", "vol", "diff", "gun", "full", "squad", "sky", "name", "addr"]: c.set_value("a", k, {"q": q, "sens": sens, "vol": vol, "diff": diff, "gun": gun, "full": full, "squad": squad, "sky": sky, "name": name, "addr": addr}[k])
	c.save("user://settings.cfg")
