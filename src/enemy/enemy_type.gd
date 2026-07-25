class_name EnemyType
extends Resource
##
## One kind of hostile, as data. Adding a third type is a new .tres file, not a
## new class — the behaviour is identical, only the numbers differ.
##
## This is the Type Object pattern: kinds of things defined in data rather than in
## a class hierarchy.
##

@export var display_name: String = "Drone"

## Any of res://assets/kenney/characters/character-*.glb
@export var model_scene: PackedScene

@export_group("Stats")
@export var max_health: float = 40.0
@export var speed: float = 6.4
@export var damage: float = 9.0
## Seconds between contact hits.
@export var attack_interval: float = 0.75
## Distance at which it can land a hit.
@export var attack_range: float = 2.0
@export var score_value: int = 10

@export_group("Presentation")
@export var body_height: float = 1.8
## Colour of the ground ring that makes it readable in the dark.
@export var ring_color: Color = Color(1.0, 0.15, 0.7)
@export var ring_radius: float = 0.75
