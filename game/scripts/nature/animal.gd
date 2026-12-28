class_name Animal
extends Node3D
## One of the town's animals: a model from projects/09-nature with its own
## skeleton and clips. Wildlife puts them out.
##
## This is the body. It walks a way at the speed its legs were made for, keeps
## its feet on the ground and its back along the slope, turns its head and ears
## to what it minds, and its eyes throw the light of a torch back. Some can be
## asleep (`can_sleep_as`): then a scan of a real sleeper lies there and breathes.
## What it wants is in the scripts that extend it: Deer, Rabbit, Squirrel, Cat,
## StrayDog, PetDog, Owl. They answer `think`, about seven times a second.

const DIR := "res://assets/animals/"
const ONCE := ["bark", "shake", "beg", "stretch"]
const INSTEAD := {"down": "lie"}     # the first dog knows only one way of lying
## The light that comes back out of their eyes.
const EYESHINE := {"deer": Color(0.80, 1.0, 0.85), "dog": Color(0.60, 1.0, 0.80), "cat": Color(0.62, 1.0, 0.30), "rabbit": Color(1.0, 0.42, 0.30),
	"screech_owl": Color(1.0, 0.48, 0.16)}
const EYES := {"deer": Color(0.012, 0.009, 0.007), "dog": Color(0.05, 0.022, 0.010), "rabbit": Color(0.020, 0.012, 0.008), "screech_owl": Color(0.55, 0.36, 0.05)}

static var facts := {}
static var _coats := {}

var kind := ""
var family := ""                     # "dog" for every kind of dog, "cat" for every cat
var grown := 1.0                     # how big, beside the common one of its family
var wild: Wildlife
var map: WalkMap
var rng := RandomNumberGenerator.new()
var model: Node3D
var collar := Color(0.30, 0.035, 0.03)
var asleep := false
var skeleton: Skeleton3D
var clips: AnimationPlayer
var drawn := 60.0                    # metres: past this it is neither drawn nor moved (on High: see `seen`)
var long := 0.6                      # metres between its fore feet and its hind feet
var hooves := false                  # goes over what is low

var yaw := 0.0
var speed := 0.0
var legs := "walk"                   # the clip for being on the way
var pace := 1.0                      # metres a second it wants to make
var quick := 6.0                     # how fast it gets there
var nimble := 4.0                    # radians a second
var rest := "stand"                  # the clip for being still
var route := PackedVector3Array()
var leg := 0
var facing := INF                    # turn this way while still
var watch := Vector3.INF             # look at this
var head_free := 1.0                 # how far the clip lets it look about
var held := false                    # something else places it (a trunk, a branch)

var gap := INF                       # metres to the player
var _clip := ""
var _act := 0.0
var _think := 0.0
var _leap := -1.0
var _leap_long := 4.5
var _pitch := 0.0
var _look := 0.0
var _look_yaw := 0.0
var _look_pitch := 0.0
var _ears := [0.0, 0.0, 0.0, 0.0]    # left now, wanted; right now, wanted
var _ears_in := 1.0
var _wag := 0.0
var _wag_phase := 0.0
var _neck: Array = []                # [bone, share]
var _ear_bones: Array = []
var _tail: Array = []
var _ahead := Vector3.BACK
var _sleeper: MeshInstance3D
var _coats_on: Array[ShaderMaterial] = []      # of those that go under roofs
var _sky := 1.0
var _eye: StandardMaterial3D
var _shone := -1.0
var _against := 0.0                  # seconds of pushing against a car
var _voice: AudioStreamPlayer3D
var _off_screen := 0.0


func setup(which: String, manager: Wildlife, coat := "", tint := Color.WHITE) -> void:
	kind = which
	family = which.get_slice("_", 0) if which.begins_with("dog") or which.begins_with("cat") else which
	wild = manager
	map = manager.map
	name = which.to_pascal_case()
	rng.seed = hash(which + str(manager.get_child_count()))
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF           # moved every drawn frame
	add_to_group("animals")
	if facts.is_empty():
		facts = JSON.parse_string(FileAccess.get_file_as_string(DIR + "animals.json"))
	model = (load(DIR + which + ".glb") as PackedScene).instantiate()
	model.name = "Model"
	add_child(model)
	HouseLights.keep_clean(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	clips = model.find_children("*", "AnimationPlayer", true, false)[0]
	clips.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for c in clips.get_animation_list():
		clips.get_animation(c).loop_mode = Animation.LOOP_NONE if c in ONCE else Animation.LOOP_LINEAR
	if EYES.has(which):
		_eye = StandardMaterial3D.new()
		_eye.albedo_color = EYES[which]
		_eye.roughness = 0.18
		_eye.metallic_specular = 0.45
		_eye.emission_enabled = true
		_eye.emission = EYESHINE[which]
		_eye.emission_energy_multiplier = 0.0
	elif EYESHINE.has(family):
		_eye = StandardMaterial3D.new()                  # its eyes are in the picture
		_eye.albedo_texture = load(DIR + (coat if coat else which) + ".jpg")
		_eye.roughness = 0.24                            # any smoother and they are white with sky in the shade of a garage
		_eye.metallic_specular = 0.32
		_eye.emission_enabled = true
		_eye.emission = EYESHINE[family]
		_eye.emission_energy_multiplier = 0.0
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for s in mesh.mesh.get_surface_count():
			var part := String(mesh.mesh.surface_get_material(s).resource_name).get_slice(".", 0)
			var cloth := _eye if part == "eye" and _eye else (webbing(collar) if part == "collar" else fur(coat if coat else which, part, tint))
			if family in ["dog", "cat"] and cloth is ShaderMaterial and cloth not in _coats_on:
				_coats_on.append(cloth)
			mesh.set_surface_override_material(s, cloth)
		mesh.visibility_range_end = drawn
		mesh.visibility_range_end_margin = 3.0
		var box := mesh.mesh.get_aabb()
		mesh.custom_aabb = box.grow(box.get_longest_axis_size() * 0.35)
		if mesh.mesh.get_surface_count() > 1:
			TownShade.body(mesh, ["eye"])
	_find_bones()


## What collars and leashes are made of.
static func webbing(colour: Color) -> StandardMaterial3D:
	var key := "webbing " + colour.to_html()
	if not _coats.has(key):
		var m := StandardMaterial3D.new()
		m.resource_name = "webbing"
		m.albedo_color = colour
		m.roughness = 0.62
		m.metallic_specular = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_coats[key] = m
	return _coats[key]


## It can lie there asleep: `scan` is the sleeping body of a real one, on the ground, breathing.
func can_sleep_as(scan: String, tint := Color.WHITE, size := 1.0) -> void:
	var root: Node3D = (load(DIR + scan + ".glb") as PackedScene).instantiate()
	var from: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	_sleeper = MeshInstance3D.new()
	_sleeper.name = "Sleeper"
	_sleeper.layers = HouseLights.CLEAN_LAYER
	_sleeper.mesh = from.mesh
	_sleeper.transform = from.transform
	_sleeper.scale = Vector3.ONE * size
	var coat := fur(scan, "coat", tint) as ShaderMaterial
	coat.set_shader_parameter("breath", 0.0034 if family == "cat" else 0.0052)
	coat.set_shader_parameter("breaths", 0.36 if family == "cat" else 0.24)
	_coats_on.append(coat)
	_sleeper.material_override = coat
	_sleeper.visibility_range_end = drawn
	_sleeper.visibility_range_end_margin = 3.0
	_sleeper.visible = false
	root.free()
	add_child(_sleeper)


## Asleep or up. Nobody sees one turn into the other, if it can be helped: ask `unwatched` first.
func sleep(on: bool) -> void:
	if _sleeper == null or on == asleep:
		return
	asleep = on
	_sleeper.visible = on
	model.visible = not on
	if on:
		stop()
		speed = 0.0
		facing = INF
	else:
		_clip = ""


## Nobody would see it if it were gone in a moment.
func unwatched(least := 11.0) -> bool:
	return wild.eye.distance_to(position) > seen() or (not wild.in_view(position + Vector3.UP * 0.2) and wild.eye.distance_to(position) > least)


static func fur(picture: String, part := "coat", tint := Color.WHITE) -> Material:
	var key := "%s %s %s" % [picture, part, tint.to_html()]
	if not _coats.has(key):
		if part == "antler":
			var bone := StandardMaterial3D.new()
			bone.albedo_color = Color(0.36, 0.29, 0.21)
			bone.roughness = 0.6
			_coats[key] = bone
		else:
			var m := ShaderMaterial.new()
			m.resource_name = "fur_" + picture
			m.shader = load("res://scripts/nature/fur.gdshader")
			m.set_shader_parameter("coat", load(DIR + picture + ".jpg"))
			m.set_shader_parameter("tint", tint)
			_coats[key] = m
	return _coats[key]


static func forget() -> void:
	_coats.clear()
	facts.clear()


func _find_bones() -> void:
	for pair: Array in [["neck", 0.30], ["neck2", 0.30], ["head", 0.40]]:
		var b := skeleton.find_bone(pair[0])
		if b >= 0:
			_neck.append([b, pair[1]])
	if _neck.size() == 1:
		_neck[0][1] = 1.0
	if not _neck.is_empty():
		_ahead = skeleton.get_bone_global_rest(_neck[-1][0]).basis.inverse() * Vector3.BACK
	for n: String in ["ear_L", "ear_R"]:
		if skeleton.find_bone(n) >= 0:
			_ear_bones.append(skeleton.find_bone(n))
	for n: String in ["tail1", "tail2", "tail3", "tail4"]:
		if skeleton.find_bone(n) >= 0:
			_tail.append(skeleton.find_bone(n))


## Stand here, turned this way (radians, 0 = +z).
func put(at: Vector3, way := INF) -> void:
	position = at
	if way != INF:
		yaw = way
	facing = INF
	speed = 0.0
	stop()
	_place(0.0)


# --- For the minds ----------------------------------------------------------------

func think(_dt: float) -> void:
	pass


## The way there has ended.
func arrived() -> void:
	pass


## A car is in the way, and has been for a moment: it thinks of something else.
func held_up(_car: StreetCar) -> void:
	stop()


## Round the nearer end of a car that stands in its way, `room` metres clear of it, and on.
func go_round(car: StreetCar, room: float) -> bool:
	if car == null or not on_way():
		stop()
		return false
	var here := car.to_local(position)
	var there := car.to_local(route[leg])
	var nose := car.front + room
	var tail := -car.back - room
	var end := nose if absf(nose - here.z) + absf(nose - there.z) < absf(tail - here.z) + absf(tail - there.z) else tail
	var side := (car.half + room * 0.75) * (1.0 if here.x >= 0.0 else -1.0)
	var way := PackedVector3Array([position])
	for x: float in ([side, -side] if there.x * side < 0.0 else [side]):
		var p := car.to_global(Vector3(x, 0.0, end))
		way.append(Vector3(p.x, ground(p.x, p.z), p.z))
	way.append_array(route.slice(leg))
	return follow(way, legs, pace)


## Something loud: a shot, a horn. `at` is where.
func startle(_at: Vector3) -> void:
	pass


func go(to: Vector3, clip := "walk", metres_a_second := 0.0) -> bool:
	var way := map.path(position, to, hooves, false)
	if way.size() < 2:
		return false
	return follow(way, clip, metres_a_second)


func follow(way: PackedVector3Array, clip := "walk", metres_a_second := 0.0) -> bool:
	route = way
	leg = 1 if way.size() > 1 else 0
	legs = clip
	pace = metres_a_second if metres_a_second > 0.0 else float(facts[kind]["speeds"].get(clip, 1.0))
	facing = INF
	return true


func stop() -> void:
	route = PackedVector3Array()
	leg = 0


func on_way() -> bool:
	return leg < route.size()


## One movement, once; then on with what it was doing.
func act(clip: String, blend := 0.12) -> void:
	if not clips.has_animation(clip):
		return
	_clip = ""
	_play(clip, blend, 1.0)
	_act = clips.get_animation(clip).length


func acting() -> bool:
	return _act > 0.0


func way_to(at: Vector3) -> float:
	return atan2(at.x - position.x, at.z - position.z)


func cry(sound: String, db := 0.0, pitch := 1.0, unit := 7.0) -> void:
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.max_distance = 140.0
		_voice.attenuation_filter_cutoff_hz = 9000.0
		_voice.position.y = 0.3
		add_child(_voice)
		if AudioServer.get_bus_index("FeelSFX") >= 0:
			_voice.bus = "FeelSFX"
	_voice.unit_size = unit
	_voice.stream = load(DIR + "audio/" + sound + ".ogg")
	_voice.volume_db = db
	_voice.pitch_scale = pitch * rng.randf_range(0.96, 1.04)
	_voice.play()


func crying() -> bool:
	return _voice != null and _voice.playing


## A run of the kind that shakes someone off: the open place farthest from
## `from` among some within these distances.
func away_from(from: Vector3, least: float, most: float, tries := 14, in_sight := false) -> Vector3:
	var best := Vector3.INF
	var score := -INF
	for i in tries:
		var a := atan2(position.x - from.x, position.z - from.z) + rng.randf_range(-1.5, 1.5)
		var r := rng.randf_range(least, most)
		var x := position.x + sin(a) * r
		var z := position.z + cos(a) * r
		if not map.open(x, z) or map.kind(x, z) == WalkMap.BOARDS:
			continue
		var straight := map.clear(position, Vector3(x, 0, z), hooves)
		if in_sight and not straight:
			continue
		var s := Vector2(x - from.x, z - from.z).length() + (4.0 if straight else 0.0) + (2.0 if map.kind(x, z) == WalkMap.SOFT else 0.0)
		if s > score:
			score = s
			best = map.on_ground(x, z)
	return best


# --- Every frame --------------------------------------------------------------------

func _process(delta: float) -> void:
	var to_eye := wild.eye.distance_to(position)
	gap = Vector2(wild.guest.x - position.x, wild.guest.z - position.z).length() if wild.guest != Vector3.INF else INF
	_think -= delta
	if _think <= 0.0:
		var dt := 0.14 - _think
		_think = 0.14 if to_eye < 70.0 else 0.4
		think(dt)
		_under_roof(dt)
	if not visible:
		return
	if _act > 0.0:
		_act -= delta
	if not held:
		_move(delta)
	if to_eye > seen() + 4.0 or asleep:
		return
	_frame += 1
	_late += delta
	if _frame % PersonBody.steps(to_eye, to_eye < 5.0 or wild.in_view(position + Vector3(0, long * 0.5, 0))):      # from afar it moves in fewer steps
		return
	_animate(_late)
	_late = 0.0

var _frame := randi() % 6
var _late := 0.0


## Metres: how far off it is drawn on this graphics level.
func seen() -> float:
	return drawn * float(GraphicsQuality.value("distance"))


## What stands under a roof sees half of the sky.
func _under_roof(dt: float) -> void:
	if _coats_on.is_empty() or not visible:
		return
	var now := move_toward(_sky, 0.5 if map.covered(position.x, position.z) else 1.0, dt * 0.8)
	if now != _sky:
		_sky = now
		for m in _coats_on:
			m.set_shader_parameter("sky", _sky)


func _move(delta: float) -> void:
	var want := 0.0
	if on_way() and _act <= 0.0:
		var to := route[leg] - position
		to.y = 0.0
		var left := to.length()
		var last := leg == route.size() - 1
		if left < maxf(0.10, speed * delta * 1.5) or (not last and left < maxf(long * 0.7, speed * 0.16)):
			leg += 1
			if not on_way():
				stop()
				arrived()
		else:
			var off := angle_difference(yaw, atan2(to.x, to.z))
			var turn := nimble * (1.0 + speed * 0.25)
			yaw += clampf(off, -turn * delta, turn * delta)
			want = pace * clampf(1.35 - absf(off) * 1.1, 0.12, 1.0)
			if last:
				want = minf(want, maxf(left * 3.0, 0.25))
	elif facing != INF and _act <= 0.0:
		var off := angle_difference(yaw, facing)
		if absf(off) < 0.04:
			facing = INF
		else:
			yaw += clampf(off, -nimble * 0.5 * delta, nimble * 0.5 * delta)
	speed = move_toward(speed, want, quick * (1.0 if want > speed else 1.6) * delta)
	if speed > 0.01:
		position += Vector3(sin(yaw), 0.0, cos(yaw)) * speed * delta
		if wild.traffic and _leap < 0.0:                   # along a car, not through it; and not for long
			var beside := wild.traffic.beside(position, 0.1)
			_against = _against + delta if beside != position else 0.0
			position = beside
			if _against > 0.6:
				_against = 0.0
				held_up(wild.traffic.car_at(position, 0.2))
	_place(delta)


func _place(delta: float) -> void:
	var y := ground(position.x, position.z)
	var ahead := Vector3(sin(yaw), 0.0, cos(yaw)) * long * 0.5
	var fore := ground(position.x + ahead.x, position.z + ahead.z)
	var hind := ground(position.x - ahead.x, position.z - ahead.z)
	var slope := clampf(-atan2(fore - hind, long), -0.6, 0.6)
	if hooves:
		y = _over(y, delta)
	position.y = y if delta <= 0.0 or _leap >= 0.0 else lerpf(position.y, (fore + hind + 2.0 * y) * 0.25, 1.0 - exp(-14.0 * delta))
	_pitch = slope if delta <= 0.0 else lerpf(_pitch, slope, 1.0 - exp(-9.0 * delta))
	basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _pitch)


func ground(x: float, z: float) -> float:
	var y := map.height(x, z)
	return y if not is_nan(y) and x < WalkMap.X0 + WalkMap.WIDE * WalkMap.STEP - 0.6 else wild.outside(x, z)


## A fence in the way of something running: over it in one bound.
func _over(y: float, delta: float) -> float:
	if _leap < 0.0:
		var ahead := Vector3(sin(yaw), 0.0, cos(yaw))
		var reach := clampf(speed * 0.30, 0.8, 2.2)
		if speed > 1.5 and map.kind(position.x + ahead.x * reach, position.z + ahead.z * reach) == WalkMap.FENCE:
			_leap = 0.0
			_leap_long = reach * 2.0 + 0.8
		return y
	_leap += speed * delta / _leap_long
	if _leap >= 1.0:
		_leap = -1.0
		return y
	return y + sin(PI * _leap) * 1.05


# --- Clips, head, ears, eyes ------------------------------------------------------------

func _play(clip: String, blend: float, rate: float) -> void:
	if clip != _clip:
		_clip = clip
		clips.play(clip if clips.has_animation(clip) else INSTEAD.get(clip, facts[kind]["clips"][0]), blend)
	clips.speed_scale = rate


func _animate(delta: float) -> void:
	if _act <= 0.0:
		if speed > 0.06:
			_play(legs, 0.22, clampf(speed / float(facts[kind]["speeds"].get(legs, 1.0)), 0.55, 1.7))
		elif facing != INF and not held and facts[kind]["speeds"].has("walk"):
			_play("walk", 0.25, 0.75)                     # stepping round on the spot
		else:
			_play(rest, 0.45, 1.0)
	clips.advance(delta)
	_turn_head(delta)
	_flick(delta)
	_swing(delta)
	_shine()


func _turn_head(delta: float) -> void:
	if _neck.is_empty():
		return
	var head: int = _neck[-1][0]
	var pose := skeleton.get_bone_global_pose(head)
	var now := pose.basis.orthonormalized() * _ahead
	var want := 0.0
	var yaw_to := 0.0
	var pitch_to := 0.0
	if watch != Vector3.INF and head_free > 0.0:
		var to := skeleton.global_transform.affine_inverse() * watch - pose.origin
		yaw_to = atan2(to.x, to.z)
		pitch_to = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.8, 0.7)
		want = head_free * clampf((far_round() - absf(yaw_to)) * 3.0 + 1.0, 0.0, 1.0)
		yaw_to = clampf(yaw_to, -far_round(), far_round())
	_look = move_toward(_look, want, delta * 2.6)
	var ease_in := 1.0 - exp(-7.0 * delta)
	if want > 0.0:
		_look_yaw += angle_difference(_look_yaw, yaw_to) * ease_in
		_look_pitch = lerpf(_look_pitch, pitch_to, ease_in)
	if _look < 0.01:
		return
	var turn := angle_difference(atan2(now.x, now.z), _look_yaw) * _look
	var tilt := (_look_pitch - atan2(now.y, Vector2(now.x, now.z).length())) * _look
	for pair: Array in _neck:
		var b: int = pair[0]
		var side := Basis(Vector3.UP, atan2(now.x, now.z)) * Vector3.RIGHT
		_turn_bone(b, Basis(Vector3.UP, turn * float(pair[1])) * Basis(side, -tilt * float(pair[1])))


## Turn a bone on top of what the clip gave it. Only its rotation is written: the
## clips have no scale to put back, and set_bone_global_pose() lets a little creep in each frame.
func _turn_bone(b: int, by: Basis) -> void:
	var up := skeleton.get_bone_parent(b)
	var under := skeleton.get_bone_global_pose(up).basis.orthonormalized() if up >= 0 else Basis.IDENTITY
	skeleton.set_bone_pose_rotation(b, (under.transposed() * by * under * Basis(skeleton.get_bone_pose_rotation(b))).get_rotation_quaternion())


## How far round it can look, radians.
func far_round() -> float:
	return 1.35


func _flick(delta: float) -> void:
	if _ear_bones.size() < 2:
		return
	_ears_in -= delta
	if _ears_in <= 0.0:
		_ears_in = rng.randf_range(0.25, 2.2)
		if watch != Vector3.INF and rng.randf() < 0.7:
			_ears[1] = 0.0
			_ears[3] = 0.0
		else:
			var which := 1 if rng.randf() < 0.5 else 3
			_ears[which] = rng.randf_range(-0.7, 0.5)
	for i in 2:
		_ears[i * 2] = lerpf(_ears[i * 2], _ears[i * 2 + 1], 1.0 - exp(-16.0 * delta))
		var b: int = _ear_bones[i]
		var up := skeleton.get_bone_global_pose(_neck[-1][0]).basis.orthonormalized() * (skeleton.get_bone_global_rest(_neck[-1][0]).basis.inverse() * Vector3.UP)
		_turn_bone(b, Basis(up.normalized(), _ears[i * 2] * (1.0 if i == 0 else -1.0)))


## `amount` 0..1: a tail that wags.
func wag(amount: float) -> void:
	_wag = amount


func _swing(delta: float) -> void:
	if _wag <= 0.0 or _tail.is_empty():
		return
	_wag_phase += delta * lerpf(11.0, 24.0, _wag)
	for i in _tail.size():
		_turn_bone(_tail[i], Basis(Vector3.UP, sin(_wag_phase - i * 0.7) * (0.25 + 0.28 * _wag)))


## Where its breath comes out, `out` metres from the head's joint, and which way.
func muzzle(out: float) -> Array[Vector3]:
	if _neck.is_empty():
		return [global_position, Vector3.UP]
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(_neck[-1][0])
	var ahead := (skeleton.global_basis * (skeleton.get_bone_global_pose(_neck[-1][0]).basis.orthonormalized() * _ahead)).normalized()
	return [head.origin + ahead * out, ahead]


func _shine() -> void:
	if _eye == null:
		return
	var glow := 0.0
	if wild.torch != Vector3.INF:
		var head := skeleton.global_transform * skeleton.get_bone_global_pose(_neck[-1][0])
		var to := head.origin - wild.torch
		var d := to.length()
		if d < 32.0 and d > 0.5:
			var look := (skeleton.global_basis * (skeleton.get_bone_global_pose(_neck[-1][0]).basis.orthonormalized() * _ahead)).normalized()
			glow = smoothstep(0.90, 0.975, wild.beam.dot(to / d)) * smoothstep(0.30, 0.80, look.dot(-to / d)) * clampf(1.4 - d / 32.0, 0.0, 1.0)
	if absf(glow - _shone) > 0.01:
		_shone = glow
		_eye.emission_energy_multiplier = glow * 5.0
