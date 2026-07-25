extends State
##
## Short invulnerable burst. The whole point of the button is escaping a swarm
## that has closed in, so it grants i-frames — a dash that still lets you die
## mid-animation reads as broken.
##

var _time_left: float = 0.0
var _direction: Vector3 = Vector3.FORWARD


func enter(msg: Dictionary = {}) -> void:
	var requested: Vector3 = msg.get("direction", Vector3.ZERO)
	# Dash where you are steering; fall back to where you are aiming.
	_direction = requested.normalized() if requested != Vector3.ZERO else host.aim_direction
	_time_left = host.config.dash_duration

	host.set_invulnerable(host.config.dash_invulnerable)
	host.play(&"sprint")
	host.start_dash_cooldown()

	Vfx.dash_burst(host.global_position, _direction)
	EventBus.player_dashed.emit()


func physics_update(delta: float) -> void:
	host.slide(delta, _direction, host.config.dash_speed)
	host.face(_direction, delta)
	_time_left -= delta
	if _time_left <= 0.0:
		machine.transition_to(&"Combat")


func exit() -> void:
	host.set_invulnerable(false)
