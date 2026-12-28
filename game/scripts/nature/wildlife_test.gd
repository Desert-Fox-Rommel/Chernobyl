class_name WildlifeTest
extends RefCounted
## `-- --world=town --wildlife-selftest`: the animals of the town.
##
## The walk map still agrees with the town's collision; nobody stands in a wall
## or walks through one in some minutes of their day; deer run and are gone;
## the dog comes along when it has been patted; those that belong to somebody
## live as they should (on the leash, on the porch, before the garage); a cat
## purrs, sleeps, and wakes for a shot; pigeons go up and come down; a squirrel
## climbs; owls are out by night and pigeons on the roofs;
## the horn gets a rabbit out of the road, and the traffic comes round with all of
## them about.

const TICK := 1.0 / 30.0

static var ok := true
static var _shrunk := 0.0


static func say(good: bool, what: String) -> void:
	ok = ok and good
	print("TEST wildlife %s: %s" % ["PASS" if good else "FAIL", what])


static func run(world: Node3D) -> void:
	await world.get_tree().create_timer(2.0).timeout
	var main := world.get_tree().current_scene
	var w := world.get_node("Wildlife") as Wildlife
	var player := main.get("player") as CharacterBody3D
	player.set_physics_process(false)
	w.process_mode = Node.PROCESS_MODE_DISABLED             # _live() moves them
	player.global_position = Vector3(3.0, 0.5, -3.0)
	_same_ground(w)
	_everyone_here(w)
	_room_to_sit(w)
	_a_while(w, 13.0, 45.0)
	_pigeons(w, player)
	_squirrel(w, player)
	_cat(w, player)
	_dog(w, player)
	_pets(w, player)
	_walter(w, player)
	_sleepers(w, player)
	_thunder(w)
	_deer(w, player)
	_night(w, main)
	# Time does not pass for the people in what follows: whoever is crossing the road would stand there for ever.
	var folk := w.get_tree().get_nodes_in_group("townsfolk").filter(func(p: Node3D) -> bool: return p.visible)
	for p: Node3D in folk:
		p.visible = false
	_rabbit_in_the_road(w)
	_traffic(w, player)
	for p: Node3D in folk:
		p.visible = true
	say(_shrunk < 0.01, "their bones keep their size (off by %.4f at most)" % _shrunk)
	print("TEST wildlife-selftest passed: ", ok)
	world.get_tree().quit(0 if ok else 1)


## The map was baked from this very town: a few thousand places, looked at again.
static func _same_ground(w: Wildlife) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var space := w.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var seen := 0
	var off := 0
	var worst := ""
	while seen < 4000:
		var i := rng.randi() % WalkMap.WIDE
		var j := rng.randi() % WalkMap.DEEP
		var x := WalkMap.X0 + (i + 0.5) * WalkMap.STEP
		var z := WalkMap.Z0 + (j + 0.5) * WalkMap.STEP
		if not w.map.open(x, z):
			continue
		seen += 1
		var y := w.map.height(x, z)
		ray.from = Vector3(x, y + 0.7, z)
		ray.to = Vector3(x, y - 1.0, z)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf((hit["position"] as Vector3).y - y) > 0.12:
			off += 1
			worst = "%.1f, %.1f (%.2f for %.2f)" % [x, z, (hit["position"] as Vector3).y if hit else NAN, y]
	say(off < seen * 0.012, "the walk map lies on the ground at %d of %d places%s" % [seen - off, seen, ", last not at " + worst if off else ""])
	var way := w.map.path(Vector3(1.8, 0, 4.0), Vector3(-60.0, 0, -35.0))
	var long := 0.0
	for k in range(1, way.size()):
		long += way[k].distance_to(way[k - 1])
	say(way.size() > 2 and long > 70.0 and long < 160.0, "a way from number 14 to the allotments: %.0f m in %d pieces" % [long, way.size()])


static func _everyone_here(w: Wildlife) -> void:
	var count := {}
	for a in w.animals:
		count[a.kind] = int(count.get(a.kind, 0)) + 1
	say(count.get("deer", 0) == 4 and count.get("rabbit", 0) >= 6 and count.get("squirrel", 0) >= 4 and w.animals.filter(func(a: Animal) -> bool: return a is Cat).size() == Wildlife.CATS.size()
		and w.dogs.size() == Wildlife.DOGS.size() + 1 and count.get("dog_terrier", 0) == 1 and count.get("screech_owl", 0) == 1 and count.get("barn_owl", 0) == 1, "out there: %s" % count)
	var kinds := {}
	for f in w.birds.flocks:
		kinds[f.kind] = int(kinds.get(f.kind, 0)) + f.birds.size()
	say(kinds.get("pigeon", 0) == 23 and kinds.get("sparrow", 0) >= 20 and kinds.get("crow", 0) >= 20, "birds: %s" % kinds)


## Nothing that one sees stands where they sit and sleep. The walk map does not know the pots and planters
## that came to the porches later: a cat once sat in the middle of one.
static func _room_to_sit(w: Wildlife) -> void:
	var seats := []                                     # [whose, its frame, the room it takes]
	for a in w.animals:
		var at: Array = (a as Cat).spots if a is Cat else ((a as PetDog).beds if a is PetDog else [])
		var size := (Vector3(0.20, 0.26, 0.50) if a is Cat else Vector3(0.28, 0.24, 1.0)) * a.grown
		for s: Array in at:
			seats.append([a.name, Transform3D(Basis(Vector3.UP, s[1]), s[0]), AABB(Vector3(-size.x * 0.5, 0.045, -size.z * 0.5), size)])
	var taken := []
	for g: GeometryInstance3D in w.main.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or w.is_ancestor_of(g):
			continue
		var mesh: Mesh = null
		var frames: Array[Transform3D] = []
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
			frames = [g.global_transform]
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and DisplayServer.get_name() != "headless":   # a run without a screen forgets where they stand
			var mm := (g as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			if mm.transform_format == MultiMesh.TRANSFORM_3D and mm.instance_count < 4000:
				for i in mm.instance_count:
					frames.append(g.global_transform * mm.get_instance_transform(i))
		if mesh == null or mesh.get_aabb().get_longest_axis_size() > 14.0:      # whole streets of walls and ground
			continue
		for f in frames:
			var box := f * mesh.get_aabb()
			for seat: Array in seats:
				if box.intersects((seat[1] as Transform3D) * (seat[2] as AABB)) and _inside(mesh, (seat[1] as Transform3D).affine_inverse() * f, seat[2]) > 8:
					taken.append("%s in %s at %s" % [seat[0], g.name, (seat[1] as Transform3D).origin.snapped(Vector3.ONE * 0.01)])
	say(seats.size() > 30 and taken.is_empty(), "nothing stands in the %d places where cats sit and dogs sleep %s" % [seats.size(), taken if taken else ""])


## How many triangles of a mesh have a corner in the box.
static func _inside(mesh: Mesh, frame: Transform3D, box: AABB) -> int:
	var many := 0
	var corners := mesh.get_faces()
	for i in range(0, corners.size(), 3):
		if box.has_point(frame * corners[i]) or box.has_point(frame * corners[i + 1]) or box.has_point(frame * corners[i + 2]):
			many += 1
	return many


static func _set_time(w: Wildlife, hours: float) -> void:
	var presets := w.main.get_node("LightingPresets")
	presets.call("set_time", hours, false)


## Let them live and look after every frame where they are.
static func _a_while(w: Wildlife, hours: float, seconds: float) -> void:
	_set_time(w, hours)
	var bad := {}
	var moved := {}
	var from := {}
	for a in w.animals:
		from[a] = a.position
	var t := 0.0
	while t < seconds:
		_live(w, TICK * 0.5)
		t += TICK
		for a in w.animals:
			if not a.visible or a.held or (a is Deer and (a as Deer).herd.mood == "running"):
				continue
			moved[a] = maxf(float(moved.get(a, 0.0)), a.position.distance_to(from[a]))
			var p := a.position
			if w.map.kind(p.x, p.z) == WalkMap.BLOCKED and w.map.kind(p.x + 0.15, p.z) == WalkMap.BLOCKED and w.map.kind(p.x - 0.15, p.z) == WalkMap.BLOCKED \
					and w.map.kind(p.x, p.z + 0.15) == WalkMap.BLOCKED and w.map.kind(p.x, p.z - 0.15) == WalkMap.BLOCKED:
				bad[a.name] = "%.1f, %.1f" % [p.x, p.z]
			if absf(p.y - w.map.height(p.x, p.z)) > 0.35:
				bad[a.name + " off the ground"] = "%.2f for %.2f" % [p.y, w.map.height(p.x, p.z)]
	say(bad.is_empty(), "%.0f seconds of their day, nobody in a wall or in the air %s" % [seconds, bad if bad else ""])
	var walked := moved.values().filter(func(m: float) -> bool: return m > 0.4).size()
	say(walked >= 5, "%d of them went somewhere" % walked)


## One that dreams in front of a car: the horn wakes it.
static func _rabbit_in_the_road(w: Wildlife) -> void:
	var rabbit := w.animals.filter(func(a: Animal) -> bool: return a is Rabbit)[0] as Rabbit
	var d := w.traffic.drives[0]
	for o in w.traffic.drives:
		o.leg = 0
		o.v = 0.0
		o.s = 20.0 + 14.0 * w.traffic.drives.find(o)
		w.traffic._set_down(o)
	d.s = w.traffic._where(w.traffic.routes[0], Vector2(-75.4, 0.0), 180.0) + 6.0
	d.v = StreetTraffic.CRUISE
	d.resting = false
	w.traffic._set_down(d)
	var home := rabbit.position
	var ahead := w.traffic.routes[0].point(d.s + 22.0)
	rabbit.stop()
	rabbit.put(w.map.on_ground(ahead.x, ahead.z), 0.0)
	rabbit.visible = true
	var t := 0.0
	while t < 12.0 and not rabbit.on_way():
		w.traffic.drive(d, TICK)
		t += TICK
	say(d.v == 0.0 and rabbit.on_way(), "a car stops for a rabbit, and after %.0f s its horn gets it going" % t)
	for i in int(5.0 / TICK):
		rabbit._process(TICK)
		w.traffic.drive(d, TICK)
	say(d.v > 3.0, "then drives on (%.1f m/s, the rabbit %.0f m away)" % [d.v, rabbit.position.distance_to(ahead)])
	rabbit.stop()
	rabbit.put(home)


## Three minutes of cars with the animals about, seen from the front door of number 14.
static func _traffic(w: Wildlife, player: CharacterBody3D) -> void:
	_set_time(w, 11.0)
	player.global_position = Vector3(1.8, 0.05, -0.95)
	w.traffic._clock(true)
	var laps := w.traffic.laps
	var still := {}
	var worst := 0.0
	var why := ""
	for i in int(180.0 / TICK):
		w._process(TICK)
		for a in w.animals:
			a._process(TICK)
		for d in w.traffic.drives:
			if not d.resting:
				w.traffic.drive(d, TICK)
				still[d] = 0.0 if d.v > 0.05 else float(still.get(d, 0.0)) + TICK
				if still[d] > worst:
					worst = still[d]
					why = "%s at %.0f, %.0f, for a %s" % [d.car.kind, d.car.position.x, d.car.position.z, _who_stands_near(d.car) if d.blocker == "person" else d.blocker]
	say(w.traffic.laps - laps >= 5 and worst < 45.0, "in three minutes the cars came round %d times; the longest stop took %.0f s (%s)" % [w.traffic.laps - laps, worst, why])


static func _who_stands_near(car: StreetCar) -> String:
	var nose := car.global_position + car.global_basis.z * car.front
	var near := car.get_tree().get_nodes_in_group("townsfolk") + car.get_tree().get_nodes_in_group("animals")
	near = near.filter(func(n: Node3D) -> bool: return n.visible)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(nose) < b.global_position.distance_to(nose))
	return "%s %.1f m off" % [near[0].name, near[0].global_position.distance_to(nose)] if near else "nobody"


## Let the animals live for so long, or until `done`; returns how long it took. The
## test moves them itself, so this takes a small part of the time it stands for.
static func _live(w: Wildlife, seconds: float, done := Callable()) -> float:
	var t := 0.0
	while t < seconds and not (done.is_valid() and done.call()):
		w._process(TICK)
		for a in w.animals:
			a._process(TICK)
		w.birds._process(TICK)
		t += TICK
		for a in w.animals:
			for i in a.skeleton.get_bone_count():
				var by := a.skeleton.get_bone_pose_scale(i)
				_shrunk = maxf(_shrunk, (by - Vector3.ONE).length())
	return t


static func _pigeons(w: Wildlife, player: CharacterBody3D) -> void:
	var f: Birds.Flock = w.birds.flocks[0]
	player.global_position = f.home + Vector3(9.0, 0.1, 0)
	_live(w, 1.5)
	var still := not f.up
	player.global_position = f.home + Vector3(0.4, 0.1, 0.4)
	var t: float = _live(w, 3.0, func() -> bool: return f.up)
	say(still and f.up, "pigeons leave a man nine metres off alone and go up %.1f s after he walks in" % t)
	_live(w, 3.0)
	var high := 0.0
	for b in f.birds:
		high = maxf(high, b.at.y)
	player.global_position = Vector3(3.0, 0.5, -3.0)
	t = _live(w, 60.0, func() -> bool: return not f.up)
	var low := f.birds.all(func(b: Birds.Bird) -> bool: return absf(b.at.y - w.map.height(b.at.x, b.at.z)) < 0.1)
	say(high > 4.0 and not f.up and low, "%.0f m up in three seconds, all %d down again after %.0f more" % [high, f.birds.size(), t])


static func _squirrel(w: Wildlife, player: CharacterBody3D) -> void:
	var s: Squirrel = null
	for a in w.animals:
		if a is Squirrel and (s == null or a.position.z > 0.0):
			s = a
	s._come_down()
	player.global_position = s.position + Vector3(2.0, 0.1, 2.0)
	var most := [0.0]
	var t: float = _live(w, 14.0, func() -> bool:
		most[0] = maxf(most[0], s.position.y)
		return s._mood == "high")
	say(s._mood == "high" and most[0] > 3.5, "a squirrel is %.1f m up its tree after %.1f s" % [most[0], t])
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _cat(w: Wildlife, player: CharacterBody3D) -> void:
	var c: Cat = null
	for a in w.animals:
		if a is Cat and c == null:
			c = a
	c._sit_down(0)
	player.global_position = c.position + Vector3(0.2, 0.0, 1.1)
	_live(w, 0.6)
	var hint := c.use_hint()
	c.use(player)
	_live(w, 1.2)
	say(hint == "stroke the cat" and c._purr != null and c._purr.playing and c._mood == "rest", "the black cat lets itself be stroked and purrs")
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _dog(w: Wildlife, player: CharacterBody3D) -> void:
	var d := w.dog
	d.put(w.map.on_ground(0.0, 11.8), 0.0)
	d._mood = "idle"
	d._t = 9.0
	d.rest = "stand"
	d._barked = 99.0
	player.global_position = Vector3(0.6, -0.3, 10.7)
	_live(w, 1.0)
	var hint := d.use_hint()
	d.use(player)
	# off down the street at a walk, then a run
	var worst := [0.0]
	var step := func(speed: float, seconds: float) -> void:
		var t := 0.0
		while t < seconds:
			t += TICK
			player.global_position.x -= speed * TICK
			_live(w, TICK * 0.5)
			if t > 3.0:
				worst[0] = maxf(worst[0], d.gap)
	step.call(1.6, 9.0)
	step.call(4.6, 5.0)
	_live(w, 6.0, func() -> bool: return d.gap < 2.6 and d.speed < 0.1)
	say(hint == "pat the dog" and worst[0] < 12.0 and d.gap < 3.2, "the dog comes along for 37 m, never more than %.1f m behind, and stops %.1f m away" % [worst[0], d.gap])
	# and round a car that stands between the two
	var car := w.traffic.mine
	var stood := car.global_transform
	var here := d.position
	car.global_transform = Transform3D(Basis(Vector3.UP, 0.0), Vector3(here.x - 3.4, w.map.height(here.x - 3.4, here.z), here.z))
	player.global_position = Vector3(here.x - 7.5, -0.3, here.z)
	d._friend = 60.0
	_live(w, 1.4)
	var t := _live(w, 12.0, func() -> bool: return d.gap < 2.6)
	say(d.gap < 2.6 and w.traffic.car_at(d.position, -0.1) == null, "it goes round a car that stands in its way, in %.1f s" % t)
	car.global_transform = stood
	d._friend = 0.0
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _pet(w: Wildlife, called: String) -> PetDog:
	return w.get_node(called) as PetDog


## The dogs of the houses: their beds are dry and there is room for them, and each has its way with a stranger.
static func _pets(w: Wildlife, player: CharacterBody3D) -> void:
	_set_time(w, 12.0)
	var tight := []
	for d in w.dogs:
		if not d is PetDog:
			continue
		for b: Array in (d as PetDog).beds:
			for i in 8:
				var p: Vector3 = b[0] + Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)) * 0.3
				if not w.map.open(p.x, p.z) or absf(w.map.height(p.x, p.z) - b[0].y) > 0.1 or not (w.map.covered(p.x, p.z) or d.name == &"Crumb"):
					tight.append("%s's bed" % d.name)
					break
		for s in (d as PetDog).spots:
			if not w.map.open(s.x, s.z) or w.map.path(d.position, s).is_empty():
				tight.append("%s cannot get to %.1f, %.1f" % [d.name, s.x, s.z])
	say(tight.is_empty(), "every dog has a dry bed with room in it, and gets to where it likes to smell %s" % [tight if tight else ""])

	var wary := _pet(w, "Duchess")
	wary._in_bed(0)
	player.global_position = Vector3(-59.8, -0.3, 43.2)
	var t := _live(w, 12.0, func() -> bool: return wary._said > 1)
	var kept_off := wary.gap
	player.global_position = wary.position + Vector3(1.0, 0.1, 0.9)
	_live(w, 1.4)                                      # until the way here is forgotten
	wary._still = 0.0
	_live(w, 0.8)
	var too_soon := wary.use_hint()
	var patience: float = _live(w, 8.0, func() -> bool: return wary.use_hint() != "")
	var hint := wary.use_hint()
	wary.use(player)
	_live(w, 1.0)
	var friends := wary.use_hint()
	wary._content = 0.0
	wary._said = 0
	_live(w, 12.0)
	say(kept_off > 2.0 and too_soon == "" and hint == "hold out a hand" and patience > 0.2 and wary.known and wary._said == 0 and friends == "" and wary.use_hint() in ["pat the dog", ""],
		"the dog of the garage barks at a stranger twice in %.1f s, %.1f m off; to a hand held still she says no more (%s)" % [t, kept_off, [too_soon, hint, friends, wary.use_hint(), wary._said]])

	var glad := _pet(w, "Waffles")
	glad._in_bed(0)
	glad._dull = 0.0
	player.global_position = Vector3(14.6, -0.3, 6.6)
	t = _live(w, 15.0, func() -> bool: return glad.gap < 1.8)
	say(glad.gap < 1.8 and glad._mood == "meet", "the dog of number 16 comes to say hello in %.1f s" % t)

	var small := _pet(w, "The Judge")
	small._in_bed(0)
	small._barked = 0.0
	player.global_position = Vector3(14.6, -0.3, -28.0)
	var farthest := [0.0]
	t = _live(w, 14.0, func() -> bool:
		farthest[0] = maxf(farthest[0], absf(small.position.y - small.beds[0][0].y))
		return small._said > 2)
	say(small._said > 2 and farthest[0] < 0.1, "the little one gives it three times from its porch in %.0f s, and stays up there" % t)

	Talk.known.erase("major")
	Talk.told.erase("ray")
	var old := _pet(w, "Major")
	old._in_bed(0)
	player.global_position = old.position + Vector3(0.4, 0.1, 1.2)
	_live(w, 0.6)
	var said := [old.use_hint(), "", ""]
	old.use(player)
	Talk.told["ray"] = {"major": true}
	old._content = 0.0
	said[1] = old.use_hint()
	Talk.told.erase("ray")
	old.startle(old.position + Vector3(3, 0, 0))
	said[2] = old._mood
	say(said == ["pat the old dog", "pat Major", "bed"] and Talk.known.has("major"), "the old one can be patted, has a name once one knows it, and minds no shot (%s)" % [said])
	player.global_position = Vector3(3.0, 0.5, -3.0)


## Walter cannot sleep, and so his dog gets its walk at three: along the pavement and back, the strap never too long.
static func _walter(w: Wildlife, player: CharacterBody3D) -> void:
	var folk := w.folk
	folk.process_mode = Node.PROCESS_MODE_DISABLED
	_set_time(w, 3.0)
	folk._hours(true)
	var walter := folk.person("walter")
	var dog := _pet(w, "Bobbin")
	player.global_position = Vector3(1.8, 0.05, -0.95)
	_live(w, 0.5)
	var far := 0.0
	var longest := 0.0
	var went := 0.0
	var through := 0
	var ways := {}
	var last := walter.position
	var t := 0.0
	while t < 75.0:
		walter._physics_process(TICK)
		walter._process(TICK)
		_live(w, TICK * 0.5)
		t += TICK
		went += last.distance_to(walter.position)
		last = walter.position
		ways[dog.legs if dog.speed > 0.06 else dog.rest] = true
		var gap := Vector2(dog.position.x - walter.position.x, dog.position.z - walter.position.z).length()
		if t > 2.0:
			far = maxf(far, gap)
			through += int(gap < 0.16)
			if dog.leash.visible:
				var hook := dog.skeleton.global_transform * (dog.skeleton.get_bone_global_pose(dog._neck_bone) * dog.hook)
				longest = maxf(longest, hook.distance_to(walter.body._hand("R").global_position))
	say(walter.visible and dog.visible and dog.leash.visible and went > 12.0 and far < 2.6 and longest < PetDog.LEASH * 1.25 and through < 6 and ways.size() >= 3,
		"at three in the morning Walter walks his dog %.0f m: never more than %.1f m apart, the strap %.2f m at most (%s; %d times under his feet)" % [went, far, longest, ", ".join(ways.keys()), through])
	_set_time(w, 21.0)
	folk._hours(true)
	_live(w, 0.5)
	say(not walter.visible and not dog.visible and not dog.leash.visible, "and it goes in when he does")
	folk.process_mode = Node.PROCESS_MODE_INHERIT


## Those that can sleep do, when nobody looks; a shot has the cat up and off, and the old dog sleeps on.
static func _sleepers(w: Wildlife, player: CharacterBody3D) -> void:
	_set_time(w, 2.0)
	player.global_position = Vector3(20.0, 0.5, 60.0)
	_live(w, 1.0)
	var able := w.animals.filter(func(a: Animal) -> bool: return a._sleeper != null and a.visible)
	var t := _live(w, 240.0, func() -> bool: return able.all(func(a: Animal) -> bool: return a.asleep))
	var well := able.all(func(a: Animal) -> bool: return a.asleep and a._sleeper.visible and not a.model.visible and w.map.open(a.position.x, a.position.z))
	say(able.size() >= 4 and well, "at two in the morning %d of them are asleep within %.0f s" % [able.size(), t])
	var cat := w.get_node("CatTabby") as Cat
	var old := _pet(w, "Major")
	player.global_position = cat.position + Vector3(1.0, 0.1, 0.8)
	_live(w, 0.5)
	var hint := cat.use_hint()
	cat.use(player)
	_live(w, 1.5)
	var purrs := cat.asleep and cat._purr != null and cat._purr.playing
	w.frighten(cat.position + Vector3(4.0, 0.0, 4.0))
	_live(w, 0.6)
	say(hint == "stroke the cat" and purrs and not cat.asleep and cat.model.visible and cat.on_way() and old.asleep,
		"the tabby purrs in its sleep; a shot, and it is up and away while the old dog sleeps on")
	player.global_position = Vector3(3.0, 0.5, -3.0)
	_set_time(w, 13.0)


## Thunder overhead: the dog runs for a roof and lies down there, the herd is off.
static func _thunder(w: Wildlife) -> void:
	var d := w.dog
	d.put(w.map.on_ground(2.0, 9.4), 0.0)
	d._mood = "idle"
	d._t = 30.0
	d.rest = "stand"
	d._act = 0.0
	w.thunder(300.0, Vector3(0.9, 0.3, 0.1))
	var ran := d.legs == "run" and d.on_way()
	var t := _live(w, 20.0, func() -> bool: return not d.on_way())
	var dry := w.map.covered(d.position.x, d.position.z)
	w.thunder(500.0, Vector3(0.9, 0.3, 0.1))
	_live(w, 0.5)
	say(ran and dry and d.rest == "lie", "thunder sends the dog under a roof in %.0f s, and there it lies%s" % [t, "" if d.rest == "lie" else " (%s)" % [[ran, dry, d.rest, d._mood, d._act, d.gap]]])
	say(w.herd.mood in ["running", "gone"], "and the deer are off")
	_live(w, 12.0)
	d._mood = "idle"
	d._t = 1.0
	w.herd.settle(0)


static func _deer(w: Wildlife, player: CharacterBody3D) -> void:
	w.herd.settle(0)
	var from := w.herd.members[0].position
	player.global_position = from + Vector3(6.0, 0.1, 5.0)
	var over := [0.0]
	var t: float = _live(w, 40.0, func() -> bool:
		for d in w.herd.members:
			if d.visible and d._leap >= 0.0:
				over[0] = maxf(over[0], d.position.y - d.ground(d.position.x, d.position.z))
		return w.herd.mood == "gone")
	var out := w.herd.members.all(func(d: Deer) -> bool: return d.position.distance_to(from) > 60.0 and not d.visible)
	say(w.herd.mood == "gone" and out and over[0] > 0.7, "four deer over the fence (%.1f m) and away in %.0f s" % [over[0], t])
	# a car stands across their way: round it, not up against it for ever
	var car := w.traffic.mine
	var stood := car.global_transform
	w.herd.settle(0)
	var a := w.herd.members[0].position
	var b: Vector2 = w.herd.places[0][2][0]
	var across := atan2(b.x - a.x, b.y - a.z) + PI / 2.0
	var middle := Vector3(-32.0, 0.0, 13.3) - Vector3(sin(across), 0.0, cos(across)) * (car.front - car.back) / 2.0      # where all four come by
	car.global_transform = Transform3D(Basis(Vector3.UP, across), Vector3(middle.x, w.map.height(middle.x, middle.z), middle.z))
	var held := [0]
	var inside := [0]
	player.global_position = a + Vector3(6.0, 0.1, 5.0)
	t = _live(w, 45.0, func() -> bool:
		for d in w.herd.members:
			if d.visible and d.position.y - d.ground(d.position.x, d.position.z) < 0.3:
				held[0] = maxi(held[0], int(d._against > 0.3))
				inside[0] += int(w.traffic.car_at(d.position, -0.1) != null)
		return w.herd.mood == "gone")
	say(w.herd.mood == "gone" and held[0] > 0 and inside[0] == 0, "with a car across their way they go round it, and are away in %.0f s" % t)
	car.global_transform = stood
	player.global_position = Vector3(3.0, 0.5, -3.0)


static func _night(w: Wildlife, _main: Node) -> void:
	var owls := w.animals.filter(func(a: Animal) -> bool: return a is Owl)
	var by_day := owls.any(func(a: Animal) -> bool: return a.visible)
	_set_time(w, 23.0)
	_live(w, 3.0)
	var by_night := owls.all(func(a: Animal) -> bool: return a.visible)
	say(not by_day and by_night, "%d owls, out at night only" % owls.size())
	var f: Birds.Flock = w.birds.flocks[0]
	_live(w, 40.0, func() -> bool: return f.asleep)          # something may just have put them up
	var up := f.birds.all(func(b: Birds.Bird) -> bool: return b.at.y > 2.5)
	say(f.asleep and up, "the pigeons sleep on the roofs, %.1f m up" % f.birds[0].at.y)
	w.frighten(Vector3(0, 0, 10))
	_live(w, 0.5)
	say(w.birds.flocks.any(func(g: Birds.Flock) -> bool: return g.wires and g.up), "a shot puts the crows up off the wires")
	_live(w, 2.0)
