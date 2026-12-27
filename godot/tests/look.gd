extends Node3D
## Pictures of fixed places:  godot --path godot tests/look.tscn -- <folder> <x,z,height,yaw,pitch> ...
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var t := Time.get_ticks_msec(); var w := World.new(); add_child(w); await w.build(OS.get_environment("RR_Q") if OS.has_environment("RR_Q") else "high"); print("built ", Time.get_ticks_msec() - t)
	var c := Camera3D.new(); c.fov = 70; c.near = 0.08; c.far = 7000; add_child(c); c.make_current()
	for i in range(1, a.size()):
		var v := a[i].split_floats(","); c.position = Vector3(v[0], Ter.H(v[0], v[1]) + v[2], v[1]); c.rotation = Vector3(deg_to_rad(v[4]), deg_to_rad(v[3]), 0); t = Time.get_ticks_msec()
		while w.stream(v[0], v[1]): await get_tree().process_frame
		w.near_models(c.position, false); w.grass.update(c.position, v[2] > 40); var t2 := Time.get_ticks_msec()
		for k in 40: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("%s/%d.jpg" % [a[0], i], 0.9)
		print(i, " blocks ", w.blocks.size(), " loaded in ", t2 - t, " ms; frame ", (Time.get_ticks_msec() - t2) / 40.0, " ms; draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
