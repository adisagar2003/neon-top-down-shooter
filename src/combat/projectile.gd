class_name Projectile
extends Area3D
##
## One blaster bolt. Lives in a pool, so it is never freed — it deactivates and
## waits to be handed out again.
##
## An Area3D moved by hand rather than a RigidBody3D: bolts need exact speed,
## zero gravity and no interest in being pushed around. Physics simulation would
## add cost and unpredictability for no gain.
##

## Collision layers are configured in projectile.tscn, not here:
##   layer 8 (projectile), mask 1 | 4 (world + enemies) — so bolts pass through
##   the player who fired them without any exclusion bookkeeping.

var _velocity: Vector3 = Vector3.ZERO
var _damage: float = 0.0
var _time_left: float = 0.0
var _active: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	set_physics_process(false)
	visible = false
	monitoring = false


## Called by Weapon. `direction` must be normalised.
func launch(origin: Vector3, direction: Vector3, speed: float, damage: float, lifetime: float) -> void:
	global_position = origin
	look_at(origin + direction, Vector3.UP, true)
	_velocity = direction * speed
	_damage = damage
	_time_left = lifetime
	_active = true
	visible = true
	monitoring = true
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not _active:
		return
	global_position += _velocity * delta
	_time_left -= delta
	if _time_left <= 0.0:
		_deactivate()


func _on_body_entered(body: Node3D) -> void:
	if not _active:
		return
	# Duck typing rather than a type check: anything that can be shot just needs
	# to answer take_hit(). Enemies do; walls and crates do not.
	if body.has_method(&"take_hit"):
		body.take_hit(_damage, global_position, _velocity.normalized())
	else:
		Vfx.spark(global_position, -_velocity.normalized())
	_deactivate()


func _deactivate() -> void:
	_active = false
	visible = false
	monitoring = false
	set_physics_process(false)
