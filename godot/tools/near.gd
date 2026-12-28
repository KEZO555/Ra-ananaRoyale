extends SceneTree
## Writes data/near.res: where the trees, cars and street furniture of every block stand, so that the game need not read them back from the graphics card (that makes a frame stumble).
## godot --path godot --script tools/near.gd   (with a renderer or xvfb; again after tools/build.gd cells)
func _process(_d):
	var LOD: Array = load("res://scripts/world.gd").LOD; var o := {}; var n := 0
	for x in ResourceLoader.list_directory("res://city/cells"):
		var c: Node = load("res://city/cells/" + x).instantiate(); var d := {}
		for k in LOD:
			var e: MultiMeshInstance3D = c.get_node_or_null("s_" + k)
			if e: d[k] = e.multimesh.buffer; n += e.multimesh.instance_count
		o[int(x.get_basename())] = d; c.free()
	var r := Resource.new(); r.set_meta("near", o); print("saved ", ResourceSaver.save(r, "res://data/near.res", ResourceSaver.FLAG_COMPRESS), " blocks ", o.size(), " things ", n); quit(); return true
