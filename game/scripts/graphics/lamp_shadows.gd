class_name LampShadows
extends Node
## Which lamps throw shadows, where the graphics level cannot afford it of all of them: the nearest. (The street lamps have a
## rule of their own in town.gd, the mill's in mill_interior.gd.)
##
## Rooms ("room_shadows" in graphics_quality.gd): the lamps in them, and the daylight that comes in at their windows. On OpenGL
## whatever a lamp with a shadow shines on is drawn once more for it, and number 14 alone has ten windows and as many lamps:
## indoors that was most of the work. The others go on shining. They light nothing but the rooms (HouseLights.confine) and
## reach a few metres, and a wall turns its back to the lamp behind it, so hardly anything shows in the next room.
##
## Beams ("beam_shadows"): headlights, the light bar of the police, the torches of people out at night. Every one of those
## moves, so its shadow is drawn anew in every frame; only the highest levels have them.

const ROOMS := &"room_lamp"
const BEAMS := &"beam_lamp"
const ALL := 99
const EVERY := 0.4                   # seconds
const BEAM_SEEN := 45.0              # metres: further off nobody misses the shadow of a fence in a headlight

static var current: LampShadows

var _level := -1
var _tick := 0.0


func _init() -> void:
	name = "LampShadows"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


## A headlight or a torch.
static func beam(lamp: Light3D) -> void:
	HouseLights.outside(lamp, false)
	lamp.add_to_group(BEAMS)


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0 or _level != GraphicsQuality.revision:
		look_round()


func look_round() -> void:
	var changed := _level != GraphicsQuality.revision
	_level = GraphicsQuality.revision
	_tick = EVERY
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else Vector3.ZERO
	var rooms: int = GraphicsQuality.value("room_shadows")
	if rooms < ALL or changed:
		var lamps := _nearest(ROOMS, eye, rooms)
		for i in lamps.size():
			lamps[i].shadow_enabled = i < rooms or rooms >= ALL
	var beams: int = GraphicsQuality.value("beam_shadows")
	if beams > 0 or changed:
		var lamps := _nearest(BEAMS, eye, beams)
		for i in lamps.size():
			HouseLights.outside(lamps[i], i < beams and _burns(lamps[i]) and lamps[i].global_position.distance_to(eye) < BEAM_SEEN)


## Those of a group, the nearest that burn first (if it matters).
func _nearest(group: StringName, eye: Vector3, most: int) -> Array[Light3D]:
	var lamps: Array[Light3D] = []
	lamps.assign(get_tree().get_nodes_in_group(group))
	if most > 0 and most < ALL:
		var far := {}
		for lamp in lamps:
			far[lamp] = lamp.global_position.distance_squared_to(eye) + (0.0 if _burns(lamp) else 1e6)
		lamps.sort_custom(func(a: Light3D, b: Light3D) -> bool: return far[a] < far[b])
	return lamps


static func _burns(lamp: Light3D) -> bool:
	return lamp.is_visible_in_tree() and lamp.light_energy > 0.0
