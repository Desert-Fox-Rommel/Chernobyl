class_name ViewDistance
extends Node
## How far off things are drawn, on every level: the rows under "view" in graphics_quality.gd.
##
## Whoever builds something gives it the distance that suits High (visibility_range_end), and lamps where their light ends
## (distance_fade_begin). Here all of that is made longer or shorter for the level that is on, also for what comes later:
## a neighbour's rooms, a car, somebody with a torch. On the lower levels what was given no distance gets one by its size,
## so that a cup across the street is not drawn at all.
##
## The engine measures to the middle of a thing. A long fence is still beside the camera when its middle is far off, so
## only what lies beyond half its width is made longer or shorter.

## Where a thing gets its distance from: a row of the table, in metres, in place of the one it was made with.
const ROW := &"seen_row"
## Its own script sets its distance, by the level.
const OWN := &"seen_own"
## It is a part of something, so many metres long: a wheel is seen as far as its car.
const WHOLE := &"seen_whole"
## What it was made with: the distance, how it throws shadows.
const MADE := &"seen_made"
const THREW := &"threw"

const WIDEST := 230.0                # metres: what would get more than this by its size is drawn at any distance
const BRIGHT := 3.0                  # a small thing that glows at night is seen from so many times as far

static var current: ViewDistance

var stats := Vector3i.ZERO           # things with a distance, those that got it by their size, those that lost their shadow

var _root: Node
var _seen := -1
var _new: Array[Node] = []


## From now on everything under `root` is looked after.
static func attach(root: Node) -> ViewDistance:
	var v := ViewDistance.new()
	v.name = "ViewDistance"
	v._root = root
	v.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(v)
	return v


## `thing` is drawn as far as this row of the table says, in metres beyond half its width.
static func by_row(thing: GeometryInstance3D, row: String) -> void:
	thing.set_meta(ROW, row)


## `thing` belongs to something bigger and is not to vanish before it.
static func part_of(thing: GeometryInstance3D, metres: float) -> void:
	thing.set_meta(WHOLE, metres)


static func leave_alone(thing: Node3D) -> void:
	thing.set_meta(OWN, true)


func _enter_tree() -> void:
	current = self
	get_tree().node_added.connect(_joined)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_joined)
	if current == self:
		current = null


func _joined(node: Node) -> void:
	if node is GeometryInstance3D or node is Light3D or node is Decal:
		_new.append(node)


func _process(_delta: float) -> void:
	if _seen != GraphicsQuality.revision:
		_seen = GraphicsQuality.revision
		_new.clear()
		apply()
	elif not _new.is_empty():
		var now := _new
		_new = []
		for node: Variant in now:        # by now whoever made it is done with it, or has thrown it away again
			if is_instance_valid(node) and (node as Node).is_inside_tree() and _root.is_ancestor_of(node):
				_place(node)


func apply() -> void:
	stats = Vector3i.ZERO
	for kind: String in ["GeometryInstance3D", "Light3D", "Decal"]:
		for node: Node in _root.find_children("*", kind, true, false):
			_place(node)


func _place(node: Node) -> void:
	if node.has_meta(OWN):
		return
	if node is Light3D:
		_light(node)
	elif node is Decal:
		_stain(node)
	else:
		_thing(node)


func _thing(thing: GeometryInstance3D) -> void:
	var part := thing.get_parent() as GeometryInstance3D
	if part and thing.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:       # its shade: town_shade.gd
		thing.visibility_range_begin = part.visibility_range_begin
		thing.visibility_range_end = part.visibility_range_end
		_shadow(thing, _box(thing))
		return
	if not thing.has_meta(MADE):
		thing.set_meta(MADE, thing.visibility_range_end)
	var made: float = thing.get_meta(MADE)
	var box := _box(thing)
	var half := box.length() * 0.5
	var far := 0.0
	if thing.has_meta(ROW):
		far = half + float(GraphicsQuality.value(thing.get_meta(ROW)))
	else:
		if made > 0.0:
			far = maxf(half + (made - half) * float(GraphicsQuality.value("distance")), minf(made, half + 4.0))
		var times: float = GraphicsQuality.value("small_things")
		if times > 0.0 and thing.extra_cull_margin < 100.0:
			var one := _one(thing, box)
			var by_size := half + one * times * (BRIGHT if _glows(thing) else 1.0)
			if by_size < WIDEST and (far == 0.0 or by_size < far):
				far = by_size
				stats.y += 1
	if thing.visibility_range_end != far:
		thing.visibility_range_end = far
		if far > 0.0 and thing.visibility_range_end_margin == 0.0:
			thing.visibility_range_end_margin = minf(far * 0.05, 3.0)       # so that it does not come and go on the edge
	stats.x += int(far > 0.0)
	_shadow(thing, box)


## Out of doors, what is small throws no shadow on the lower levels.
func _shadow(thing: GeometryInstance3D, box: Vector3) -> void:
	if thing.layers & (HouseLights.HOME_LAYER | HouseLights.RESIDENCES | HouseLights.ACTOR_LAYER):
		return
	var least: float = GraphicsQuality.value("small_casters")
	if not thing.has_meta(THREW):
		if thing.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or least <= 0.0:
			return
		thing.set_meta(THREW, thing.cast_shadow)
	var small := _one(thing, box) < least
	thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if small and thing.get_meta(THREW) != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY \
		else thing.get_meta(THREW)
	if thing.get_meta(THREW) == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		thing.visible = not small
	stats.z += int(small)


## The box it takes up, in metres: the one it was given, if any (birds, smoke, grass: the engine measures to the middle of that
## one, which has nothing to do with where they are; it is so big that they get no distance here and look after it themselves).
static func _box(thing: GeometryInstance3D) -> Vector3:
	var size := thing.custom_aabb.size if thing.custom_aabb.has_volume() else thing.get_aabb().size
	return size * thing.global_basis.get_scale() if thing.is_inside_tree() else size


## How long the thing is; of many in one node, one of them.
static func _one(thing: GeometryInstance3D, box: Vector3) -> float:
	if thing.has_meta(WHOLE):
		return thing.get_meta(WHOLE)
	var many := thing as MultiMeshInstance3D
	if many and many.multimesh and many.multimesh.mesh:
		box = many.multimesh.mesh.get_aabb().size * many.global_basis.get_scale()
	return maxf(box.x, maxf(box.y, box.z))


static func _glows(thing: GeometryInstance3D) -> bool:
	var node := thing as MeshInstance3D
	if node == null or node.mesh == null:
		return false
	for s in node.mesh.get_surface_count():
		var m := node.get_active_material(s) as BaseMaterial3D
		if m and m.emission_enabled:
			return true
	return false


func _stain(decal: Decal) -> void:
	if not decal.distance_fade_enabled:
		return
	if not decal.has_meta(MADE):
		decal.set_meta(MADE, decal.distance_fade_begin)
	decal.distance_fade_begin = float(decal.get_meta(MADE)) * float(GraphicsQuality.value("distance"))


## Small lights: jack-o'-lanterns, torches, headlights, a neighbour's lamps. (The street lamps and the lamps of number 14 are
## looked after by town.gd and main.gd.)
func _light(lamp: Light3D) -> void:
	if lamp is DirectionalLight3D:
		return
	if not lamp.has_meta(MADE):
		lamp.set_meta(MADE, Vector3(lamp.distance_fade_begin, lamp.distance_fade_length, lamp.distance_fade_shadow) if lamp.distance_fade_enabled else Vector3.ZERO)
	var made: Vector3 = lamp.get_meta(MADE)
	if made == Vector3.ZERO:
		return
	var share: float = GraphicsQuality.value("small_lights")
	var reach := (lamp as OmniLight3D).omni_range if lamp is OmniLight3D else (lamp as SpotLight3D).spot_range
	lamp.distance_fade_begin = maxf(made.x * share, minf(made.x, reach + 2.0))
	lamp.distance_fade_length = made.y
	lamp.distance_fade_shadow = lamp.distance_fade_begin + (made.z - made.x)
