class_name ArenaPlan
extends RefCounted
##
## What the builder hands back: everything another system needs to know about the
## arena it was dropped into.
##
## A RefCounted, not a Node — it holds no children, draws nothing and processes
## nothing, so paying for a Node would be pure overhead.
##

## Neon gate mouths. Enemies spawn here.
var spawn_points: PackedVector3Array = PackedVector3Array()

## Middle of the plaza; where the player starts.
var center: Vector3 = Vector3.ZERO

## Half-width of the fighting floor.
var extent: float = 42.0


func random_spawn(rng: RandomNumberGenerator) -> Vector3:
	if spawn_points.is_empty():
		return center
	return spawn_points[rng.randi_range(0, spawn_points.size() - 1)]
