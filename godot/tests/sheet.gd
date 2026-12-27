extends SceneTree
## Puts pictures next to each other:  godot --headless --script tests/sheet.gd -- <out.jpg> <columns> <width> <height> <pictures...>
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var c := int(a[1]); var w := int(a[2]); var h := int(a[3]); var n := a.size() - 4; var o := Image.create(w * c, h * ceili(float(n) / c), false, Image.FORMAT_RGB8)
	for i in n:
		var m := Image.load_from_file(a[i + 4]); m.convert(Image.FORMAT_RGB8); m.resize(w, h, Image.INTERPOLATE_LANCZOS); o.blit_rect(m, Rect2i(0, 0, w, h), Vector2i(i % c * w, i / c * h))
	o.save_jpg(a[0], .88); quit()
