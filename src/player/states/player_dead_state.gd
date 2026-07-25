extends State
##
## Terminal state. Input is ignored; the run summary is the HUD's job.
##


func enter(_msg: Dictionary = {}) -> void:
	host.set_invulnerable(true)
	host.play(&"die")
	host.velocity = Vector3.ZERO


func physics_update(_delta: float) -> void:
	host.velocity = Vector3.ZERO
	host.move_and_slide()
