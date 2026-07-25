class_name Weapon
extends Node3D
##
## The blaster: holds the model, owns the bolt pool, enforces the fire rate.
##
## A component on the aim pivot rather than logic inside Player, so a second
## weapon (shotgun, beam) is a different node with the same interface, and an
## enemy that shoots would use the identical script.
##

@export var projectile_scene: PackedScene

## Where the bolt appears. Set to the muzzle of the model.
@export var muzzle_offset: Vector3 = Vector3(0.0, 0.0, 0.9)

## Any of res://assets/kenney/blasters/blaster-*.glb
@export var model_scene: PackedScene
@export var model_length: float = 0.85

## Ring size for the bolt pool. 9 rounds/sec x 1.4 s life ≈ 13 live bolts.
@export var pool_size: int = 48

var _pool: ScenePool
var _cooldown: float = 0.0
var _config: RunConfig


func _ready() -> void:
	_config = GameState.config
	if model_scene != null:
		var model := model_scene.instantiate() as Node3D
		add_child(model)
		model.scale = Vector3.ONE * ModelUtils.scale_to_footprint(model, model_length)

	# Bolts are parented to the scene root, not to the weapon: a bolt must not
	# inherit the shooter's rotation once it has left the barrel.
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	_pool = ScenePool.of_scene(projectile_scene, pool_size, host)


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)


func can_fire() -> bool:
	return is_zero_approx(_cooldown)


## Fires along `direction` if the cooldown allows. Returns true if a bolt left
## the barrel, so the caller can react (recoil, shake, sound).
func try_fire(direction: Vector3) -> bool:
	if not can_fire() or _pool == null:
		return false
	_cooldown = 1.0 / maxf(0.1, _config.rounds_per_second)

	var spread := deg_to_rad(_config.spread_degrees)
	var aim := direction.rotated(Vector3.UP, randf_range(-spread, spread)).normalized()
	var origin := global_position + global_transform.basis * muzzle_offset

	var bolt := _pool.next() as Projectile
	if bolt == null:
		return false
	bolt.launch(origin, aim, _config.projectile_speed, _config.damage, _config.projectile_lifetime)

	Vfx.muzzle_flash(origin, aim)
	Audio.shot()
	EventBus.camera_shake_requested.emit(_config.shake_on_fire)
	return true
