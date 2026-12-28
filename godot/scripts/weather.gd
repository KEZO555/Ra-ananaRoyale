class_name Weather
extends Node3D
## The hour and the weather of a match: day, dusk, night, rain. Sun, sky, fog, lit windows, street lamps, rain, the light on the weapon.
## The shaders know about it through the global numbers "night" (0..1) and "wet" (0..1) (see project.godot).
const NAMES := {"any": "אקראי", "day": "יום", "dusk": "שקיעה", "night": "לילה", "rain": "גשם"}
##            sun: where from, colour, strength | light of the sky | fog: colour, density, strength | exposure | sky: dusk, night, wet | windows and lamps | how far one sees
const KINDS := {
	"day": [Vector3(-.62, .66, .5), Color(1, .886, .729), 1.35, 1.1, Color(.72, .7, .66), .0004, .9, .92, Vector3(0, 0, 0), 0.0, 1.0],
	"dusk": [Vector3(-.86, .2, .36), Color(1, .7, .46), 1.4, 1.15, Color(.74, .54, .46), .0007, .8, 1.02, Vector3(1, 0, 0), .5, .9],
	"night": [Vector3(.45, .7, -.4), Color(.6, .7, .92), .42, .24, Color(.1, .13, .22), .0012, .55, 1.25, Vector3(0, 1, 0), 1.0, .6],
	"rain": [Vector3(-.5, .8, .4), Color(.8, .87, 1), .3, .9, Color(.5, .54, .58), .0042, .8, .95, Vector3(0, 0, 1), .3, .72]}
const HEAD := {"lamp": Vector3(1.62, 6.24, 0), "plamp": Vector3(0, 3.5, 0)}
const RN := 32            # the roofs around the camera, for the rain: squares of 0.75 m
const RS := .75
var G: Game
var kind := "day"
var torch := SpotLight3D.new()
var on := false           # the light on the weapon
var pool: Array[SpotLight3D] = []
var at := []              # heads of the lamps of the loaded blocks
var ver := -1
var bulbs := MultiMesh.new()
var disc := MultiMesh.new()
var bulb_e := MultiMeshInstance3D.new()
var disc_e := MultiMeshInstance3D.new()
var tick := 0.0
var rain := MultiMeshInstance3D.new()
var rmat := ShaderMaterial.new()
var tops := PackedFloat32Array()
var img: Image
var tex: ImageTexture
var ri := 0
var roofed := 0.0

func setup(g: Game) -> void:
	G = g; torch.light_color = Color(1, .96, .86); torch.light_energy = 7; torch.spot_range = 48; torch.spot_angle = 25; torch.spot_angle_attenuation = .8; torch.spot_attenuation = .9; torch.shadow_enabled = G.W.q != "low"; torch.shadow_bias = .12; torch.shadow_normal_bias = 2.0; torch.light_cull_mask = 0xfffff & ~2; torch.position = Vector3(.16, -.12, -.1); torch.visible = false; G.cam.add_child(torch)
	for i in {"low": 5, "med": 10, "high": 18}[G.W.q]:
		var l := SpotLight3D.new(); l.light_color = Color(1, .77, .47); l.spot_range = 12; l.spot_angle = 68; l.spot_attenuation = .7; l.spot_angle_attenuation = .6; l.rotation.x = -PI / 2; l.visible = false; l.set_meta("to", Vector3.INF); add_child(l); pool.append(l)
	var s := SphereMesh.new(); s.radius = .13; s.height = .16; s.radial_segments = 8; s.rings = 4; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(5, 3.6, 2); s.material = m
	var q := PlaneMesh.new(); q.size = Vector2(15, 15); var dm := ShaderMaterial.new(); dm.shader = load("res://shaders/pool.gdshader"); q.material = dm
	for e in [[bulbs, s, bulb_e], [disc, q, disc_e]]: var k: MultiMesh = e[0]; k.transform_format = MultiMesh.TRANSFORM_3D; k.mesh = e[1]; k.instance_count = 0; e[2].multimesh = k; e[2].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; e[2].custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 300, 10000)); add_child(e[2])
	var r := MultiMesh.new(); r.transform_format = MultiMesh.TRANSFORM_3D; var rq := QuadMesh.new(); rq.size = Vector2.ONE; r.mesh = rq; r.instance_count = {"low": 1400, "med": 2600, "high": 4200}[G.W.q]; var rnd := RandomNumberGenerator.new(); rnd.seed = 3
	for i in r.instance_count: r.set_instance_transform(i, Transform3D(Basis(), Vector3(rnd.randf(), rnd.randf(), rnd.randf()) * 24))
	tops.resize(RN * RN); tops.fill(-500); img = Image.create_from_data(RN, RN, false, Image.FORMAT_RF, tops.to_byte_array()); tex = ImageTexture.create_from_image(img)
	rmat.shader = load("res://shaders/rain.gdshader"); rmat.set_shader_parameter("tops", tex); rain.multimesh = r; rain.material_override = rmat; rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rain.custom_aabb = AABB(Vector3(-5000, -200, -5000), Vector3(10000, 900, 10000)); rain.visible = false; add_child(rain)

static func pick() -> String:
	if Config.sky != "any": return Config.sky
	var r := randf(); return "day" if r < .4 else "dusk" if r < .62 else "night" if r < .82 else "rain"
func make(k: String) -> void:
	kind = k; var v: Array = KINDS[k]; var W := G.W; var e := W.env; W.sun.look_at_from_position(v[0], Vector3.ZERO); W.sun.light_color = v[1]; W.sun.light_energy = v[2]; W.sun.light_angular_distance = 3.0 if k == "rain" else .5; e.ambient_light_energy = v[3]; e.fog_light_color = v[4]; e.fog_density = v[5]; e.fog_light_energy = v[6]; e.tonemap_exposure = v[7]; e.sky.sky_material.set_shader_parameter("mood", v[8])
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if k == "night" else Environment.AMBIENT_SOURCE_SKY; e.ambient_light_sky_contribution = 0.0 if k == "night" else {"day": .35, "dusk": .4}.get(k, .7); e.ambient_light_color = {"night": Color(.5, .56, .72), "day": Color(.62, .6, .58), "dusk": Color(.5, .42, .42)}.get(k, Color(.55, .58, .62))      # the night sky alone would leave the streets black
	e.glow_intensity = .55 if k == "night" else .35; RenderingServer.global_shader_parameter_set("night", v[9]); RenderingServer.global_shader_parameter_set("wet", 1.0 if k == "rain" else 0.0); G.sight = v[10]; on = false; ver = -1; tick = 0; rain.visible = k == "rain"; ri = 0
	if k == "rain": tops.fill(-500)
	G.fx.pmat.set_shader_parameter("dim", {"night": .16, "dusk": .7, "rain": .75}.get(k, 1.0))
func lit() -> bool: return KINDS[kind][9] > .4
func toggle() -> void: on = not on; G.sfx.play("tick", -4)

func gather() -> void:
	ver = G.W.version; at.clear()
	for b in G.W.blocks.values():
		for k in HEAD:
			var c = b.n.get_node_or_null("s_" + k)
			if c == null: continue
			var l: PackedVector3Array = b.get_or_add("l_" + k, PackedVector3Array())      # read once: near models are moved out of these lists
			if l.is_empty():
				if k == "plamp":
					if b.near.has(k):
						var a: PackedFloat32Array = b.near[k].a
						for i in range(0, a.size(), 16): l.append(Transform3D(Vector3(a[i], a[i + 4], a[i + 8]), Vector3(a[i + 1], a[i + 5], a[i + 9]), Vector3(a[i + 2], a[i + 6], a[i + 10]), Vector3(a[i + 3], a[i + 7], a[i + 11])) * HEAD[k])
				else:
					for i in c.multimesh.instance_count: l.append(c.multimesh.get_instance_transform(i) * HEAD[k])
				b["l_" + k] = l
			for q in l: at.append([q, k == "lamp"])

func update(dt: float, high: bool) -> void:
	var c := G.cam.position; var play := G.state in ["play", "pause"] and G.P.alive and G.P.mode == ""; torch.visible = on and play and G.P.ride.is_empty() and G.P.zip.is_empty() and G.map_on == false
	tick -= dt
	if lit():
		bulb_e.visible = true; disc_e.visible = true
		if tick <= 0: tick = .3; if ver != G.W.version: gather(); lay()
		if tick <= 0 or tick == .3: lamps(c)
		for l in pool:      # a lamp taken over by another place goes out first
			var to: Vector3 = l.get_meta("to"); var there := l.position == to; l.light_energy = Game.damp(l.light_energy, l.get_meta("e", 0.0) if there else 0.0, 7, dt)
			if not there and l.light_energy < .05: l.position = to if to != Vector3.INF else l.position; l.visible = to != Vector3.INF
	elif bulb_e.visible or pool[0].visible:
		bulb_e.visible = false; disc_e.visible = false
		for l in pool: l.visible = false; l.light_energy = 0; l.set_meta("to", Vector3.INF)
	if kind == "rain": pour(c, dt, high)
	elif G.sfx.rain.playing: G.sfx.loop(G.sfx.rain, 0)

## a glowing head on every lamp and a round patch of light under it
func lay() -> void:
	bulbs.instance_count = at.size(); disc.instance_count = at.size()
	for i in at.size():
		var p: Vector3 = at[i][0]; var s := Ter.slope(p.x, p.z); bulbs.set_instance_transform(i, Transform3D(Basis(), p)); disc.set_instance_transform(i, Transform3D(Basis(Quaternion(Vector3.UP, Vector3(-s.x, 1, -s.y).normalized())).scaled(Vector3.ONE * (1.0 if at[i][1] else .6)), Vector3(p.x, Ter.H(p.x, p.z) + .1, p.z)))
## real lights for the nearest ones
func lamps(c: Vector3) -> void:
	var l := []
	for e in at: var d: float = c.distance_squared_to(e[0]); if d < 6400: l.append([d, e])
	l.sort_custom(func(a, b): return a[0] < b[0]); l.resize(mini(l.size(), pool.size())); var want := {}
	for e in l: want[e[1][0]] = e[1][1]
	var idle := []
	for s in pool:
		var to: Vector3 = s.get_meta("to")
		if want.has(to): want.erase(to)
		else: idle.append(s)
	for s in idle:
		if want.is_empty(): s.set_meta("to", Vector3.INF); continue
		var k: Vector3 = want.keys()[0]; s.set_meta("to", k); s.set_meta("e", 5.0 if want[k] else 2.6); want.erase(k)

## which way the drops are stopped: the highest thing over every square around the camera, a few squares a frame
func pour(c: Vector3, dt: float, high: bool) -> void:
	rain.visible = not high or G.P.mode != ""; var x0 := floori(c.x / RS) - RN / 2; var z0 := floori(c.z / RS) - RN / 2
	for i in 48:
		ri = (ri * 5 + 7) % (RN * RN); var x := x0 + ri % RN; var z := z0 + ri / RN; var h := G.W.ray(Vector3((x + .5) * RS, c.y + 60, (z + .5) * RS), Vector3.DOWN, 90); tops[posmod(z, RN) * RN + posmod(x, RN)] = h.position.y if h else -500.0
	img.set_data(RN, RN, false, Image.FORMAT_RF, tops.to_byte_array()); tex.update(img)
	var top := tops[posmod(floori(c.z / RS), RN) * RN + posmod(floori(c.x / RS), RN)]; roofed = Game.damp(roofed, 1.0 if top > c.y + .3 else 0.0, 4, dt); G.sfx.loop(G.sfx.rain, (.42 - .3 * roofed) * (0.0 if G.state in ["pause", "lobby", "load"] else 1.0))
