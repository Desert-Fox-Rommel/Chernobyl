class_name WetGlints
extends Node
## Which lamps the wet street shows from afar: street lamps, lit windows, headlights and tail lamps.
##
## A lamp lights the ground for some twenty metres round it, and there the engine leaves it at that. On a wet
## road one sees it from ten times as far, as a long, broken streak towards the eye. The road's own shader
## works that streak out (world/shaders/wet_glints.gdshaderinc) for as many lamps as it has room for. This
## node picks them: those that are bright from where the camera stands, and that nothing stands before. One
## that is no longer among them goes out slowly, and nothing jumps.
##
## How strong: "Wet ground", reflections, in res://presets/night_look.tres.

const ROOM := 16                       # as many as the shader has places for
const MANY := {"low": 4, "medium": 8, "high": 12, "ultra": 14}
const SEEN := 140.0                    # metres
## Strengths: the light at one metre, as a share of the lamp's own energy where there is one.
const STREET := 4.5
const PANE := 5.0
const BEAM := 60.0
const TAIL := 5.0
const BRAKE := 16.0
const WHITE := Color(1.0, 0.87, 0.68)  # as StreetCar's beams
const RED := Color(1.0, 0.05, 0.03)


class Glint:
	var lamp: SpotLight3D              # one of these three it is
	var pane: WindowSpill.Opening
	var car: StreetCar
	var rear := false
	var at := Vector3.ZERO
	var out := Vector3.ZERO            # the way it shines; ZERO: all round
	var light := Vector3.ZERO          # linear, at one metre
	var reach := 0.0                   # how far the engine already has it shine in the wet
	var width := 0.3
	var score := 0.0
	var open := 1.0                    # how much of it nothing stands before
	var level := 0.0
	var wanted := 0.0


static var current: WetGlints

var glints: Array[Glint] = []

var _town: Node3D
var _paving: WetPaving
var _cars := {}                        # StreetCar -> true: those that are in the list
var _tick := 0.0
var _turn := 0
var _best: Array[Glint] = []
var _dark := true


static func attach(town: Node3D, paving: WetPaving, lamps: Array[SpotLight3D]) -> WetGlints:
	var w := WetGlints.new()
	w.name = "WetGlints"
	w.process_priority = 31                # after WindowSpill
	w._town = town
	w._paving = paving
	for l in lamps:
		var g := Glint.new()
		g.lamp = l
		w.glints.append(g)
	town.add_child(w)
	return w


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if _paving.soaked < 0.01 or camera == null:
		if not _dark:
			_dark = true
			_paving.shine(0, _nothing(), _nothing())
		return
	_dark = false
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.2
		_choose(camera)
	for g in _best:
		g.level = move_toward(g.level, g.wanted * g.open, delta * 3.0)
	_show(camera.global_position)


## A few of them at a time: does something stand before it?
func _physics_process(_delta: float) -> void:
	if _dark or _best.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for i in 4:
		_turn = (_turn + 1) % _best.size()
		_look_past(_best[_turn], camera.global_position)


func _nothing() -> PackedVector4Array:
	var a := PackedVector4Array()
	a.resize(ROOM)
	return a


## Where each is now, and how bright it is from here.
func _choose(camera: Camera3D) -> void:
	_join()
	var eye := camera.global_position
	var ahead := -camera.global_basis.z
	var in_reach: Array[Glint] = []
	for g in glints:
		_read(g)
		var to := g.at - eye
		var metres := to.length()
		g.score = 0.0
		if metres > SEEN or g.light == Vector3.ZERO:
			continue
		var side := _side(g, eye) * smoothstep(-0.55, 0.15, to.dot(ahead) / maxf(metres, 0.01))
		g.score = (g.light.x + g.light.y + g.light.z) * side / maxf(metres * metres, 16.0) * (1.0 - smoothstep(SEEN * 0.75, SEEN, metres))
		if g.score > 0.001:
			in_reach.append(g)
	in_reach.sort_custom(func(a: Glint, b: Glint) -> bool: return a.score > b.score)
	var most: int = MANY.get(_town.get_parent().get("quality"), 8)
	var cut := in_reach[most].score if in_reach.size() > most else 0.0
	for g in _best:
		g.wanted = 0.0
	var now: Array[Glint] = []
	for i in mini(in_reach.size(), most):
		# the last ones are half gone already when the next one takes their place
		in_reach[i].wanted = clampf((in_reach[i].score - cut) / (in_reach[i].score * 0.35), 0.0, 1.0)
		now.append(in_reach[i])
	for g in _best:
		if g.level > 0.0 and not g in now and now.size() < ROOM:
			now.append(g)
		elif not g in now:
			g.level = 0.0
	_best = now


## Windows and cars that have come since.
func _join() -> void:
	var spill := WindowSpill.current
	if spill and not has_meta("panes") and not spill.openings.is_empty():
		set_meta("panes", true)
		for o in spill.openings:
			var g := Glint.new()
			g.pane = o
			glints.append(g)
	var traffic := _town.get_node_or_null("StreetTraffic") as StreetTraffic
	if traffic == null:
		return
	for d in traffic.everyone:
		if not _cars.has(d.car):
			_cars[d.car] = true
			for rear: bool in [false, true]:
				var g := Glint.new()
				g.car = d.car
				g.rear = rear
				glints.append(g)


func _read(g: Glint) -> void:
	g.light = Vector3.ZERO
	if g.lamp:
		g.at = g.lamp.global_position
		if g.lamp.is_visible_in_tree():
			g.light = _linear(g.lamp.light_color) * (g.lamp.light_energy * g.lamp.light_specular * STREET * PI)
			g.reach = g.lamp.spot_range
	elif g.pane:
		var glow := WindowSpill.current._glow(g.pane) if WindowSpill.current else Color.BLACK
		g.at = g.pane.at
		g.out = g.pane.out
		g.width = sqrt(g.pane.area)
		g.light = Vector3(glow.r, glow.g, glow.b) * (g.pane.area * PANE)
	elif is_instance_valid(g.car):
		var c := g.car
		var way := c.global_basis.z
		g.at = c.global_position + way * (-c.back - 0.05 if g.rear else c.front + 0.05) + Vector3.UP * 0.66
		g.out = -way if g.rear else way
		g.width = 1.2 if g.rear else 0.9
		if c.is_visible_in_tree():
			if g.rear and (c.lamps_on or c.braking):
				g.light = _linear(RED) * ((BRAKE if c.braking else TAIL) * PI)
			elif not g.rear and c.lamps_on:
				g.light = _linear(WHITE) * (BEAM * PI)


static func _linear(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


## Seen from the side a window is narrow, and from behind it is not there.
func _side(g: Glint, eye: Vector3) -> float:
	return 1.0 if g.out == Vector3.ZERO else smoothstep(0.0, 0.5, (eye - g.at).normalized().dot(g.out))


## From where the street would show it: three lines side by side, so that a pole in the way does not put it out.
func _look_past(g: Glint, eye: Vector3) -> void:
	var map := WalkMap.walk_map()
	var ground := map.height(eye.x, eye.z) if map else NAN
	if is_nan(ground):
		ground = eye.y - 1.6
	var above := maxf(eye.y - ground, 0.3)
	var from := eye.lerp(g.at, clampf(above / (above + maxf(g.at.y - ground, 0.2)), 0.05, 0.9))
	from.y = ground + 0.35
	var to := g.at - from
	if to.length() < 2.0:
		g.open = 1.0
		return
	var aside := to.cross(Vector3.UP).normalized() * 0.45
	to = to.normalized() * (to.length() - 0.9)
	var space := _town.get_world_3d().direct_space_state
	var clear := 0
	for s: float in [-1.0, 0.0, 1.0]:
		var q := PhysicsRayQueryParameters3D.create(from + aside * s, from + aside * s + to, 1)
		if space.intersect_ray(q).is_empty():
			clear += 1
	g.open = clear / 3.0


func _show(eye: Vector3) -> void:
	var at := _nothing()
	var light := _nothing()
	var n := 0
	var strength := NightLook.current().reflections
	var by_day := _by_day()                # a street lamp's own energy knows
	for g in _best:
		if g.level < 0.004 or n == ROOM:
			continue
		if g.car and is_instance_valid(g.car):
			_read(g)                       # it drives
		var l := g.light * (g.level * _side(g, eye) * strength * (1.0 if g.lamp else by_day))
		at[n] = Vector4(g.at.x, g.at.y, g.at.z, g.width)
		light[n] = Vector4(l.x, l.y, l.z, g.reach)
		n += 1
	_paving.shine(n, at, light)


## A headlight on a rainy noon is a glimmer in the road, not a streak.
func _by_day() -> float:
	var presets := _town.get_parent().get_node_or_null("LightingPresets") as LightingPresets
	return presets.preset().lamps_show if presets else 1.0


## As if one had been standing here for a while (tests, pictures).
func settle() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _paving.soaked < 0.01:
		return
	_dark = false
	_choose(camera)
	for g in _best:
		_look_past(g, camera.global_position)
		g.level = g.wanted * g.open
	_show(camera.global_position)
