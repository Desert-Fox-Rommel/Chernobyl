class_name Breaths
extends Node3D
## In the cold one sees them breathe: the player, the deer, the dogs
## (climate.gd adds this; the neighbours' breath goes with what they say and is
## in life/person_body.gd). Out of doors only. After a run it comes in short puffs.

const CALM := 4.3                    # seconds from one breath to the next
const SPENT := 1.4                   # out of breath
## metres from the head's joint to the nostrils, how much lower they are, the size of the cloud, seconds a breath
const BEASTS := {"deer": [0.24, 0.05, 0.26, 3.6], "dog": [0.16, 0.03, 0.17, 1.7]}
const NEAR := 22.0                   # metres: nobody sees an animal's breath from further off

var _mine: CPUParticles3D
var _phase := 0.35
var _theirs := {}                    # animal -> [vapour, phase]
var _tick := 0.0


func _init() -> void:
	name = "Breaths"


## `cold`: Climate.breath(). `cover`: 1 indoors, where it is as cold but nothing shows.
func update(main: Node, cold: float, cover: float, delta: float) -> void:
	_own(main, cold * (1.0 - smoothstep(0.55, 0.95, cover)), delta)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.6
		_who_is_near(cold)
	for a: Animal in _theirs.keys():
		if not is_instance_valid(a):
			_theirs.erase(a)
			continue
		var facts: Array = BEASTS[a.family]
		var v: CPUParticles3D = _theirs[a][0]
		_theirs[a][1] = fposmod(_theirs[a][1] + delta / (facts[3] * (0.45 if a.speed > 2.0 else 1.0)), 1.0)
		v.emitting = a.visible and _theirs[a][1] < 0.32
		if v.emitting:
			var nose := a.muzzle(facts[0] * a.grown)
			_blow(v, nose[0] - Vector3(0, facts[1], 0), nose[1] + Vector3(0, -0.25, 0), 0.75, a.speed)


func _who_is_near(cold: float) -> void:
	for n in get_tree().get_nodes_in_group("animals"):
		var a := n as Animal
		if a == null or not BEASTS.has(a.family):
			continue
		var on := cold > 0.08 and a.visible and a.gap < NEAR and not a.asleep
		if on and not _theirs.has(a):
			var v := Things.breath(BEASTS[a.family][2] * lerpf(1.0, a.grown, 0.6), cold)
			add_child(v)
			_theirs[a] = [v, randf()]
		elif not on and _theirs.has(a):
			_theirs[a][0].queue_free()
			_theirs.erase(a)


func _own(main: Node, cold: float, delta: float) -> void:
	var player := main.get("player") as CharacterBody3D if "player" in main else null
	if player == null or not player.visible or cold < 0.08 or MyCar.at_wheel:
		if _mine:
			_mine.emitting = false
		return
	if _mine == null:
		_mine = Things.breath(0.26, cold)
		add_child(_mine)
	var feel := main.get_node_or_null("GameFeel")
	var fresh: float = feel.get("stamina") if feel else 1.0
	_phase = fposmod(_phase + delta / lerpf(SPENT, CALM, smoothstep(0.1, 0.9, fresh)), 1.0)
	_mine.emitting = _phase < lerpf(0.42, 0.28, fresh)
	if not _mine.emitting:
		return
	var from: Vector3
	var way: Vector3
	var own_eyes: bool = player.get("first_person")
	if own_eyes or player.get("rig") == null:
		var cam := player.get("camera") as Camera3D
		way = -cam.global_basis.z
		from = cam.global_position + way * 0.20 - cam.global_basis.y * 0.13
	else:
		way = player.call("_facing")
		from = (player.get("rig") as Node).call("eye_position") + way * 0.08 - Vector3(0, 0.09, 0)
	Things.breath_as_cold(_mine, cold, 0.55 if own_eyes else 1.0)
	_blow(_mine, from, way + Vector3(0, -0.16, 0), 0.9, Vector2(player.velocity.x, player.velocity.z).length())


## `along`: how fast whoever breathes is walking into it.
func _blow(v: CPUParticles3D, from: Vector3, way: Vector3, speed: float, along: float) -> void:
	v.global_position = from
	v.direction = way.normalized()
	v.initial_velocity_min = speed * 0.5 + along * 0.55
	v.initial_velocity_max = speed + along * 0.75


## Does the player's breath show just now? (The tests ask.)
func shows() -> bool:
	return _mine != null and _mine.emitting
