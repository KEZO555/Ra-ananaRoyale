extends Node3D
## Pictures of soldiers and of every weapon in the hands:  tests/run.sh 60 troops <folder>
func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]; var w := World.new(); add_child(w); await w.build("high"); var x := 306.0; var z := 246.0
	while w.stream(x, z): await get_tree().process_frame
	var c := Camera3D.new(); c.fov = 60; c.near = .03; c.far = 5000; add_child(c); c.make_current(); var y := Ter.H(x, z); c.position = Vector3(x, y + 1.6, z); c.rotation.y = deg_to_rad(60); w.near_models(c.position, false); var B := c.global_transform.basis
	var l := []
	for i in 8:
		var s := Soldier.new(); add_child(s); s.setup(i); s.arm(Guns.KINDS[i]); s.position = c.position + B * Vector3((i - 3.5) * .85, 0, -4.6 - (i % 2) * .7); s.position.y = Ter.H(s.position.x, s.position.z); s.rotation.y = c.rotation.y + PI + (.5 if i % 2 else -.3); l.append(s)
	for k in 45:
		for i in 8: l[i].pose(.033, [0, 1.4, 3.8, 6, 0, 0, 2, 0][i], [0, 0, 0, 0, 0, 0, 1.2, 0][i], i == 4, i in [0, 4, 5, 6], .1, i == 7)
		if k == 30: l[3].die(true)
		await get_tree().process_frame
	await shot(out + "/troops.jpg")
	for s in l: s.visible = false
	var v := ViewModel.new(); c.add_child(v)
	for k in Guns.KINDS:
		v.arm(Guns.make(k, 4)); for q in 50: v.update(.03, false, false); await get_tree().process_frame if q % 10 == 0 else null
		await shot(out + "/vm_%s.jpg" % k)
	v.arm(Guns.make("rifle")); for q in 50: v.update(.03, false, true)
	await shot(out + "/vm_ads.jpg"); get_tree().quit()
func shot(p: String) -> void:
	for i in 6: await get_tree().process_frame
	var im := get_viewport().get_texture().get_image(); im.resize(800, 450, Image.INTERPOLATE_LANCZOS); im.save_jpg(p, .9)
