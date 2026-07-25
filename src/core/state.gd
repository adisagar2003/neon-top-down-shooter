class_name State
extends Node
##
## One behaviour of one actor. Base class for every state node.
##
## Contract:
##   * `host` is the actor that owns the machine (Player, Pedestrian, ...).
##   * A state may only change state via `machine.transition_to(name)`.
##   * A state must not know about its siblings' internals — only their names.
##
## Empty method bodies are intentional: subclasses override the two or three
## hooks they care about and ignore the rest.
##

var machine: StateMachine
var host: Node


## Called once when the machine enters this state. `msg` carries optional
## hand-off data from the previous state (e.g. a knockback direction).
func enter(_msg: Dictionary = {}) -> void:
	pass


## Called once when the machine leaves this state. Undo anything temporary here.
func exit() -> void:
	pass


## Per-frame logic (visuals, timers). Runs from the machine's _process.
func update(_delta: float) -> void:
	pass


## Per-physics-tick logic (movement). Runs from the machine's _physics_process.
func physics_update(_delta: float) -> void:
	pass
