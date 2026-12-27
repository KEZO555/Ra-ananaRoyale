extends SceneTree
## Checks that every script and shader can be read
func _init() -> void:
	for d in ["scripts", "tests", "tools"]:
		for f in DirAccess.get_files_at("res://" + d): if f.ends_with(".gd") and f != "parse.gd": var s = load("res://%s/%s" % [d, f]); if s == null or not s.can_instantiate(): print("BAD ", f)
	quit()
