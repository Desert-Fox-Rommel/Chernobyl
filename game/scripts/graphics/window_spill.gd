class_name WindowSpill
extends Node3D
## The light that falls out of the lit windows: on the porch, the steps, the lawn, a fence that stands near.
##
## The windows know who is at home and what burns in there (life/home_windows.gd), but they only glow. Here a
## handful of lamps stand behind the glass of the nearest lit ones and shine out and down, in the colour of the
## room, and go with it: on, off, and restless before a television. A lamp that is wanted at another window goes
## dark first and comes up there, so nothing jumps. The player's own house takes part with the lamps that burn in
## its rooms, and from outside its curtains and blinds let their light through. The lanterns beside the neighbours'
## front doors are in it as well: they light the door, the deck, the rail and the steps.
##
## On the highest graphics levels ("window_shadows") the nearest of them throw shadows: rails, pickets, bushes and
## whoever goes by lie long over the lawn. They stand before the glass then, for the neighbours' walls have no hole
## where a window is.
##
## How strong, how far and how many: res://presets/night_look.tres.

const SEEN := 62.0                  # metres: from further off nobody misses it
const FADES := 18.0                 # the last metres of that
const BEHIND := 0.42                # how far behind the glass a lamp stands: so the wall round it stays dark
const BEFORE := 0.06                # in the player's own house it stands before the glass: his rooms are real, and it lit curtains and blinds from inside
const CLEAR := 0.17                 # and so far before it, clear of frame and sill, where it throws shadows
const DOWN := 0.42                  # how much it looks down, against one metre out
const UPSTAIRS := 9.0               # an upper window has to be so much nearer to be worth a lamp
const LANTERNS := {"lit_window_L3_1": Vector3.BACK, "lit_window_L13_1": Vector3.BACK}        # the town's lamp by a door, and the way out
const DOOR := 5.0                   # a door may be so much further off
const CLOTH := 1.7                  # so much of a room's light comes through a curtain


class Opening:
	var at := Vector3.ZERO          # the middle of the glass
	var out := Vector3.FORWARD
	var area := 1.0
	var up := false
	var door: Light3D               # a lantern beside a front door: the town's own small light in it
	var room: HomeWindows.Room      # a neighbour's, or none
	var lamps: Array[Light3D] = []  # the player's own: what burns behind it
	var glow := Color.BLACK         # linear, now
	var taken := false


class Lamp:
	var light: SpotLight3D
	var there: Opening              # where it stands
	var level := 0.0                # 0 dark .. 1


static var current: WindowSpill

var openings: Array[Opening] = []
var cloth: Array = []               # [material, the opening it hangs in] of each curtain and blind of the player's house

var _town: Node3D
var _lamps: Array[Lamp] = []
var _tick := 0.0
var _ready_to_go := false
var _level := -1


static func attach(town: Node3D) -> WindowSpill:
	var w := WindowSpill.new()
	w.name = "WindowSpill"
	w._town = town
	w.process_priority = 30             # after the windows, the presets and the flicker
	town.add_child(w)
	return w


func _enter_tree() -> void:
	current = self
	add_to_group("night_look")


func _exit_tree() -> void:
	if current == self:
		current = null


## The rooms are known a little after the town is there.
func _find() -> bool:
	var windows := HomeWindows.current
	var main := _town.get_parent()
	if main.get_node_or_null("LightingPresets") == null or (windows and not windows.awake()):
		return false
	if windows:
		for h in windows.houses:
			if h.name == HomeWindows.EMPTY:
				continue
			for w in h.windows:
				var frame := h.node.global_transform
				var size: Vector2 = w["size"]
				_open(frame * (w["at"] as Vector3), frame.basis * (w["n"] as Vector3), size.x * size.y, w["up"], h.rooms[w["room"]], [])
	_own_house(main)
	for called: String in LANTERNS:
		var lantern := _town.find_child(called, true, false) as Light3D
		if lantern:
			var o := Opening.new()
			o.at = lantern.global_position
			o.out = LANTERNS[called]
			o.area = 0.25               # as the wet street shows it (wet_glints.gd)
			o.door = lantern
			openings.append(o)
	return true


func _own_house(main: Node) -> void:
	var daylight := main.get_node_or_null("HouseDaylight") as HouseDaylight
	if daylight == null:
		return
	for spot in daylight.windows:
		if spot.get_parent() != main:
			continue                    # a neighbour's: his windows are in the list already
		var inward := (-spot.global_basis.z).slide(Vector3.UP).normalized()
		var at := spot.global_position - inward * HouseDaylight.WINDOW_INSET
		var burning: Array[Light3D] = []
		for key: String in GraphicsExtras.ROOMS:
			var room := AABB(GraphicsExtras.ROOMS[key][0] - GraphicsExtras.ROOMS[key][1] * 0.5, GraphicsExtras.ROOMS[key][1]).grow(0.06)
			if room.has_point(at + inward * 0.6):
				for l: Light3D in main.get("_lamp_lights"):
					if room.has_point(l.global_position):
						burning.append(l)
		if not burning.is_empty():
			_open(at, -inward, daylight._area[spot], at.y > 2.8, null, burning)
	var house := _town.get_node_or_null("House")
	if house == null:
		return
	for piece: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if not (String(piece.name).begins_with("curtain_") or String(piece.name).begins_with("blind_")) or piece.mesh == null:
			continue
		var middle := piece.global_transform * piece.get_aabb().get_center()
		var there: Opening
		for o in openings:
			if o.room == null and not o.lamps.is_empty() and o.at.distance_to(middle) < 1.9 \
					and (there == null or o.at.distance_to(middle) < there.at.distance_to(middle)):
				there = o
		if there == null:
			continue
		for s in piece.mesh.get_surface_count():
			var m := piece.get_active_material(s) as BaseMaterial3D
			if m and not m.emission_enabled:
				m = m.duplicate()
				m.emission_texture = m.albedo_texture
				m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				m.emission_enabled = true
				m.emission_energy_multiplier = 0.0
				piece.set_surface_override_material(s, m)
				cloth.append([m, there])


## Two sashes side by side are one opening.
func _open(at: Vector3, out: Vector3, area: float, up: bool, room: HomeWindows.Room, burning: Array[Light3D]) -> void:
	for o in openings:
		if o.room == room and o.lamps == burning and o.out.dot(out) > 0.9 and o.at.distance_to(at) < 1.8:
			o.at = (o.at * o.area + at * area) / (o.area + area)
			o.area += area
			return
	var o := Opening.new()
	o.at = at
	o.out = out.normalized()
	o.area = area
	o.up = up
	o.room = room
	o.lamps = burning
	openings.append(o)


func night_look_changed() -> void:
	for l in _lamps:
		_shape(l.light, l.there and l.there.door)


func _shape(light: SpotLight3D, door := false) -> void:
	var look := NightLook.current()
	light.spot_range = look.porch_reach if door else look.window_reach
	light.spot_attenuation = 1.15
	light.spot_angle = 82.0 if door else 68.0
	light.spot_angle_attenuation = 1.6 if door else 0.9
	light.light_specular = 0.6
	light.light_volumetric_fog_energy = 0.4
	light.light_size = 0.12                     # a room's light is no point: a shadow gets soft a few steps on
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.0
	light.light_bake_mode = Light3D.BAKE_DISABLED
	light.light_cull_mask &= ~HouseLights.RESIDENCES


## Where a lamp stands for its window or its door, and where it looks.
func _put(light: SpotLight3D, o: Opening) -> void:
	if o.door:
		light.look_at_from_position(o.at, o.at + o.out * 0.6 + Vector3.DOWN, Vector3.UP)
	else:
		var before := CLEAR if int(GraphicsQuality.value("window_shadows")) > 0 else (BEFORE if o.room == null else -BEHIND)
		var from := o.at + o.out * before
		light.look_at_from_position(from, from + o.out + Vector3.DOWN * DOWN, Vector3.UP)
	_shape(light, o.door != null)


## The nearest throw shadows.
func _shadows(eye: Vector3) -> void:
	var many: int = GraphicsQuality.value("window_shadows")
	var standing := _lamps.filter(func(l: Lamp) -> bool: return l.there != null)
	standing.sort_custom(func(a: Lamp, b: Lamp) -> bool: return a.there.at.distance_squared_to(eye) < b.there.at.distance_squared_to(eye))
	for i in standing.size():
		(standing[i] as Lamp).light.shadow_enabled = i < many


func _process(delta: float) -> void:
	if not _ready_to_go:
		_ready_to_go = _find()
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		look_round()
	for l in _lamps:
		_live(l, delta)


## What comes out of a window now. Linear.
func _glow(o: Opening) -> Color:
	if o.door:
		var burns := float(o.door.get_meta("preset_scale", 1.0)) * (HomeWindows.current.dark if HomeWindows.current else 1.0)
		return NightLook.current().on_film(NightLook.current().porch_kelvin).srgb_to_linear() * burns
	if o.room:
		var c := o.room.flick * 0.55 if o.room.tv else o.room.colour
		return c.srgb_to_linear() * (o.room.level * o.room.level * HomeWindows.current.dark)
	var sum := Color(0, 0, 0)
	for l in o.lamps:
		if is_instance_valid(l) and l.visible:
			sum += l.light_color.srgb_to_linear() * l.light_energy
	var most := maxf(sum.r, 0.001)
	return sum * (minf(most, 0.9) / most)


## Which windows are worth a lamp.
func look_round() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var wanted: Array[Opening] = []
	var far := {}
	for o in openings:
		o.taken = false
		o.glow = _glow(o)
		var metres := o.at.distance_to(eye)
		if o.glow.r + o.glow.b > 0.02 and metres < SEEN:
			var behind := maxf((o.at - eye).dot(o.out), 0.0)        # the house stands between, or the eye is in the room
			far[o] = metres + behind * 2.0 + (UPSTAIRS if o.up else 0.0) - (DOOR if o.door else 0.0) - (4.0 if _stands_at(o) else 0.0)
			wanted.append(o)
	for row: Array in cloth:
		var o: Opening = row[1]
		var m: BaseMaterial3D = row[0]
		var most := maxf(maxf(o.glow.r, o.glow.g), maxf(o.glow.b, 0.0001))
		m.emission = (Color(o.glow.r / most, o.glow.g / most, o.glow.b / most) * m.albedo_color.srgb_to_linear()).linear_to_srgb()
		# from inside it is cloth in a lit room, as everything else in there
		m.emission_energy_multiplier = CLOTH * most if most > 0.002 and (eye - o.at).dot(o.out) > 0.0 else 0.0
	wanted.sort_custom(func(a: Opening, b: Opening) -> bool: return far[a] < far[b])
	var many: int = GraphicsQuality.value("window_lights")
	wanted.resize(mini(wanted.size(), many))
	if _level != GraphicsQuality.revision:
		_level = GraphicsQuality.revision
		for l in _lamps:
			if l.there:
				_put(l.light, l.there)
	while _lamps.size() < wanted.size():
		var l := Lamp.new()
		l.light = SpotLight3D.new()
		l.light.name = "spill_%d" % _lamps.size()
		l.light.visible = false
		_shape(l.light)
		add_child(l.light)
		_lamps.append(l)
	for l in _lamps:
		if l.there and l.there in wanted:
			l.there.taken = true
	for l in _lamps:
		if l.there and not l.there.taken and l.level > 0.0:
			continue                        # it is still going dark where it was
		if l.there and l.there.taken:
			continue
		l.there = null
		for o in wanted:
			if not o.taken:
				o.taken = true
				l.there = o
				_put(l.light, o)
				break
	_shadows(eye)


func _stands_at(o: Opening) -> bool:
	return _lamps.any(func(l: Lamp) -> bool: return l.there == o)


func _live(l: Lamp, delta: float) -> void:
	if l.there == null:
		l.light.visible = false
		return
	l.level = move_toward(l.level, 1.0 if l.there.taken else 0.0, delta * 2.5)
	var glow := _glow(l.there)
	var most := maxf(maxf(glow.r, glow.g), maxf(glow.b, 0.0001))
	var camera := get_viewport().get_camera_3d()
	var near := 1.0
	if camera:
		near = 1.0 - smoothstep(SEEN - FADES, SEEN, l.there.at.distance_to(camera.global_position))
	var look := NightLook.current()
	var strong := look.porch_energy * 1.3 if l.there.door else look.window_energy * clampf(l.there.area / 1.5, 0.45, 1.7)
	l.light.light_energy = strong * most * l.level * near
	l.light.light_color = Color(glow.r / most, glow.g / most, glow.b / most).linear_to_srgb()
	l.light.visible = l.light.light_energy > 0.004


## As if it had been so all evening (tests, pictures).
func settle() -> void:
	if not _ready_to_go:
		_ready_to_go = _find()
	for round in 2:
		look_round()
		for l in _lamps:
			_live(l, 10.0)
