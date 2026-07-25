extends Node3D
##
## Composition root. The only place that knows the boot order.
##
## Every system below is inert until something calls it — none of them find each
## other through the scene tree or through autoloads. That is what makes them
## testable in isolation and what makes this the first file to read.
##

@export var player_scene: PackedScene

@onready var arena: ArenaBuilder = $Arena
@onready var waves: WaveDirector = $WaveDirector


func _ready() -> void:
	# 1. Geometry first — everything else needs a floor to stand on.
	var plan := arena.build()

	# 2. The player, in the middle of the plaza.
	var player := player_scene.instantiate() as Node3D
	player.position = plan.center + Vector3(0.0, 0.6, 0.0)
	add_child(player)

	# 3. Waves, which spawn at the gates the arena reported.
	waves.begin(plan)

	# 4. Start the run last, so no time is charged to world building.
	GameState.start_run()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart"):
		GameState.restart()
	elif event.is_action_pressed(&"ui_cancel"):
		GameState.to_menu()
