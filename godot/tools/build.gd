extends SceneTree
## Turns godot/bake (written by tools/godot_bake in the web project) into materials, models and one scene per block of the city.
##   godot --headless --path godot --script tools/build.gd -- mats | models | fixed | far | cells <from> <to>
var M := {}

func _init() -> void:
	var a := OS.get_cmdline_user_args(); var t := Time.get_ticks_msec()
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://bake/meta.json"))
	Ter.load_heights(meta.grid)
	match a[0]:
		"mats": mats(meta)
		"models": models()
		"fixed": fixed()
		"far": far(meta)
		"troops": troops()
		"cells":
			var houses := PackedFloat32Array()
			for i in range(int(a[1]), int(a[2])): cell(i)
	print(a[0], " done in ", Time.get_ticks_msec() - t, " ms"); quit()

func tex(p) -> Texture2D:
	if p == null: return null
	return load("res://assets/" + p.trim_prefix("pub:")) if p.begins_with("pub:") else load("res://assets/pics/" + p)

func save(r: Resource, p: String) -> void:
	var e := ResourceSaver.save(r, p, ResourceSaver.FLAG_COMPRESS)
	if e: push_error("%s: %d" % [p, e])

func mats(meta: Dictionary) -> void:
	var J: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://bake/materials.json"))
	var S := load("res://shaders/surface.gdshader"); var T := "res://assets/tex/"
	var wall := {"f0": ["plaster2", Vector3(6, 5.6, .45)], "f1": ["stone", Vector3(5, 4.6, .8)], "f2": ["plaster", Vector3(6, 5.6, .45)], "f3": ["plaster2", Vector3(6, 5.6, .45)], "plain": ["plaster2", Vector3(1.35, 1.35, .6)]}
	var layer := {"walk": 1, "curb": 2, "court": 2, "road": 3, "mark": 4}
	var surface := ["f0", "f1", "f2", "f3", "plain", "conc", "shop", "roof", "tiles", "stone", "soil", "pic", "pic2", "band", "sttw", "brick", "clad", "win", "walk", "curb", "court", "road", "mark"]
	J["curb"] = J["court"]
	for k in J:
		var m: Dictionary = J[k]; var r: Material
		if k in surface:
			r = ShaderMaterial.new(); r.shader = S
			var f := func(n, v): if v != null: r.set_shader_parameter(n, v)
			f.call("map", tex(m.map)); f.call("nmap", tex(m.normal)); f.call("orm", tex(m.orm)); f.call("has_n", m.normal != null)
			f.call("rough", m.rough); f.call("metal", m.metal); f.call("tone", Vector3(m.color[0], m.color[1], m.color[2])); f.call("rep", Vector2(m.rep[0], m.rep[1])); f.call("mirrored", m.rep[0] != 1.0)
			if m.emit: f.call("emap", tex(m.emit)); f.call("emit", m.ei)
			if k in wall: f.call("detail", true); f.call("dscale", wall[k][1]); f.call("dcol", load(T + wall[k][0] + "_Diffuse.webp")); f.call("dnor", load(T + wall[k][0] + "_nor_gl.webp"))
			f.call("grime", 1 if k in wall or k == "conc" else 2 if k in ["roof", "tiles", "stone", "walk", "road"] else 0)
			f.call("layer", float(layer.get(k, 0)))
		elif k == "glass": r = ShaderMaterial.new(); r.shader = load("res://shaders/glass.gdshader")
		elif k in ["t0_1", "t2_1"]: r = ShaderMaterial.new(); r.shader = load("res://shaders/leaf.gdshader"); r.set_shader_parameter("map", tex(m.map))
		elif m.vc and m.map == null:
			for t in [false, true]:
				r = ShaderMaterial.new(); r.shader = load("res://shaders/prop.gdshader"); r.set_shader_parameter("rough", m.rough); r.set_shader_parameter("metal", m.metal); r.set_shader_parameter("tint", t)
				if k == "car0": r.set_shader_parameter("coat", 1.0)
				if t: save(r, "res://materials/%s_t.tres" % k)
				else: save(r, "res://materials/%s.tres" % k)
			continue
		else:
			r = StandardMaterial3D.new(); r.albedo_color = Color(m.color[0], m.color[1], m.color[2]).linear_to_srgb(); r.albedo_texture = tex(m.map); r.roughness = m.rough; r.metallic = m.metal
			if m.normal: r.normal_enabled = true; r.normal_texture = tex(m.normal)
			if m.orm: r.roughness_texture = tex(m.orm); r.roughness_texture_channel = 1; r.metallic_texture = tex(m.orm); r.metallic_texture_channel = 2
			if m.cut > 0: r.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; r.alpha_scissor_threshold = m.cut
			if m.two: r.cull_mode = BaseMaterial3D.CULL_DISABLED
			if m.emit: r.emission_enabled = true; r.emission_texture = tex(m.emit); r.emission_energy_multiplier = m.ei
			if k == "p_ride_17": r.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		save(r, "res://materials/%s.tres" % k)
	var g := ShaderMaterial.new(); g.shader = load("res://shaders/ground.gdshader")
	var gr: Array = meta.grid
	g.set_shader_parameter("grass", load(T + "grass_Diffuse.webp")); g.set_shader_parameter("grass_n", load(T + "grass_nor_gl.webp")); g.set_shader_parameter("pav", load(T + "paver_Diffuse.webp")); g.set_shader_parameter("mask", load("res://assets/pics/ground_mask.png"))
	g.set_shader_parameter("area", Vector4(gr[0], gr[1], (gr[2] - 1) * gr[4], (gr[3] - 1) * gr[4])); save(g, "res://materials/ground.tres")
	for k in ["house", "road"]: var r := ShaderMaterial.new(); r.shader = load("res://shaders/far_%s.gdshader" % k); save(r, "res://materials/far_%s.tres" % k)
	var fl := ShaderMaterial.new(); fl.shader = load("res://shaders/prop.gdshader"); fl.set_shader_parameter("rough", .95); fl.set_shader_parameter("metal", 0.0); fl.set_shader_parameter("tint", true); save(fl, "res://materials/far_leaf.tres")
	var b := BoxMesh.new(); b.size = Vector3(2, 2, 2); var bm := ArrayMesh.new(); bm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.get_mesh_arrays()); save(bm, "res://models/box.res")

func mat(k: String) -> Material:
	if not M.has(k): M[k] = load("res://materials/%s.tres" % k)
	return M[k]

func read(p: String) -> Dictionary:
	var b := FileAccess.get_file_as_bytes("res://bake/" + p); var n := b.decode_u32(0)
	var j: Dictionary = JSON.parse_string(b.slice(4, 4 + n).get_string_from_utf8()); j.data = b; j.at = 4 + n; return j

func arr(f: Dictionary, k: String) -> PackedByteArray:
	if not f.a.has(k): return PackedByteArray()
	var e: Array = f.a[k]; return f.data.slice(f.at + int(e[0]) * 4, f.at + int(e[0] + e[1]) * 4)

## one surface: equal corners are joined
func surface(m: ArrayMesh, f: Dictionary, k: String, mt: Material) -> void:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = arr(f, k + "/p").to_vector3_array(); a[Mesh.ARRAY_NORMAL] = arr(f, k + "/n").to_vector3_array()
	if f.a.has(k + "/u"): a[Mesh.ARRAY_TEX_UV] = arr(f, k + "/u").to_vector2_array()
	if f.a.has(k + "/c"): a[Mesh.ARRAY_COLOR] = arr(f, k + "/c").to_color_array()
	if f.a.has(k + "/y"): a[Mesh.ARRAY_TEX_UV2] = arr(f, k + "/y").to_vector2_array()
	var s := SurfaceTool.new(); s.create_from_arrays(a); s.index()
	if mt is StandardMaterial3D and mt.normal_enabled: s.generate_tangents()
	s.set_material(mt); s.commit(m)

func groups(f: Dictionary, pre: String) -> Array:
	var o := []
	for k: String in f.a: if k.begins_with(pre) and k.ends_with("/p"): o.append(k.trim_suffix("/p"))
	return o

func models() -> void:
	for n in DirAccess.get_files_at("res://bake/models"):
		if n.get_basename().trim_suffix("_low") in ["t0", "t1", "t2", "t3", "t4", "t5", "hedge", "car0", "car1", "car2"]: continue      # made by tools/plants.gd and tools/autos.gd
		var f := read("models/" + n); var m := ArrayMesh.new(); var i := 0
		for k: String in groups(f, "m/"):
			var name := k.get_slice(":", 1)
			if f.has("tint") and f.tint[i] and ResourceLoader.exists("res://materials/%s_t.tres" % name): name += "_t"
			surface(m, f, k, mat(name)); i += 1
		save(m, "res://models/%s.res" % n.get_basename())

func own(n: Node, r: Node) -> void:
	for c in n.get_children(): c.owner = r; own(c, r)

func fill(r: Node3D, f: Dictionary) -> void:
	var flat := ["walk", "curb", "court", "road", "mark", "glass"]
	for k: String in groups(f, "m/"):
		var name := k.trim_prefix("m/").get_slice(":", 0) if not ":" in k else k.get_slice(":", 1)
		var m := ArrayMesh.new(); surface(m, f, k, mat(name)); var e := MeshInstance3D.new(); e.name = name; e.mesh = m
		if name in flat: e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(e, true)
	for k: String in f.a:
		if k.begins_with("b/"): r.add_child(multi("box_" + k.substr(2), load("res://models/box.res"), arr(f, k).to_float32_array(), true, mat(k.substr(2)), k.substr(2) in flat), true)
		elif k.begins_with("s/"):
			var n := k.substr(2); var low := "res://models/%s_low.res" % n
			var e := multi("s_" + n, load(low if ResourceLoader.exists(low) else "res://models/%s.res" % n), arr(f, k).to_float32_array(), false, null, false); r.add_child(e, true)

func multi(n: String, m: Mesh, b: PackedFloat32Array, col: bool, mt: Material, flat: bool) -> MultiMeshInstance3D:
	var q := MultiMesh.new(); q.transform_format = MultiMesh.TRANSFORM_3D; q.use_colors = col; q.use_custom_data = true; q.mesh = m; q.instance_count = b.size() / (20 if col else 16); q.buffer = b
	var e := MultiMeshInstance3D.new(); e.name = n; e.multimesh = q; e.material_override = mt
	if flat: e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return e

func solid(r: Node3D, l: PackedFloat32Array) -> void:
	r.set_meta("solid", l)
	var fs := Ter.prisms(l)
	if fs.is_empty(): return
	var b := StaticBody3D.new(); b.name = "Solid"; var c := CollisionShape3D.new(); c.name = "Shape"; var s := ConcavePolygonShape3D.new(); s.backface_collision = true; s.set_faces(fs); c.shape = s; b.add_child(c); r.add_child(b)

func pack(r: Node3D, p: String) -> void:
	own(r, r); var s := PackedScene.new(); s.pack(r); save(s, p); r.free()

func cell(i: int) -> void:
	var f := read("cells/%d.bin" % i)
	if groups(f, "m/").is_empty() and arr(f, "solid").is_empty(): return
	var r := Node3D.new(); r.name = "Block%d" % i; fill(r, f); solid(r, arr(f, "solid").to_float32_array()); pack(r, "res://city/cells/%d.scn" % i)

func fixed() -> void:
	var r := Node3D.new(); r.name = "Landmarks"; fill(r, read("fixed.bin")); fill(r, read("loose.bin")); pack(r, "res://city/landmarks.scn")

## the light copy of the whole city, and the shapes of all buildings
func far(meta: Dictionary) -> void:
	var r := Node3D.new(); r.name = "Far"; var houses := PackedFloat32Array()
	for i in DirAccess.get_files_at("res://bake/cells").size():
		var f := read("cells/%d.bin" % i); houses.append_array(arr(f, "houses").to_float32_array())
		for k in ["house", "road"]:
			if not f.a.has("f/%s/p" % k): continue
			var m := ArrayMesh.new(); surface(m, f, "f/" + k, mat("far_" + k)); var e := MeshInstance3D.new(); e.name = "%s_%d" % [k, i]; e.mesh = m
			if k == "road": e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			r.add_child(e)
		for t in 4:
			var l := arr(f, "s/t%d" % t).to_float32_array()
			if t == 2: l.append_array(arr(f, "s/t5").to_float32_array())
			if l.is_empty(): continue
			var e := multi("tree%d_%d" % [t, i], load("res://models/far_t%d.res" % t), l, false, mat("far_leaf"), false); r.add_child(e)
	var w := FileAccess.open("res://data/houses.bin", FileAccess.WRITE); w.store_buffer(houses.to_byte_array()); w.close()
	pack(r, "res://city/far.scn")

## Microsoft Rocketbox soldiers and motion clips: copy the .fbx files from the web project's public/assets/chars and public/assets/anim to assets/chars and assets/anim first
func troops() -> void:
	var lib := AnimationLibrary.new(); var clips := {"idle": "m_idle_neutral_01", "walk": "m_walk_neutral", "run": "m_run_neutral", "fast": "m_run_fast_01", "crouch": "m_crouch_idle"}
	var bad := RegEx.create_from_string("Finger|Footsteps|Helper|Mouth|[Ll]ip|Eye|Cheek|Jaw|Tongue|Masseter|Caninus|Nose|Nub")
	for k in clips:
		var s: Node = load("res://assets/anim/%s.fbx" % clips[k]).instantiate(); var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
		var a: Animation = ap.get_animation(ap.get_animation_list()[0]).duplicate(true)
		for i in range(a.get_track_count() - 1, -1, -1):
			var p := a.track_get_path(i); var b := p.get_concatenated_subnames(); var t := a.track_get_type(i)
			if not str(p).begins_with("Skeleton3D:") or bad.search(b) or t == Animation.TYPE_SCALE_3D or (t == Animation.TYPE_POSITION_3D and b != "Bip01"): a.remove_track(i); continue
			a.track_set_path(i, NodePath(".:" + b))
			if t == Animation.TYPE_POSITION_3D: for q in a.track_get_key_count(i): var v: Vector3 = a.track_get_key_value(i, q); a.track_set_key_value(i, q, Vector3(0, v.y, 0))
		a.loop_mode = Animation.LOOP_LINEAR; lib.add_animation(k, a); s.free()
	save(lib, "res://models/moves.res")
	var n := 0
	for name in ["Military_Male_01", "Military_Male_03", "Military_Male_04", "Military_Female_01"]:
		var s: Node = load("res://assets/chars/%s.fbx" % name).instantiate(); var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]; var mi: MeshInstance3D = s.find_children("*", "MeshInstance3D", true, false)[0]
		var im := ImporterMesh.new(); var parts := []
		for i in mi.mesh.get_surface_count():
			var part: String = mi.mesh.surface_get_material(i).resource_name.get_slice("_", 1)
			if not part in ["body", "head", "helmet", "equipment"]: continue
			var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/chars/%s_%s_color.webp" % [name, part]); m.normal_enabled = true; m.normal_texture = load("res://assets/chars/%s_%s_normal.webp" % [name, part]); m.roughness = 0.62 if part == "head" else 0.85
			save(m, "res://materials/troop%d_%s.tres" % [n, part]); m = load("res://materials/troop%d_%s.tres" % [n, part]); parts.append(part)
			var a := mi.mesh.surface_get_arrays(i); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m, part)
			if n == 0 and part == "body": arms(a, sk, mi.skin)
		im.generate_lods(60, 25, []); var r := Skeleton3D.new(); r.name = "Skeleton"
		for i in sk.get_bone_count(): r.add_bone(sk.get_bone_name(i))
		for i in sk.get_bone_count(): r.set_bone_parent(i, sk.get_bone_parent(i)); r.set_bone_rest(i, sk.get_bone_rest(i)); r.set_bone_pose(i, sk.get_bone_rest(i))
		var e := MeshInstance3D.new(); e.name = "Mesh"; e.mesh = im.get_mesh(); e.skin = mi.skin.duplicate(); r.add_child(e); e.skeleton = NodePath(".."); r.set_meta("parts", parts); pack(r, "res://models/troop%d.scn" % n); s.free(); n += 1

## only the triangles that hang on the arms: what the player sees of the body
func arms(a: Array, sk: Skeleton3D, skin: Skin) -> void:
	var ok := {}; var re := RegEx.create_from_string(" [LR] (UpperArm|Forearm|Hand|Finger)")
	for i in skin.get_bind_count():
		var b := skin.get_bind_name(i); if b == "": b = sk.get_bone_name(skin.get_bind_bone(i))
		ok[i] = re.search(b) != null
	var bo = a[Mesh.ARRAY_BONES]; var w = a[Mesh.ARRAY_WEIGHTS]; var c: int = bo.size() / a[Mesh.ARRAY_VERTEX].size(); var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var o := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		var good := true
		for k in 3:
			var s := 0.0
			for q in c: if ok[bo[ix[t + k] * c + q]]: s += w[ix[t + k] * c + q]
			good = good and s >= 0.55
		if good: o.append_array([ix[t], ix[t + 1], ix[t + 2]])
	var b := a.duplicate(); b[Mesh.ARRAY_INDEX] = o; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	var mt := StandardMaterial3D.new(); mt.albedo_texture = load("res://assets/chars/Military_Male_01_body_color.webp"); mt.normal_enabled = true; mt.normal_texture = load("res://assets/chars/Military_Male_01_body_normal.webp"); mt.roughness = 0.86; mt.albedo_color = Color(0.86, 0.88, 0.68).linear_to_srgb(); mt.use_z_clip_scale = true; mt.z_clip_scale = 0.1
	save(mt, "res://materials/arms.tres"); m.surface_set_material(0, load("res://materials/arms.tres")); save(m, "res://models/arms.res"); print("arms ", o.size() / 3)
