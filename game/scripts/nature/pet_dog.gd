class_name PetDog
extends Dog
## A dog that belongs to somebody (Wildlife.DOGS). It has a bed under a roof, a
## yard to look round in, and people. By night and in the rain it lies there; by
## day it goes its rounds. Each has a way of its own with strangers:
##
##   friendly   comes to the fence, bows, would like to play
##   watchful   stands in the way and barks, until it has smelt a hand that was held still (E)
##   small      barks at whoever goes by, from the safety of its porch
##   old        sleeps. Thunder, shots and strangers are all one to it
##
## One whose person goes out goes with them, on the leash or at their heels, and
## is at home when they are.

const LEASH := 1.75
const ROOM := 1.15                   # metres round its person in which it noses about while they stand

var called := ""                     # its name, and the word for it in talk.json
var people: Array[Townsperson] = []
var manner := "friendly"
var minds := 8.0                     # metres from which it minds a stranger
var area := Rect2()                  # it goes no farther than this: x, z
var beds: Array = []                 # [Vector3, yaw]
var spots: Array[Vector3] = []       # where there is something to smell
var hours := Vector2(0.0, 24.0)
var known := false                   # it has smelt the player's hand
var leash: Leash
var hook := Vector3.ZERO             # where the leash is hooked in, seen from the neck bone

var _with: Townsperson               # goes where they go
var _bed := 0
var _keen := 0.0                     # seconds it still finds the player interesting
var _dull := 0.0                     # and seconds until it does again
var _still := 0.0                    # seconds the player has stood still beside it
var _content := 0.0                  # seconds it still thinks about having been patted
var _said := 0                       # how often it has barked at them
var _sniffs := 0
var _settled := 0.0                  # seconds its person has stood where they stand
var _neck_bone := -1


func ready_to_go(manager: Wildlife, data: Dictionary) -> void:
	collar = data.get("collar", collar)
	be(data["kind"], manager, data.get("tint", Color.WHITE))
	called = String(data["name"]).to_lower()
	name = data["name"]
	voice = data.get("voice", 1.0)
	manner = data.get("manner", manner)
	minds = data.get("minds", minds)
	area = data.get("area", Rect2())
	hours = data.get("hours", hours)
	if data.has("asleep"):
		can_sleep_as(data["asleep"])
	for who: String in data["people"]:
		var p := wild.folk.person(who) if wild.folk else null
		if p:
			people.append(p)
	for b: Array in data.get("beds", []):
		beds.append([map.on_ground(b[0], b[1]), deg_to_rad(b[2])])
	for s: Vector2 in data.get("spots", []):
		spots.append(map.on_ground(s.x, s.y))
	if data.has("goes_with") and wild.folk:
		_with = wild.folk.person(data["goes_with"])
	if data.get("leash", false) and _with:
		leash = Leash.new()
		leash.long = LEASH
		leash.visible = false
		add_child(leash)
		_neck_bone = skeleton.find_bone("neck")
		var at: Array = facts[kind].get("collar", [0.0, 0.2, 0.15])
		hook = skeleton.get_bone_global_rest(_neck_bone).affine_inverse() * Vector3(at[0], at[1], at[2])
	_come_or_go(true)


# --- Where it is -------------------------------------------------------------------------

func _out_with() -> bool:
	return _with != null and _with.visible


## Out when its person is out, or when it is its time; and nobody sees it come or go. True if it is there at all.
func _come_or_go(at_once := false) -> bool:
	if _out_with():
		if not visible or (position.distance_to(_with.position) > 24.0 and (at_once or unwatched())):
			_beside_person()
		return true
	if beds.is_empty():                                # only ever seen with its person
		visible = false
		return false
	var h := wild.hour
	var here := h >= hours.x and h < hours.y if hours.x <= hours.y else h >= hours.x or h < hours.y
	if here != visible and (at_once or unwatched(14.0)):
		visible = here
	if here and (at_once or (_mood == "with" and position.distance_to(beds[0][0]) > 30.0 and unwatched())):
		_in_bed(0)
	return visible


func _beside_person() -> void:
	var p := map.near(_with.position, 1.0, [WalkMap.PAVED, WalkMap.SOFT, WalkMap.BOARDS], rng, 0.55)
	put(p if p != Vector3.INF else _with.position, _with.rotation.y)
	visible = true
	_mood = "with"
	rest = "stand"
	_t = 1.0


func _in_bed(which: int) -> void:
	sleep(false)
	_bed = which
	put(beds[which][0], beds[which][1])
	_mood = "bed"
	_lie_down()


func _lie_down() -> void:
	var tired := manner == "old" or not wild.day or wild.rain > 0.1
	rest = "lie" if rng.randf() < (0.75 if tired else 0.35) else "down"
	_t = rng.randf_range(40.0, 110.0) if tired else rng.randf_range(15.0, 45.0)


# --- Its mind ----------------------------------------------------------------------------------

func think(dt: float) -> void:
	_pass(dt)
	_content = maxf(_content - dt, 0.0)
	_dull = maxf(_dull - dt, 0.0)
	_still = _still + dt if gap < 2.4 and wild.guest_speed < 0.5 else 0.0
	if not _come_or_go():
		return
	if asleep:
		if (wild.day and wild.rain < 0.1 and _t <= 0.0 and unwatched()) or _out_with():
			sleep(false)
			_mood = "bed"
			_lie_down()
		return
	if acting():
		return
	watch = wild.guest + Vector3(0, 1.3, 0) if wild.guest != Vector3.INF and gap < maxf(minds, 7.0) and manner != "old" else Vector3.INF
	head_free = 1.0
	wag(1.0 if _content > 0.0 else 0.0)
	if _out_with():
		_keep_by_person(dt)
		return
	if _mood == "with":                                # they have gone in: home
		_to_bed("trot")
	if _wet > 0.35 and map.covered(position.x, position.z) and not on_way():
		_shake()
		return
	if _mood != "bed" and _mood != "to bed" and _mood != "afraid" and wild.rain > 0.12:
		_to_bed("trot")
	if _content > 0.0:
		if not on_way() and manner != "old":
			rest = "sit"
		return
	if _mood != "afraid" and _notices():
		return
	_routine()


## Someone is there. True while that keeps it busy.
func _notices() -> bool:
	if wild.guest == Vector3.INF or manner == "old":
		return false
	var near := gap < minds * (1.35 if _mood in ["meet", "warn"] else 1.0)
	if not near:
		if _mood in ["meet", "warn"]:
			_mood = "look"
			_t = 3.0
			_said = 0
		return false
	if manner == "friendly" or known:
		if _dull > 0.0 or (wild.rain > 0.12 and not map.covered(wild.guest.x, wild.guest.z)):
			return false
		if _mood != "meet":
			_mood = "meet"
			_keen = rng.randf_range(16.0, 30.0)
		_meet()
	else:
		if _mood != "warn":
			_mood = "warn"
			_barked = minf(_barked, 0.4)
		_warn()
	return true


## The nearest place to them it may go to, no nearer than `least`.
func _toward_guest(least: float) -> Vector3:
	var to := Vector2(wild.guest.x, wild.guest.z)
	var me := Vector2(position.x, position.z)
	if me.distance_to(to) > 0.01:
		to += (me - to).normalized() * least
	if area.has_area():
		to = to.clamp(area.position, area.end)
	for i in 5:                                        # not into the flower bed: a little back towards itself
		if map.open(to.x, to.y):
			return map.on_ground(to.x, to.y)
		to = to.lerp(me, 0.25)
	return Vector3.INF


func _meet() -> void:
	_keen -= 0.14
	if _keen <= 0.0:
		_dull = rng.randf_range(35.0, 80.0)
		_mood = "look"
		_t = 2.0
		return
	wag(1.0 if gap < 3.0 else 0.6)
	var to := _toward_guest(1.0)
	var off := Vector2(to.x - position.x, to.z - position.z).length() if to != Vector3.INF else 0.0
	if off > 0.7 and _way_age > 0.5 and (gap > 1.7 or on_way()):
		_way_age = 0.0
		rest = "stand"
		var fast := clampf(0.6 + off * 0.8, 0.7, 4.0) * lerpf(1.0, grown, 0.5)
		go(to, gait(fast), fast)
	elif not on_way():
		if absf(angle_difference(yaw, way_to(wild.guest))) > 0.7 and facing == INF:
			rest = "stand"
			facing = way_to(wild.guest)
		elif _barked <= 0.0:
			_barked = rng.randf_range(5.0, 11.0)
			if rng.randf() < 0.65 and grown < 1.1:
				act("beg")                                 # come on, then
			elif manner == "small" or gap > 2.5:
				_bark_at(wild.guest, Vector2(8.0, 16.0))
		else:
			rest = "sit" if _still > 1.5 else "stand"


func _warn() -> void:
	var to := _toward_guest(2.6 if manner == "watchful" else 1.6)
	var off := Vector2(to.x - position.x, to.z - position.z).length() if to != Vector3.INF else 0.0
	rest = "stand"
	if _still > 2.0 and gap < 2.2:                     # it waits what that hand is about
		watch = wild.guest + Vector3(0, 0.8, 0)
		return
	if _barked <= 0.0 and absf(angle_difference(yaw, way_to(wild.guest))) < 0.9:
		_said += 1
		_bark_at(wild.guest, Vector2(1.8, 3.8) if _said % 4 != 0 else Vector2(6.0, 12.0))
	elif off > 0.8 and _way_age > 0.4 and _said > 0:                         # and nearer, between one and the next
		_way_age = 0.0
		var fast := clampf(off * 1.5, 1.2, 4.5) * lerpf(1.0, grown, 0.5)
		go(to, gait(fast), fast)
	elif not on_way() and facing == INF and absf(angle_difference(yaw, way_to(wild.guest))) > 0.6:
		facing = way_to(wild.guest)


## A day of its own.
func _routine() -> void:
	match _mood:
		"to bed", "afraid":
			if not on_way():
				if _mood == "to bed" or _t <= 0.0:
					_mood = "bed"
					_lie_down()
				elif rest != "lie":
					rest = "lie"
					facing = beds[_bed][1]
		"bed":
			head_free = 0.0 if rest == "lie" and gap > 5.0 else 1.0
			if rest == "lie" and gap < 6.0 and wild.guest_speed > 0.6 and manner != "old":
				rest = "down"                              # who is that
			if _sleeper and unwatched() and (not wild.day or manner == "old" or wild.rain > 0.1) and rng.randf() < 0.1:
				sleep(true)
				_t = rng.randf_range(120.0, 400.0)
			elif _t <= 0.0:
				if spots.is_empty() or not wild.day or wild.rain > 0.1 or rng.randf() < 0.35:
					_lie_down()
				else:
					_next_spot()
		"round":
			if not on_way():
				_mood = "smell"
				_sniffs = rng.randi_range(1, 3)
		"smell":
			head_free = 0.0
			if not on_way():
				_sniffs -= 1
				var p := map.near(position, 0.9, [WalkMap.SOFT, WalkMap.PAVED, WalkMap.BOARDS], rng, 0.3) if _sniffs > 0 else Vector3.INF
				if p != Vector3.INF and (not area.has_area() or area.grow(0.5).has_point(Vector2(p.x, p.z))):
					go(p, "sniff", float(facts[kind]["speeds"]["sniff"]))
				else:
					_mood = "look"
					rest = "sit" if rng.randf() < 0.45 else "stand"
					_t = rng.randf_range(3.0, 10.0)
		_:
			if _t <= 0.0 and not on_way():
				if wild.day and rng.randf() < 0.6 and not spots.is_empty():
					_next_spot()
				else:
					_to_bed("walk")


func _next_spot() -> void:
	var to: Vector3 = spots[rng.randi() % spots.size()]
	var trots := rng.randf() < 0.4 and manner != "old"
	rest = "stand"
	_mood = "round" if to.distance_to(position) > 0.6 and go(to, "trot" if trots else "walk") else "smell"


func _to_bed(how: String) -> void:
	if beds.is_empty():
		return
	_bed = 0
	for i in beds.size():                              # the nearest that is dry
		if beds[i][0].distance_to(position) < beds[_bed][0].distance_to(position) - 1.0:
			_bed = i
	_mood = "to bed"
	rest = "stand"
	if beds[_bed][0].distance_to(position) > 0.35 and not go(beds[_bed][0], how):
		if unwatched():
			_in_bed(_bed)


func arrived() -> void:
	if _mood in ["to bed", "afraid"] and not beds.is_empty():
		facing = beds[_bed][1]


# --- With its person ----------------------------------------------------------------------------

func _keep_by_person(dt: float) -> void:
	_mood = "with"
	var p := _with
	var from := Vector2(position.x - p.position.x, position.z - p.position.z)
	var ahead := Vector3(sin(p.rotation.y), 0.0, cos(p.rotation.y))
	var right := ahead.cross(Vector3.UP)
	var goes := p.state in ["walk", "run", "wait"]
	var reach := ROOM if leash else 3.2
	if goes or from.length() > reach + 0.35:
		_settled = 0.0
		rest = "stand"
		if _way_age < 0.28:
			return
		_way_age = 0.0
		var pace_now := p._speed
		var to := p.position + (right * 0.55 + ahead * (0.35 + pace_now * 0.7) if leash else -ahead * 1.3 + right * 0.4)
		if not goes:
			to = p.position + Vector3(from.x, 0, from.y).normalized() * reach * 0.8
		if not map.open(to.x, to.z):
			to = p.position - ahead * 0.7
		var need := Vector2(to.x - position.x, to.z - position.z)
		if need.length() < 0.12:
			return
		var way := PackedVector3Array([position])
		var side := Vector2(p.position.x, p.position.z) - Geometry2D.get_closest_point_to_segment(Vector2(p.position.x, p.position.z),
			Vector2(position.x, position.z), Vector2(to.x, to.z))
		if side.length() < 0.34:                           # round behind their legs, not through them
			way.append(map.on_ground(p.position.x - ahead.x * 0.75, p.position.z - ahead.z * 0.75))
		way.append(map.on_ground(to.x, to.z))
		var fast := clampf(pace_now + (need.length() - pace_now * 0.7) * 1.2, 0.35, 5.5)
		if need.length() > 5.0 or not map.clear(position, to):
			if not go(to, gait(fast), fast):
				follow(way, gait(fast), fast)
		else:
			follow(way, gait(fast), fast)
		return
	_settled += dt
	if p.state in ["duck", "up"]:                      # down with them
		stop()
		rest = "lie"
		return
	if on_way():
		return
	if p.state == "chat" or _content > 0.0:
		rest = "sit"
		if facing == INF and absf(angle_difference(yaw, way_to(wild.guest))) > 0.9:
			facing = way_to(wild.guest)
		return
	if _t > 0.0:
		return
	var roll := rng.randf()
	if roll < 0.40 or _settled < 3.0:                  # what has been here
		var to := map.near(p.position, reach, [WalkMap.PAVED, WalkMap.SOFT, WalkMap.BOARDS], rng, 0.5)
		rest = "stand"
		_t = rng.randf_range(1.0, 3.5)
		if to != Vector3.INF and map.clear(position, to):
			go(to, "sniff", float(facts[kind]["speeds"]["sniff"]) * 1.3)
	else:
		var tired := _settled > 40.0 or p.state == "sit"
		rest = "down" if tired and roll < 0.85 else ("sit" if roll < 0.80 else "stand")
		_t = rng.randf_range(20.0, 60.0) if rest == "down" else rng.randf_range(5.0, 16.0)


## Round the legs of its person, not through them; and the strap goes from their right hand to the collar.
func _process(delta: float) -> void:
	super(delta)
	if not visible or not _out_with():
		if leash:
			leash.visible = false
		return
	var off := Vector2(position.x - _with.position.x, position.z - _with.position.z)
	var least := 0.24 + long * 0.35
	if off.length() < least:
		var out := off.normalized() if off.length() > 0.01 else Vector2(-cos(_with.rotation.y), sin(_with.rotation.y))
		off = off.lerp(out * least, 1.0 - exp(-14.0 * delta))
		position.x = _with.position.x + off.x
		position.z = _with.position.z + off.y
	if leash == null:
		return
	leash.visible = wild.eye.distance_to(position) < 38.0
	if not leash.visible:
		return
	var hand := _with.body._hand("R").global_transform
	var at := skeleton.global_transform * (skeleton.get_bone_global_pose(_neck_bone) * hook)
	leash.hang(hand.origin + hand.basis.orthonormalized() * Vector3(0.075, 0.02, 0.0), at, position.y, wild.eye)


# --- Loud things -------------------------------------------------------------------------------------

func thunder() -> void:
	if manner == "old" or asleep or acting() or not visible:
		return
	if rng.randf() < 0.6 and manner != "watchful":
		_whine()
	if _out_with():
		rest = "lie" if not on_way() else rest
		_t = maxf(_t, 5.0)
	elif not beds.is_empty() and _mood != "bed":
		_be_afraid()


func startle(at: Vector3) -> void:
	if manner == "old" or not visible or at.distance_to(position) > 60.0:
		return
	if asleep:
		sleep(false)
		_mood = "bed"
		rest = "down"
		_t = 20.0
	if _out_with():
		_whine()
		return
	if manner == "watchful" and at.distance_to(position) > 8.0:
		_bark_at(at, Vector2(2.0, 4.0))
		_mood = "look"
		_t = 12.0
	elif not beds.is_empty():
		_be_afraid()


func _be_afraid() -> void:
	_to_bed("run")
	_mood = "afraid"
	_t = rng.randf_range(25.0, 50.0)
	_content = 0.0


# --- E ---------------------------------------------------------------------------------------------------

func _by_name() -> String:
	for p in people:
		if Talk.has_told(p.who, called):
			return String(name)
	return "the old dog" if manner == "old" else ("the little dog" if grown < 0.6 else "the dog")


func use_hint() -> String:
	if acting() or speed > 0.6 or _content > 9.0:
		return ""
	if manner == "watchful" and not known and not asleep:
		return "hold out a hand" if _still > 1.2 else ""
	return "pat " + _by_name()


func use(_player: Node3D) -> void:
	Talk.learn(called)
	known = true
	_said = 0
	_content = 12.0
	_keen = maxf(_keen, 14.0)
	if asleep:
		return                                         # it does not even open an eye
	stop()
	if manner != "old":
		rest = "sit"
		facing = way_to(wild.guest)
	wag(1.0)
	if rng.randf() < 0.35 and manner != "old":
		_whine(-12.0)
