class_name Hanging
extends Node3D
## Something on a cord, a chain or a hook (WindThings hangs them up and moves them).
##
## A pendulum: the air leans on it, a walker shoves it aside, E may give it a
## push. This node is where it is tied; what is under it hangs down from here.

var long := 1.0                      # metres from here down to its weight
var light := 0.1                     # how far the light air of a still day leans it (the tangent of it)
var open := 1.0                      # how much of the wind gets here
var loss := 0.5                      # how soon it comes to rest, 1/s
var ways := Vector2.ONE              # which ways it can go: east, south
var most := 1.25                     # and how far, radians
var twist := 0.0                     # how much it turns on its cord
var girth := 0.0                     # metres round its weight that are in a walker's way; 0: over everybody's head
var wide := 0.0                      # a bench is longer than it is deep: half of that, across the way it goes
var hint := ""                       # what E does with it

var lean := Vector2.ZERO             # radians: east, south
var rate := Vector2.ZERO
var turn := 0.0                      # radians about the cord
var turning := 0.0
var ended := 0.0                     # it has just come to the end of a swing, that far out
var which := 0.0                     # another piece of the noise for everyone

var _rest := Basis.IDENTITY


## Hang it up here. `which` tells it from the others.
func hang(at: Transform3D, number: int) -> void:
	transform = at
	_rest = at.basis
	which = 17.3 * number
	if not hint.is_empty():
		add_to_group(Usable.GROUP)


## Where the middle of its weight is now.
func weight() -> Vector3:
	return global_position + _down() * long


func _down() -> Vector3:
	return Vector3(sin(lean.x), -cos(minf(lean.length(), 1.5)), sin(lean.y)).normalized()


## `air` is how it pushes, not how fast it goes: the wind squared. `restless` from -1 to 1 turns it on its cord.
func step(delta: float, air: Vector2, restless := 0.0) -> void:
	var pull := 9.81 / long
	var force := air.length() * open
	var goal := air.normalized() * atan(force * light) * ways
	var before := rate
	var left := minf(delta, 0.1)
	while left > 0.0001:
		var h := minf(left, 0.016)
		left -= h
		rate += ((goal - lean) * pull - rate * loss) * h
		lean += rate * h
	if lean.length() > most:
		lean = lean.limit_length(most)
		rate *= -0.3
	ended = lean.length() if before.dot(rate) < 0.0 and before.length() > 0.004 else 0.0
	if twist > 0.0:
		turning += (restless * twist * minf(sqrt(force), 3.0) * 2.4 - turn * 3.0 - turning * 0.5) * minf(delta, 0.05)
		turn += turning * minf(delta, 0.05)
	place()


func place() -> void:
	basis = Basis(Quaternion(Vector3.DOWN, _down())) * Basis(Vector3.UP, turn) * _rest


## Somebody `radius` wide stands at `feet`: it cannot be where they are.
func give_way(feet: Vector3, radius: float, delta: float) -> bool:
	var here := weight()
	if girth <= 0.0 or here.y - girth > feet.y + 1.75 or here.y + girth < feet.y:
		return false
	var off := Vector2(here.x - feet.x, here.z - feet.z)
	if (ways.x == 0.0 and absf(off.x) > wide + radius) or (ways.y == 0.0 and absf(off.y) > wide + radius):
		return false
	off *= ways
	var into := girth + radius - off.length()
	if into <= 0.0:
		return false
	var out := off.normalized() if off.length() > 0.02 else (ways if ways != Vector2.ONE else Vector2.RIGHT)
	var move := minf(into / long, 3.0 * delta)
	lean = (lean + out * move).limit_length(most)
	rate = out * maxf(rate.dot(out), minf(move / maxf(delta, 0.004), 1.2) * 0.7)
	return true


func push(way: Vector2, speed: float) -> void:
	rate += way * ways * speed


# --- E (life/usable.gd) ---------------------------------------------------------------------

func use_hint() -> String:
	return hint


func use(player: Node3D) -> void:
	var ahead := Basis(Vector3.UP, player.view_yaw()) * Vector3.FORWARD
	var way := Vector2(ahead.x, ahead.z) * ways
	push(way.normalized() if way.length() > 0.2 else ways.normalized(), minf(0.42 * sqrt(9.81 / long), most * sqrt(9.81 / long) * 0.8))


func use_reach() -> float:
	return 1.7


func use_at() -> Vector3:
	return weight()
