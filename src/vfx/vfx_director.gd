class_name VfxDirector
extends Node3D
##
## Every particle effect in the game, as a set of pooled emitters.
##
## Autoloaded under the name `Vfx`; the class name exists so the level builder can
## call the static emitter factories without going through the singleton.
##
## Autoloaded as `Vfx`. It is a Node3D under /root, which shares the root
## viewport's World3D with the current scene — so its particles render in the
## game world and survive a scene reload.
##
## Why a service and not EventBus: "spawn sparks here" is an imperative request
## with no gameplay meaning, not a fact other systems might want to observe.
## Gameplay facts go on the bus; presentation calls come straight here.
##
## Emitters are built in code rather than saved as .tscn files. Six effects that
## differ only in colour, count and speed would otherwise be six near-identical
## scene files kept in sync by hand.
##

const NEON_CYAN := Color(0.25, 0.95, 1.0)
const NEON_MAGENTA := Color(1.0, 0.18, 0.72)
const NEON_AMBER := Color(1.0, 0.72, 0.15)
const HOT_WHITE := Color(1.0, 0.95, 0.85)

## Hit-stop: freeze the world for a few real milliseconds on impact. Paired with
## camera shake this is what makes a kill feel like it landed rather than like a
## health bar changing. Values are real seconds, not game seconds.
const HIT_STOP_SCALE := 0.06
const STOP_ON_KILL := 0.045
const STOP_ON_PLAYER_HIT := 0.1
const STOP_ON_DEATH := 0.3

## Ring sizes: peak concurrency of each effect, with headroom.
const POOL_MUZZLE := 12
const POOL_SPARK := 24
const POOL_DEATH := 16
const POOL_DASH := 8
const POOL_HURT := 6

var _muzzle: ScenePool
var _spark: ScenePool
var _death: ScenePool
var _dash: ScenePool
var _hurt: ScenePool

var _hit_stop_until_ms: int = 0


func _ready() -> void:
	_muzzle = ScenePool.of_factory(_make_muzzle, POOL_MUZZLE, self)
	_spark = ScenePool.of_factory(_make_spark, POOL_SPARK, self)
	_death = ScenePool.of_factory(_make_death, POOL_DEATH, self)
	_dash = ScenePool.of_factory(_make_dash, POOL_DASH, self)
	_hurt = ScenePool.of_factory(_make_hurt, POOL_HURT, self)

	# Impact feel is a presentation concern, so it lives here with the particles
	# rather than in gameplay code.
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.player_damaged.connect(_on_player_damaged)
	EventBus.player_died.connect(_on_player_died)
	EventBus.run_started.connect(_on_run_started)


## Briefly collapses Engine.time_scale. Never shortens a longer stop already in
## flight, so rapid kills cannot cut a death freeze short.
func hit_stop(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	if until <= _hit_stop_until_ms:
		return
	_hit_stop_until_ms = until
	Engine.time_scale = HIT_STOP_SCALE


## Measured against real wall-clock ticks, because delta itself is what we are
## busy distorting.
func _process(_delta: float) -> void:
	if _hit_stop_until_ms > 0 and Time.get_ticks_msec() >= _hit_stop_until_ms:
		_hit_stop_until_ms = 0
		Engine.time_scale = 1.0


func _on_enemy_died(_position: Vector3, _score_value: int) -> void:
	hit_stop(STOP_ON_KILL)


func _on_player_damaged(_amount: float) -> void:
	hit_stop(STOP_ON_PLAYER_HIT)


func _on_player_died() -> void:
	hit_stop(STOP_ON_DEATH)


## A reload can land mid-freeze; never hand the next run a slowed clock.
func _on_run_started() -> void:
	_hit_stop_until_ms = 0
	Engine.time_scale = 1.0


# --- public API --------------------------------------------------------------

func muzzle_flash(at: Vector3, direction: Vector3) -> void:
	_fire(_muzzle, at, direction)


func spark(at: Vector3, direction: Vector3 = Vector3.UP) -> void:
	_fire(_spark, at, direction)


func enemy_death(at: Vector3) -> void:
	_fire(_death, at + Vector3.UP * 0.8, Vector3.UP)


func dash_burst(at: Vector3, direction: Vector3) -> void:
	_fire(_dash, at + Vector3.UP * 0.6, -direction)


func player_hurt(at: Vector3) -> void:
	_fire(_hurt, at + Vector3.UP * 1.0, Vector3.UP)


## Continuous emitters are owned by whoever builds the level, not pooled here.
static func make_embers(extent: float) -> GPUParticles3D:
	var node := _emitter(160, 6.0, false)
	var mat := _process_material(Vector3(0.0, 0.6, 0.0), 0.25, 0.9)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(extent, 6.0, extent)
	mat.gravity = Vector3(0.6, 0.35, 0.2)
	mat.scale_min = 0.5
	mat.scale_max = 1.6
	mat.color = Color(NEON_CYAN, 0.5)
	node.process_material = mat
	node.draw_pass_1 = _quad(0.06, NEON_CYAN, 1.4)
	return node


static func make_steam() -> GPUParticles3D:
	var node := _emitter(46, 2.6, false)
	var mat := _process_material(Vector3.UP, 1.4, 2.6)
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.5
	mat.gravity = Vector3(0.0, 1.2, 0.0)
	mat.spread = 18.0
	mat.scale_min = 1.4
	mat.scale_max = 3.6
	mat.color = Color(0.55, 0.75, 0.95, 0.16)
	node.process_material = mat
	node.draw_pass_1 = _quad(0.5, Color(0.6, 0.8, 1.0), 0.35)
	return node


# --- emitter construction ----------------------------------------------------

func _fire(pool: ScenePool, at: Vector3, direction: Vector3) -> void:
	var node := pool.next() as GPUParticles3D
	if node == null:
		return
	node.global_position = at
	# look_at throws a warning when the target direction is colinear with the up
	# vector, which is exactly the case for the straight-up bursts.
	if direction.length_squared() > 0.001 and absf(direction.normalized().dot(Vector3.UP)) < 0.98:
		node.look_at(at + direction, Vector3.UP, true)
	else:
		node.rotation = Vector3.ZERO
	node.restart()
	node.emitting = true


func _make_muzzle() -> GPUParticles3D:
	var node := _emitter(14, 0.18, true)
	var mat := _process_material(Vector3(0.0, 0.0, 1.0), 7.0, 13.0)
	mat.spread = 16.0
	mat.damping_min = 18.0
	mat.damping_max = 26.0
	mat.scale_min = 0.6
	mat.scale_max = 1.5
	node.process_material = mat
	node.draw_pass_1 = _quad(0.22, HOT_WHITE, 6.0)
	return node


func _make_spark() -> GPUParticles3D:
	var node := _emitter(18, 0.42, true)
	var mat := _process_material(Vector3(0.0, 0.0, 1.0), 5.0, 12.0)
	mat.spread = 62.0
	mat.gravity = Vector3(0.0, -14.0, 0.0)
	mat.damping_min = 3.0
	mat.damping_max = 8.0
	mat.scale_min = 0.4
	mat.scale_max = 1.1
	node.process_material = mat
	node.draw_pass_1 = _quad(0.1, NEON_CYAN, 4.5)
	return node


func _make_death() -> GPUParticles3D:
	var node := _emitter(56, 0.85, true)
	var mat := _process_material(Vector3.UP, 4.0, 14.0)
	mat.spread = 180.0
	mat.gravity = Vector3(0.0, -9.0, 0.0)
	mat.damping_min = 2.0
	mat.damping_max = 6.0
	mat.scale_min = 0.5
	mat.scale_max = 2.2
	node.process_material = mat
	node.draw_pass_1 = _quad(0.18, NEON_MAGENTA, 5.0)
	return node


func _make_dash() -> GPUParticles3D:
	var node := _emitter(30, 0.5, true)
	var mat := _process_material(Vector3(0.0, 0.0, 1.0), 2.0, 7.0)
	mat.spread = 34.0
	mat.damping_min = 6.0
	mat.damping_max = 12.0
	mat.scale_min = 0.8
	mat.scale_max = 2.0
	node.process_material = mat
	node.draw_pass_1 = _quad(0.2, NEON_CYAN, 3.5)
	return node


func _make_hurt() -> GPUParticles3D:
	var node := _emitter(34, 0.6, true)
	var mat := _process_material(Vector3.UP, 3.0, 9.0)
	mat.spread = 180.0
	mat.gravity = Vector3(0.0, -8.0, 0.0)
	mat.scale_min = 0.6
	mat.scale_max = 1.8
	node.process_material = mat
	node.draw_pass_1 = _quad(0.16, Color(1.0, 0.2, 0.2), 4.0)
	return node


static func _emitter(amount: int, lifetime: float, one_shot: bool) -> GPUParticles3D:
	var node := GPUParticles3D.new()
	node.amount = amount
	node.lifetime = lifetime
	node.one_shot = one_shot
	node.emitting = false
	node.explosiveness = 0.92 if one_shot else 0.0
	node.local_coords = false
	return node


static func _process_material(dir: Vector3, min_speed: float, max_speed: float) -> ParticleProcessMaterial:
	var mat := ParticleProcessMaterial.new()
	mat.direction = dir
	mat.initial_velocity_min = min_speed
	mat.initial_velocity_max = max_speed
	mat.gravity = Vector3.ZERO
	mat.spread = 25.0
	# Fade every particle out over its life so nothing pops off screen.
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	mat.color_ramp = ramp_texture
	return mat


## Additive unshaded quad — the look that makes neon read as light rather than
## as paint, and the reason the environment needs glow enabled.
static func _quad(size: float, tint: Color, energy: float) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy
	mat.disable_receive_shadows = true
	mesh.material = mat
	return mesh
