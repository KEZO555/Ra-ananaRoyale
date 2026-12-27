class_name Config
## Settings of this computer, kept in user://settings.cfg
const DIFF := [["קל", .55], ["רגיל", .85], ["קשה", 1.25]]
const QN := {"low": "נמוכה", "med": "בינונית", "high": "גבוהה"}
static var q := ""
static var sens := 1.0
static var vol := .8
static var diff := 1
static var gun := "rifle"
static var full := false
static func load_it() -> void:
	var c := ConfigFile.new(); c.load("user://settings.cfg"); var strong := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	q = c.get_value("a", "q", "high" if strong else "med"); sens = c.get_value("a", "sens", 1.0); vol = c.get_value("a", "vol", .8); diff = c.get_value("a", "diff", 1); gun = c.get_value("a", "gun", "rifle"); full = c.get_value("a", "full", false)
	if not QN.has(q): q = "med"
	if OS.has_environment("RR_Q"): q = OS.get_environment("RR_Q")
static func save() -> void:
	if OS.has_environment("RR_TEST"): return
	var c := ConfigFile.new()
	for k in ["q", "sens", "vol", "diff", "gun", "full"]: c.set_value("a", k, {"q": q, "sens": sens, "vol": vol, "diff": diff, "gun": gun, "full": full}[k])
	c.save("user://settings.cfg")
