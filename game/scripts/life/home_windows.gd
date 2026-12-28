class_name HomeWindows
extends Node
## Whoever is at home shows in the windows (townsfolk.gd adds this).
##
## In the houses that are lived in a lamp burns where somebody is: it moves from
## the kitchen to a bedroom, a shadow crosses the curtain, a television flickers,
## and one after the other goes to bed. In the night somebody gets up now and
## then. A shot in the street wakes them: a light, somebody behind the curtain,
## and dark again. Whoever stands at a window steps back when a torch finds them.
## The rooms downstairs are real ones (homes/): their lamps go with the windows.
##
## The curtains are those house_fronts.gd has hung. Here they get a shader that
## lets the light through (window_life.gdshaderinc), and the dark card behind
## them becomes a room with depth.
##
## Nobody lives at number 13. Once in a while there is a light in it.

## `up`: the hours they are about when at home; `night`: lamps that burn till morning; `tv`: who falls asleep
## in front of it, and where.
const HOUSES := {
	"house_L3": {"lot": "L3", "who": ["beth", "peter", "emma"], "up": [[5.9, 9.2], [13.0, 23.2]], "first": 38.0,
		"night": [Vector3(16.70, 1.55, -0.23), Vector3(24.17, 4.38, -2.54)]},
	"house_L4": {"lot": "L4", "who": ["erin"], "up": [[6.9, 8.4], [17.0, 18.4]], "night": [Vector3(-7.05, 1.55, 25.03)]},      # in case Elian comes back
	"house_L11": {"lot": "L11", "who": ["walter", "danny", "gus"], "up": [[4.4, 8.2], [16.4, 23.1]], "tv": ["gus", Vector3(-20.83, 4.38, -36.48)]},
	"house_L12": {"lot": "L12", "who": ["frank", "hank"], "up": [[5.8, 10.0], [16.0, 24.0]]},
	"house_L13": {"lot": "L13", "who": ["ruth", "carol", "diane", "ray"], "up": [[6.0, 9.4], [15.2, 22.6]], "night": [Vector3(13.30, 1.55, -34.43)]},
	"house_L10": {"lot": "", "who": [], "up": []},
}
const EMPTY := "house_L10"
const KINDS := {"emma": 2.0}             # a child; who else is a woman or a man TownCast says
const MOST := 15                         # windows to a house; the sixteenth is every other one, dark
const SEEN := 80.0                       # metres: from further off nothing moves behind the curtains
const WALK := 0.75                       # metres a second, indoors
const BRIGHT := 3.0
const LAMPS := [Color(1.0, 0.66, 0.36), Color(1.0, 0.72, 0.44), Color(1.0, 0.60, 0.30)]
const TUBE := [Color(0.30, 0.44, 0.95), Color(0.52, 0.62, 0.90), Color(0.20, 0.30, 0.66), Color(0.75, 0.68, 0.62), Color(0.42, 0.60, 0.70)]
const CANDLE := Color(1.0, 0.56, 0.22)
const TALKING := "res://assets/life/audio/television_loop.ogg"      # an old film, through a wall


class Room:
	var windows: Array[int] = []
	var upstairs := true
	var key := ""                        # downstairs: the room of HomePlan behind the window
	var night := false                   # its lamp burns till morning
	var sleeper := ""                    # who nods off before the television in there
	var on := false
	var tv := false
	var told: Variant = null             # what the lamp of the real room was last told
	var taken := false                   # the player has switched it: it is theirs
	var level := 0.0
	var off_in := -1.0
	var bulb := 0.0
	var colour := Color.WHITE
	var flick := Color.BLACK             # the picture on the television, and the one it turns into
	var flick_to := Color.BLACK
	var next_picture := 0.0
	# whoever is seen in there
	var at_window := -1
	var kind := 0.0
	var path: Array = []                 # [across, how far in, seconds there], …
	var at := Vector2.ZERO
	var there := 0.0
	var waits := 0.0
	var pace := 1.0
	var looks_out := false
	var turned := 1.0                    # 0 facing the window .. 1 on their way past it
	var way := 1.0
	var stands := 0.0                    # how they are turned when they stop
	var arm := 1.0                       # 1 holds the curtain, 2 a cup or a telephone
	var arm_up := 0.0
	var arm_to := 0.0


class House:
	var node: MeshInstance3D
	var name := ""
	var lot := ""
	var who: Array = []
	var up: Array = []
	var middle := Vector3.ZERO
	var windows: Array[Dictionary] = []  # at, n, size, up, gap, room
	var rooms: Array[Room] = []
	var paints: Array[ShaderMaterial] = []
	var cards: MeshInstance3D            # the rooms downstairs, as long as the real ones are not there
	var sitters: Array = []              # [name, room, seconds left]
	var restless := 100.0
	var bedtime := false                 # it was that hour when last looked at
	var hush := 0.0                      # seconds nobody dares to show themselves
	var wake := -1.0
	var wake_at := Vector3.ZERO
	var far := 0.0
	var lamp := PackedVector4Array()
	var somebody := PackedVector4Array()
	var bearing := PackedVector4Array()
	var pane := PackedVector4Array()
	var aside := PackedVector4Array()
	var changed := true


static var current: HomeWindows

var folk: Townsfolk
var houses: Array[House] = []
var rng := RandomNumberGenerator.new()
var dark := 0.0                          # how much the lamps are needed, 0 by day .. 1
var hour := 3.0
var ghost := -1.0                        # seconds the light at number 13 has been walking

var _homes: TownHomes                    # the real rooms downstairs
var _presets: LightingPresets
var _facts := {}                         # house -> its line of HOUSES, until the rooms are known
var _talking: AudioStreamPlayer3D
var _set: Room                           # the television that is heard
var _tick := 0.0
var _ghost_in := 260.0
var _ghost_way := 1.0
var _torch := Vector3.INF
var _beam := Vector3.FORWARD


static func attach(to: Townsfolk) -> HomeWindows:
	var w := HomeWindows.new()
	w.name = "HomeWindows"
	w.folk = to
	to.add_child(w)
	return w


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	rng.randomize()
	for called: String in HOUSES:
		var node := folk.world.find_child(called, true, false) as MeshInstance3D
		if node and HouseFronts.fitted.has(called):
			houses.append(_move_in(node, HOUSES[called]))


## The clock and the rooms downstairs come after the town (main.gd): is everything there by now?
func awake() -> bool:
	if _facts.is_empty():
		return true
	var main := get_tree().current_scene
	_presets = main.get_node_or_null("LightingPresets")
	_homes = main.get_node_or_null("TownHomes")
	if _presets == null or _homes == null:
		return false
	for h in houses:
		_find_rooms(h, _facts[h].get("night", []))
		if _facts[h].has("tv"):
			for r in h.rooms:
				for i in r.windows:
					if (h.windows[i]["at"] as Vector3).distance_to(_facts[h]["tv"][1]) < 0.4:
						r.sleeper = _facts[h]["tv"][0]
						_put_a_set(h, r, h.windows[i])
	_facts.clear()
	settle()
	return true


func _put_a_set(h: House, r: Room, w: Dictionary) -> void:
	_set = r
	_talking = AudioStreamPlayer3D.new()
	_talking.stream = load(TALKING)
	(_talking.stream as AudioStreamOggVorbis).loop = true
	_talking.unit_size = 3.4
	_talking.max_distance = 26.0
	_talking.volume_db = -7.0
	if AudioServer.get_bus_index("FeelSFX") >= 0:
		_talking.bus = "FeelSFX"
	add_child(_talking)
	_talking.global_position = h.node.global_transform * ((w["at"] as Vector3) - (w["n"] as Vector3) * 0.6)


# --- Moving in -------------------------------------------------------------------------------

func _move_in(node: MeshInstance3D, facts: Dictionary) -> House:
	var h := House.new()
	h.node = node
	h.name = node.name
	h.lot = facts["lot"]
	h.who = facts["who"]
	h.up = facts["up"]
	h.restless = facts.get("first", rng.randf_range(60.0, 170.0))
	h.lamp.resize(MOST + 1)
	h.somebody.resize(MOST + 1)
	h.bearing.resize(MOST + 1)
	h.pane.resize(MOST + 1)
	h.aside.resize(MOST + 1)
	h.aside.fill(Vector4(1, 0, 0, 1.45))
	h.somebody.fill(Vector4(0, 1, 0, 0))
	h.bearing.fill(Vector4(1, 1, 1, 0))
	for w: Array in HouseFronts.fitted[h.name]:
		var q: Array = w[0]
		var upstairs := (q[0] as Vector3).y > 2.8
		if h.windows.size() < MOST and (upstairs or h.lot != ""):
			h.windows.append({"at": q[0], "right": q[1], "n": q[2], "size": q[3], "up": upstairs, "gap": 0.0, "room": -1})
	for w in h.windows:
		h.middle += w["at"] / h.windows.size()
	_dress(h)
	_facts[h] = facts
	return h


## Give the kit's curtains, nets, blinds and dark cards the shaders that know which window they hang in.
func _dress(h: House) -> void:
	var kit := h.node.get_node("WindowKit") as MeshInstance3D
	var mesh := ArrayMesh.new()
	var covered := []                                        # window -> 24 strips across it, hung or not
	for w in h.windows:
		var strips := PackedByteArray()
		strips.resize(24)
		covered.append(strips)
	var own := {}
	for s in kit.mesh.get_surface_count():
		var m := kit.mesh.surface_get_material(s)
		var arrays := kit.mesh.surface_get_arrays(s)
		var paint := _paint(h, m, own)
		if paint == null:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count() - 1, m)
			continue
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var where := PackedFloat32Array()
		where.resize(points.size() * 4)
		var i := -1
		for k in points.size():
			if i < 0 or not _belongs(h.windows[i], points[k]):
				i = -1
				for j in h.windows.size():
					if _belongs(h.windows[j], points[k]):
						i = j
						break
			if i < 0:
				where[k * 4 + 2] = MOST
				continue
			var w := h.windows[i]
			var from: Vector3 = points[k] - w["at"]
			where[k * 4] = from.dot(w["right"])
			where[k * 4 + 1] = from.y
			where[k * 4 + 2] = i
			where[k * 4 + 3] = absf(normals[k].dot(w["n"]))
		if m.resource_name.ends_with("curtain"):
			_cover(h, covered, where)
		arrays[Mesh.ARRAY_CUSTOM0] = where
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.surface_set_material(mesh.get_surface_count() - 1, paint)
	kit.mesh = mesh
	for i in h.windows.size():
		h.windows[i]["gap"] = _widest_gap(covered[i], (h.windows[i]["size"] as Vector2).x)
	_cards_downstairs(h, own)


static func _belongs(w: Dictionary, p: Vector3) -> bool:
	var from: Vector3 = p - w["at"]
	var size: Vector2 = w["size"]
	return absf(from.dot(w["n"])) < 0.3 and absf(from.dot(w["right"])) < size.x * 0.5 + 0.25 and absf(from.y) < size.y * 0.5 + 0.35


func _paint(h: House, m: Material, own: Dictionary) -> ShaderMaterial:
	var kind := ""
	match m.resource_name:
		"kit_curtain", "window_lit_curtain": kind = "cloth"
		"kit_blind": kind = "blind"
		"kit_nets": kind = "nets"
		"kit_room_dark", "window_lit_room": kind = "room"
		_: return null
	if own.has(kind):
		return own[kind]
	var paint := ShaderMaterial.new()
	paint.resource_name = "home_" + kind
	paint.shader = load("res://scripts/life/window_%s.gdshader" % ("cloth" if kind == "blind" else kind))
	if kind in ["cloth", "nets"]:
		paint.set_shader_parameter("cloth", (m as BaseMaterial3D).albedo_texture)
	if kind == "nets":
		paint.set_shader_parameter("weave", 4.0)
	if kind == "blind":
		for pair: Array in [["rough", 0.85], ["shine", 0.25], ["thin", Color(0.30, 0.28, 0.22)], ["lets_through", 0.8]]:
			paint.set_shader_parameter(pair[0], pair[1])
	own[kind] = paint
	h.paints.append(paint)
	return paint


## Which strips of a window have cloth before them at the height of a head.
func _cover(h: House, covered: Array, where: PackedFloat32Array) -> void:
	for t in range(0, where.size() - 11, 12):
		var i := int(where[t + 2] + 0.5)
		if i >= h.windows.size():
			continue
		var low := minf(where[t + 1], minf(where[t + 5], where[t + 9]))
		var high := maxf(where[t + 1], maxf(where[t + 5], where[t + 9]))
		if low > 0.12 or high < 0.12:
			continue
		var wide: float = (h.windows[i]["size"] as Vector2).x
		var a := int((minf(where[t], minf(where[t + 4], where[t + 8])) / wide + 0.5) * 24.0)
		var b := int((maxf(where[t], maxf(where[t + 4], where[t + 8])) / wide + 0.5) * 24.0)
		for k in range(clampi(a, 0, 23), clampi(b, 0, 23) + 1):
			covered[i][k] = 1


static func _widest_gap(strips: PackedByteArray, wide: float) -> float:
	var best := 0
	var middle := 11.5
	var from := 0
	for k in 25:
		if k == 24 or strips[k] == 1:
			if k - from > best:
				best = k - from
				middle = (from + k - 1) * 0.5
			from = k + 1
	return ((middle + 0.5) / 24.0 - 0.5) * wide


## The kit leaves the windows downstairs open for the real rooms. From further off a dark box stands in there:
## a card before it shows the lamp.
func _cards_downstairs(h: House, own: Dictionary) -> void:
	if h.lot == "":
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var any := false
	for i in h.windows.size():
		var w := h.windows[i]
		if w["up"]:
			continue
		any = true
		var half: Vector2 = (w["size"] as Vector2) * 0.5 + Vector2.ONE * (HouseFronts.F + 0.03)
		var back := HouseFronts.GLASS_TO_WALL - HouseFronts.REVEAL - 0.006 if h.name in HouseFronts.SASH else -0.075
		var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			var c: Vector2 = corners[k]
			st.set_custom(0, Color(c.x, c.y, i, 1.0))
			st.set_normal(w["n"])
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex((w["at"] as Vector3) + (w["right"] as Vector3) * c.x + Vector3.UP * c.y + (w["n"] as Vector3) * back)
	if not any:
		return
	if not own.has("room"):
		var paint := ShaderMaterial.new()
		paint.resource_name = "home_room"
		paint.shader = load("res://scripts/life/window_room.gdshader")
		own["room"] = paint
		h.paints.append(paint)
	h.cards = MeshInstance3D.new()
	h.cards.name = "RoomsFromAfar"
	h.cards.mesh = st.commit()
	h.cards.material_override = own["room"]
	h.cards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.cards.visible = false
	h.node.add_child(h.cards)


## Two windows round one corner belong to one room, and so do those of one room downstairs.
func _find_rooms(h: House, night: Array) -> void:
	var middles: Array[Vector3] = []
	for i in h.windows.size():
		var w := h.windows[i]
		var middle: Vector3 = w["at"] - w["n"] * 1.6
		var key := ""
		if not w["up"] and _homes.plans.has(h.lot):
			var plan := _homes.plans[h.lot]
			var local: Vector3 = plan.frame.inverse() * (h.node.global_transform * ((w["at"] as Vector3) - (w["n"] as Vector3) * 0.5))
			key = plan.room_at(Vector2(local.x, -local.z))
		var found := -1
		for k in h.rooms.size():
			var r := h.rooms[k]
			if r.upstairs == w["up"] and (r.key == key and key != "" if not w["up"] else middles[k].distance_to(middle) < 2.0):
				found = k
		if found < 0:
			found = h.rooms.size()
			var r := Room.new()
			r.upstairs = w["up"]
			r.key = key
			r.bulb = rng.randf_range(-0.45, 0.45)
			r.colour = LAMPS[rng.randi() % LAMPS.size()] * rng.randf_range(0.85, 1.15)
			h.rooms.append(r)
			middles.append(middle)
		h.rooms[found].windows.append(i)
		w["room"] = found
		for at: Vector3 in night:
			if at.distance_to(w["at"]) < 0.4:
				h.rooms[found].night = true
	for i in h.windows.size():
		var w := h.windows[i]
		h.pane[i] = Vector4(w["at"].x, w["at"].y, w["at"].z, 0.62 if w["up"] else 0.78)
		h.aside[i] = Vector4(w["right"].x, float(w["room"]) + hash(h.name) % 23, w["right"].z, 1.43 if w["up"] else 1.55)
	for m in h.paints:
		m.set_shader_parameter("pane", h.pane)
		m.set_shader_parameter("aside", h.aside)


# --- What goes on in there -------------------------------------------------------------------

func _process(delta: float) -> void:
	if not awake():
		return
	_tick -= delta
	var think := _tick <= 0.0
	if think:
		_look_round()
	for h in houses:
		if think:
			h.far = folk.eye.distance_to(h.middle)
			_think(h, 0.25)
		if h.name == EMPTY:
			_walk_about(h, delta)
		if h.far < SEEN or h.changed:
			_live(h, delta)
			_send(h)
	if think:
		_tick = 0.25
		if _talking:
			var heard := _set.tv and _set.on and folk.eye.distance_to(_talking.global_position) < 27.0
			if heard != _talking.playing:
				_talking.play(rng.randf_range(0.0, 60.0)) if heard else _talking.stop()


func _look_round() -> void:
	hour = _presets.time_hours
	dark = smoothstep(0.35, 0.80, _presets.preset().window_glow_scale)
	var main := get_tree().current_scene
	var player: Node3D = main.get("player") if "player" in main else null
	var lamp: SpotLight3D = player.get("flashlight") if player else null
	_torch = lamp.global_position if lamp and lamp.is_visible_in_tree() else Vector3.INF
	if lamp:
		_beam = -lamp.global_basis.z


## As if they had lived like this all evening.
func settle() -> void:
	_look_round()
	for h in houses:
		h.sitters.clear()
		h.wake = 0.0
		h.hush = 0.0
		for r in h.rooms:
			r.on = false
			r.tv = false
			r.next_picture = 0.0
			r.there = 0.0
			r.path.clear()
			r.at_window = -1
		_think(h, 0.0)
		for r in h.rooms:
			r.level = 1.0 if r.on else 0.0
		h.changed = true


func inside(h: House) -> Array:
	return h.who.filter(func(who: String) -> bool:
		var p := folk.person(who)
		return p == null or p.state == "home" or (not p.visible and p.stops.is_empty()))


func about(h: House) -> bool:
	return h.up.any(func(t: Array) -> bool: return hour >= t[0] and hour < t[1])


func _think(h: House, dt: float) -> void:
	h.hush = maxf(h.hush - dt, 0.0)
	_guard(h)
	if h.who.is_empty():
		return
	var home := inside(h)
	if dark < 0.05 or home.is_empty():
		h.sitters.clear()
		for r in h.rooms:
			_lamp(r, r.night and dark > 0.05)
			r.tv = false
	elif about(h):
		h.bedtime = false
		_evening(h, home, dt)
	else:
		_night(h, home, dt)
	if h.wake > 0.0:
		h.wake -= dt
		if h.wake <= 0.0 and dark > 0.05 and not home.is_empty():
			_look_what_it_was(h, home)
	_tell_the_real_ones(h)


func _evening(h: House, home: Array, dt: float) -> void:
	h.sitters = h.sitters.filter(func(s: Array) -> bool: return s[0] in home)
	for who: String in home.slice(0, 3):
		if not h.sitters.any(func(s: Array) -> bool: return s[0] == who):
			h.sitters.append([who, -1, 0.0, 0.0])
	for s: Array in h.sitters:
		s[2] -= dt
		if s[2] <= 0.0:
			s[1] = _next_room(h, s[1])
			s[2] = rng.randf_range(30.0, 95.0)
			s[3] = 0.0
			var r: Room = h.rooms[s[1]]
			r.tv = r.upstairs and not r.night and hour > 19.0 and rng.randf() < 0.45
		var in_there: Room = h.rooms[s[1]]
		s[3] -= dt
		if s[3] <= 0.0 and in_there.upstairs and in_there.path.is_empty() and h.hush <= 0.0:
			s[3] = rng.randf_range(9.0, 24.0)
			_visit(h, in_there, s[0], "pass" if in_there.tv or rng.randf() < 0.3 else ("look" if rng.randf() < 0.45 else "busy"))
	for i in h.rooms.size():
		var r := h.rooms[i]
		var used := r.night or not r.path.is_empty() or h.sitters.any(func(s: Array) -> bool: return s[1] == i)
		if used:
			_lamp(r, true)
			r.off_in = -1.0
		elif r.on:
			if r.off_in < 0.0:
				r.off_in = rng.randf_range(1.0, 6.0) if rng.randf() < 0.65 else rng.randf_range(20.0, 45.0)
			r.off_in -= dt
			if r.off_in <= 0.0:
				_lamp(r, false)
				r.tv = false


## To bed, one lamp after the other. They sleep; now and then somebody gets up.
func _night(h: House, home: Array, dt: float) -> void:
	h.sitters.clear()
	if not h.bedtime:
		h.bedtime = true
		for r in h.rooms:
			r.off_in = rng.randf_range(3.0, 50.0)
	h.restless -= dt
	var up := h.rooms.any(func(r: Room) -> bool: return not r.path.is_empty())
	if h.restless <= 0.0 and h.hush <= 0.0 and not up:
		h.restless = rng.randf_range(80.0, 220.0)
		var r := _room_to(h, folk.eye, 0.5)
		if r:
			_visit(h, r, home[rng.randi() % home.size()], "look" if rng.randf() < 0.55 else "busy")
			r.off_in = rng.randf_range(0.8, 2.6)
	for r in h.rooms:
		if r.sleeper in home:
			r.tv = true
			_lamp(r, true)
		elif r.night or not r.path.is_empty():
			_lamp(r, true)
		elif r.on:
			r.off_in -= dt
			if r.off_in <= 0.0:
				_lamp(r, false)
				r.tv = false
				for other in h.rooms:          # the way to the next switch: two never go out in the same moment
					other.off_in = maxf(other.off_in, 1.5)


func _lamp(r: Room, on: bool) -> void:
	r.on = on


func _next_room(h: House, last: int) -> int:
	var best := 0
	var most := -1.0
	for i in h.rooms.size():
		var r := h.rooms[i]
		var how := rng.randf() * (1.0 if r.upstairs else 1.25) * (0.35 if h.sitters.any(func(s: Array) -> bool: return s[1] == i) else 1.0)
		if r.upstairs:
			how *= 0.7 + 0.6 * _faces(h, r, folk.eye)
		if i != last and how > most:
			most = how
			best = i
	return best


## 0 none of its windows, 1 one of them looks straight at `at`.
func _faces(h: House, r: Room, at: Vector3) -> float:
	var most := 0.0
	for i in r.windows:
		var w := h.windows[i]
		most = maxf(most, (w["n"] as Vector3).dot((at - (w["at"] as Vector3)).normalized()))
	return most


## A room upstairs, rather one that looks at `at`. `dark`: not one whose lamp burns all night.
func _room_to(h: House, at: Vector3, by_chance: float, dark := false) -> Room:
	var best: Room = null
	var most := -2.0
	for r in h.rooms:
		if r.upstairs and r.sleeper == "" and not (dark and r.night):
			var how := _faces(h, r, at) + rng.randf() * by_chance
			if how > most:
				most = how
				best = r
	return best


## Somebody comes into a room upstairs: "pass" through, be "busy", or "look" out.
func _visit(h: House, r: Room, who: String, what: String, window := -1) -> void:
	r.at_window = window
	var most := -2.0
	for i in r.windows:
		var how: float = (h.windows[i]["n"] as Vector3).dot((folk.eye - (h.windows[i]["at"] as Vector3)).normalized())
		if window < 0 and how > most:
			most = how
			r.at_window = i
	var person := folk.person(who)
	r.kind = KINDS.get(who, 1.0 if person and person.spec.get("sex", "m") == "f" else 0.0)
	var from := 1.7 if rng.randf() < 0.5 else -1.7
	var gap: float = h.windows[r.at_window]["gap"]
	r.at = Vector2(from, 1.75)
	r.there = 0.0
	r.waits = 0.35
	r.pace = rng.randf_range(0.85, 1.15) * (1.35 if r.kind == 2.0 else 1.0)
	r.looks_out = what == "look"
	r.turned = 1.0
	r.stands = 0.0 if r.looks_out or rng.randf() < 0.5 else rng.randf_range(0.8, 1.0)
	r.arm = 1.0 if r.looks_out else 2.0
	r.arm_up = 0.0
	r.arm_to = 1.0 if rng.randf() < (0.6 if r.looks_out else 0.4) else 0.0
	match what:
		"pass":
			r.path = [[-from, rng.randf_range(1.2, 1.7), 0.0]]
		"busy":
			r.path = [[rng.randf_range(-0.35, 0.35), rng.randf_range(0.9, 1.5), rng.randf_range(2.5, 7.0)],
				[rng.randf_range(-0.45, 0.45), rng.randf_range(0.7, 1.3), rng.randf_range(2.0, 6.0)], [from if rng.randf() < 0.6 else -from, 1.75, 0.0]]
		"look":
			r.path = [[gap * 0.6, 1.0, rng.randf_range(0.3, 1.5)], [gap, 0.32, rng.randf_range(4.5, 10.0)], [from, 1.75, 0.0]]
	h.changed = true


# --- What they notice ------------------------------------------------------------------------

## Something loud at `at`: whoever sleeps within `reach` metres is awake now.
func woken(at: Vector3, reach := 75.0, how_many := 1.0) -> void:
	for h in houses:
		if not h.who.is_empty() and h.wake <= 0.0 and h.middle.distance_to(at) < reach and rng.randf() < how_many:
			h.wake = rng.randf_range(0.7, 2.8)
			h.wake_at = at


func _look_what_it_was(h: House, home: Array) -> void:
	var r := _room_to(h, h.wake_at, 0.15, true)
	if r == null or h.hush > 0.0 or not r.path.is_empty():
		return
	_visit(h, r, home[rng.randi() % home.size()], "look")
	r.pace = 1.7
	r.off_in = rng.randf_range(3.0, 9.0)
	_lamp(r, true)


## A torch on the window at which somebody stands.
func _guard(h: House) -> void:
	if _torch == Vector3.INF or h.far > 45.0:
		return
	for r in h.rooms:
		if r.looks_out and r.there > 0.5 and r.at.y < 0.8 and r.at_window >= 0:
			var to: Vector3 = h.windows[r.at_window]["at"] - _torch
			if to.length() < 34.0 and _beam.angle_to(to) < 0.17:
				_step_back(h, r)


func _step_back(h: House, r: Room) -> void:
	r.looks_out = false
	r.path = [[1.7 if r.at.x > 0.0 else -1.7, 1.8, 0.0]]
	r.waits = 0.12
	r.pace = 2.6
	r.off_in = 0.5
	h.hush = 50.0


# --- Lamps, shadows, pictures ----------------------------------------------------------------

func _live(h: House, delta: float) -> void:
	for r in h.rooms:
		var want := 1.0 if r.on else 0.0
		if r.level != want:
			r.level = move_toward(r.level, want, delta * (7.0 if want > 0.0 else 5.0))
			h.changed = true
		if r.tv and r.level > 0.0:
			r.next_picture -= delta
			if r.next_picture <= 0.0:                       # a cut, or something moves in the picture
				r.next_picture = rng.randf_range(0.08, 0.35) if rng.randf() < 0.4 else rng.randf_range(0.5, 2.8)
				r.flick_to = TUBE[rng.randi() % TUBE.size()] * rng.randf_range(0.5, 1.7)
			r.flick = r.flick.lerp(r.flick_to, 1.0 - exp(-22.0 * delta))
			h.changed = true
		if not r.path.is_empty():
			_step(r, delta)
			h.changed = true
		elif r.there > 0.0:
			r.there = 0.0
			h.changed = true


func _step(r: Room, delta: float) -> void:
	r.there = move_toward(r.there, 1.0, delta * 6.0)
	var stays := r.waits > 0.0 and absf(r.at.x) < 1.2
	var up := r.arm_to if stays and (r.arm == 2.0 or r.at.y < 0.5) else 0.0
	r.arm_up = move_toward(r.arm_up, up, delta * 1.8)
	r.turned = move_toward(r.turned, r.stands if stays else 1.0, delta * 2.6)
	if r.waits > 0.0:
		r.waits -= delta
		return
	var to := Vector2(r.path[0][0], r.path[0][1])
	if absf(to.x - r.at.x) > 0.05 and r.turned > 0.5:
		r.way = signf(to.x - r.at.x)
	r.at = r.at.move_toward(to, WALK * r.pace * delta * lerpf(0.35, 1.0, r.turned))
	if r.at.is_equal_approx(to):
		r.waits = r.path[0][2]
		r.path.pop_front()
		if r.path.is_empty():
			r.looks_out = false
			r.at_window = -1


func _send(h: House) -> void:
	if not h.changed:
		return
	h.changed = false
	var time := Time.get_ticks_msec() / 1000.0
	var any := false
	for i in h.windows.size():
		var r := h.rooms[h.windows[i]["room"]]
		if h.name != EMPTY:
			var c := (r.flick if r.tv else r.colour) * (r.level * r.level * dark * BRIGHT)
			h.lamp[i] = Vector4(c.r, c.g, c.b, r.bulb)
			h.pane[i].w = -0.30 if r.tv else (0.62 if h.windows[i]["up"] else 0.78)      # a television stands low
		any = any or h.lamp[i].x > 0.001
		h.somebody[i] = Vector4(r.at.x + 0.010 * sin(time * 1.3 + i) * (1.0 - r.turned), r.at.y, r.kind, r.there if r.at_window == i else 0.0)
		h.bearing[i] = Vector4(r.turned, r.way, r.arm, smoothstep(0.0, 1.0, r.arm_up))
	for m in h.paints:
		m.set_shader_parameter("lamp", h.lamp)
		m.set_shader_parameter("pane", h.pane)
		m.set_shader_parameter("somebody", h.somebody)
		m.set_shader_parameter("bearing", h.bearing)
	if h.cards:
		h.cards.visible = any and not _real_rooms(h)


func _real_rooms(h: House) -> bool:
	return _homes.active.has(h.lot)


## The lamps of the real rooms downstairs are on where the windows are lit, until the player has used the switch.
func _tell_the_real_ones(h: House) -> void:
	if h.cards and h.cards.visible and _real_rooms(h):
		h.cards.visible = false
	if not _homes.settings.has(h.lot):
		return
	var states: Dictionary = _homes.settings[h.lot]
	for r in h.rooms:
		if r.taken and h.far > 45.0:                  # they are among themselves again
			r.taken = false
			r.told = states.get(r.key)
		if r.key == "":
			continue
		if states.has(r.key) and (r.told == null or states[r.key] != r.told):
			r.taken = true
		if r.taken and states.has(r.key):
			if r.on != states[r.key]:
				r.on = states[r.key]
				h.changed = true
		else:
			states[r.key] = r.on
			r.told = r.on


# --- Number 13 -------------------------------------------------------------------------------

## A small light goes along the windows of a house in which nobody lives. It is gone when one comes near.
func _walk_about(h: House, delta: float) -> void:
	if ghost < 0.0:
		_ghost_in -= delta
		if _ghost_in > 0.0:
			return
		_ghost_in = 20.0
		if dark < 0.6 or not (hour > 22.0 or hour < 5.0) or h.far < 22.0 or h.far > 62.0 or folk.eye.z > 22.0:
			return
		ghost = 0.0
		_ghost_way = 1.0 if rng.randf() < 0.5 else -1.0
	ghost += delta
	var along := lerpf(-28.6, -17.8, clampf(ghost / 15.0, 0.0, 1.0))
	if _ghost_way < 0.0:
		along = -46.4 - along
	var flame := CANDLE * (0.62 + 0.16 * sin(ghost * 11.0) * sin(ghost * 3.7) + 0.1 * sin(ghost * 23.0))
	var burns := smoothstep(0.0, 0.8, ghost) * (1.0 - smoothstep(15.6, 15.9, ghost))
	if h.far < 17.0 or _torch != Vector3.INF and h.far < 40.0 and _beam.angle_to(h.middle - _torch) < 0.25:
		burns = 0.0
		ghost = 99.0
	for i in h.windows.size():
		var w := h.windows[i]
		h.lamp[i] = Vector4.ZERO
		if (w["n"] as Vector3).z < -0.9:                       # the front
			var off := (Vector3(along, 0, 0) - Vector3((w["at"] as Vector3).x, 0, 0)).dot(w["right"])
			var c := flame * burns * smoothstep(2.4, 1.0, absf(off)) * BRIGHT
			h.lamp[i] = Vector4(c.r, c.g, c.b, off)
	h.changed = true
	if ghost > 16.0:
		ghost = -1.0
		_ghost_in = rng.randf_range(280.0, 520.0)


# --- For tests and pictures ------------------------------------------------------------------

func house(called: String) -> House:
	for h in houses:
		if h.name == called:
			return h
	return null


## How many windows have light in them.
func lit(h: House) -> int:
	return h.windows.filter(func(w: Dictionary) -> bool: return h.rooms[w["room"]].on).size()
