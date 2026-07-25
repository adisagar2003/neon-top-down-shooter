class_name CameraShake
extends Camera3D
##
## Screen shake, trauma-style. Small, cheap, and doing most of the work for how
## the game feels — a shot with no shake reads as a click, a shot with shake reads
## as a hit.
##
## Three things make this read as *impact* rather than as jitter:
##   1. Trauma is squared before it becomes offset, so a hit snaps hard and then
##      tails off fast instead of wobbling linearly for a second.
##   2. Motion is a smooth oscillation plus a little noise, not pure random per
##      frame — random-only shake reads as a broken camera.
##   3. It rolls the camera as well as translating it. Roll is what sells a heavy
##      hit, and on a top-down camera it is far more visible than translation.
##
## Listens on EventBus rather than exposing itself, so nothing that wants to shake
## the screen needs a reference to the camera.
##

## Trauma units bled off per second. Higher = snappier recovery.
@export var decay: float = 3.4

## Metres of translation at full trauma.
@export var max_offset: float = 1.35

## Degrees of roll at full trauma.
@export var max_roll: float = 3.2

## Oscillations per second. Fast enough to feel violent, slow enough to see.
@export var frequency: float = 24.0

var _trauma: float = 0.0
var _phase: float = 0.0
var _base_position: Vector3
var _base_rotation: Vector3


func _ready() -> void:
	_base_position = position
	_base_rotation = rotation_degrees
	EventBus.camera_shake_requested.connect(add_shake)


func add_shake(strength: float) -> void:
	_trauma = minf(_trauma + strength, 1.0)


func _process(delta: float) -> void:
	if is_zero_approx(_trauma):
		position = _base_position
		rotation_degrees = _base_rotation
		return

	# Squared trauma: the difference between "the camera got hit" and "the camera
	# is vibrating".
	var amount := _trauma * _trauma
	_phase += delta * frequency

	var wobble := Vector3(
		sin(_phase * 1.0) + randf_range(-0.35, 0.35),
		cos(_phase * 1.37) + randf_range(-0.35, 0.35),
		sin(_phase * 0.71) * 0.5
	)
	position = _base_position + wobble * max_offset * amount * 0.5
	rotation_degrees = _base_rotation + Vector3(0.0, 0.0, sin(_phase * 1.13) * max_roll * amount)

	_trauma = move_toward(_trauma, 0.0, decay * delta)
