class_name StateMachine
extends Node
##
## Finite state machine whose states are its child nodes.
##
## Why nodes instead of a `match` on an enum: states become individually
## inspectable in the editor, individually @export-tunable, and — the reason it
## matters here — reusable across actors. Player and Pedestrian run the same
## machine class with different state children.
##
## Usage:
##   var sm := $StateMachine
##   sm.setup(self)                     # host injection, from the actor's _ready
##   sm.transition_to(&"Move")
##
## The host is injected rather than discovered (`get_parent()`) so the machine
## can sit anywhere in the tree and so tests can drive it with a fake host.
##

signal state_entered(state_name: StringName)

## Name of the child state to start in. Defaults to the first child.
@export var initial_state: NodePath

var current: State
var current_name: StringName = &""

var _host: Node
var _states: Dictionary[StringName, State] = {}


func setup(host: Node) -> void:
	_host = host
	_states.clear()
	for child in get_children():
		var state := child as State
		if state == null:
			push_warning("%s: child %s is not a State, ignoring" % [name, child.name])
			continue
		state.machine = self
		state.host = host
		_states[StringName(child.name)] = state

	var first: State = get_node_or_null(initial_state) as State
	if first == null and not _states.is_empty():
		first = _states.values()[0]
	if first == null:
		push_error("%s: no states to start in" % name)
		return
	transition_to(StringName(first.name))


func transition_to(state_name: StringName, msg: Dictionary = {}) -> void:
	var next: State = _states.get(state_name)
	if next == null:
		push_error("%s: unknown state '%s'" % [name, state_name])
		return
	if current == next:
		return
	if current != null:
		current.exit()
	current = next
	current_name = state_name
	current.enter(msg)
	state_entered.emit(state_name)


func is_in(state_name: StringName) -> bool:
	return current_name == state_name


func _process(delta: float) -> void:
	if current != null:
		current.update(delta)


func _physics_process(delta: float) -> void:
	if current != null:
		current.physics_update(delta)
