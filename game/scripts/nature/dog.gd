class_name Dog
extends Animal
## What every dog of the town does, the stray and those that belong to somebody:
## bark, shake the rain out of its coat, find a roof, mind thunder, and hold still
## for whoever pats it (E). What it does with its day is in StrayDog and PetDog.

const USUAL := 0.463                 # metres between its feet: the dog the sounds and the breath were made for

var voice := 1.0                     # how high it barks
var _mood := "idle"
var _t := 0.0
var _barked := 6.0                   # seconds until it barks at something again
var _barks: Array = []               # seconds until the next ones are heard
var _wet := 0.0
var _way_age := 0.0


## Its body, by the kind of dog it is (projects/09-nature/pets.py).
func be(which: String, manager: Wildlife, tint := Color.WHITE) -> void:
	drawn = 65.0
	setup(which, manager, "", tint)
	long = float(facts[which].get("long", USUAL))
	grown = long / USUAL
	nimble = 4.2 / lerpf(1.0, grown, 0.4)
	quick = 5.0
	rest = "stand"
	add_to_group(Usable.GROUP)


## What the time does: called first in every `think`.
func _pass(dt: float) -> void:
	_t -= dt
	_barked -= dt
	_way_age += dt
	_wet = move_toward(_wet, 1.0 if wild.rain > 0.1 and not map.covered(position.x, position.z) else 0.0, dt / (12.0 if wild.rain > 0.1 else 60.0))


## The clip for going this fast.
func gait(metres_a_second: float) -> String:
	var how: Dictionary = facts[kind]["speeds"]
	return "walk" if metres_a_second < float(how["walk"]) * 1.75 else ("trot" if metres_a_second < float(how["trot"]) * 1.75 else "run")


## `seldom`: seconds until it may bark at something else, from and to.
func _bark_at(at: Vector3, seldom := Vector2(14.0, 34.0)) -> void:
	_barked = rng.randf_range(seldom.x, seldom.y)
	if on_way():
		stop()
	speed = 0.0
	yaw = lerp_angle(yaw, way_to(at), 0.7)
	act("bark")
	_barks = [0.14, 0.48, 0.93]           # with the three in the clip


func _shake() -> void:
	_wet = 0.0
	act("shake")
	cry("dog_shake", -5.0 + 6.0 * minf(grown - 1.0, 0.0), 1.0 / lerpf(1.0, grown, 0.35), 4.0)
	_t = 1.5


func _whine(db := -6.0) -> void:
	cry("dog_whine", db, rng.randf_range(0.95, 1.06) * lerpf(1.0, voice, 0.6), 5.0)


## Round a car that stands there; and no other way until it is past it.
func held_up(car: StreetCar) -> void:
	if go_round(car, 0.75):
		_way_age = -5.0 / maxf(pace, 0.8)


## Thunder, near enough to mind (wildlife.gd).
func thunder() -> void:
	pass


func _process(delta: float) -> void:
	super(delta)
	for i in range(_barks.size() - 1, -1, -1):
		_barks[i] -= delta
		if _barks[i] <= 0.0:
			_barks.remove_at(i)
			cry("dog_bark_%d" % (rng.randi() % 3), -1.0 + 5.0 * minf(grown - 1.0, 0.0), voice, 9.0 * lerpf(1.0, grown, 0.5))


# --- E --------------------------------------------------------------------------------

func use_reach() -> float:
	return 1.9


func use_at() -> Vector3:
	return position + Vector3(0, 0.2 + 0.3 * grown, 0)
