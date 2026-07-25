class_name Player
extends CharacterBody3D
##
## The runner. Strafes with WASD, aims with the mouse, holds to fire, dashes with
## Space — movement and aim are fully independent (twin-stick).
##
## This script holds state *nouns* and verbs. Every decision about when to do
## something lives in the state nodes under $StateMachine. Read player.gd for what
## the player CAN do; read the states for what it DOES.
##

@export var turn_speed: float = 26.0
@export var gravity: float = 30.0

## How far the feet travel between footstep sounds.
@export var stride: float = 2.1

@onready var rig: ModelRig = $Rig
@onready var aim: Node3D = $Aim
@onready var weapon: Weapon = $Aim/Weapon
@onready var health: Health = $Health
@onready var state_machine: StateMachine = $StateMachine
@onready var camera: Camera3D = $Camera3D

var config: RunConfig
var aim_direction: Vector3 = Vector3.FORWARD
var dash_ready_at: float = 0.0

var _stride_progress: float = 0.0


func _ready() -> void:
	add_to_group(&"player")
	config = GameState.config
	health.max_health = config.max_health
	health.reset()
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	state_machine.setup(self)
	EventBus.player_health_changed.emit(health.current, health.max_health)


func _process(_delta: float) -> void:
	aim_direction = _aim_direction_from_mouse()
	aim.rotation.y = atan2(aim_direction.x, aim_direction.z)


# --- verbs -------------------------------------------------------------------

## Screen-space input mapped straight onto world XZ. Valid because the camera's
## yaw is fixed; if the camera ever rotates this needs the camera basis.
func get_input_direction() -> Vector3:
	var raw := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	return Vector3(raw.x, 0.0, raw.y).limit_length(1.0)


func move(delta: float, direction: Vector3, speed: float) -> void:
	var target := direction * speed
	var rate := config.acceleration if direction != Vector3.ZERO else config.friction
	velocity.x = move_toward(velocity.x, target.x, rate * delta)
	velocity.z = move_toward(velocity.z, target.z, rate * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	move_and_slide()
	_advance_stride(delta)


## Straight-line burst used by the dash state; ignores input entirely.
func slide(delta: float, direction: Vector3, speed: float) -> void:
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	velocity.y = 0.0
	move_and_slide()


## The body never rotates — only the visual and the aim pivot do, so that wall
## sliding stays predictable.
func face(direction: Vector3, delta: float) -> void:
	rig.face_direction(direction, delta, turn_speed)


func play(clip: StringName) -> void:
	rig.play(clip)


func fire() -> void:
	weapon.try_fire(aim_direction)


func can_dash() -> bool:
	return Time.get_ticks_msec() / 1000.0 >= dash_ready_at


func start_dash_cooldown() -> void:
	dash_ready_at = Time.get_ticks_msec() / 1000.0 + config.dash_cooldown


func set_invulnerable(value: bool) -> void:
	health.invulnerable = value


## Enemies call this on contact.
func take_hit(amount: float, _from: Vector3, _direction: Vector3) -> void:
	health.apply_damage(amount)


# --- internals ---------------------------------------------------------------

## Where the mouse points, projected onto the plane the player stands on.
func _aim_direction_from_mouse() -> Vector3:
	var mouse := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var ray := camera.project_ray_normal(mouse)
	var ground := Plane(Vector3.UP, global_position.y + 1.0)
	var hit: Variant = ground.intersects_ray(from, ray)
	if hit == null:
		return aim_direction
	var flat := (hit as Vector3) - global_position
	flat.y = 0.0
	if flat.length_squared() < 0.04:
		return aim_direction
	return flat.normalized()


func _advance_stride(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 1.0:
		return
	_stride_progress += speed * delta
	if _stride_progress >= stride:
		_stride_progress = 0.0
		Audio.footstep()


func _on_damaged(amount: float, remaining: float) -> void:
	EventBus.player_damaged.emit(amount)
	EventBus.player_health_changed.emit(remaining, health.max_health)
	EventBus.camera_shake_requested.emit(config.shake_on_hit)
	Vfx.player_hurt(global_position)


func _on_died() -> void:
	EventBus.player_health_changed.emit(0.0, health.max_health)
	EventBus.camera_shake_requested.emit(config.shake_on_death)
	EventBus.player_died.emit()
	state_machine.transition_to(&"Dead")
	GameState.end_run("Flatlined")
