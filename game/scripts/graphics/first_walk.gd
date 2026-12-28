class_name FirstWalk
extends RefCounted
## Once round the town behind the loading screen, so that nobody waits for a shader while they play.
##
## With OpenGL (the renderer of Low) the graphics driver builds a shader when something first needs it, and until then the
## picture stands still: a moment at every corner, and several seconds when the sun comes up and everything throws a shadow for
## the first time. So the first time a camera goes to every place the scenes have one for, looks round, by night with a torch
## and without, by day and in snow, in a very small picture. What the driver has built the engine keeps on disk
## (user://shader_cache), and from the next start on it is only read.
##
## It is done once for a graphics level on a graphics card, and at most LONGEST at a time: what is left is seen to at the next
## start. The full renderer needs none of it, it builds everything while the world is loaded.

const LONGEST := 60.0                # seconds at one start
const SMALL := 0.1                   # of the window's lines: what has to be built does not depend on them
const VIEW := 105.0                  # degrees: three looks go all the way round
const LOOKS := 3
const TOGETHER := 8                  # places seen under one sky before the next: so the day has had its turn early on
## What is over the town, how many looks at every place, and whether a torch is lit for a second one. The first is the sky there is.
const SKIES: Array[Array] = [["", 0.0, LOOKS, true], ["clear", 13.0, LOOKS, false], ["rain", 3.0, 1, true], ["snow", 17.0, 1, false]]

static var walked := ""              # for which level, card and driver, and how far


static func go(main: Node, loading: LoadingScreen) -> void:
	if DisplayMode.left_alone() or not GraphicsQuality.compatibility() or Climate.current == null or done():
		return
	loading.look_behind(true)
	await about(main,
		func(share: float) -> bool:
			loading.set_progress(share, "Getting the graphics card ready: %d %%      (Space: skip)" % int(share * 100.0))
			return not Input.is_physical_key_pressed(KEY_SPACE))
	loading.look_behind(false)
	GraphicsStart.save()


## For whom it was done: the level with the parts set by themselves, the card with its driver, and this very game.
static func who() -> String:
	return "%s%s, %s, %s, %d" % [GraphicsQuality.level, GraphicsQuality.own if GraphicsQuality.own else "", GraphicsStart.card(),
		RenderingServer.get_video_adapter_api_version(), FileAccess.get_modified_time(OS.get_executable_path())]


static func done() -> bool:
	return walked == who()


## From where the last one ended. `going` hears how far it is, and says whether to go on.
static func about(main: Node, going: Callable, longest := LONGEST) -> void:
	var tree := main.get_tree()
	var view := main.get_viewport()
	var places := _places(main)
	var stops: Array[Array] = []             # sky, place
	for k in range(0, places.size(), TOGETHER):
		for sky in SKIES:
			for place in places.slice(k, k + TOGETHER):
				stops.append([sky, place])
	var first := 0
	if walked.begins_with(who() + ", "):
		first = walked.get_slice(", ", walked.count(", ")).to_int()

	var presets := main.get_node("LightingPresets") as LightingPresets
	var before := [presets.time_hours, Climate.current.kind, presets.frozen]
	var eye := view.get_camera_3d()
	var waits := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	AudioServer.set_bus_mute(0, true)
	presets.frozen = true
	view.scaling_3d_scale = SMALL
	var camera := Camera3D.new()
	camera.fov = VIEW
	camera.near = 0.05
	camera.far = eye.far if eye else 600.0
	main.add_child(camera)
	camera.make_current()
	var torch := _torch(main)
	camera.add_child(torch)

	var sky_now: Array = []
	var from := Time.get_ticks_msec()
	var i := first
	while i < stops.size():
		if (Time.get_ticks_msec() - from) / 1000.0 > longest or not going.call(float(i) / stops.size()):
			break
		if not DisplayServer.window_can_draw() and DisplayServer.get_name() != "headless":      # nothing is drawn, nothing is built
			from += 100
			await tree.create_timer(0.1).timeout
			continue
		var sky: Array = stops[i][0]
		var place: Transform3D = stops[i][1]
		if sky != sky_now:
			sky_now = sky
			if sky[0] != "":
				_under(presets, sky[0], sky[1])
				await tree.process_frame
		for look: int in sky[2]:
			camera.global_transform = Transform3D(Basis(Vector3.UP, TAU * look / LOOKS) * place.basis, place.origin)
			if look == 0:
				_lamps_near(main)
			for lit in ([false, true] if sky[3] else [false]):
				torch.visible = lit
				await tree.process_frame
		i += 1
	walked = who() if i >= stops.size() else "%s, %d" % [who(), i]

	camera.queue_free()
	if eye:
		eye.make_current()
	if sky_now and sky_now[0] != "":
		_under(presets, before[1], before[0])
	presets.frozen = before[2]
	main.call("fit_window")
	AudioServer.set_bus_mute(0, false)
	DisplayServer.window_set_vsync_mode(waits)
	await tree.process_frame


## Where the scenes have a camera of their own: every room of number 14, the streets, gardens, the mill. First those round the
## player, then always the one that is furthest from all before it: that is where most is new.
static func _places(main: Node) -> Array[Transform3D]:
	var left: Array[Transform3D] = []
	for c: Camera3D in main.find_children("cam_*", "Camera3D", true, false):
		left.append(Transform3D(Basis(Vector3.UP, c.global_rotation.y), c.global_position))
	var home := (main.get("player") as Node3D).global_position
	left.sort_custom(func(a: Transform3D, b: Transform3D) -> bool:
		return a.origin.distance_squared_to(home) < b.origin.distance_squared_to(home))
	var places := left.slice(0, TOGETHER / 2)
	left = left.slice(TOGETHER / 2)
	while not left.is_empty():
		var best := 0
		var most := -1.0
		for i in left.size():
			var gap := INF
			for p in places:
				gap = minf(gap, p.origin.distance_squared_to(left[i].origin))
			if gap > most:
				most = gap
				best = i
		places.append(left.pop_at(best))
	return places


## Something like the player's torch: what it shines on is drawn by another shader.
static func _torch(main: Node) -> SpotLight3D:
	var theirs := (main.get("player") as Node).get("flashlight") as SpotLight3D
	var torch := SpotLight3D.new()
	torch.spot_range = 30.0
	torch.spot_angle = 80.0
	torch.shadow_enabled = theirs != null and theirs.shadow_enabled
	return torch


static func _under(presets: LightingPresets, weather: String, hour: float) -> void:
	presets.time_hours = hour
	Climate.current.choose(weather, false, false)
	presets._show_target()
	Climate.current.settle()


## Which lamps throw shadows and which windows light the ground is seen to a few times in a second: here at once.
static func _lamps_near(main: Node) -> void:
	for part in ["LampShadows", "WindowSpill"]:
		var node := main.find_child(part, true, false)
		if node:
			node.call("look_round")
