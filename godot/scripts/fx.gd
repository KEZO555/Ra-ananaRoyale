class_name Fx
extends Node3D
## Dust, blood, smoke, sparks, tracers, bullet holes.
const N := 1600
var pm := MultiMesh.new()
var tm := MultiMesh.new()
var dm := MultiMesh.new()
var pmat := ShaderMaterial.new()
var tmat := ShaderMaterial.new()
var i := 0
var ti := 0
var di := 0
var now := 0.0
var glow := OmniLight3D.new()      # the light of an explosion
var glow_e := 0.0

func _ready() -> void:
	pmat.shader = load("res://shaders/sparks.gdshader"); pmat.set_shader_parameter("flash", load("res://assets/pics/flash.webp")); tmat.shader = load("res://shaders/tracer.gdshader")
	glow.light_color = Color(1, .62, .3); glow.omni_range = 34; glow.light_energy = 0; glow.visible = false; add_child(glow)
	add(pm, N, QuadMesh.new(), pmat, true); add(tm, 64, QuadMesh.new(), tmat, false)
	var g := Gradient.new(); g.offsets = [0, .3, .5, 1]; g.colors = [Color(.03, .03, .03, 1), Color(.1, .09, .08, .9), Color(.35, .33, .3, .45), Color(.47, .43, .39, 0)]; var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(.5, .5); t.fill_to = Vector2(.97, .5); t.width = 64; t.height = 64
	var m := StandardMaterial3D.new(); m.albedo_texture = t; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = 1; var q := QuadMesh.new(); q.size = Vector2(.17, .17); add(dm, 256, q, m, false)

func add(m: MultiMesh, n: int, mesh: Mesh, mat: Material, col: bool) -> void:
	m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = col; m.use_custom_data = col; m.mesh = mesh; m.instance_count = n
	for k in n: m.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), Vector3(0, -900, 0)))
	var e := MultiMeshInstance3D.new(); e.multimesh = m; e.material_override = mat; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; e.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 900, 10000)); add_child(e)

func update(dt: float) -> void:
	if glow_e > 0: glow_e = maxf(0, glow_e - dt * (4 + glow_e * 5)); glow.light_energy = glow_e; glow.visible = glow_e > 0
	now += dt; pmat.set_shader_parameter("now", now); tmat.set_shader_parameter("now", now)

func part(p: Vector3, v: Vector3, life: float, size: float, grow: float, c: Color, grav := 0.0, drag := 2.0, floor_y := -500.0, kind := 0.0) -> void:
	i = (i + 1) % N; pm.set_instance_transform(i, Transform3D(Basis(v, Vector3(size, grow, life), Vector3(grav, drag, now)), p)); pm.set_instance_color(i, c); pm.set_instance_custom_data(i, Color(floor_y, kind, 0, 0))
static func r() -> float: return randf() - .5
func blood(p: Vector3) -> void: for k in 9: part(p, Vector3(r() * 2.4, r() * 2 + .8, r() * 2.4), .35 + randf() * .25, .05 + randf() * .08, .25, Color(.28, .015, .01, .75), 6)
func impact(p: Vector3, n: Vector3) -> void:
	for k in 7: part(p, Vector3(n.x * (1 + randf() * 2) + r() * 1.2, n.y * 1.8 + randf(), n.z * (1 + randf() * 2) + r() * 1.2), .5 + randf() * .6, .07, .65, Color(.36, .3, .21, .42), .6, 2.5)
	for k in 5: part(p, Vector3(n.x * 4 + r() * 6, n.y * 4 + randf() * 3, n.z * 4 + r() * 6), .14 + randf() * .22, .02, 0, Color(6, 3.4, 1, 1), 9, .4, -500, 3)
	part(p, n * .7 + Vector3(0, .3, 0), .9 + randf() * .5, .16, .9, Color(.44, .4, .33, .3), -.05, 2)
	var b := Basis.looking_at(-n, Vector3.UP if absf(n.y) < .95 else Vector3.RIGHT).rotated(n, randf() * 6).scaled(Vector3.ONE * (.7 + randf() * .6)); di = (di + 1) % 256; dm.set_instance_transform(di, Transform3D(b, p + n * .009))
func tracer(a: Vector3, b: Vector3) -> void:
	var d := a.distance_to(b)
	if d < 3: return
	ti = (ti + 1) % 64; tm.set_instance_transform(ti, Transform3D(Basis((b - a) / d, Vector3(now, d, 0), Vector3(0, 0, 1)), a))
func muzzle(p: Vector3) -> void: part(p, Vector3.ZERO, .045, .5 + randf() * .4, 0, Color(6, 4.4, 2.4, 1), 0, 1, -500, 1)
## the player's own shot: a wisp of smoke and a few sparks, d: where it goes
func shot(p: Vector3, d: Vector3, v: Vector3, quiet: bool) -> void:
	part(p + d * .1, d * 1.6 + v + Vector3(r() * .3, .35, r() * .3), .5 + randf() * .35, .07, .5, Color(.6, .58, .55, .13 if quiet else .2), -.25, 3)
	if not quiet: for k in 3: part(p, d * (7 + randf() * 8) + v + Vector3(r(), r(), r()) * 4, .06 + randf() * .06, .008, 0, Color(6, 3.6, 1.2, 1), 3, 1, -500, 3)
## an empty case, thrown to the right
func case_(p: Vector3, v: Vector3, big_: bool, f: float) -> void: part(p, v, .9, .024 if big_ else .013, 0, Color(.62, .13, .08, 1) if big_ else Color(.95, .7, .3, 1), 12, .2, f + .02, 3)
func boom(p: Vector3) -> void:
	if p.distance_to(get_viewport().get_camera_3d().global_position) > 450: return
	var o := p + Vector3(0, .4, 0); var f := Ter.H(p.x, p.z) + .05
	glow.position = o + Vector3(0, 1, 0); glow_e = 14.0; part(o, Vector3.ZERO, .09, 5, 6, Color(7, 5, 3, 1), 0, 1, -500, 1); part(Vector3(p.x, f + .12, p.z), Vector3.ZERO, .5, 1, 17, Color(.62, .54, .42, .5), 0, 1, f, 2)
	for k in 14: part(o, Vector3(r() * 2.4, 4 + randf() * 6, r() * 2.4), 2.4 + randf() * 2.2, 1.1, 3.4, Color(.2, .185, .165, .42), -.6, 1.9, f)
	for k in 60: part(o, Vector3(r() * 9, randf() * 6, r() * 9), 1.6 + randf() * 2, 1, 2.4, Color(.15, .135, .12, .34), -.5, 2.6, f)
	for k in 40: part(o, Vector3(r() * 13, randf() * 8, r() * 13), .35 + randf() * .3, .9, 2.4, Color(5, 2.1, .5, .9), -1, 4, f)
	for k in 50: part(o, Vector3(r() * 24, randf() * 15, r() * 24), .5 + randf() * .5, .045, 0, Color(6, 3, .8, 1), 14, .5, f, 3)
