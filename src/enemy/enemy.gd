class_name Enemy
extends CharacterBody3D
##
## A hostile android. One script for every type; the differences live in the
## EnemyType resource it is configured with.
##
## No navigation mesh: the plaza is open by design (see ArenaLayout), so "walk
## straight at the player and slide off whatever you bump into" is both correct
## and free. That design choice is what deletes an entire subsystem here.
##

@onready var rig: ModelRig = $Rig
@onready var health: Health = $Health
@onready var ring: MeshInstance3D = $Ring
@onready var state_machine: StateMachine = $StateMachine

var type: EnemyType
var speed_multiplier: float = 1.0

var _player: Node3D
var _attack_cooldown: float = 0.0


## Called by WaveDirector before the node enters the tree.
func configure(enemy_type: EnemyType, multiplier: float) -> void:
	type = enemy_type
	speed_multiplier = multiplier
	var rig_node := get_node_or_null("Rig") as ModelRig
	if rig_node != null and enemy_type.model_scene != null:
		rig_node.model_scene = enemy_type.model_scene
		rig_node.target_height = enemy_type.body_height


func _ready() -> void:
	add_to_group(&"enemies")
	if type == null:
		type = EnemyType.new()
	health.max_health = type.max_health
	health.reset()
	health.died.connect(_on_died)
	_style_ring()
	_fit_collision()
	state_machine.setup(self)


func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)


# --- verbs used by the states ------------------------------------------------

func player() -> Node3D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	return _player


func distance_to_player() -> float:
	var target := player()
	if target == null:
		return INF
	return global_position.distance_to(target.global_position)


func step_toward_player(delta: float) -> void:
	var target := player()
	if target == null:
		velocity = Vector3.ZERO
		move_and_slide()
		return
	var to_player := target.global_position - global_position
	to_player.y = 0.0
	var direction := to_player.normalized()
	var speed := type.speed * speed_multiplier
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	velocity.y = 0.0
	move_and_slide()
	rig.face_direction(direction, delta, 10.0)


## Contact damage on a cooldown. Returns true if a hit landed.
func try_attack() -> bool:
	if _attack_cooldown > 0.0 or distance_to_player() > type.attack_range:
		return false
	var target := player()
	if target == null or not target.has_method(&"take_hit"):
		return false
	_attack_cooldown = type.attack_interval
	target.take_hit(type.damage, global_position, (target.global_position - global_position).normalized())
	return true


func play(clip: StringName) -> void:
	rig.play(clip)


func set_ring_visible(value: bool) -> void:
	ring.visible = value


# --- damage ------------------------------------------------------------------

## Duck-typed entry point used by Projectile — anything shootable answers this.
func take_hit(amount: float, at: Vector3, direction: Vector3) -> void:
	if not health.is_alive():
		return
	Vfx.spark(at, -direction)
	Audio.hit()
	health.apply_damage(amount)


func _on_died() -> void:
	EventBus.enemy_died.emit(global_position, type.score_value)
	EventBus.camera_shake_requested.emit(GameState.config.shake_on_kill)
	Vfx.enemy_death(global_position)
	state_machine.transition_to(&"Die")


## The hitbox has to match the model, or shots at a tall enemy's head sail
## through it. Sized from data instead of hand-tuned per type.
func _fit_collision() -> void:
	var shape_node := get_node_or_null("Collision") as CollisionShape3D
	if shape_node == null:
		return
	var capsule := shape_node.shape.duplicate() as CapsuleShape3D
	if capsule == null:
		return
	capsule.height = type.body_height
	capsule.radius = clampf(type.body_height * 0.24, 0.3, 0.75)
	shape_node.shape = capsule
	shape_node.position.y = type.body_height * 0.5


func _style_ring() -> void:
	var torus := ring.mesh.duplicate() as TorusMesh
	if torus != null:
		torus.inner_radius = type.ring_radius - 0.18
		torus.outer_radius = type.ring_radius
		ring.mesh = torus
	var material := ring.material_override
	if material != null:
		var unique := material.duplicate() as StandardMaterial3D
		unique.albedo_color = type.ring_color
		unique.emission = type.ring_color
		ring.material_override = unique
