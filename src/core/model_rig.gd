class_name ModelRig
extends Node3D
##
## Visual half of a character. Instantiates a Kenney character .glb, normalises
## its height, fixes up the imported animation loop flags, and exposes `play()`.
##
## This is the Component pattern doing real work: Player and Pedestrian are
## completely different actors with different brains, but they wear the same rig.
## Neither inherits from the other, and swapping the model is a data change
## (`model_scene`), not a code change.
##

## Any of res://assets/kenney/characters/character-*.glb
@export var model_scene: PackedScene

## Kenney characters are ~9 units tall; a human should be ~1.8m in our world.
@export var target_height: float = 1.8

## Imported glTF clips default to non-looping. These are the ones we hold.
@export var looping_animations: Array[String] = [
	"idle", "walk", "sprint", "holding-both", "holding-right", "sit", "drive",
]

var animator: AnimationPlayer

var _model: Node3D
var _current: StringName = &""


func _ready() -> void:
	if _model == null:
		build()


## Idempotent, and callable before _ready so spawners can configure a rig the
## same frame they instantiate it.
func build() -> void:
	if _model != null:
		_model.queue_free()
		_model = null
	if model_scene == null:
		push_error("%s: model_scene not set" % name)
		return

	_model = model_scene.instantiate() as Node3D
	add_child(_model)

	var factor := ModelUtils.scale_to_height(_model, target_height)
	_model.scale = Vector3.ONE * factor

	# Kenney rigs sit with feet at y=0 but a small negative offset on some parts;
	# pin the visual to the ground plane so the capsule and the mesh agree.
	var box := ModelUtils.local_aabb(_model)
	_model.position.y = -box.position.y * factor

	animator = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animator == null:
		push_warning("%s: no AnimationPlayer in %s" % [name, model_scene.resource_path])
		return
	for clip_name in looping_animations:
		var clip := animator.get_animation(clip_name)
		if clip != null:
			clip.loop_mode = Animation.LOOP_LINEAR


## Cross-fades to `clip_name`. No-ops when that clip is already playing, so it is
## safe (and intended) to call this every frame from a state.
func play(clip_name: StringName, speed: float = 1.0, blend: float = 0.15) -> void:
	if animator == null or _current == clip_name:
		return
	if not animator.has_animation(String(clip_name)):
		push_warning("%s: no animation '%s'" % [name, clip_name])
		return
	_current = clip_name
	animator.play(String(clip_name), blend, speed)


## Yaw the visual only — never the physics body, whose basis stays axis-aligned
## so that wall sliding behaves predictably.
func face_direction(direction: Vector3, delta: float, turn_speed: float) -> void:
	if direction.length_squared() < 0.001:
		return
	# Kenney assets are authored facing +Z, NOT Godot's -Z "forward" (verified
	# from the car kit: front wheels sit at +Z). So aim +Z down `direction` —
	# using the usual atan2(-x, -z) makes every character walk backwards.
	var target := atan2(direction.x, direction.z)
	rotation.y = lerp_angle(rotation.y, target, clampf(turn_speed * delta, 0.0, 1.0))
