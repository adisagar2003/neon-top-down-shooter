extends State
##
## Dead: collapse, then remove.
##
## The corpse lingers for a moment so the kill reads visually — the particle burst
## and the ragdoll-ish drop are the player's feedback that the shot connected.
##

@export var linger: float = 0.55

var _time_left: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_time_left = linger
	host.health.invulnerable = true
	host.play(&"die")
	host.set_ring_visible(false)
	host.velocity = Vector3.ZERO
	# Stop blocking bullets and bodies the instant it dies.
	host.collision_layer = 0
	host.collision_mask = 0


func physics_update(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		host.queue_free()
