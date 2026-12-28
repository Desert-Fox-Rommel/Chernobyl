class_name GraphicsPage
extends VBoxContainer
## Settings > Graphics: the five levels, each part of them by itself, how large the picture is drawn, how many frames a second
## there are at most, and the renderer. What a change does is to be seen at once beside the page.
## What the levels have is not here but in scripts/graphics/graphics_quality.gd, how the first one is found in
## scripts/graphics/graphics_start.gd.

const LEVELS: Dictionary[String, String] = {
	"low": "For an old laptop, or a PC without a graphics card of its own. The whole town, drawn as simply as it goes.",
	"medium": "For the built-in graphics of the last years, and for small graphics cards.",
	"high": "For a graphics card. Light that bounces off things, reflections, and air with depth.",
	"very_high": "For a strong graphics card. More shadows, finer light, and everything from further off.",
	"ultra": "Everything at its most. For the strongest graphics cards.",
}
const PARTS: Dictionary[String, String] = {
	"textures": "How sharp the pictures on all surfaces are. They are most of the memory the game takes.",
	"shadows": "How many lamps throw shadows, how far off, and how fine these are.",
	"lighting": "Light that bounces, wet reflections, fog with depth, and how far off lamps and lit windows shine.",
	"edges": "How smooth edges are, and how calm twigs and wires stay when you move.",
	"view": "How far off things, people and whole trees are drawn, and how fine their shapes are there.",
	"nature": "How thick and wide the grass is, and how much rain, snow and leaves are in the air.",
	"film": "Grade, grain, the glow round lamps, and the far street a little soft.",
}
const SCALE := "Smaller than the window it is drawn faster, larger it gets finer than the screen can show, and takes far longer."
const FRAMES := "As many frames a second as the screen shows, or fewer: 30 are more even than 30 to 45, and a laptop stays cooler."
const RENDERER := "The simple one is for old and built-in graphics; Low has it. Light with depth and calm edges need the full one."
const TEXT := Color(0.85, 0.82, 0.75)
const FAINT := Color(0.85, 0.82, 0.75, 0.6)
const LIT := Color(0.95, 0.8, 0.55)

var menu: FeelMenu
var _facts: Label
var _about: Label
var _levels: Array[Button] = []
var _meters: Dictionary[String, Meter] = {}
var _scale: HSlider
var _scale_label: Label
var _frames: Array[Button] = []
var _renderers: Array[Button] = []
var _restart: Control
var _restart_label: Label
var _syncing := false
var _tick := 0.0


func setup(feel_menu: FeelMenu) -> void:
	menu = feel_menu
	position = Vector2(110, 96)
	add_theme_constant_override("separation", 12)
	menu._heading(self, "Graphics", 40)
	_facts = _line(self, 14, FAINT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	for level in GraphicsQuality.LEVELS:
		_levels.append(_choice(row, GraphicsQuality.NAMES[level], level, LEVELS[level], func() -> void:
			_main().call("choose_quality", level)))
	_about = _line(self, 15, TEXT)
	_about.custom_minimum_size = Vector2(660, 48)                     # two lines: the rows below stay where they are
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 9)
	add_child(grid)
	for part in GraphicsQuality.PARTS:
		_label(grid, GraphicsQuality.PARTS[part])
		var meter := Meter.new()
		grid.add_child(meter)
		_meters[part] = meter
		_tell(meter, PARTS[part])
		meter.picked.connect(func(level: String) -> void:
			menu._click()
			GraphicsQuality.choose_part(part, level)
			_changed())
	_label(grid, "Resolution scale")
	var size_row := HBoxContainer.new()
	grid.add_child(size_row)
	_scale = HSlider.new()
	_scale.min_value = GraphicsQuality.AT_LEAST * 100.0
	_scale.max_value = GraphicsQuality.MOST * 100.0
	_scale.step = 5.0
	_scale.custom_minimum_size.x = 240
	_scale.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tell(_scale, SCALE)
	_scale.value_changed.connect(func(share: float) -> void:
		if not _syncing:
			_scale_label.text = "%d %%" % roundi(share))
	# When it is let go: each new size takes other pictures behind the scenes.
	_scale.drag_ended.connect(func(moved: bool) -> void:
		if moved:
			_set_scale())
	_scale.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_released("ui_left") or event.is_action_released("ui_right"):
			_set_scale())
	size_row.add_child(_scale)
	_scale_label = _line(size_row, 15, TEXT)
	_label(grid, "FPS limit")
	var frames_row := HBoxContainer.new()
	grid.add_child(frames_row)
	for kind in DisplayMode.FRAMES:
		_frames.append(_choice(frames_row, DisplayMode.FRAMES[kind], kind, FRAMES, func() -> void: DisplayMode.set_frames(kind)))
	_label(grid, "Renderer")
	var renderer_row := HBoxContainer.new()
	grid.add_child(renderer_row)
	for kind in GraphicsStart.RENDERERS:
		_renderers.append(_choice(renderer_row, GraphicsStart.RENDERERS[kind], kind, RENDERER, func() -> void:
			GraphicsStart.renderer = kind
			GraphicsStart.save()))
	_restart = HBoxContainer.new()
	_restart.add_theme_constant_override("separation", 18)
	add_child(_restart)
	_restart_label = _line(_restart, 15, LIT)
	_restart_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu._button(_restart, "Restart now", func() -> void: GraphicsStart.again(get_tree()))
	menu._button(self, "Find the best for this PC", func() -> void:
		menu._click()
		menu.find_level())
	menu._button(self, "Back", func() -> void:
		menu._click()
		menu.graphics_back())
	visibility_changed.connect(sync)


## Where the focus begins: on the level that is on.
func first() -> Button:
	return _levels[GraphicsQuality.LEVELS.find(GraphicsQuality.level)]


## Everything as it is now.
func sync() -> void:
	if not is_visible_in_tree():
		return
	_syncing = true
	for b in _levels:
		b.set_pressed_no_signal(b.get_meta("kind") == GraphicsQuality.level)
	for part in _meters:
		_meters[part].show_level(GraphicsQuality.part_level(part), GraphicsQuality.level)
	for b in _frames:
		b.set_pressed_no_signal(b.get_meta("kind") == DisplayMode.frames)
	for b in _renderers:
		b.set_pressed_no_signal(b.get_meta("kind") == GraphicsStart.renderer)
	var share := GraphicsQuality.render_scale(_window().size.y)
	_scale.set_value_no_signal(share * 100.0)
	_scale_label.text = "%d %%%s" % [roundi(share * 100.0), "" if GraphicsQuality.own_scale > 0.0 else "  (as the level has it)"]
	_restart.visible = GraphicsStart.other_wanted()
	_restart_label.text = "%s is drawn by the %s renderer, from the next start on." % [
		GraphicsQuality.NAMES[GraphicsQuality.level], "simple" if GraphicsStart.wanted() == GraphicsStart.SIMPLE else "full"]
	_about.text = LEVELS[GraphicsQuality.level]
	_syncing = false
	_tick = 0.0


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or not is_visible_in_tree():
		return
	_tick = 0.5
	var window := _window().size
	var drawn := Vector2i(Vector2(window) * get_viewport().scaling_3d_scale)
	_facts.text = "%s  ·  %s\n%d × %d%s  ·  %d FPS  ·  %d MB of the graphics card's memory" % [
		RenderingServer.get_video_adapter_name(), "Forward+" if GraphicsQuality.forward_plus() else "OpenGL", window.x, window.y,
		"" if drawn == window else ", drawn as %d × %d" % [drawn.x, drawn.y], Engine.get_frames_per_second(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) >> 20]


func _set_scale() -> void:
	GraphicsQuality.own_scale = _scale.value / 100.0
	_changed()


## The player has changed a part of it.
func _changed() -> void:
	_main().call("apply_quality")
	GraphicsStart.chosen()
	GraphicsStart.save()
	sync()


func _main() -> Node:
	return menu.feel.main


func _window() -> Window:
	return get_tree().root


# --- Widgets -----------------------------------------------------------------------

func _line(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _label(grid: Control, text: String) -> void:
	var l := _line(grid, 18, TEXT)
	l.text = text
	l.custom_minimum_size.x = 230


## What `about` says of it stands under the levels while the mouse or the focus is on it.
func _tell(on: Control, about: String) -> void:
	var tell := func() -> void: _about.text = about
	on.mouse_entered.connect(tell)
	on.focus_entered.connect(tell)
	on.mouse_exited.connect(func() -> void: _about.text = LEVELS[GraphicsQuality.level])


func _choice(row: Control, text: String, kind: String, about: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.set_meta("kind", kind)
	_tell(b, about)
	b.pressed.connect(func() -> void:
		menu._click()
		action.call()
		sync())
	row.add_child(b)
	return b


## One part of the picture: five bars, as many of them lit as its level is high, and its name. A click on one, or left and
## right, changes it.
class Meter extends Control:
	signal picked(level: String)

	const BAR := Vector2(44, 16)
	const GAP := 5.0
	const NAME_AT := 262.0

	var _level := 2
	var _base := 2                   # what the level that is on has for it
	var _over := -1

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size = Vector2(400, 24)
		mouse_exited.connect(func() -> void:
			_over = -1
			queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func show_level(level: String, base: String) -> void:
		_level = GraphicsQuality.LEVELS.find(level)
		_base = GraphicsQuality.LEVELS.find(base)
		queue_redraw()

	func _at(where: Vector2) -> int:
		var n := int(where.x / (BAR.x + GAP))
		return n if where.x >= 0.0 and n < GraphicsQuality.LEVELS.size() else -1

	func _pick(n: int) -> void:
		n = clampi(n, 0, GraphicsQuality.LEVELS.size() - 1)
		if n != _level:
			picked.emit(GraphicsQuality.LEVELS[n])

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var over := _at((event as InputEventMouseMotion).position)
			if over != _over:
				_over = over
				queue_redraw()
		elif event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var n := _at((event as InputEventMouseButton).position)
			if n >= 0:
				_pick(n)
				accept_event()
		elif event.is_action_pressed("ui_left", true):
			_pick(_level - 1)
			accept_event()
		elif event.is_action_pressed("ui_right", true):
			_pick(_level + 1)
			accept_event()

	func _draw() -> void:
		var top := (size.y - BAR.y) * 0.5
		for n in GraphicsQuality.LEVELS.size():
			var bar := Rect2(n * (BAR.x + GAP), top, BAR.x, BAR.y)
			draw_rect(bar, Color(LIT, 0.85) if n <= _level else Color(1, 1, 1, 0.12))
			if n == _over:
				draw_rect(bar.grow(1.0), Color(1, 1, 1, 0.5), false, 1.0)
		if has_focus():
			draw_rect(Rect2(-5, top - 5, 5 * (BAR.x + GAP) + 5, BAR.y + 10), Color(LIT, 0.6), false, 1.0)
		var shown := _over if _over >= 0 else _level
		draw_string(get_theme_default_font(), Vector2(NAME_AT, top + BAR.y - 2.0), GraphicsQuality.NAMES[GraphicsQuality.LEVELS[shown]],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TEXT if _level == _base else LIT)
