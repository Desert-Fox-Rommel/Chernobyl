class_name WireFence
extends RefCounted
## An old stock fence round the edge of the wood, a few metres out from the
## wooded banks (WorldSurround calls build()): split wooden posts leaning every
## which way, three strands of barbed wire sagging between them, rusted and
## broken in places, a post down here and there with its wire trailing.
##
## It follows the play area's edge at FENCE_OUT metres, and stops wherever the
## ground is tarmac, paving or a building (WorldSurround.spot), or where the
## line would come closer to another part of the play area. It is made in
## stretches of some thirty metres: one that is a long way round the town would
## be out of sight for whoever stands beside it, and in every lamp's shadows.

const FENCE_OUT := 3.2
const SPACING := 2.8
const RANGE := 70.0
const STRETCH := 34.0                # metres to a piece

var s: WorldSurround
var rng := RandomNumberGenerator.new()
var _wood := SurfaceTool.new()
var _wire := SurfaceTool.new()
var _posts := 0                      # in the piece being built
var _first := Vector3.ZERO           # its first one
var stats := {"posts": 0, "fallen": 0, "spans": 0}


func _init(surround: WorldSurround) -> void:
	s = surround
	rng.seed = 2093


func build() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_wire.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Rect2 in WorldSurround.PLAY:
		var g := r.grow(FENCE_OUT)
		var corners := [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]
		for i in 4:
			_run(corners[i], corners[(i + 1) % 4])
	stats["ms"] = Time.get_ticks_msec() - t0
	return stats


## The posts and the wire put up so far, as a piece of their own. (Wire is too thin to throw a shadow.)
func _piece() -> void:
	if _posts == 0:
		return
	_posts = 0
	for part: Array in [[_wood, "plywood", "posts"], [_wire, "iron", "wire"]]:
		var st: SurfaceTool = part[0]
		st.generate_normals()
		var mesh := st.commit()
		st.clear()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, MillKit.material(part[1]))
		var node := MeshInstance3D.new()
		node.name = "wire_fence_%s" % part[2]
		node.mesh = mesh
		node.visibility_range_end = RANGE
		if part[2] == "wire":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.add_child(node, true)


## Posts from a to b; wire between each standing pair.
func _run(a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	var n := int(length / SPACING)
	var prev: Array = []          # wire points of the last post, [] if none
	for i in n + 1:
		var p := a.lerp(b, float(i) / n) + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
		var at := s.spot(p)
		if at == Vector3.INF or s.play_distance(p) < FENCE_OUT - 0.8 or s.in_buildings(p) or rng.randf() < 0.06:
			prev = []
			continue
		if _posts > 0 and at.distance_to(_first) > STRETCH:
			_piece()
		if _posts == 0:
			_first = at
		if rng.randf() < 0.08:
			# a post down in the grass, its wire trailing to the ground
			var dir := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
			_post(at + Vector3(0, 0.05, 0), at + dir * 1.25 + Vector3(0, 0.08, 0))
			_posts += 1
			stats["fallen"] += 1
			if not prev.is_empty():
				for k in prev.size():
					_strand(prev[k], at + dir * (0.35 + k * 0.35) + Vector3(0, 0.07, 0), 0.05)
			prev = []
			continue
		var lean := Vector3(rng.randf_range(-0.18, 0.18), 0, rng.randf_range(-0.18, 0.18))
		var h := rng.randf_range(1.05, 1.3)
		var top := at + Vector3(0, h, 0) + lean
		_post(at - Vector3(0, 0.2, 0), top)
		_posts += 1
		stats["posts"] += 1
		var points: Array = []
		for k in 3:
			var t := (0.32 + k * 0.28) / h
			points.append((at).lerp(top, t))
		if not prev.is_empty():
			for k in 3:
				if rng.randf() < 0.07:
					# a strand snapped: both ends hang down
					_strand(prev[k], (prev[k] as Vector3).lerp(points[k], 0.3) - Vector3(0, 0.5, 0), 0.05)
					_strand(points[k], (points[k] as Vector3).lerp(prev[k], 0.25) - Vector3(0, 0.45, 0), 0.05)
				else:
					_strand(prev[k], points[k], rng.randf_range(0.04, 0.16))
			stats["spans"] += 1
		prev = points
	_piece()                         # round the corner another one starts


## A split wooden post, square-ish and uneven.
func _post(a: Vector3, b: Vector3) -> void:
	var r := rng.randf_range(0.05, 0.07)
	WorldSurround.tube(_wood, [a, a.lerp(b, 0.5) + Vector3(rng.randf_range(-0.02, 0.02), 0, rng.randf_range(-0.02, 0.02)), b],
		[r, r * 0.95, r * 0.85], 5)


## A strand of barbed wire from a to b, sagging, with a barb every 25 cm.
func _strand(a: Vector3, b: Vector3, sag: float) -> void:
	var pts: Array[Vector3] = []
	var radii: Array = []
	for i in 7:
		var t := i / 6.0
		pts.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
		radii.append(0.006)
	WorldSurround.tube(_wire, pts, radii, 3)
	var length := a.distance_to(b)
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var k := 0.25
	while k < length - 0.1:
		var t := k / length
		var c := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var x := (side + Vector3(0, 0.7, 0)).normalized() * 0.03
		WorldSurround.tube(_wire, [c - x, c + x], [0.004, 0.004], 3)
		k += 0.25
