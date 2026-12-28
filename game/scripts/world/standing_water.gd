class_name StandingWater
extends RefCounted
## Where water stands on the town's paving: a map of its depth seen from above, for paving.gdshader.
##
## On a dry day the puddles are photos and cards laid on the ground: the town's own "puddle" cards, the photos of a
## puddle and of a pothole's dry gravel (user_photos.gd), the dark rings and gutters of road_edges.gd. At night those
## were holes in the light, for the sky painted in them has no lamps in it, and in the rain no drop falls in them. So
## the paving's own water (a mirror, with the rings of the drops on it and the lamps in it) rises in the same places
## as they are put away, and goes down again when they come back. On Forward+ it stands there by day too: the pictures
## lay three deep there (OpenGL draws the cards alone), and made black blots in the sun.

const METRES := 0.125                    # of ground in a pixel of the map
const SHORE := 0.34                      # how far the edge wanders in and out, of the puddle's own size

var map: ImageTexture
var area := Rect2()                      # what the map covers (x, z)
var count := 0
var _decals: Array = []                  # [Decal, how opaque it is by day]
var _cards: Array = []                   # [material, how opaque it is by day]
var _pools: Array = []                   # [middle, half its length, half its width (x, z), how deep]
var _away := 0.0


## `paved`: the boxes round the meshes that have the water. Puddles elsewhere (the mill's yard, a flat roof) stay cards.
func gather(world: Node3D, paved: Array[AABB]) -> void:
	for d: Decal in world.find_children("*", "Decal", true, false):
		if _is_water(d) and _on(d.global_position, paved):
			var b := d.global_basis
			_pools.append([_flat(d.global_position), _flat(b.x) * d.size.x * 0.5, _flat(b.z) * d.size.z * 0.5, d.modulate.a])
			_decals.append([d, d.modulate.a])
	var copies := {}
	for m: MeshInstance3D in world.find_children("decals_*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count() if m.mesh else 0:
			var card := m.get_active_material(s) as BaseMaterial3D
			if card == null or card.resource_name != "puddle":
				continue
			var here := _cards_of(m, s)
			if here.any(func(p: Array) -> bool: return not _on(p[4], paved)):
				continue
			_pools.append_array(here)
			if not copies.has(card):
				copies[card] = card.duplicate()            # a flat roof has the same material
				_cards.append([copies[card], card.albedo_color.a])
			m.set_surface_override_material(s, copies[card])
	count = _pools.size()
	if count > 0:
		_draw()


## `away` 0..1: how far the street has water of its own.
func put_away(away: float) -> void:
	if is_equal_approx(away, _away):
		return
	_away = away
	for d: Array in _decals:
		if is_instance_valid(d[0]):
			var decal := d[0] as Decal
			decal.modulate.a = d[1] * (1.0 - away)
			decal.visible = away < 0.99
	for c: Array in _cards:
		(c[0] as BaseMaterial3D).albedo_color.a = c[1] * (1.0 - away)


## How deep the map says it is at a place, 0..1.
func depth_at(at: Vector3) -> float:
	if map == null or not area.has_point(_flat(at)):
		return 0.0
	var img := map.get_image()
	var p := Vector2i((_flat(at) - area.position) / METRES)
	return img.get_pixelv(p.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)).r


static func _is_water(d: Decal) -> bool:
	var t := d.texture_albedo
	if t == null:
		return false
	return t == UserPhotos.small(UserPhotos.PUDDLE) or t == UserPhotos.small("pothole.png") or t.resource_path.get_file() == "puddle.png" \
			or d.texture_orm != null and d.texture_orm == RoadEdges._wet_orm()


static func _on(at: Vector3, paved: Array[AABB]) -> bool:
	return paved.any(func(box: AABB) -> bool: return box.grow(0.4).has_point(at))


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## The puddles of one surface of cards: each is four corners with the whole picture on them.
static func _cards_of(m: MeshInstance3D, surface: int) -> Array:
	var arrays := m.mesh.surface_get_arrays(surface)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var card_of := {}                    # corner -> its card
	var cards: Array = []                # the corners of each
	for t in range(0, index.size(), 3):
		var mine := -1
		for k in 3:
			mine = maxi(mine, card_of.get(index[t + k], -1))
		if mine < 0:
			mine = cards.size()
			cards.append({})
		for k in 3:
			card_of[index[t + k]] = mine
			cards[mine][index[t + k]] = true
	var out: Array = []
	for corners: Dictionary in cards:
		var middle := Vector3.ZERO
		var along := Vector3.ZERO
		var across := Vector3.ZERO
		for i: int in corners:
			var p := m.global_transform * at[i]
			middle += p / corners.size()
			along += p * (uv[i].x - 0.5) * 2.0 / corners.size()
			across += p * (uv[i].y - 0.5) * 2.0 / corners.size()
		if along.length() > 0.05 and across.length() > 0.05:
			out.append([_flat(middle), _flat(along), _flat(across), 1.0, middle])
	return out


func _draw() -> void:
	area = Rect2(_pools[0][0], Vector2.ZERO)
	for p: Array in _pools:
		area = area.expand(p[0])
	area = area.grow(4.0)
	var size := Vector2i((area.size / METRES).ceil())
	area.size = Vector2(size) * METRES
	var depth := PackedByteArray()
	depth.resize(size.x * size.y)
	var lumps := FastNoiseLite.new()
	lumps.seed = 12
	lumps.frequency = 0.45
	lumps.fractal_octaves = 3
	for p: Array in _pools:
		var middle: Vector2 = p[0]
		var along: Vector2 = p[1]
		var across: Vector2 = p[2]
		var reach := (along.abs() + across.abs()) * (1.0 + SHORE)
		var from := Vector2i(((middle - reach - area.position) / METRES).floor()).clamp(Vector2i.ZERO, size - Vector2i.ONE)
		var to := Vector2i(((middle + reach - area.position) / METRES).ceil()).clamp(Vector2i.ZERO, size - Vector2i.ONE)
		for y in range(from.y, to.y + 1):
			for x in range(from.x, to.x + 1):
				var at := area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * METRES
				var d := at - middle
				var r := Vector2(d.dot(along) / along.length_squared(), d.dot(across) / across.length_squared()).length()
				r += SHORE * lumps.get_noise_2dv(at)
				var deep := int(255.0 * float(p[3]) * (1.0 - smoothstep(0.25, 1.0, r)))
				var i := y * size.x + x
				if deep > depth[i]:
					depth[i] = deep
	var img := Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, depth)
	img.generate_mipmaps()
	map = ImageTexture.create_from_image(img)
