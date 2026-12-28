class_name TextureDiet
extends Node
## Smaller pictures on the lower graphics levels ("texture_side" in graphics_quality.gd).
##
## The town's pictures take a gigabyte, most of the memory the game needs, and a weak PC has it neither to spare nor the
## time to read it. Every picture comes with halved copies of itself (its mipmaps), the largest first. When the world is
## loaded on one of the lower levels, `Loader` steps in for the engine's own and reads a picture from the first copy that
## is small enough; what is larger never leaves the disk. When the level changes while the game runs, the pictures are
## changed one after the other, a few in each frame.

## Sheets of many small things, faces, and what somebody reads, get twice as much. Not their bumps and their gloss.
const SHEETS: Array[String] = ["atlas", "cards", "poster", "sign_", "notice", "paper", "plates", "letter", "label", "face", "head"]
const RELIEF: Array[String] = ["_nor", "_n.", "_orm", "_arm", "_rough"]
const HEADER := 52                   # bytes before the first copy in a .ctex file
const BLOCK := {                     # bytes that hold four by four pixels
	Image.FORMAT_DXT1: 8, Image.FORMAT_DXT3: 16, Image.FORMAT_DXT5: 16, Image.FORMAT_RGTC_R: 8, Image.FORMAT_RGTC_RG: 16,
	Image.FORMAT_BPTC_RGBA: 16, Image.FORMAT_BPTC_RGBF: 16, Image.FORMAT_BPTC_RGBFU: 16,
}
const A_FRAME := 5                   # milliseconds of each frame for pictures that have to change
const AT_ONCE := 8                   # so many are on their way from the disk

static var side := 0                 # no picture is wider than this now; 0: as they were made
static var _loader: Loader
static var _files := {}              # picture -> the file the engine made of it
static var _made: Array[Array] = []  # [what the game made itself (weak), what makes it again]
static var _lock := Mutex.new()

var _level := -1
var _todo: Array = []                # pictures by path, or a row of _made
var _much := 1
var _coming: Array[Read] = []


## Before the world is loaded.
static func begin() -> void:
	side = GraphicsQuality.value("texture_side")
	if side > 0 and _loader == null:
		_loader = Loader.new()
		ResourceLoader.add_resource_format_loader(_loader, true)


## Afterwards: another level, other pictures.
static func follow(main: Node) -> void:
	var diet := TextureDiet.new()
	diet.name = "TextureDiet"
	diet.process_mode = Node.PROCESS_MODE_ALWAYS
	diet._level = GraphicsQuality.revision
	main.add_child(diet)


static func end() -> void:
	if _loader:
		ResourceLoader.remove_resource_format_loader(_loader)
		_loader = null
	_files.clear()
	_made.clear()
	side = 0


## A picture the game makes for itself: `make` returns the whole Image, and is asked again when the level changes.
static func made(make: Callable) -> ImageTexture:
	var image: Image = make.call()
	if image == null:
		return null
	var texture := ImageTexture.create_from_image(_fit(image))
	_made.append([weakref(texture), make])
	return texture


## The whole of a picture, whatever this level shows of it: for what is made out of it and kept on disk.
static func whole(shown: Texture2D) -> Image:
	var file := _file(shown.resource_path, shown)
	var image := read(file, 0) if side > 0 and file != "" else null
	return image if image else shown.get_image()


## A picture some sixteen pixels wide, for who wants to know what colour it has.
static func thumb(shown: Texture2D) -> Image:
	var file := _file(shown.resource_path, shown)
	var image := read(file, 16) if file != "" else null
	if image == null:
		image = shown.get_image()
	if image == null:
		return null
	image = image.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	if maxi(image.get_width(), image.get_height()) > 16:
		image.resize(mini(image.get_width(), 16), mini(image.get_height(), 16), Image.INTERPOLATE_BILINEAR)
	return image


static func _fit(image: Image) -> Image:
	while side > 0 and image.has_mipmaps() and maxi(image.get_width(), image.get_height()) > side:
		image.shrink_x2()
	return image


static func _file(picture: String, shown: Texture2D) -> String:
	if shown is CompressedTexture2D:
		return (shown as CompressedTexture2D).load_path
	return _files.get(picture, "")


## How wide a picture may be.
static func limit(picture: String) -> int:
	var called := picture.get_file()
	var holds := func(word: String) -> bool: return called.contains(word)
	return side * 2 if SHEETS.any(holds) and not RELIEF.any(holds) else side


## The picture in this file with nothing wider than `most`, or null if it cannot be made smaller that way.
static func read(file: String, most: int) -> Image:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() < HEADER or f.get_buffer(4) != PackedByteArray([0x47, 0x53, 0x54, 0x32]):      # GST2
		return null
	f.seek(36)
	var packed := f.get_32()
	var wide := f.get_16()
	var high := f.get_16()
	var copies := f.get_32()
	var format := f.get_32()
	if packed != 0 or copies == 0 or not BLOCK.has(format):
		return null
	var skip := 0
	while most > 0 and maxi(wide, high) > most and wide % 8 == 0 and high % 8 == 0:      # a block stays whole
		skip += ceili(wide / 4.0) * ceili(high / 4.0) * int(BLOCK[format])
		wide >>= 1
		high >>= 1
	if skip == 0 and most > 0:
		return null
	f.seek(HEADER + skip)
	return Image.create_from_data(wide, high, true, format, f.get_buffer(f.get_length() - f.get_position()))


# --- While the game runs ---------------------------------------------------------------

func _process(_delta: float) -> void:
	if _level != GraphicsQuality.revision:
		_level = GraphicsQuality.revision
		var wanted: int = GraphicsQuality.value("texture_side")
		if wanted != side:
			side = wanted
			_made = _made.filter(func(row: Array) -> bool: return (row[0] as WeakRef).get_ref() != null)
			_todo.assign(_made)
			_todo.append_array(_all("res://assets"))       # first, from the back: the others are made out of these
			_much = _todo.size()
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < A_FRAME and _next():
		pass


## How much is still to be changed, 0..1.
func left() -> float:
	return float(_todo.size() + _coming.size()) / maxi(_much, 1)


## One step. False when there is nothing to do or the disk has not answered yet.
func _next() -> bool:
	if not _coming.is_empty() and WorkerThreadPool.is_task_completed(_coming[0].task):
		var here: Read = _coming.pop_front()
		WorkerThreadPool.wait_for_task_completion(here.task)
		_change(here.picture, here.image)
		return true
	if _coming.size() >= AT_ONCE or _todo.is_empty():
		return false
	if _todo[-1] is Array:
		if not _coming.is_empty():
			return false
		var row: Array = _todo.pop_back()
		_change(row, _fit((row[1] as Callable).call()))      # not in a task: what one of those loads, the engine never lets go of
		return true
	var picture: String = _todo.pop_back()
	var file := _file(picture, ResourceLoader.get_cached_ref(picture)) if ResourceLoader.has_cached(picture) else ""
	if file != "":
		var next := Read.new()
		next.picture = picture
		next.task = WorkerThreadPool.add_task(next.fetch.bind(file, limit(picture)))
		_coming.append(next)
	return true


class Read:
	var picture := ""
	var image: Image
	var task := -1

	func fetch(file: String, most: int) -> void:
		image = TextureDiet.read(file, most)


func _change(what: Variant, image: Image) -> void:
	var shown: Texture2D = (what[0] as WeakRef).get_ref() if what is Array else ResourceLoader.get_cached_ref(what)
	if shown is ImageTexture and image:
		(shown as ImageTexture).set_image(image)
	elif shown is CompressedTexture2D:
		var whole := shown as CompressedTexture2D
		if image and side > 0:
			RenderingServer.texture_replace(whole.get_rid(), RenderingServer.texture_2d_create(image))
		elif side == 0:
			whole.load(whole.load_path)


func _all(folder: String) -> Array:
	var found := []
	for entry in ResourceLoader.list_directory(folder):
		if entry.ends_with("/"):
			found.append_array(_all(folder.path_join(entry.trim_suffix("/"))))
		elif entry.get_extension() in ["png", "jpg", "jpeg", "webp"]:
			found.append(folder.path_join(entry))
	return found


func _exit_tree() -> void:
	for one in _coming:
		WorkerThreadPool.wait_for_task_completion(one.task)


# --- While the world is loaded -----------------------------------------------------------

## Asked before the engine's own loader for every picture.
class Loader extends ResourceFormatLoader:
	func _get_recognized_extensions() -> PackedStringArray:
		return ["ctex"]

	func _recognize_path(path: String, _type: StringName) -> bool:
		return TextureDiet.side > 0 and path.get_extension() == "ctex"

	func _handles_type(type: StringName) -> bool:
		return ClassDB.is_parent_class(type, "Texture2D")

	func _get_resource_type(path: String) -> String:
		return "CompressedTexture2D" if path.get_extension() == "ctex" else ""

	func _load(path: String, original_path: String, _use_sub_threads: bool, _cache_mode: int) -> Variant:
		var image := TextureDiet.read(path, TextureDiet.limit(original_path))
		if image == null:                # small enough, or not made of blocks: whole, as ever
			var whole := CompressedTexture2D.new()
			var error := whole.load(path)
			return whole if error == OK else error
		TextureDiet._lock.lock()
		TextureDiet._files[original_path] = path
		TextureDiet._lock.unlock()
		return ImageTexture.create_from_image(image)
