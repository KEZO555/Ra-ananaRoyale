class_name Grass
extends Node3D
## Blades of grass around the camera; see shaders/grass.gdshader. A small picture of the roads and houses nearby keeps them off the pavement.
const CONF := {"med": [36.0, 11.0], "high": [64.0, 20.0]}   # width of the square, tufts per square metre
var W: World
var mat: ShaderMaterial
var view: SubViewport
var pen: Pen
var at := Vector2(1e9, 0)
const SIDE := 110.0

class Pen extends Node2D:
	var W: World
	var c := Vector2()
	func _draw() -> void:
		var k := 1100.0 / SIDE; draw_set_transform(Vector2(550, 550) - c * k, 0, Vector2(k, k))
		for r in W.near_roads(c, SIDE * 0.75): draw_polyline(r[0], Color.RED, r[1]); for e in [r[0][0], r[0][-1]]: draw_circle(e, r[1] / 2, Color.RED)
		for s in W.near_houses(c, SIDE * 0.6): 
			var t := Ter.tris(s)      # in triangles: a building with stairs has a hole
			for i in range(0, t.size(), 3): draw_primitive([s[t[i]], s[t[i + 1]], s[t[i + 2]]], [Color.RED], [])

func setup(w: World) -> void:
	W = w
	if not CONF.has(w.q): return
	var span: float = CONF[w.q][0]; var n := int(span * span * CONF[w.q][1]); mat = ShaderMaterial.new(); mat.shader = load("res://shaders/grass.gdshader")
	var im := Image.create_from_data(Ter.NX, Ter.NZ, false, Image.FORMAT_RF, Ter.h.to_byte_array()); mat.set_shader_parameter("heights", ImageTexture.create_from_image(im)); mat.set_shader_parameter("mask", load("res://assets/pics/ground_mask.png"))
	mat.set_shader_parameter("area", Vector4(Ter.X0, Ter.Z0, (Ter.NX - 1) * Ter.S, (Ter.NZ - 1) * Ter.S)); mat.set_shader_parameter("span", span)
	view = SubViewport.new(); view.size = Vector2i(1100, 1100); view.render_target_update_mode = SubViewport.UPDATE_DISABLED; view.disable_3d = true; view.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS; add_child(view); pen = Pen.new(); pen.W = w; view.add_child(pen); mat.set_shader_parameter("roads", view.get_texture())
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 7:
		var a := b * 2.4; var o := 0.02 + 0.13 * fmod(b * 0.618, 1.0); var c := Vector3(cos(a) * o, 0, sin(a) * o); var hh := 0.6 + 0.4 * fmod(b * 0.37, 1.0); var l := Vector3(cos(a), 0, sin(a)) * 0.42 * hh; var d := Vector3(cos(a + 1.1), 0, sin(a + 1.1)) * 0.011
		var F := c + l * 0.3 - d * 0.8 + Vector3(0, hh * 0.6, 0); var G := c + l * 0.3 + d * 0.8 + Vector3(0, hh * 0.6, 0)
		for v in [c - d, c + d, F, F, c + d, G, F, G, c + l + Vector3(0, hh, 0)]: st.set_normal(Vector3.UP); st.add_vertex(v)
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = st.commit(); m.instance_count = n; var r := RandomNumberGenerator.new(); r.seed = 5; var bf := PackedFloat32Array(); bf.resize(n * 12)
	for i in n: bf[i * 12] = 1; bf[i * 12 + 5] = 1; bf[i * 12 + 10] = 1; bf[i * 12 + 3] = r.randf() * span; bf[i * 12 + 11] = r.randf() * span
	m.buffer = bf; var e := MultiMeshInstance3D.new(); e.multimesh = m; e.material_override = mat; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; e.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 300, 10000)); add_child(e)

func update(p: Vector3, high: bool) -> void:
	if not mat: return
	visible = not high; var c := Vector2(p.x, p.z)
	if high or c.distance_to(at) < 14.0: return
	at = c.round(); pen.c = at; pen.queue_redraw(); view.render_target_update_mode = SubViewport.UPDATE_ONCE; mat.set_shader_parameter("spot", Vector4(at.x, at.y, SIDE, 0))
