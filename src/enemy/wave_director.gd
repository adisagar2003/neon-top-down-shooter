class_name WaveDirector
extends Node
##
## Runs the wave loop: spawn a batch, wait until the plaza is clear, ramp the
## numbers, repeat until the player dies.
##
## A plain node inside the level, not an autoload: it is meaningless without an
## arena to spawn into, and its whole dependency list is the ArenaPlan handed to
## `begin()`.
##
## Enemies are instantiated and freed rather than pooled. They arrive a few per
## second at most, not per frame, so a pool would add lifecycle bugs (stale
## state, half-reset health) for no measurable gain — unlike bolts and particles,
## which genuinely do spawn per frame.
##

@export var enemy_scene: PackedScene
@export var runner_type: EnemyType
@export var brute_type: EnemyType

var _plan: ArenaPlan
var _config: RunConfig
var _rng := RandomNumberGenerator.new()

var _wave: int = 0
var _to_spawn: int = 0
var _alive: int = 0
var _spawn_timer: float = 0.0
var _break_timer: float = 0.0
var _running: bool = false


func begin(plan: ArenaPlan) -> void:
	_plan = plan
	_config = GameState.config
	_rng.seed = 0x5EED ^ int(plan.extent)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.run_ended.connect(_on_run_ended)
	_running = true
	_break_timer = 1.2
	_wave = 0


func _process(delta: float) -> void:
	if not _running or not GameState.is_playing():
		return

	if _break_timer > 0.0:
		_break_timer -= delta
		if _break_timer <= 0.0:
			_start_wave()
		return

	if _to_spawn <= 0:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = _config.spawn_interval
		_spawn_one()


func _start_wave() -> void:
	_wave += 1
	GameState.set_wave(_wave)
	_to_spawn = _config.first_wave_enemies + int(float(_wave - 1) * _config.enemies_per_wave)
	_spawn_timer = 0.0
	EventBus.wave_started.emit(_wave, _to_spawn)
	EventBus.toast_requested.emit("WAVE %d" % _wave)


func _spawn_one() -> void:
	if enemy_scene == null or runner_type == null:
		return
	var brute_chance := minf(float(_wave) * _config.brute_chance_per_wave, 0.45)
	var pick := brute_type if (brute_type != null and _rng.randf() < brute_chance) else runner_type

	var enemy := enemy_scene.instantiate() as Enemy
	enemy.configure(pick, 1.0 + float(_wave - 1) * _config.speed_ramp_per_wave)
	enemy.position = _plan.random_spawn(_rng) + Vector3(
		_rng.randf_range(-1.5, 1.5), 0.4, _rng.randf_range(-1.5, 1.5)
	)
	add_child(enemy)

	_to_spawn -= 1
	_alive += 1
	EventBus.enemies_remaining_changed.emit(_alive + _to_spawn)


func _on_enemy_died(_position: Vector3, _score_value: int) -> void:
	_alive = maxi(0, _alive - 1)
	EventBus.enemies_remaining_changed.emit(_alive + _to_spawn)
	if _alive > 0 or _to_spawn > 0:
		return
	EventBus.wave_cleared.emit(_wave)
	EventBus.toast_requested.emit("WAVE %d CLEAR" % _wave)
	_break_timer = _config.wave_break_seconds


func _on_run_ended(_summary: Dictionary) -> void:
	_running = false
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy != null and enemy.health.is_alive():
			enemy.state_machine.transition_to(&"Die")
