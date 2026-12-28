class_name ClimateTest
extends RefCounted
## `-- --world=town --climate-selftest`: the weather.
##
## Every kind has a look for every hour; the map knows the roofs; a storm wets
## the streets and a dry spell dries them back to what they were; where puddles lie
## by day there is real water in a rainy night; lamps that burn at a rainy noon
## leave the street to the sky; snow comes with
## frost and melts, and feet and tyres leave their marks in it; there is smoke where
## somebody has a fire, and breath in the cold; on a clear still night the grass turns
## white, and shows where somebody has walked; what hangs between the houses swings
## in the wind; dusk is lighter than the night it leads to; left alone the weather visits every kind; a stroke of lightning leaves
## the light as it found it; and in the other tests the air stands still.

static var ok := true


static func say(good: bool, what: String) -> void:
	ok = ok and good
	print("TEST climate %s: %s" % [what, "PASS" if good else "FAIL"])


static func run(climate: Climate) -> void:
	var tree := climate.get_tree()
	while not tree.get_first_node_in_group("outdoor_world").get("is_built"):
		await tree.process_frame
	await tree.create_timer(1.0).timeout
	say(climate._still and climate.rain == 0.0 and climate.snow == 0.0 and is_equal_approx(climate.strength, 1.0), "stands still in tests")
	climate._still = false
	climate.set_process(false)                 # this test turns the clock itself
	_looks(climate)
	_map(climate)
	_storm(climate)
	_puddles(climate)
	_lamps_at_noon(climate)
	_snow(climate)
	_tracks(climate)
	_frost(climate)
	_smoke(climate)
	_breath(climate)
	_wind(climate)
	_in_and_out(climate)
	_dusk(climate)
	_changes(climate)
	await _flash(climate)
	_menu(climate)
	print("TEST climate-selftest passed: ", ok)
	tree.quit(0 if ok else 1)


static func _pass_time(c: Climate, seconds: float) -> void:
	var step := 0.1
	for i in int(seconds / step):
		c._time += step
		c._ease(step)
		c._blow_about(step)


static func _looks(c: Climate) -> void:
	var missing := PackedStringArray()
	var dark := PackedStringArray()
	for id: String in LightingPresets.TIME_IDS:
		for kind: String in Climate.ORDER:
			var p: LightingPreset = c.presets.presets.get("%s_%s" % [id, kind])
			if p == null:
				missing.append("%s_%s" % [id, kind])
			elif p.outdoor_ambient_energy < 0.12:
				dark.append("%s_%s" % [id, kind])
	say(missing.is_empty() and dark.is_empty(), "%d kinds have a look at every hour %s %s" % [Climate.ORDER.size(), missing, dark])


static func _map(c: Climate) -> void:
	var h := c.heights
	say(h.at(0.0, -3.0) > 5.0, "the house has a roof at %.1f m" % h.at(0.0, -3.0))
	say(absf(h.at(3.5, 30.0) + 0.53) < 0.25, "Mill Road is open at %.2f m" % h.at(3.5, 30.0))
	say(c.sheltered(Vector3(1.78, 1.6, -0.95)) > 0.8, "the hall is under cover (%.2f)" % c.sheltered(Vector3(1.78, 1.6, -0.95)))
	say(c.sheltered(Vector3(-16.0, 1.2, 14.0)) < 0.05, "the street is not (%.2f)" % c.sheltered(Vector3(-16.0, 1.2, 14.0)))
	var eaves := h.eaves()
	say(eaves.size() > 2000, "%d places drip from the eaves" % eaves.size())


static func _storm(c: Climate) -> void:
	var road: Array = []
	for w: Array in c._wettable:
		if w[0] is BaseMaterial3D and (w[0] as BaseMaterial3D).resource_name == "sidewalk":
			road = w
	say(not road.is_empty(), "%d materials of the town get wet" % c._wettable.size())
	c.choose("storm", true, false)
	_pass_time(c, 3.0)
	say(c.rain == 0.0, "a storm darkens the sky before the first drops")
	_pass_time(c, 90.0)
	var strongest := 0.0
	var weakest := INF
	for i in 600:
		_pass_time(c, 0.1)
		strongest = maxf(strongest, c.strength)
		weakest = minf(weakest, c.strength)
	say(c.rain > 0.99 and c.wet > 0.99 and c.falling.flow > 0.95, "it pours: rain %.2f, wet %.2f, eaves %.2f" % [c.rain, c.wet, c.falling.flow])
	say(strongest > 3.0 and weakest < 2.6, "gusts from %.1f to %.1f" % [weakest, strongest])
	say(c.rained_on(Vector3(3.0, 0.5, 14.0)) and not c.rained_on(Vector3(1.78, 1.6, -0.95)), "it rains in the street and not in the hall")
	c._wet_everything()
	if road:
		var m := road[0] as BaseMaterial3D
		say(m.roughness < float(road[1]) * 0.6 and m.albedo_color.v < (road[2] as Color).v * 0.8, "the pavement is dark and shines")
	# (a dry stain on a wet road is a pale patch)
	var wetter := func(stain: Array) -> float: return (stain[0] as Decal).modulate.v / maxf((stain[1] as Color).v, 0.001)
	var stains: Array = c._stains.map(wetter)
	say(stains.size() > 100 and stains.max() < 0.7, "so are %d stains, cracks and patches on it" % stains.size())
	# the road's own shader (world/wet_paving.gd) under a sunny sky, first with the rain still on it, then dry
	var tar := (c.get_tree().get_first_node_in_group("outdoor_world").get("_paving") as WetPaving).surface("road")
	c.choose("clear", true, false)
	c.presets._show_target()
	c._wet_everything()
	say(float(tar.get_shader_parameter("moisture")) > 0.99, "the sun comes out on a wet road")
	_pass_time(c, 200.0)
	c._wet_everything()
	var left: float = tar.get_shader_parameter("moisture")
	say(left < 0.8 and is_equal_approx(left, WetPaving.moisture(c.presets.preset())), "and it dries to the damp of the season (%.2f)" % left)
	say(c.rain == 0.0 and c.wet == 0.0 and c.falling.flow == 0.0, "it dries: rain %.2f, wet %.2f" % [c.rain, c.wet])
	if road:
		var m := road[0] as BaseMaterial3D
		say(is_equal_approx(m.roughness, road[1]) and m.albedo_color.is_equal_approx(road[2]), "the pavement is as it was")
	stains = c._stains.map(wetter)
	say(is_equal_approx(stains.min(), 1.0) and is_equal_approx(stains.max(), 1.0), "and the stains on it")


## The puddles are pictures by day (world/standing_water.gd). A picture of the sky in the lamplight is a hole in the road.
static func _puddles(c: Climate) -> void:
	var was := [c.kind, c.presets.time_hours]
	var water := (c.get_tree().get_first_node_in_group("outdoor_world").get("_paving") as WetPaving).pools
	# how much of the pictures is there: the least of any, and the most
	var at := func(kind: String, hour: float) -> Vector2:
		c.kind = kind
		c.presets.weather = kind
		c.presets.time_hours = hour
		c.settle()
		c.presets._show_target()
		c._wet_everything()
		var there: Array = water._decals.map(func(d: Array) -> float: return d[0].modulate.a / d[1] if d[0].visible else 0.0)
		there.append_array(water._cards.map(func(m: Array) -> float: return m[0].albedo_color.a / m[1]))
		return Vector2(there.min(), there.max())
	var dry: Array = RoadEdges.PUDDLES.filter(func(p: Vector3) -> bool: return water.depth_at(Vector3(p.x, 0.0, p.y)) < 0.8)
	say(water.count > 100 and water._decals.size() > 40 and water._cards.size() > 0 and dry.is_empty(), "%d puddles of the town are on the map of its water %s" % [water.count, dry])
	say(water.depth_at(Vector3(-16.0, 0.0, 14.2)) == 0.0 and water.depth_at(Vector3(1.8, 0.0, -3.0)) == 0.0, "none in the middle of the road or in the hall")
	for renderer: String in ["gl_compatibility", "forward_plus"]:
		GraphicsQuality.stand_in = renderer
		var pictures: Array = [at.call("rain", 3.0), at.call("rain", 12.0), at.call("clear", 3.0), at.call("clear", 12.0)]
		say(pictures[0].y < 0.01 and pictures[2].y < 0.05, "%s: at night their pictures are put away, in the rain and without (%.2f, %.2f)" % [renderer, pictures[0].y, pictures[2].y])
		var water_by_day := GraphicsQuality.forward_plus()
		say(pictures[1].y < 0.01 and (pictures[3].y < 0.01 if water_by_day else pictures[3].x > 0.99),
			"by day %s (%.2f, %.2f)" % ["too, for there is water at any hour" if water_by_day else "only while it rains", pictures[1].y, pictures[3].x])
	GraphicsQuality.stand_in = ""
	at.call(was[0], was[1])


## The weather lights them on a dark day. One sees that they burn, and next to nothing of it on the road.
static func _lamps_at_noon(c: Climate) -> void:
	var was := [c.kind, c.presets.time_hours]
	var town := c.get_tree().get_first_node_in_group("outdoor_world")
	var lamps := c.main.find_children("street_sodium*", "SpotLight3D", true, false).filter(
			func(l: SpotLight3D) -> bool: return not l.name.contains("flicker"))
	# the strongest of them on the ground and in the wet, how many throw a shadow, how much of a headlight one sees
	var at := func(kind: String, hour: float) -> Vector4:
		c.kind = kind
		c.presets.weather = kind
		c.presets.time_hours = hour
		c.settle()
		c.presets._show_target()
		town.call("_update_shadows", c.main)
		var lit: Array = lamps.filter(func(l: SpotLight3D) -> bool: return l.visible)
		return Vector4(lit.map(func(l: SpotLight3D) -> float: return l.light_energy).max(), lit.map(func(l: SpotLight3D) -> float: return l.light_specular).max(),
				lit.filter(func(l: SpotLight3D) -> bool: return l.shadow_enabled).size(), c.presets.preset().lamps_show)
	var night: Vector4 = at.call("rain", 3.0)
	var noon: Vector4 = at.call("rain", 12.0)
	var storm: Vector4 = at.call("storm", 12.0)
	var look := NightLook.current()
	var share := look.lamps_by_day
	say(noon.x > 0.0 and noon.x < night.x * 0.2 * share and storm.x < night.x * 0.5 * share, "at noon the lamps leave the road to the sky (%.2f and %.2f, by night %.1f)" % [noon.x, storm.x, night.x])
	say(noon.y < night.y * share * 1.05 and is_equal_approx(noon.w, share) and night.w == 1.0, "nor are they in its puddles as they are at night (%.2f, %.2f)" % [noon.y, night.y])
	say((share >= 0.3 or noon.z + storm.z == 0) and (night.z > 0 or GraphicsQuality.value("lamp_shadows") == 0), "and throw no shadows (%d, %d, by night %d)" % [noon.z, storm.z, night.z])
	at.call(was[0], was[1])


static func _snow(c: Climate) -> void:
	c.choose("snow", true, false)
	_pass_time(c, 120.0)
	say(c.snowing > 0.7 and c.snow > 0.95 and c.temperature < 1.0, "snow lies %.2f deep at %.1f degrees" % [c.snow, c.temperature])
	var cards := Climate.ground_cards(c.get_tree().get_first_node_in_group("outdoor_world"))
	var over := cards.filter(func(card: Array) -> bool: return (card[2] as BaseMaterial3D).render_priority >= c.falling.lying.render_priority)
	say(cards.size() > 50 and over.is_empty(), "it covers the cracks and the tyre marks, %d meshes of them %s" % [cards.size(), over])
	c.choose("normal", true, false)
	_pass_time(c, 160.0)
	say(c.snow == 0.0 and c.snowing == 0.0, "it melts")


## Feet and tyres leave their marks; more snow fills them; they go when it melts.
static func _tracks(c: Climate) -> void:
	var t := c.tracks
	c.choose("snow", true, false)
	_pass_time(c, 120.0)
	var player: CharacterBody3D = c.main.get("player")
	var home := player.global_position
	var street := Vector3(-16.0, c.heights.at(-16.0, 13.0), 13.0)
	say(c.underfoot(street) == "snow" and c.underfoot(home) == "", "it crunches underfoot in the street and not in the hall")
	player.global_position = street
	t._last.clear()
	t.prints = 0
	t._walk(player, "boot", 0.72, 0.10)
	for i in 41:
		player.global_position.x += 0.18
		t._walk(player, "boot", 0.72, 0.10)
	var left := 0
	var right := 0
	for i in 400:
		var x := street.x + 0.02 * i
		left += int(t.depth(Vector2(x, street.z - 0.10)) > 0.5)
		right += int(t.depth(Vector2(x, street.z + 0.10)) > 0.5)
	say(t.prints == 10 and left > 40 and left < 160 and right > 40 and right < 160, "7.4 m on foot leave %d prints, left and right" % t.prints)
	player.global_position = home
	t._last.clear()
	t._walk(player, "boot", 0.72, 0.10)
	for i in 20:
		player.global_position.z -= 0.18
		t._walk(player, "boot", 0.72, 0.10)
	say(t.prints == 10, "and none under a roof")
	player.global_position = home
	var track := t.depth(Vector2(street.x + 0.72, street.z + 0.10))
	for i in 6000:                                      # twenty minutes of snow
		t._fill_up(0.2)
	say(track > 0.5 and t.depth(Vector2(street.x + 0.72, street.z + 0.10)) < track * 0.3, "more snow fills them (%.2f to %.2f)" % [track,
		t.depth(Vector2(street.x + 0.72, street.z + 0.10))])
	c.choose("normal", true, false)
	_pass_time(c, 160.0)
	t._process(0.02)
	say(t._sheets.is_empty() and t.depth(Vector2(street.x + 0.72, street.z + 0.10)) == 0.0, "they go with the snow")


## Rime comes on a clear still night, grows until the morning and goes with the sun. Grass takes it, the road does not.
static func _frost(c: Climate) -> void:
	var was := [c.kind, c.presets.time_hours]
	var at := func(kind: String, hour: float) -> float:
		c.kind = kind
		c.presets.time_hours = hour
		c.settle()
		return c.frost
	var wrong := PackedStringArray()
	for kind: String in ["windy", "drizzle", "rain", "storm", "snow"]:
		if at.call(kind, 3.0) > 0.0:
			wrong.append("%s at 3" % kind)
	for hour: float in [13.0, 17.0, 20.0]:
		if at.call("clear", hour) > 0.02:
			wrong.append("clear at %d" % hour)
	if at.call("clear", 12.0) > 0.2:                  # on the stroke of noon it was white all over
		wrong.append("clear at noon")
	var night: Array = [at.call("clear", 23.0), at.call("clear", 3.0), at.call("clear", 6.0), at.call("clear", 10.0)]
	say(wrong.is_empty() and night[0] > 0.1 and night[1] > 0.9 and night[1] > night[0] and night[2] >= night[1] and night[3] < 0.8 and at.call("foggy", 3.0) < 0.8,
		"rime on clear still nights only: %.2f at eleven, %.2f at three, %.2f at ten in the morning %s" % [night[0], night[1], night[3], wrong])
	at.call("clear", 10.0)
	var sun := c._sun()
	say(sun.z > 0.8 and sun.x > 0.5 and sun.y > 0.5 and at.call("foggy", 8.0) > 0.1 and c._sun().z == 0.0, "at ten it is left where a house shades it from the south-east")
	at.call("windy", 3.0)
	c.choose("clear", false, false)
	_pass_time(c, 10.0)
	var soon := c.frost
	_pass_time(c, 60.0)
	var later := c.frost
	c.presets.time_hours = 13.0
	_pass_time(c, 5.0)
	say(soon < 0.4 and later > 0.9 and c.frost == 0.0, "it grows slowly (%.2f after ten seconds, %.2f after seventy), and goes with the hand of the clock" % [soon, later])
	# who walks on it
	at.call("clear", 3.0)
	var t := c.tracks
	var player: CharacterBody3D = c.main.get("player")
	var home := player.global_position
	var lawn := Vector3(3.6, c.heights.at(3.6, 5.0), 5.0)
	var street := Vector3(-16.0, c.heights.at(-16.0, 13.0), 13.0)
	say(c.underfoot(lawn) == "frost" and c.underfoot(street) == "" and c.underfoot(home) == "", "frozen grass snaps underfoot, the street and the hall do not")
	t.wipe()
	var made := []
	for from: Vector3 in [lawn, street]:
		t.prints = 0
		t._last.clear()
		player.global_position = from
		t._walk(player, "boot", 0.72, 0.10)
		for i in 28:
			player.global_position.x += 0.18
			t._walk(player, "boot", 0.72, 0.10)
		made.append(t.prints)
	player.global_position = home
	say(made[0] == 6 and made[1] == 0, "five metres over the lawn leave %d dark prints, and as many on the road %d" % made)
	t.wipe()
	t._process(0.01)
	var stood := func(x: float, z: float) -> float: return maxf(t.depth(Vector2(x - 0.13, z)), t.depth(Vector2(x + 0.13, z)))
	say(stood.call(6.1, 1.75) > 0.4 and stood.call(3.3, -10.2) > 0.4 and stood.call(6.0, 3.0) == 0.0, "in the night somebody has stood under the window of 14, and at its back door")
	at.call("clear", 13.0)
	t._process(0.01)
	say(t._sheets.is_empty(), "nothing is left of that at noon")
	at.call(was[0], was[1])


## The oven of the bakery at night, the stoves in the evening, nothing at the mill; and the wind takes it along.
static func _smoke(c: Climate) -> void:
	var h := c.hearths
	var off := PackedStringArray()
	for who: String in Hearths.CHIMNEYS:
		var at: Vector3 = Hearths.CHIMNEYS[who]["at"]
		var top := -INF
		for n in 25:
			top = maxf(top, c.heights.at(at.x - 0.5 + 0.25 * (n % 5), at.z - 0.5 + 0.25 * int(n / 5.0)))
		var high := at.y - top                          # the hall's solid has no chimneys, and the mill lies beyond the map
		if who != "mill" and (high < -0.1 or high > (1.35 if who == "bakery" else 0.35)):
			off.append("%s: %.2f for %.2f" % [who, top, at.y])
	say(off.is_empty(), "every fire has its chimney %s" % [off])
	var was: float = c.presets.time_hours
	var seen := {}
	for hour: float in [3.0, 13.0, 20.0]:
		c.presets.time_hours = hour
		h.settle(c)
		seen[hour] = Array(h.fires).slice(0, Hearths.CHIMNEYS.size())
	var night: Array = seen[3.0]
	var evening: Array = seen[20.0]
	say(night[0] > 0.6 and night.slice(1).max() < 0.5 and evening[0] == 0.0 and evening.slice(1, 6).min() > 0.5 and evening[6] == 0.0,
		"the bakery's oven at three (%.2f), the stoves at eight (%.2f and more), the mill never" % [night[0], evening.slice(1, 6).min()])
	h.steam_up(60.0)
	for i in 400:
		h.update(c, 0.1, Vector3.ONE * 0.3)
	say(h.burns("mill"), "but it could")
	h.steam = 0.0
	var gone: Vector2 = (h._paint.get_shader_parameter("gone") as PackedVector2Array)[20]
	say(gone.normalized().dot(c.wind) > 0.99 and gone.length() > 2.0, "smoke ten seconds old is %.0f m down the wind" % gone.length())
	c.presets.time_hours = was
	h.settle(c)


## Out in the cold, not in a house, and in short puffs after a run.
static func _breath(c: Climate) -> void:
	var feel: Node = c.main.get_node("GameFeel")
	var fresh: float = feel.get("stamina")
	var count := func(cold: float, cover: float, stamina: float) -> int:
		feel.set("stamina", stamina)
		var n := 0
		var before := false
		for i in 200:
			c.breaths.update(c.main, cold, cover, 0.1)
			n += int(c.breaths.shows() and not before)
			before = c.breaths.shows()
		return n
	var calm: int = count.call(1.0, 0.0, 1.0)
	var spent: int = count.call(1.0, 0.0, 0.0)
	var inside: int = count.call(1.0, 1.0, 1.0)
	var mild: int = count.call(0.0, 0.0, 1.0)
	feel.set("stamina", fresh)
	say(calm >= 4 and calm <= 6 and spent >= 12 and inside == 0 and mild == 0,
		"breath: %d in twenty seconds, %d after a run, %d indoors, %d when it is mild" % [calm, spent, inside, mild])


## What hangs between the houses hardly stirs in the fog, swings and clanks in a storm, and gives way.
static func _wind(c: Climate) -> void:
	var t := c.things
	var eye := Camera3D.new()
	c.add_child(eye)
	eye.global_position = Vector3(0, 1.6, 4.0)               # the garden path of 14, the back to Garden Lane
	eye.rotation.y = PI
	var player: CharacterBody3D = c.main.get("player")
	var home := player.global_position
	var blow := func(seconds: float) -> Dictionary:
		var far := {}
		for i in int(seconds * 30.0):
			c._time += 1.0 / 30.0
			c._ease(1.0 / 30.0)
			c._blow_about(1.0 / 30.0)
			t.update(eye, 1.0 / 30.0)
			for h in t.hung:
				far[String(h.name)] = maxf(far.get(String(h.name), 0.0), h.lean.length())
		return far
	var bare := t.hung.filter(func(h: Hanging) -> bool: return h.find_children("*", "MeshInstance3D", true, false).is_empty())
	say(t.hung.size() == 7 and bare.is_empty() and t.shutter != null and t.washing.size() == WindThings.LINES.size(), "%d things hang in the wind, and %d lines of washing %s" % [
		t.hung.size(), t.washing.size(), bare])
	c.choose("foggy", true, false)
	blow.call(40.0)
	t.heard = {}
	var calm: Dictionary = blow.call(30.0)
	var quiet := t.heard.duplicate()
	var limp := t._stands
	c.choose("storm", true, false)
	blow.call(30.0)
	t.heard = {}
	var wild: Dictionary = blow.call(30.0)
	say(calm.values().max() < 0.12 and limp < 0.05 and quiet.keys().all(func(what: String) -> bool: return what == "chime") and int(quiet.get("chime", 0)) < 15,
		"in the fog they hardly stir (%.2f), now and then a chime %s" % [calm.values().max(), quiet])
	say(calm.keys().all(func(n: String) -> bool: return wild[n] > calm[n] * 3.0 and wild[n] < 1.3) and t._stands > 0.4 and t.heard.size() == WindThings.SOUNDS.size(),
		"in a storm they swing (%.2f), the flag stands out, and all of it is heard %s" % [wild.values().max(), t.heard])
	# a lined-up walk into the seat, then a push, then a shot at the tyre
	c.choose("foggy", true, false)
	blow.call(40.0)
	var seat: Hanging = t.get_node("PorchSwing")
	var tyre: Hanging = t.get_node("TyreSwing")
	player.global_position = seat.weight() - Vector3(0, 0.6, 0.35)
	blow.call(0.6)
	var shoved := seat.lean.y
	player.global_position = home
	seat.lean = Vector2.ZERO
	seat.rate = Vector2.ZERO
	seat.use(player)
	var pushed: float = blow.call(1.5)["PorchSwing"]
	t.shot(tyre.weight() - Vector3(8, 0, 0), Vector3.RIGHT, 20.0)
	var shot: float = blow.call(1.5)["TyreSwing"]
	say(shoved > 0.08 and pushed > 0.1 and pushed <= seat.most and shot > 0.12, "the seat gives way (%.2f), E swings it (%.2f), a shot the tyre (%.2f)" % [shoved, pushed, shot])
	# through the washing behind the house
	var line := t.washing[-1]
	player.global_position = line.global_position + line.global_basis.z * 0.35 - Vector3(0, 1.9, 0)
	blow.call(0.4)
	var parted := line.much * line.way
	player.global_position = home
	blow.call(0.1)
	say(is_equal_approx(parted, -1.0) and line.way == 0.0 and line.rate < -0.4, "one walks through the washing")
	# who takes the washing in (once the streets have dried)
	c.choose("normal", true, false)
	_pass_time(c, 200.0)
	var was: float = c.presets.time_hours
	var out := func() -> int: return t.washing.filter(func(w: Node3D) -> bool: return w.visible).size()
	var seen := {}
	for hour: float in [13.0, 23.0]:
		c.presets.time_hours = hour
		blow.call(0.1)
		seen[hour] = out.call()
	c.presets.time_hours = 13.0
	blow.call(0.1)
	c.choose("rain", true, false)
	blow.call(30.0)
	say(seen[13.0] == 6 and seen[23.0] == 4 and out.call() == 4 and t.soaked > 0.3, "it is out by day and taken in at night and when it rains, some is forgotten (%s, %d) and soaked" % [seen, out.call()])
	c.presets.time_hours = was
	c.choose("normal", true, false)
	_pass_time(c, 200.0)
	t.settle()
	eye.free()


## Into the house at night and out again: in the rooms the sky has no part in the light of the shade, outside it has its
## own share back. (It had not, and every shadow in the street was ten times too light until the hour changed.)
static func _in_and_out(c: Climate) -> void:
	var rooms := c.main.get_node("HouseDaylight") as HouseDaylight
	var env: Environment = c.main.world_env.environment
	var was := [c.kind, c.presets.time_hours]
	c.presets.time_hours = 3.0
	c.choose("rain", true, false)
	c.presets._show_target()
	c.settle()
	var before := c.get_viewport().get_camera_3d()
	var eye := Camera3D.new()
	c.main.add_child(eye)
	eye.make_current()
	var shares := []
	var right := true
	for at: Vector3 in [Vector3(2.0, 1.6, 9.0), Vector3(4.9, 1.6, -2.0), Vector3(2.0, 1.6, 9.0)]:
		eye.global_position = at
		rooms._update(10.0, false)
		var p := c.presets.preset()
		shares.append(env.ambient_light_sky_contribution)
		if at.z > 0.0:
			right = right and is_equal_approx(env.ambient_light_energy, TownAtmosphere.energy(p)) and env.ambient_light_color.is_equal_approx(TownAtmosphere.fill(p)) \
				and is_equal_approx(env.ambient_light_sky_contribution, NightLook.sky_share(p))
	before.make_current()
	eye.free()
	say(right and shares[0] > 0.8 and shares[1] < 0.01, "at night the shade has %.2f of its light from the sky, in the rooms %.2f, and outside again %.2f" % shares)
	c.presets.time_hours = was[1]
	c.choose(was[0], true, false)
	c.presets._show_target()
	c.settle()


## From the afternoon into the night it only ever gets darker, in the sky and in the shade under it, in every weather
## and on every quality; and a sun or a moon that is behind the cloud is not mirrored in the windows. (Dusk in the
## rain was darker than midnight, with every pane in the street burning white.)
static func _dusk(c: Climate) -> void:
	var was := [c.presets.weather, c.presets.time_hours]
	var key: DirectionalLight3D = c.main.moon
	var wrong := PackedStringArray()
	var glare := PackedStringArray()
	for kind: String in Climate.ORDER:
		c.presets.weather = kind
		for way: Array in [[13.0, 23.0], [10.0, 3.0]]:
			var before := [INF, INF, INF, INF]
			for i in 41:
				var hour := lerpf(way[0], way[1], i / 40.0)
				c.presets.time_hours = hour
				var look: Array = c.presets._target()
				var p: LightingPreset = look[0]
				var from: Vector3 = (look[1] as Basis).z                # where the sun or the moon is
				var sky := NightLook._brightness(p)
				var share := NightLook.sky_share(p)
				var flat := TownAtmosphere.fill(p).srgb_to_linear().get_luminance() * TownAtmosphere.energy(p, false)
				var shade := NightLook.sky_gain(p, true) * sky * p.outdoor_exposure_high
				var now := [sky, shade, (flat * (1.0 - share) + NightLook.sky_gain(p, false) * sky * share) * p.outdoor_exposure_low,
					0.35 * shade + Vector2(from.x, from.z).length() * p.outdoor_key_energy * NightLook.sun_gain(p) * p.outdoor_exposure_high]       # a fence that faces it
				for j in 3 if hour > 6.0 and hour < 17.0 else 4:          # (by day a low sun does light a fence more than a high one)
					if now[j] > before[j] * 1.2:
						wrong.append("%s %.2f %s" % [kind, hour, ["sky", "high", "low", "fence"][j]])
					before[j] = minf(before[j], now[j])
				c.presets._sun_shadow(key, p, true)
				if p.sky_sun_disc + p.sky_moon_disc < 0.05 and key.light_specular > 0.01:
					glare.append("%s %.2f" % [kind, hour])
	say(wrong.is_empty(), "every evening gets darker and every morning lighter, sky, shade and fences, on all qualities %s" % " ".join(wrong))
	say(glare.is_empty(), "no glare in the windows from a sun or moon behind cloud %s" % " ".join(glare))
	c.presets.weather = was[0]
	c.presets.time_hours = was[1]
	c.presets._show_target()


static func _changes(c: Climate) -> void:
	var been := {}
	var kind := "normal"
	var rng := RandomNumberGenerator.new()
	rng.seed = 26
	for i in 4000:
		kind = c.pick_next(kind, rng.randf())
		been[kind] = been.get(kind, 0) + 1
	say(been.size() == Climate.KINDS.size() and int(been["snow"]) < 700, "left alone it visits every kind: %s" % been)
	c.set_auto(true, false)
	c.set_process(true)
	c._until = 0.05
	var before := c.kind
	for i in 5:
		c._process(0.05)
	say(c.kind != before and c.auto and c.presets.weather == c.kind, "it changes by itself, %s to %s" % [before, c.kind])
	say(c.presets.fade_seconds > 10.0, "and the light follows over %.0f seconds" % c.presets.fade_seconds)
	c.choose("normal", true, false)
	say(not c.auto and c.presets.fade_seconds < 5.0, "picked by hand it comes at once and stays")


static func _flash(c: Climate) -> void:
	for i in 60:
		await c.get_tree().process_frame
	c.presets._fade = 1.0
	c.presets._show_target()
	await c.get_tree().process_frame
	var key: DirectionalLight3D = c.main.moon
	var env: Environment = c.main.world_env.environment
	var was := [key.light_energy, key.light_color, env.ambient_light_energy]
	c.lightning.strike(Vector3(0, 1.5, 14.0), 400.0)
	var brightest := 0.0
	for i in 90:
		c.lightning._process(0.02) if c.lightning.has_method("_process") else null
		await c.get_tree().process_frame
		brightest = maxf(brightest, key.light_energy)
	for i in 400:
		if c.lightning.glow <= 0.0:
			break
		await c.get_tree().create_timer(0.02).timeout
	await c.get_tree().process_frame
	await c.get_tree().process_frame
	say(brightest > float(was[0]) + 0.8, "a stroke lights the town (%.1f, was %.1f)" % [brightest, was[0]])
	say(absf(key.light_energy - float(was[0])) < 0.02 and absf(env.ambient_light_energy - float(was[2])) < 0.02 and key.light_color.is_equal_approx(was[1]),
		"and leaves the light as it was (%.2f, %.2f)" % [key.light_energy, env.ambient_light_energy])


static func _menu(c: Climate) -> void:
	var labels := PackedStringArray()
	for b in c._buttons:
		labels.append(b.text)
	say(c._buttons.size() == ClimateLooks.KINDS.size() and c._auto_box != null, "the World menu offers %s" % ", ".join(labels))
