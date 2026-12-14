extends Node3D
## Base class of every scene. A scene is a pure function of its local time t.

const U := preload("res://util.gd")

var cam: Camera3D
var env: Environment
var params: Dictionary = {}
var dur: float = 5.0
var rng := RandomNumberGenerator.new()
var sky: Node3D = null


func setup(c: Camera3D, e: Environment, p: Dictionary, d: float, s: int) -> void:
	cam = c
	env = e
	params = p
	dur = maxf(d, 0.1)
	rng.seed = s
	build()
	update(0.0)


func build() -> void:
	pass


func update(_t: float) -> void:
	pass


func pf(key: String, d: float) -> float:
	return float(params.get(key, d))


## Linear sweep over the scene; params[key] = [from, to] overrides defaults.
func sweep(key: String, d0: float, d1: float, t: float) -> float:
	var a := d0
	var b := d1
	var pair = params.get(key, null)
	if pair is Array and pair.size() >= 2:
		a = float(pair[0])
		b = float(pair[1])
	elif pair != null and (pair is float or pair is int):
		a = float(pair)
		b = a
	var k := clampf(t / dur, 0.0, 1.0)
	return lerpf(a, b, k)


func add_sky(count: int = 2200, size_px: float = 6.0) -> void:
	sky = U.star_sky(count, 800.0, rng.randi(), size_px)
	add_child(sky)


func follow() -> void:
	if sky != null:
		sky.global_position = cam.global_position


func orbit(center: Vector3, r: float, az_deg: float, el_deg: float, roll_deg: float = 0.0) -> void:
	var az := deg_to_rad(az_deg)
	var el := deg_to_rad(el_deg)
	var pos := center + Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az)) * r
	cam.look_at_from_position(pos, center, Vector3.UP)
	if roll_deg != 0.0:
		cam.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(roll_deg))


func palette(default_cols: Array) -> Array:
	var out: Array = []
	var src = params.get("palette", null)
	if src is Array and src.size() > 0:
		for c in src:
			out.append(Color(float(c[0]), float(c[1]), float(c[2])))
	else:
		out = default_cols
	return out
