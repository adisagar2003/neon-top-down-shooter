extends State
##
## Materialising at a gate. Brief, invulnerable, and telegraphed.
##
## Without this window enemies could appear on top of the player and land a free
## hit — the least fair thing a wave shooter can do.
##

@export var duration: float = 0.4

var _time_left: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_time_left = duration
	host.health.invulnerable = true
	host.play(&"idle")
	host.set_ring_visible(true)
	# Scale the VISUAL, never the body: Jolt refuses non-uniform scale on a
	# physics body and spams an error every frame of the animation.
	host.rig.scale = Vector3(1.0, 0.1, 1.0)


func physics_update(delta: float) -> void:
	_time_left -= delta
	# Rise into existence rather than pop.
	var progress := clampf(1.0 - _time_left / duration, 0.0, 1.0)
	host.rig.scale = Vector3(1.0, lerpf(0.1, 1.0, progress), 1.0)
	if _time_left <= 0.0:
		machine.transition_to(&"Chase")


func exit() -> void:
	host.rig.scale = Vector3.ONE
	host.health.invulnerable = false
