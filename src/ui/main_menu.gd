class_name MainMenu
extends Control
##
## Title screen. Two jobs: look like the game, and get out of the way fast.
##
## It knows nothing about the arena — pressing START calls GameState.start_game(),
## which owns the scene paths. Swapping the arena for a different level is a change
## in one autoload, not in here.
##

@onready var title: Label = $Layout/Title
## Offset copy of the title, drawn on top at low alpha to fake a chromatic split.
@onready var title_ghost: Label = $Layout/Title/TitleGhost
@onready var best_label: Label = $Layout/Best
@onready var start_button: Button = $Layout/StartButton
@onready var quit_button: Button = $Layout/QuitButton

var _pulse: float = 0.0


func _ready() -> void:
	start_button.pressed.connect(_on_start_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

	best_label.text = "BEST  %d" % GameState.best_score if GameState.best_score > 0 else ""

	# Keyboard/gamepad players should not have to touch the mouse to start.
	start_button.grab_focus()

	# The city hum starts here, so audio is continuous from title to fight.
	Audio.start_ambience()


func _process(delta: float) -> void:
	# Slow breathing glow on the title. Cheap, and it stops the screen from
	# looking like a still image.
	_pulse += delta
	var glow := 0.75 + 0.25 * sin(_pulse * 2.0)
	title.modulate = Color(0.35, 0.95, 1.0, glow)
	# The offset copy behind the title fakes a chromatic split.
	title_ghost.modulate = Color(1.0, 0.15, 0.7, glow * 0.55)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		_on_start_pressed()
	elif event.is_action_pressed(&"ui_cancel"):
		_on_quit_pressed()


func _on_start_pressed() -> void:
	Audio.ui_click()
	GameState.start_game()


func _on_quit_pressed() -> void:
	Audio.ui_click()
	get_tree().quit()
