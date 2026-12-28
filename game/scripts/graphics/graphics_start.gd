class_name GraphicsStart
extends RefCounted
## With which graphics level a PC starts, and with which renderer.
##
## The first time nobody has chosen a level yet. The name of the graphics card says what to begin with (CARDS), and behind the
## loading screen it is tried out: while a picture takes too long, the level goes down. On Low and Medium the picture then gets
## fewer lines where it is still slow, and more where there is time to spare: in two steps at most, and once for all. Whoever
## chooses a level in the settings keeps it, however slow it is.
##
## Low is drawn by the simpler one of the engine's two renderers (OpenGL), the other levels by the full one (Forward+). The
## engine settles on one when it starts, so for a level that wants the other the game starts itself once more. A renderer that
## has shown the town for a while is written down where the engine looks at the next start (application/config/
## project_settings_override in project.godot). One that never came up is not, and the next start is as it was before.
##
## Nothing of this happens in a run with nobody at the keyboard, or with a level given on the command line (--quality=).

const SIMPLE := "gl_compatibility"
const FULL := "forward_plus"
## What the player may say about it: as the level has it, or always one of the two.
const RENDERERS: Dictionary[String, String] = {"": "By the level", "full": "Full (Vulkan)", "simple": "Simple (OpenGL)"}

## What a graphics card can do, by its name; the first line that fits. Rather a little too much: it is tried out.
const CARDS: Array[Array] = [
	["llvmpipe|softpipe|swiftshader|basic render|virtualbox|vmware|svga3d|gdi generic", "low"],
	["rtx.{0,6}(50[789]0|40[789]0|30[89]0)", "very_high"],
	["rtx|gtx.{0,3}(16[56]0 ?(ti|super)|1660|10[678]0|9[78]0|titan)|titan", "high"],
	["gtx.{0,3}(16[35]0|1050|9[56]0|7[78]0)|mx ?[1-5][357]0|quadro [ptm]\\d{3,4}", "medium"],
	["geforce|quadro|nvs|nvidia", "low"],
	["rx.{0,3}(9[05]|7[89]|6[89])\\d0", "very_high"],
	["rx.{0,3}(7[67]|6[67]|5[67])\\d0|vega (56|64)|radeon vii", "high"],
	["rx.{0,3}(6[45]|5[345]|5|4)\\d0|radeon.{0,5} [678][4-9]0m", "medium"],
	["radeon|amd |ati |firepro", "low"],
	["arc.{0,6}[ab][57][5-9]0", "high"],
	["arc|iris.{0,5}xe", "medium"],
	["intel", "low"],
	["apple m\\d", "high"],
]
const LITTLE_MEMORY := 5.5           # gigabytes: with less than this in the PC it is Low

## Which levels these are. Settings without this number are from the time when there were four, and Ultra asked for less than
## High does now: a level chosen then is no longer what the player chose, and the game looks once more what suits the PC.
const LEVELS_NOW := 2

const SLOW := 36.0                   # milliseconds a picture: fewer than 28 in a second
const CRAWL := 110.0                 # so slow that only Low will do
const NO_USE := 0.92                 # fewer lines have to save more than this leaves, or it is the processor that is slow
const FEWER: Array[float] = [0.83, 0.67]
const EASY := 11.0                   # so quick that there is time for more lines: other places in town take half as long again
const MORE: Array[float] = [1.33, 1.67]
const LOOK := 2500                   # milliseconds to look at each

## The level was found for the graphics card of this name, and not chosen by the player. (Each renderer has its own name for it.)
static var found := ""
## What the player wants, one of RENDERERS.
static var renderer := ""

static var _levels := LEVELS_NOW     # which levels the settings are about
static var _tried := ""              # the renderer the game has started itself again for
static var _timed := ""              # level, card and renderer that have been tried out
static var _world: World3D           # the one before size_rooms(), until the engine is done with it


# --- What is kept in the settings --------------------------------------------------

static func read(config: ConfigFile) -> void:
	_levels = int(BuildFlavor.finite_setting(config.get_value("graphics", "levels", 1), 1))
	found = str(config.get_value("graphics", "found", ""))
	renderer = str(config.get_value("graphics", "renderer", ""))
	if not RENDERERS.has(renderer):
		renderer = ""
	_tried = str(config.get_value("graphics", "renderer_tried", ""))
	_timed = str(config.get_value("graphics", "timed", ""))
	FirstWalk.walked = str(config.get_value("graphics", "walked", ""))


static func save() -> void:
	if DisplayMode.left_alone():
		return
	var config := ConfigFile.new()
	config.load(BuildFlavor.settings_file())      # keep the other sections
	config.set_value("graphics", "quality", GraphicsQuality.level)
	config.set_value("graphics", "levels", LEVELS_NOW)
	GraphicsQuality.save_own(config)
	GraphicsQuality.keep(config, "found", found, "")
	GraphicsQuality.keep(config, "renderer", renderer, "")
	GraphicsQuality.keep(config, "renderer_tried", _tried, "")
	GraphicsQuality.keep(config, "timed", _timed, "")
	GraphicsQuality.keep(config, "walked", FirstWalk.walked, "")
	config.save(BuildFlavor.settings_file())


# --- The level ---------------------------------------------------------------------

static func card() -> String:
	return "%s: %s" % [GraphicsQuality.method(), RenderingServer.get_video_adapter_name()]


## Has nobody chosen one of these levels, or was it found for a graphics card that is no longer in the PC?
static func unknown(level: String) -> bool:
	return level == "" or _levels < LEVELS_NOW or found.begins_with(GraphicsQuality.method() + ": ") and found != card()


## What to begin with on this PC. The day build begins with its own level, or with the one that was chosen for it `before`.
static func first_level(before := "") -> String:
	found = card()
	var memory := float(OS.get_memory_info().get("physical", -1)) / 1073741824.0
	var weak := OS.get_processor_count() <= 2 or memory > 0.0 and memory < LITTLE_MEMORY
	var suits := "low" if weak else level_for(RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_type())
	if not BuildFlavor.is_day():
		return suits
	return lower(suits, before if GraphicsQuality.is_level(before) else BuildFlavor.default_quality())


static func lower(one: String, other: String) -> String:
	return GraphicsQuality.LEVELS[mini(GraphicsQuality.LEVELS.find(one), GraphicsQuality.LEVELS.find(other))]


static func level_for(name: String, type: RenderingDevice.DeviceType) -> String:
	for row in CARDS:
		if RegEx.create_from_string("(?i)" + String(row[0])).search(name):
			return row[1]
	match type:
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return "high"
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU:
			return "low"
	return "medium"


## Behind the loading screen: is the picture fast enough? Once for a level on a graphics card.
static func try_out(main: Node, loading: LoadingScreen) -> void:
	if DisplayMode.left_alone() or _given() or _timed == _what() or (found == "" and int(GraphicsQuality.value("lines")) == 0):
		return
	loading.look_behind(true)
	await find(
		func(level: String) -> void:
			if level == "":
				main.call("fit_window")
			else:
				main.call("set_quality", level),
		func() -> float:
			loading.set_progress(0.97, "Trying out the graphics: %s" % GraphicsQuality.NAMES[GraphicsQuality.level])
			return await _look(main),
		main.get_window().size.y)
	loading.look_behind(false)
	if DisplayServer.window_can_draw():
		_timed = _what()
		save()


## Goes down from the present level until a picture takes no longer than SLOW. `apply` switches to a level ("": only to
## another number of lines), `look` says how many milliseconds a picture takes in a window of so many lines.
static func find(apply: Callable, look: Callable, window_lines: int) -> void:
	var took: float = await look.call()
	while took > SLOW and found != "" and GraphicsQuality.level != "low":
		apply.call("low" if took > CRAWL else GraphicsQuality.LEVELS[GraphicsQuality.LEVELS.find(GraphicsQuality.level) - 1])
		took = await look.call()
	if other_wanted() or int(GraphicsQuality.value("lines")) == 0 or GraphicsQuality.own_scale > 0.0:
		return                       # at the next start another renderer draws it: that one is tried out then
	var quick := took <= EASY
	for share in MORE if quick else FEWER:
		if took <= SLOW and not quick or quick and GraphicsQuality.render_scale(window_lines) >= 1.0:
			return
		var before := GraphicsQuality.fit
		GraphicsQuality.fit = share
		apply.call("")
		var now: float = await look.call()
		if now > (EASY if quick else took * NO_USE):
			GraphicsQuality.fit = before
			apply.call("")
			return
		took = now


## How long a picture takes: the middle one of those in LOOK milliseconds, when everything the level changes has changed.
static func _look(main: Node) -> float:
	var tree := main.get_tree()
	var waits := DisplayServer.window_get_vsync_mode()
	var limit := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await tree.process_frame
	while _changing(main):
		await tree.process_frame
	for i in 3:                      # with pictures of another size the first take longer
		await tree.process_frame
	var took: Array[float] = []
	var from := Time.get_ticks_usec()
	var last := from
	while last - from < LOOK * 1000 or took.size() < 4:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		took.append((now - last) / 1000.0)
		last = now
	DisplayServer.window_set_vsync_mode(waits)
	Engine.max_fps = limit
	took.sort()
	return took[took.size() / 2]


static func _changing(main: Node) -> bool:
	var pictures := main.get_node_or_null("TextureDiet") as TextureDiet
	var houses := main.get_node_or_null("PlainFar") as PlainFar
	return pictures and pictures.left() > 0.0 or houses and houses.busy()


static func _what() -> String:
	return "%s, %s" % [GraphicsQuality.level, card()]


## Try it out again at the next start: the player has chosen something else.
static func chosen() -> void:
	found = ""
	_timed = ""


# --- The renderer ------------------------------------------------------------------

## The one that goes with the level, or with what the player says.
static func wanted() -> String:
	return SIMPLE if renderer == "simple" or renderer == "" and GraphicsQuality.value("simple") else FULL


static func other_wanted() -> bool:
	return wanted() != RenderingServer.get_current_rendering_method()


## Before the world is loaded. True: the game is starting once more, with the other renderer.
static func begin(tree: SceneTree) -> bool:
	if DisplayMode.left_alone() or _given() or OS.has_feature("editor") or not other_wanted() or _tried == wanted():
		return false
	again(tree)
	return true


static func again(tree: SceneTree) -> void:
	_tried = wanted()
	save()
	var args := PackedStringArray()
	if OS.has_feature("editor"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array(["--rendering-method", wanted(), "--"])
	args.append_array(OS.get_cmdline_user_args())
	OS.set_restart_on_exit(true, args)
	tree.quit()


## The town is on the screen. After a while the engine may begin with this renderer by itself.
static func came_up(tree: SceneTree) -> void:
	await tree.create_timer(4.0).timeout
	if DisplayMode.left_alone() or _given() or other_wanted():
		return
	var file := BuildFlavor.renderer_file()
	if wanted() == FULL:             # as project.godot has it
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	else:
		var engine := ConfigFile.new()
		engine.set_value("rendering", "renderer/rendering_method", wanted())
		engine.save(file)
	if _tried != "":
		_tried = ""
		save()


## A level given on the command line is for that run only.
static func _given() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality=") or a.begins_with("--graphics="):
			return true
	return false


# --- What has to be settled before the world is made ---------------------------------

## Room for the reflections in the rooms ("room_mirror"). The engine asks for their size when it makes a world.
static func size_rooms(root: Window) -> void:
	var size: int = GraphicsQuality.value("room_mirror")
	const SETTING := "rendering/reflections/reflection_atlas/reflection_size"
	if size == int(ProjectSettings.get_setting(SETTING)):
		return
	ProjectSettings.set_setting(SETTING, size)
	_world = root.world_3d
	root.world_3d = World3D.new()
	await root.get_tree().process_frame
	await root.get_tree().process_frame
	_world = null
