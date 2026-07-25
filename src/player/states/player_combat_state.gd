extends State
##
## The default state: strafe, aim, shoot.
##
## Idle and Move are deliberately NOT separate states here. In a twin-stick game
## they differ only by which animation clip plays — same input handling, same
## firing, same transitions — and a state that does not change behaviour is
## bookkeeping, not architecture.
##


func enter(_msg: Dictionary = {}) -> void:
	host.set_invulnerable(false)


func physics_update(delta: float) -> void:
	var direction: Vector3 = host.get_input_direction()
	host.move(delta, direction, host.config.move_speed)

	# Aim wins over movement: the character always looks where you are shooting,
	# and strafes sideways or backwards as needed.
	host.face(host.aim_direction, delta)

	var firing := Input.is_action_pressed(&"fire")
	if firing:
		host.fire()

	if direction != Vector3.ZERO:
		host.play(&"sprint")
	else:
		host.play(&"holding-both-shoot" if firing else &"holding-both")

	if Input.is_action_just_pressed(&"dash") and host.can_dash():
		machine.transition_to(&"Dash", {"direction": direction})
