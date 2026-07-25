extends Node
##
## Authoritative run state: phase, score, kills, combo. One writer, many readers.
##
## Systems never mutate these fields directly — they call the methods here and
## learn the result through EventBus. "Who changed the score?" is answerable by
## reading this one file.
##
## The combo multiplier lives here rather than on the player because it is a
## property of the *run*, not of the body walking around.
##

enum Phase { READY, PLAYING, FINISHED }

const CONFIG_PATH := "res://data/run_config.tres"

## Scene flow lives here because it is the definition of a globally single
## concern: there is exactly one "which screen am I on". Keeping the two paths in
## one file means no other script hard-codes a scene path.
const MENU_SCENE := "res://scenes/main_menu.tscn"
const ARENA_SCENE := "res://scenes/arena.tscn"

var config: RunConfig
var phase: Phase = Phase.READY
var score: int = 0
var kills: int = 0
var wave: int = 0
var combo: int = 1

## Survives scene changes because this is an autoload — the cheapest possible
## "best score" with no save file.
var best_score: int = 0

var _combo_left: float = 0.0


func _ready() -> void:
	config = load(CONFIG_PATH) as RunConfig
	if config == null:
		push_warning("run_config.tres missing — falling back to code defaults")
		config = RunConfig.new()
	set_process(false)
	# Scoring reacts to the world rather than the world reporting to the score:
	# an enemy announces that it died, and this is the only listener that cares
	# about turning that into points.
	EventBus.enemy_died.connect(_on_enemy_died)


func start_run() -> void:
	phase = Phase.PLAYING
	score = 0
	kills = 0
	wave = 0
	combo = 1
	_combo_left = 0.0
	set_process(true)
	EventBus.run_started.emit()
	EventBus.score_changed.emit(score)
	EventBus.kills_changed.emit(kills)
	EventBus.combo_changed.emit(combo, 0.0)


func _process(delta: float) -> void:
	if phase != Phase.PLAYING or combo <= 1:
		return
	_combo_left = maxf(0.0, _combo_left - delta)
	EventBus.combo_changed.emit(combo, _combo_left / config.combo_window)
	if is_zero_approx(_combo_left):
		combo = 1
		EventBus.combo_changed.emit(combo, 0.0)


## Called by Enemy when it dies. Score scales with the live multiplier, which is
## the whole incentive to keep pushing forward instead of kiting.
func register_kill(base_value: int) -> void:
	if phase != Phase.PLAYING:
		return
	kills += 1
	score += base_value * combo
	combo = mini(combo + 1, config.combo_max)
	_combo_left = config.combo_window
	EventBus.score_changed.emit(score)
	EventBus.kills_changed.emit(kills)
	EventBus.combo_changed.emit(combo, 1.0)


func _on_enemy_died(_position: Vector3, score_value: int) -> void:
	register_kill(score_value)


func set_wave(index: int) -> void:
	wave = index


func end_run(reason: String) -> void:
	if phase == Phase.FINISHED:
		return
	phase = Phase.FINISHED
	set_process(false)
	var beat_best := score > best_score
	best_score = maxi(best_score, score)
	EventBus.run_ended.emit({
		"score": score,
		"kills": kills,
		"wave": wave,
		"reason": reason,
		"best": best_score,
		"new_best": beat_best,
	})


func restart() -> void:
	phase = Phase.READY
	get_tree().reload_current_scene()


## Menu -> arena. The arena's own _ready calls start_run().
func start_game() -> void:
	phase = Phase.READY
	get_tree().change_scene_to_file(ARENA_SCENE)


func to_menu() -> void:
	phase = Phase.READY
	get_tree().change_scene_to_file(MENU_SCENE)


func is_playing() -> bool:
	return phase == Phase.PLAYING
