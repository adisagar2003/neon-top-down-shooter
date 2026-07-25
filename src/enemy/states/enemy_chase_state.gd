extends State
##
## Run at the player and hit them on contact.
##
## Attacking is not its own state: contact damage is a cooldown check, not a
## behaviour with its own inputs and exits, so folding it in here keeps the
## machine honest instead of adding a state that does nothing but wait.
##


func enter(_msg: Dictionary = {}) -> void:
	host.play(&"sprint")


func physics_update(delta: float) -> void:
	host.step_toward_player(delta)
	host.try_attack()
