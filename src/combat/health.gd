class_name Health
extends Node
##
## "How much damage can this thing take, and is it dead yet?"
##
## A component, so the answer to "can this be shot?" is a node in the scene rather
## than a branch in every actor script. The player and both enemy types use the
## same one; so would a destructible crate, with no new code.
##
## It reports through its own signals, not EventBus: who died is the *owner's*
## business to translate into a global fact.
##

signal damaged(amount: float, remaining: float)
signal healed(amount: float, remaining: float)
signal died

@export var max_health: float = 100.0

## While true, damage is ignored — dash invulnerability, spawn grace periods.
var invulnerable: bool = false

var current: float


func _ready() -> void:
	current = max_health


func apply_damage(amount: float) -> void:
	if invulnerable or amount <= 0.0 or not is_alive():
		return
	current = maxf(0.0, current - amount)
	damaged.emit(amount, current)
	if is_zero_approx(current):
		died.emit()


func heal(amount: float) -> void:
	if not is_alive():
		return
	current = minf(max_health, current + amount)
	healed.emit(amount, current)


func reset(to_max: float = -1.0) -> void:
	if to_max > 0.0:
		max_health = to_max
	current = max_health
	invulnerable = false


func is_alive() -> bool:
	return current > 0.0


func fraction() -> float:
	return current / max_health if max_health > 0.0 else 0.0
