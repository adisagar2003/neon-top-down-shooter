class_name RunConfig
extends Resource
##
## Every number that decides how the game *feels*, in one editable file.
##
## Lives in a .tres so balance passes are a data change, not a code change —
## Godot's Resource system is the engine-native equivalent of Unity's
## ScriptableObject data containers.
##

@export_group("Player")
@export var max_health: float = 100.0
## Strafe speed. High on purpose: this is a twitch game, not a walking sim.
@export var move_speed: float = 9.5
@export var acceleration: float = 90.0
@export var friction: float = 110.0

@export_group("Dash")
@export var dash_speed: float = 26.0
@export var dash_duration: float = 0.16
@export var dash_cooldown: float = 0.55
## Dashing is a get-out-of-trouble button, so it has to actually get you out.
@export var dash_invulnerable: bool = true

@export_group("Weapon")
@export var rounds_per_second: float = 9.0
@export var damage: float = 26.0
@export var projectile_speed: float = 72.0
@export var projectile_lifetime: float = 1.4
@export var spread_degrees: float = 2.2

@export_group("Combo")
## Kills raise the multiplier by one, up to this cap.
@export var combo_max: int = 12
## Time from the last kill until the multiplier resets. Short = pressure.
@export var combo_window: float = 2.6

@export_group("Waves")
@export var first_wave_enemies: int = 6
## Extra enemies per wave, rounded down.
@export var enemies_per_wave: float = 2.4
@export var spawn_interval: float = 0.42
@export var wave_break_seconds: float = 2.4
## Enemy speed multiplier added per wave — the ramp that ends every run.
@export var speed_ramp_per_wave: float = 0.045
## Chance of the heavy enemy type, per wave, capped at 0.45.
@export var brute_chance_per_wave: float = 0.06

@export_group("Feel")
## Trauma added to the camera per event, 0..1. Taking a hit should be the loudest
## thing that happens to the camera, so it dwarfs the others.
@export var shake_on_fire: float = 0.07
@export var shake_on_kill: float = 0.34
@export var shake_on_hit: float = 0.9
@export var shake_on_death: float = 1.0
