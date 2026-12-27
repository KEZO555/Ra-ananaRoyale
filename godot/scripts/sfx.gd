class_name Sfx
extends Node
## Sounds: flat ones for the player, placed ones for everything else.
var flat: Array[AudioStreamPlayer] = []
var placed: Array[AudioStreamPlayer3D] = []
var fi := 0
var pi_ := 0
var lib := {}
var motor := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var on := true
var vol := 0.8

func _ready() -> void:
	for f in ResourceLoader.list_directory("res://assets/sfx"): if f.ends_with(".wav"): lib[f.get_basename()] = load("res://assets/sfx/" + f)
	for i in 20: var a := AudioStreamPlayer.new(); add_child(a); flat.append(a)
	for i in 28: var a := AudioStreamPlayer3D.new(); a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; a.panning_strength = .9; add_child(a); placed.append(a)
	for e in [[motor, "motor"], [wind, "wind"]]: var w: AudioStreamWAV = lib[e[1]].duplicate(); w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_begin = 0; w.loop_end = int(w.get_length() * w.mix_rate); e[0].stream = w; e[0].volume_db = -80; add_child(e[0])
	volume(vol)
func volume(v: float) -> void: vol = v; AudioServer.set_bus_volume_linear(0, v if on else 0.0)
func toggle() -> void: on = not on; volume(vol)
func play(n: String, db := 0.0, pitch := 1.0) -> void: fi = (fi + 1) % flat.size(); var a := flat[fi]; a.stream = lib[n]; a.volume_db = db - 5; a.pitch_scale = pitch * (.97 + randf() * .06); a.play()
func at(n: String, p: Vector3, db := 0.0, reach := 200.0) -> void: pi_ = (pi_ + 1) % placed.size(); var a := placed[pi_]; a.stream = lib[n]; a.global_position = p; a.volume_db = db - 3; a.unit_size = reach * .07; a.max_distance = reach; a.pitch_scale = .95 + randf() * .1; a.play()
## v below 0: off
func ride(v: float) -> void:
	if v < 0: motor.stop(); return
	if not motor.playing: motor.play()
	motor.volume_db = -26 + v * .7; motor.pitch_scale = .8 + v * .11
func air(v: float) -> void:
	if v <= .001: wind.stop(); return
	if not wind.playing: wind.play()
	wind.volume_db = linear_to_db(v)
