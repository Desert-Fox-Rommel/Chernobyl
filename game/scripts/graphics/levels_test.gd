class_name LevelsTest
extends Node
## `-- --world=town --levels-selftest`: the graphics levels, from the table (graphics_quality.gd) over the first start
## (graphics_start.gd) to the page in the settings (feel/graphics_page.gd), and the town going from Low to High and back.
## Prints TEST lines and quits.

## What gets better the smaller it is, and what 0 means without an end.
const LESS_IS_MORE: Array[String] = ["simple", "simpler", "small_casters", "bounce_frames", "bounce_half", "mirror_half", "corner_half", "unseen_frame"]
const NO_END: Array[String] = ["lines", "texture_side", "small_things", "plain_from"]
const CARDS: Dictionary[String, String] = {
	"NVIDIA GeForce RTX 4090": "very_high", "NVIDIA GeForce RTX 5070 Ti": "very_high", "NVIDIA GeForce RTX 3060 Laptop GPU": "high",
	"NVIDIA GeForce GTX 1660 SUPER": "high", "NVIDIA GeForce GTX 1060 6GB/PCIe/SSE2": "high", "NVIDIA GeForce GTX 1650": "medium",
	"NVIDIA GeForce GTX 1050 Ti": "medium", "NVIDIA GeForce MX150": "medium", "NVIDIA GeForce GT 710": "low", "NVIDIA GeForce 940MX": "low",
	"AMD Radeon RX 7900 XTX": "very_high", "AMD Radeon RX 6600": "high", "Radeon RX 580 Series": "medium", "AMD Radeon RX 5500 XT": "medium",
	"AMD Radeon 780M Graphics": "medium", "AMD Radeon(TM) Graphics": "low", "AMD Radeon R5 Graphics": "low",
	"Intel(R) HD Graphics 620": "low", "Intel(R) UHD Graphics 600": "low", "Intel(R) Iris(R) Xe Graphics": "medium",
	"Intel(R) Arc(TM) A750 Graphics": "high", "Intel(R) Arc(TM) Graphics": "medium",
	"ANGLE (Intel, Intel(R) HD Graphics 4000 Direct3D11 vs_5_0 ps_5_0, D3D11)": "low",
	"llvmpipe (LLVM 20.1.2, 256 bits)": "low", "Microsoft Basic Render Driver": "low", "Apple M2": "high",
}

var main: Node
var ok := true


static func run(main_node: Node) -> void:
	var t := LevelsTest.new()
	t.name = "LevelsTest"
	t.main = main_node
	main_node.add_child(t)
	t._run.call_deferred()


func _say(good: bool, what: String) -> void:
	ok = ok and good
	print("TEST levels: %s: %s" % [what, "PASS" if good else "FAIL"])


func _run() -> void:
	for i in 5:
		await get_tree().process_frame
	GraphicsQuality.forget_own()
	_table()
	_parts()
	_settings()
	_cards()
	_older_settings()
	await _slow_pcs()
	_renderer()
	_days()
	_frames()
	await _page()
	await _town()
	await _walk()
	print("TEST levels-selftest passed: ", ok)
	await ErrorCatcher.quit_quietly(get_tree())


# --- The table -----------------------------------------------------------------------

func _table() -> void:
	var wrong := PackedStringArray()
	var behind := PackedStringArray()
	var rows := 0
	for part: String in GraphicsQuality.TABLE:
		var table: Dictionary = GraphicsQuality.TABLE[part]
		for row: String in table:
			rows += 1
			var values: Array = table[row]
			if values.size() != GraphicsQuality.LEVELS.size() or row.ends_with("_gl") and not table.has(row.trim_suffix("_gl")):
				wrong.append(row)
				continue
			var best := values.map(_worth.bind(row.trim_suffix("_gl")))
			if best.max() != best[-1]:
				behind.append(row)
	_say(wrong.is_empty(), "%d rows with a value for each of the five levels %s" % [rows, wrong])
	_say(behind.is_empty(), "Ultra has the most of everything %s" % behind)


## How much there is of it, for comparing.
func _worth(value: Variant, row: String) -> float:
	var much := float(value)
	if row in NO_END and much == 0.0:
		return INF
	return -much if row in LESS_IS_MORE else much


func _parts() -> void:
	GraphicsQuality.choose("high")
	GraphicsQuality.choose_part("nature", "medium")
	var table: Dictionary = GraphicsQuality.TABLE["nature"]
	var good: bool = GraphicsQuality.value("leaves") == table["leaves"][1] and GraphicsQuality.value("texture_side") == 0
	good = good and GraphicsQuality.spoken() == "High, with changes"
	GraphicsQuality.choose_part("nature", "high")
	good = good and GraphicsQuality.own.is_empty() and GraphicsQuality.value("leaves") == table["leaves"][2]
	_say(good, "a part by itself has the values of its own level, and gives them back")


func _settings() -> void:
	GraphicsQuality.choose("very_high")
	GraphicsQuality.choose_part("shadows", "ultra")
	GraphicsQuality.own_scale = 1.5
	GraphicsQuality.fit = 0.83
	var config := ConfigFile.new()
	config.set_value("graphics", "own_film", "nonsense")
	GraphicsQuality.save_own(config)
	GraphicsQuality.forget_own()
	var good := GraphicsQuality.own.is_empty() and GraphicsQuality.render_scale(1080) == 1.0
	GraphicsQuality.load_own(config)
	good = good and GraphicsQuality.own.size() == 1 and GraphicsQuality.part_level("shadows") == "ultra" and is_equal_approx(GraphicsQuality.own_scale, 1.5)
	good = good and is_equal_approx(GraphicsQuality.fit, 0.83)
	for share: float in GraphicsStart.FEWER + GraphicsStart.MORE:
		GraphicsQuality.fit = share
		GraphicsQuality.save_own(config)
		GraphicsQuality.fit = 1.0
		GraphicsQuality.load_own(config)
		good = good and is_equal_approx(GraphicsQuality.fit, share)
	GraphicsQuality.forget_own()
	GraphicsQuality.save_own(config)
	good = good and not config.has_section_key("graphics", "own_shadows") and not config.has_section_key("graphics", "scale")
	_say(good, "what the player has set comes back from the settings, and nothing else stays in them")


# --- The first start -----------------------------------------------------------------

func _cards() -> void:
	var wrong := PackedStringArray()
	for card in CARDS:
		var level := GraphicsStart.level_for(card, RenderingDevice.DEVICE_TYPE_OTHER)
		if level != CARDS[card]:
			wrong.append("%s: %s" % [card, level])
	_say(wrong.is_empty(), "%d graphics cards get the level they can do %s" % [CARDS.size(), wrong])
	_say(GraphicsStart.level_for("Something New 9000", RenderingDevice.DEVICE_TYPE_DISCRETE_GPU) == "high"
		and GraphicsStart.level_for("Something New", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU) == "low", "one nobody has heard of by its kind")


## PCs that take so many milliseconds for a picture: the processor's part, and the graphics card's on each level at 900 lines.
func _slow_pcs() -> void:
	var share := func() -> float: return pow(GraphicsQuality.render_scale(900), 2.0)
	var strong := func() -> float: return 9.0
	var laptop := func() -> float: return 8.0 + float({"low": 160.0, "medium": 90.0, "high": 420.0, "very_high": 700.0}.get(GraphicsQuality.level, 900.0)) * share.call()
	var old_processor := func() -> float: return 60.0 + 10.0 * share.call()
	var quick := func() -> float: return 3.0 + 7.5 * share.call()
	var brisk := func() -> float: return 7.0 + 9.0 * share.call()
	var nearly := func() -> float: return 10.0 + float({"low": 20.0, "medium": 35.0}.get(GraphicsQuality.level, 45.0)) * share.call()
	var got := PackedStringArray()
	got.append(await _find("high", true, strong))
	got.append(await _find("high", true, laptop))
	got.append(await _find("high", true, nearly))
	got.append(await _find("low", true, old_processor))
	got.append(await _find("high", false, laptop))
	got.append(await _find("low", false, laptop))
	got.append(await _find("medium", true, quick))
	got.append(await _find("medium", false, brisk))
	var here := RenderingServer.get_current_rendering_method() == GraphicsStart.SIMPLE
	# The lines of Low are only looked at by the renderer that will draw it.
	var wanted := PackedStringArray(["high 1.00", "low %s" % ("0.67" if here else "1.00"), "medium 1.00", "low 1.00", "high 1.00", "low %s" % ("0.67" if here else "1.00"),
		"medium %s" % ("1.00" if here else "1.33"), "medium 1.00"])
	if not here:
		GraphicsStart.renderer = "full"
		got.append(await _find("low", false, laptop))
		got.append(await _find("low", true, old_processor))
		got.append(await _find("low", true, quick))
		GraphicsStart.renderer = ""
		wanted.append_array(["low 0.67", "low 1.00", "low 1.67"])
	_say(got == wanted, "a slow PC goes down until it runs, a quick one gets more lines, a chosen level stays %s" % got)


## The settings on a player's PC may be older than these five levels.
func _older_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("graphics", "quality", "ultra")
	GraphicsStart.read(config)
	var old := GraphicsStart.unknown("ultra")
	config.set_value("graphics", "levels", GraphicsStart.LEVELS_NOW)
	GraphicsStart.read(config)
	var chosen := GraphicsStart.unknown("ultra")
	config.set_value("graphics", "levels", "nonsense")
	GraphicsStart.read(config)
	var nonsense := GraphicsStart.unknown("ultra")
	config.set_value("graphics", "levels", GraphicsStart.LEVELS_NOW)
	GraphicsStart.read(config)
	var least := GraphicsStart.lower("ultra", "low") + ", " + GraphicsStart.lower("medium", "very_high")
	_say(old and nonsense and not chosen and least == "low, medium", "a level from before there were five is looked for anew, one chosen since stays")


## The level and the share of its lines that are found by a PC which draws a picture in `takes` milliseconds.
func _find(from: String, may_go_down: bool, takes: Callable) -> String:
	GraphicsQuality.forget_own()
	GraphicsQuality.choose(from)
	GraphicsStart.found = "a card" if may_go_down else ""
	await GraphicsStart.find(
		func(level: String) -> void:
			if level != "":
				GraphicsQuality.choose(level),
		func() -> float: return takes.call(), 900)
	var said := "%s %.2f" % [GraphicsQuality.level, GraphicsQuality.fit]
	GraphicsQuality.forget_own()
	GraphicsStart.found = ""
	return said


func _renderer() -> void:
	var got := PackedStringArray()
	for level in GraphicsQuality.LEVELS:
		GraphicsQuality.choose(level)
		got.append(GraphicsStart.wanted())
	var good := got == PackedStringArray([GraphicsStart.SIMPLE, GraphicsStart.FULL, GraphicsStart.FULL, GraphicsStart.FULL, GraphicsStart.FULL])
	GraphicsStart.renderer = "simple"
	good = good and GraphicsStart.wanted() == GraphicsStart.SIMPLE
	GraphicsStart.renderer = "full"
	GraphicsQuality.choose("low")
	good = good and GraphicsStart.wanted() == GraphicsStart.FULL
	GraphicsStart.renderer = ""
	good = good and str(ProjectSettings.get_setting("application/config/project_settings_override")) == BuildFlavor.renderer_file()
	_say(good, "Low is for OpenGL and the others for Forward+, unless the player wants it otherwise")


# --- The light by day, and the corners of a face -----------------------------------------

## The days were made on OpenGL, the nights on Forward+ (graphics/night_look.gd).
func _days() -> void:
	var looks: Dictionary = (main.get_node("LightingPresets") as LightingPresets).presets
	var file := NightLook.current()
	var gains := func(id: String) -> Vector2: return Vector2(NightLook.sun_gain(looks[id]), NightLook.shade_gain(looks[id], true))
	GraphicsQuality.stand_in = GraphicsStart.SIMPLE
	var good: bool = gains.call("1300_clear") == Vector2.ONE and gains.call("1700_rain") == Vector2.ONE
	GraphicsQuality.stand_in = GraphicsStart.FULL
	good = good and gains.call("1300_clear").is_equal_approx(Vector2(file.day_sun, file.day_shade["clear"]))
	good = good and gains.call("1300_rain").is_equal_approx(Vector2(file.day_sun, file.day_shade["rain"])) and gains.call("1700_clear").y >= file.day_shade_low_sun
	for night: String in ["0300_clear", "2000_rain", "1700_rain"]:                 # (at five in the rain the lamps burn)
		good = good and gains.call(night).is_equal_approx(Vector2.ONE)
	GraphicsQuality.stand_in = ""
	_say(good, "by day the sun and the shade are as bright on Forward+ as the days were made, and the nights are left alone")


## A tangent that lies along its normal leaves a black spot with a white haze round it (graphics/tangents.gd).
func _frames() -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(0.6, 0.0, 0.8)])
	arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array([1.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, -1.0, -1.0, 0.0, 1.0, 0.0, 1.0])
	var good := Tangents.mend(arrays) == 2 and Tangents.broken(arrays).is_empty() and (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).slice(4, 8) == PackedFloat32Array([1.0, 0.0, 0.0, 1.0])
	_say(good, "a face without a frame for its bumps gets one, the others keep theirs")
	var faces := 0
	var wrong := PackedStringArray()
	for thing: MeshInstance3D in main.find_children("roof_detail*", "MeshInstance3D", true, false) + main.find_children("*wire*", "MeshInstance3D", true, false):
		for s in thing.mesh.get_surface_count() if thing.mesh else 0:
			var paint := thing.get_active_material(s) as BaseMaterial3D
			if paint and paint.normal_enabled:
				var made := thing.mesh.surface_get_arrays(s)
				faces += 1
				if made[Mesh.ARRAY_TANGENT] == null or not Tangents.broken(made).is_empty():
					wrong.append("%s/%d" % [thing.name, s])
	_say(wrong.is_empty(), "and so have the roofs' dishes and the wires, %d surfaces with bumps %s" % [faces, wrong])


# --- The page in the settings, and the town --------------------------------------------

func _page() -> void:
	var menu := (main.get_node("GameFeel") as GameFeel).menu
	main.call("set_quality", "medium")
	menu.open_pause()
	menu._show("settings")
	menu._show("graphics")
	var page := menu.graphics
	await get_tree().process_frame
	var good := page.is_visible_in_tree() and page._levels[1].button_pressed and not page._levels[2].button_pressed
	page._meters["view"]._pick(3)
	good = good and GraphicsQuality.part_level("view") == "very_high" and GraphicsQuality.level == "medium"
	page._scale.value = 150.0
	page._set_scale()
	good = good and is_equal_approx(get_viewport().scaling_3d_scale, 1.5)
	page._levels[2].pressed.emit()
	good = good and main.get("quality") == "high" and GraphicsQuality.own.is_empty() and GraphicsQuality.own_scale == 0.0
	good = good and page._levels[2].button_pressed and is_equal_approx(get_viewport().scaling_3d_scale, 1.0)
	_say(good, "the graphics page changes a part, the size of the picture, and with a level everything")
	good = menu.handle_pause() and menu._state == "settings" and menu.handle_pause() and menu._state == "pause"
	menu.resume()
	_say(good and not get_tree().paused, "Esc leads back from it")


func _town() -> void:
	var houses := main.get_node_or_null("PlainFar") as PlainFar
	if houses == null or not get_tree().has_group("outdoor_world"):
		return
	var counts := PackedInt32Array()
	var tied := PackedInt32Array()
	for level: String in ["low", "high", "low", "ultra"]:
		main.call("set_quality", level)
		await get_tree().process_frame
		while houses.busy():
			await get_tree().process_frame
		await get_tree().process_frame
		counts.append(get_tree().root.find_children("*", "MeshInstance3D", true, false).filter(
			func(thing: Node) -> bool: return houses.bodies.has(thing)).size())
		tied.append(main.find_children("*", "GeometryInstance3D", true, false).filter(
			func(thing: GeometryInstance3D) -> bool: return thing.visibility_parent != NodePath("") and thing.get_node_or_null(thing.visibility_parent) == null).size())
	_say(counts[0] > 50 and counts[1] == 0 and counts[2] == counts[0] and counts[3] == 0,
		"from Low to High and back, far houses are one piece only on Low %s" % [counts])
	_say(tied == PackedInt32Array([0, 0, 0, 0]), "and nothing is left hanging on a piece that is gone %s" % [tied])
	await _window_shadows()


## The light that falls out of the windows: behind the glass and without shadows, or before it and with.
func _window_shadows() -> void:
	var spill := WindowSpill.current
	var presets := main.get_node("LightingPresets") as LightingPresets
	var hour := presets.time_hours
	presets.time_hours = 20.0
	presets._show_target()
	GraphicsQuality.stand_in = GraphicsStart.FULL
	var found := {}
	for level: String in ["high", "very_high", "ultra"]:
		main.call("set_quality", level)
		await get_tree().process_frame
		if HomeWindows.current and HomeWindows.current.awake():
			HomeWindows.current.settle()
		spill.settle()
		var lit := spill._lamps.filter(func(l: WindowSpill.Lamp) -> bool: return l.there != null)
		var before := lit.filter(func(l: WindowSpill.Lamp) -> bool:
			return l.there.door != null or (l.light.global_position - l.there.at).dot(l.there.out) > 0.0)
		found[level] = [lit.size(), lit.filter(func(l: WindowSpill.Lamp) -> bool: return l.light.shadow_enabled).size(), before.size()]
	GraphicsQuality.stand_in = ""
	presets.time_hours = hour
	presets._show_target()
	var shadows := func(level: String) -> int: return mini(GraphicsQuality.TABLE["shadows"]["window_shadows"][GraphicsQuality.LEVELS.find(level)], found[level][0])
	_say(found["high"][0] > 3 and found["ultra"][0] > found["high"][0] and found.keys().all(func(level: String) -> bool:
			return found[level][1] == shadows.call(level) and (found[level][2] == found[level][0] or level == "high")),
		"the light from windows throws shadows on the two highest levels, from before the glass (level: windows, with shadows, before it) %s" % [found])


# --- The first walk -------------------------------------------------------------------

## It ends when it is told to, begins there the next time, and leaves everything as it was.
func _walk() -> void:
	var presets := main.get_node("LightingPresets") as LightingPresets
	var view := main.get_viewport()
	var now := func() -> Array: return [snappedf(presets.time_hours, 0.01), Climate.current.kind, Climate.current.auto, view.get_camera_3d(),
		snappedf(view.scaling_3d_scale, 0.001), AudioServer.is_bus_mute(0)]
	var before: Array = now.call()
	var shares: Array[float] = []
	var skies := {}
	var going := func(share: float, stops: int) -> bool:
		shares.append(share)
		skies[Climate.current.kind] = true
		return shares.size() <= stops
	FirstWalk.walked = ""
	await FirstWalk.about(main, going.bind(26), 60.0)
	var halted := not FirstWalk.done() and is_zero_approx(shares[0])
	var until: float = shares[-1]
	shares.clear()
	await FirstWalk.about(main, going.bind(3), 60.0)
	_say(halted and until > 0.0 and is_equal_approx(shares[0], until), "the first walk stops when told to, at %.0f %%, and goes on from there" % (until * 100.0))
	_say(skies.size() >= 3 and now.call() == before, "round the town in %s, and then everything is as before" % [skies.keys()])
	FirstWalk.walked = FirstWalk.who()
	var for_low := FirstWalk.done()
	GraphicsQuality.level = "medium"
	_say(for_low and not FirstWalk.done(), "each level has a walk of its own")
	FirstWalk.walked = ""
