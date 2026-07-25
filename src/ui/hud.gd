class_name Hud
extends CanvasLayer
##
## Read-only view of the run. Subscribes to EventBus and never writes game state.
##
## This is the payoff of the event bus: the HUD holds no reference to the player,
## the wave director or the arena, and deleting it cannot break gameplay.
##

const TOAST_SECONDS := 1.6

## Ceiling on the damage tint. Above roughly this the screen reads as "broken
## render" rather than "you are nearly dead".
const MAX_VIGNETTE := 0.2
const COMBO_HOT := Color(1.0, 0.35, 0.85)
const COMBO_COOL := Color(0.35, 0.95, 1.0)

@onready var score_label: Label = $Root/TopBar/Score
@onready var kills_label: Label = $Root/TopBar/Kills
@onready var wave_label: Label = $Root/TopBar/Wave
@onready var combo_label: Label = $Root/Combo
@onready var health_bar: ProgressBar = $Root/HealthBar
@onready var toast_label: Label = $Root/Toast
@onready var vignette: ColorRect = $Root/Vignette
@onready var summary_panel: Panel = $Root/Summary
@onready var summary_label: Label = $Root/Summary/SummaryText

var _toast_left: float = 0.0
var _health_fraction: float = 1.0
var _run_over: bool = false


func _ready() -> void:
	EventBus.score_changed.connect(_on_score_changed)
	EventBus.kills_changed.connect(_on_kills_changed)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.combo_changed.connect(_on_combo_changed)
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.toast_requested.connect(_on_toast_requested)
	EventBus.run_ended.connect(_on_run_ended)

	summary_panel.visible = false
	toast_label.text = ""
	combo_label.text = ""
	vignette.color = Color(0.9, 0.05, 0.15, 0.0)


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		toast_label.modulate.a = clampf(_toast_left / 0.5, 0.0, 1.0)
		if _toast_left <= 0.0:
			toast_label.text = ""

	# On death health is 0, so the danger tint would sit at full strength forever
	# and drown the summary panel. Clear it instead.
	if _run_over:
		vignette.color.a = move_toward(vignette.color.a, 0.0, delta * 0.6)
		return

	# Damage vignette pulses as health drops — peripheral warning that needs no
	# reading, which matters when the player is watching the middle of the screen.
	var danger := clampf(1.0 - _health_fraction / 0.45, 0.0, 1.0)
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.006)
	vignette.color.a = danger * MAX_VIGNETTE * pulse


func _on_score_changed(score: int) -> void:
	score_label.text = "%d" % score


func _on_kills_changed(kills: int) -> void:
	kills_label.text = "%d kills" % kills


func _on_wave_started(index: int, _enemy_count: int) -> void:
	wave_label.text = "WAVE %d" % index


func _on_combo_changed(multiplier: int, fraction_remaining: float) -> void:
	if multiplier <= 1:
		combo_label.text = ""
		return
	combo_label.text = "x%d" % multiplier
	# Colour tracks the multiplier, alpha tracks the window running out.
	var heat := clampf(float(multiplier) / float(GameState.config.combo_max), 0.0, 1.0)
	combo_label.modulate = COMBO_COOL.lerp(COMBO_HOT, heat)
	combo_label.modulate.a = 0.35 + 0.65 * clampf(fraction_remaining, 0.0, 1.0)


func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	_health_fraction = current / maximum if maximum > 0.0 else 0.0


func _on_toast_requested(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	_toast_left = TOAST_SECONDS


func _on_run_ended(summary: Dictionary) -> void:
	_run_over = true
	summary_panel.visible = true
	var headline := "NEW BEST" if summary.get("new_best", false) else "SYSTEM FAILURE"
	summary_label.text = "%s\n\nwave %d reached\n%d kills\n%d points\nbest  %d\n\nR to jack back in     ESC for menu" % [
		headline, summary["wave"], summary["kills"], summary["score"], summary.get("best", 0),
	]
