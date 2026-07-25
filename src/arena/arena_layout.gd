class_name ArenaLayout
extends Resource
##
## The arena as data. ArenaBuilder is the only thing that reads it.
##
## An open plaza ringed by towers, not a street grid: a twin-stick fight needs
## sightlines and room to circle-strafe, and an open floor means enemies can
## charge straight at the player with no pathfinding at all.
##

## Half-width of the fighting floor. 42 → an 84x84 m plaza.
@export var plaza_extent: float = 42.0

## Spacing of the glowing floor grid, in metres.
@export var neon_grid_spacing: float = 12.0

@export var layout_seed: int = 20260725

@export_group("Models")
@export var tower_models: Array[String] = []
@export var cover_models: Array[String] = []
@export var car_models: Array[String] = []

@export_group("Skyline")
## Towers on the north, east and west rims.
@export var tower_height: float = 26.0
## The south rim faces the camera, so it stays low or it hides the fight.
@export var south_height: float = 7.0
@export var building_footprint: float = 15.0
@export var building_spacing: float = 18.0

@export_group("Contents")
@export var cover_count: int = 14
@export var car_count: int = 5
## Neon gates the enemies pour out of, spaced evenly around the rim.
@export var gate_count: int = 8
@export var steam_vents: int = 4
