class_name Leash
extends MeshInstance3D
## The strap between a hand and a collar. It hangs through by as much as it is
## too long for the way, and lies on the ground where it would hang lower.

const WIDE := 0.012
const PIECES := 16

var long := 1.75
var _strap := ImmediateMesh.new()


func _init(colour := Color(0.055, 0.045, 0.04)) -> void:
	name = "Leash"
	mesh = _strap
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	material_override = Animal.webbing(colour)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## From the hand to the collar. `low` is the ground there; `eye` is who looks at it: the strap shows them its flat side.
func hang(from: Vector3, to: Vector3, low: float, eye: Vector3) -> void:
	var straight := maxf(from.distance_to(to), 0.05)
	var sag := sqrt(0.375 * straight * maxf(long - straight, 0.0))
	_strap.clear_surfaces()
	_strap.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last := from
	for i in PIECES + 1:
		var t := float(i) / PIECES
		var at := from.lerp(to, t)
		at.y = maxf(at.y - 4.0 * sag * t * (1.0 - t), minf(low + 0.012, minf(from.y, to.y)))
		var along := (at - last) if i > 0 else (to - from) - Vector3(0, 4.0 * sag, 0)
		var seen := (eye - at).normalized()
		var side := along.cross(seen).normalized() * WIDE * 0.5
		_strap.surface_set_normal(seen)
		_strap.surface_add_vertex(at - side)
		_strap.surface_set_normal(seen)
		_strap.surface_add_vertex(at + side)
		last = at
	_strap.surface_end()
	global_transform = Transform3D.IDENTITY
