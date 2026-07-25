extends Node
##
## All sound in the game. Autoloaded as `Audio`.
##
## Structure mirrors Vfx deliberately: gameplay *facts* arrive over EventBus,
## while high-frequency presentation calls (a shot, a footstep) come in as direct
## service calls. Nothing in here can affect gameplay, so it is always safe to
## delete a cue.
##
## Playback uses a ring of plain AudioStreamPlayers rather than positional
## AudioStreamPlayer3D nodes. The camera — and therefore the listener — sits ~29 m
## above the fight, so 3D attenuation would silence everything at default unit
## sizes. With one player, centred action and a top-down camera, a 2D mix is both
## simpler and what the game actually wants.
##

## Mix balance, in decibels. Kept in code on purpose (see SoundBank).
const DB_LASER := -13.0
const DB_ENEMY_HIT := -9.0
const DB_ENEMY_DEATH := -6.0
const DB_PLAYER_HURT := -3.0
const DB_DASH := -9.0
const DB_FOOTSTEP := -21.0
const DB_WAVE := -5.0
const DB_RUN_OVER := -4.0
const DB_UI := -10.0
const DB_AMBIENCE := -22.0

const BANK_PATH := "res://data/sound_bank.tres"
const VOICES := 20

var bank: SoundBank
var muted: bool = false

var _voices: ScenePool
var _ambience: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	bank = load(BANK_PATH) as SoundBank
	if bank == null:
		push_warning("sound_bank.tres missing — the game will run silently")
		bank = SoundBank.new()

	_voices = ScenePool.of_factory(_make_voice, VOICES, self)
	_ambience = AudioStreamPlayer.new()
	_ambience.volume_db = DB_AMBIENCE
	add_child(_ambience)

	EventBus.run_started.connect(_on_run_started)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.player_damaged.connect(_on_player_damaged)
	EventBus.player_dashed.connect(_on_player_dashed)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.wave_started.connect(_on_wave_started)


# --- direct service calls (high frequency) -----------------------------------

func shot() -> void:
	_play(bank.laser, DB_LASER, 0.94, 1.08)


func hit() -> void:
	_play(bank.enemy_hit, DB_ENEMY_HIT, 0.9, 1.15)


func footstep() -> void:
	_play(bank.footstep, DB_FOOTSTEP, 0.88, 1.14)


## Menu feedback. Allowed after a run ends, since the menu is where you land.
func ui_click() -> void:
	_play(bank.ui_click, DB_UI, 1.0, 1.0, true)


## Starts the city hum. Called on run start and by the menu, so the soundscape is
## continuous from the moment the game opens.
func start_ambience() -> void:
	if bank.ambience == null:
		return
	# Imported .ogg streams default to non-looping; ambience has to loop.
	if bank.ambience is AudioStreamOggVorbis:
		(bank.ambience as AudioStreamOggVorbis).loop = true
	if _ambience.playing and is_equal_approx(_ambience.volume_db, DB_AMBIENCE):
		return
	_ambience.volume_db = DB_AMBIENCE
	_ambience.stream = bank.ambience
	_ambience.play()


# --- EventBus reactions ------------------------------------------------------

func _on_run_started() -> void:
	# Also restores the level the previous run's fade-out left behind, or the
	# second run of a session would play in silence.
	start_ambience()


## Death has to sound like death: cut everything that was in flight, play one
## stinger, then take the city hum down and actually stop it.
func _on_run_ended(_summary: Dictionary) -> void:
	stop_all_voices()
	_play(bank.run_over, DB_RUN_OVER, 1.0, 1.0, true)
	var tween := create_tween()
	tween.tween_property(_ambience, "volume_db", -60.0, 0.7)
	tween.tween_callback(_ambience.stop)


## Silences every pooled voice immediately, cutting sound tails.
func stop_all_voices() -> void:
	for i in VOICES:
		var voice := _voices.next() as AudioStreamPlayer
		if voice != null and voice.playing:
			voice.stop()


func _on_player_damaged(_amount: float) -> void:
	_play(bank.player_hurt, DB_PLAYER_HURT, 0.95, 1.05)


func _on_player_dashed() -> void:
	_play(bank.dash, DB_DASH, 1.0, 1.12)


func _on_enemy_died(_position: Vector3, _score_value: int) -> void:
	_play(bank.enemy_death, DB_ENEMY_DEATH, 0.9, 1.12)


func _on_wave_started(_index: int, _enemy_count: int) -> void:
	_play(bank.wave_start, DB_WAVE)


# --- plumbing ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"mute"):
		muted = not muted
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), muted)


## `allow_after_run` exists for the one cue that is *about* the run ending. Every
## other cue is suppressed once the run is over, so a bolt fired or a hit landed
## in the last frame before death cannot keep the mix alive under the summary.
func _play(
	streams: Array[AudioStream],
	volume_db: float,
	pitch_min := 1.0,
	pitch_max := 1.0,
	allow_after_run := false
) -> void:
	if streams.is_empty():
		return
	if not allow_after_run and GameState.phase == GameState.Phase.FINISHED:
		return
	var voice := _voices.next() as AudioStreamPlayer
	if voice == null:
		return
	voice.stream = streams[_rng.randi_range(0, streams.size() - 1)]
	voice.volume_db = volume_db
	voice.pitch_scale = _rng.randf_range(pitch_min, pitch_max)
	voice.play()


func _make_voice() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = &"Master"
	return player
