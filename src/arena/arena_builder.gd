class_name ArenaBuilder
extends Node3D
##
## Builds the arena at runtime from an ArenaLayout and returns an ArenaPlan.
##
## Generated rather than hand-placed so that "make the plaza bigger" or "swap the
## skyline" is a number in a .tres instead of an afternoon of dragging nodes, and
## so arena.tscn stays small enough to read. A fixed seed keeps every playtest
## identical unless the seed changes.
##
## It builds geometry and nothing else — no scoring, no spawning, no gameplay.
##

signal built(plan: ArenaPlan)

@export var layout: ArenaLayout

const WALL_HEIGHT := 30.0
const NEON_CYAN := Color(0.2, 0.95, 1.0)
const NEON_MAGENTA := Color(1.0, 0.15, 0.7)

var plan: ArenaPlan

var _rng := RandomNumberGenerator.new()
var _wet_concrete: StandardMaterial3D
var _neon_cyan: StandardMaterial3D
var _neon_magenta: StandardMaterial3D
var _strip_mesh: BoxMesh


func build() -> ArenaPlan:
	assert(layout != null, "ArenaBuilder needs an ArenaLayout")
	_rng.seed = layout.layout_seed
	plan = ArenaPlan.new()
	plan.extent = layout.plaza_extent

	_make_materials()
	_build_floor()
	_build_neon_grid()
	_build_rim_lights()
	_build_walls()
	_build_skyline()
	_build_gates()
	_build_cover()
	_build_atmosphere()

	built.emit(plan)
	return plan


# --- materials ---------------------------------------------------------------

func _make_materials() -> void:
	# Low roughness + some metallic reads as wet asphalt under neon.
	_wet_concrete = StandardMaterial3D.new()
	_wet_concrete.albedo_color = Color(0.05, 0.06, 0.08)
	_wet_concrete.roughness = 0.22
	_wet_concrete.metallic = 0.4

	_neon_cyan = _make_neon(NEON_CYAN)
	_neon_magenta = _make_neon(NEON_MAGENTA)

	_strip_mesh = BoxMesh.new()
	_strip_mesh.size = Vector3(layout.plaza_extent * 2.0, 0.04, 0.14)


func _make_neon(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = tint
	# Pushed well past 1.0 so the environment's glow pass blooms it.
	mat.emission_energy_multiplier = 4.5
	return mat


# --- floor and grid ----------------------------------------------------------

func _build_floor() -> void:
	var extent := layout.plaza_extent
	var visual := MeshInstance3D.new()
	visual.name = "Floor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(extent * 2.6, extent * 2.6)
	visual.mesh = plane
	visual.material_override = _wet_concrete
	add_child(visual)

	var body := StaticBody3D.new()
	body.name = "FloorBody"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(extent * 2.6, 2.0, extent * 2.6)
	shape.shape = box
	shape.position.y = -1.0
	body.add_child(shape)
	add_child(body)


## Glowing floor grid. ~14 strips as individual nodes would be fine, but the
## MultiMesh keeps it at two draw calls and makes the pattern trivial to widen.
func _build_neon_grid() -> void:
	var extent := layout.plaza_extent
	var along_x: Array[Transform3D] = []
	var along_z: Array[Transform3D] = []
	var line := -extent
	while line <= extent:
		along_x.append(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, line)))
		along_z.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(line, 0.02, 0.0)))
		line += layout.neon_grid_spacing
	_add_multimesh("GridX", along_x, _neon_cyan)
	_add_multimesh("GridZ", along_z, _neon_cyan)


func _add_multimesh(node_name: String, transforms: Array[Transform3D], material: Material) -> void:
	if transforms.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _strip_mesh
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	node.material_override = material
	add_child(node)


## Magenta light bars along the plaza boundary — the visual "edge of the ring".
func _build_rim_lights() -> void:
	var extent := layout.plaza_extent
	var holder := Node3D.new()
	holder.name = "RimLights"
	add_child(holder)
	for i in 4:
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(extent * 2.0, 0.5, 0.3)
		bar.mesh = box
		bar.material_override = _neon_magenta
		var offset := _side_offset(i) * extent
		bar.position = offset + Vector3.UP * 0.25
		bar.rotation.y = PI * 0.5 if absf(offset.x) > 0.01 else 0.0
		holder.add_child(bar)


func _build_walls() -> void:
	var extent := layout.plaza_extent
	var holder := Node3D.new()
	holder.name = "Walls"
	add_child(holder)
	for i in 4:
		var body := StaticBody3D.new()
		var offset := _side_offset(i) * (extent + 0.5)
		body.position = offset + Vector3.UP * (WALL_HEIGHT * 0.5)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var thin := 1.0
		box.size = Vector3(extent * 2.4, WALL_HEIGHT, thin) if absf(offset.z) > 0.01 \
				else Vector3(thin, WALL_HEIGHT, extent * 2.4)
		shape.shape = box
		body.add_child(shape)
		holder.add_child(body)


# --- skyline -----------------------------------------------------------------

func _build_skyline() -> void:
	if layout.tower_models.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "Skyline"
	add_child(holder)

	var extent := layout.plaza_extent
	var ring := extent + layout.building_footprint * 0.7 + 3.0
	var steps := int((extent * 2.0) / layout.building_spacing) + 1

	for side in 4:
		var offset := _side_offset(side)
		# The south rim (+Z) faces the camera, so it stays low.
		var height := layout.south_height if offset.z > 0.5 else layout.tower_height
		for i in steps:
			var along := -extent + float(i) * layout.building_spacing + layout.building_spacing * 0.5
			var spot := offset * ring
			if absf(offset.x) > 0.5:
				spot.z = along
			else:
				spot.x = along
			_add_building(holder, spot, height)


func _add_building(holder: Node3D, spot: Vector3, height: float) -> void:
	var path: String = layout.tower_models[_rng.randi_range(0, layout.tower_models.size() - 1)]
	var node := _spawn_model(holder, path, spot)
	if node == null:
		return
	# Fit the footprint, then clamp the height so the skyline stays a backdrop.
	var factor := minf(
		ModelUtils.scale_to_footprint(node, layout.building_footprint),
		ModelUtils.scale_to_height(node, height * _rng.randf_range(0.75, 1.0))
	)
	node.scale = Vector3.ONE * factor
	node.rotation.y = float(_rng.randi_range(0, 3)) * PI * 0.5

	var box := ModelUtils.local_aabb(node)
	var body := StaticBody3D.new()
	body.position = spot
	body.rotation.y = node.rotation.y
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = box.size * factor
	shape.shape = box_shape
	shape.position = (box.position + box.size * 0.5) * factor
	body.add_child(shape)
	holder.add_child(body)


# --- gates, cover, atmosphere ------------------------------------------------

## Enemy entry points: a pair of neon pillars and a magenta light, evenly spaced
## around the rim. They are the only thing telling the player where to look.
func _build_gates() -> void:
	var holder := Node3D.new()
	holder.name = "Gates"
	add_child(holder)

	var extent := layout.plaza_extent
	for i in layout.gate_count:
		var angle := TAU * float(i) / float(layout.gate_count)
		# Project the angle onto the square rim so gates sit on the wall, not a circle.
		var direction := Vector3(sin(angle), 0.0, cos(angle))
		var scale_to_edge := extent / maxf(absf(direction.x), absf(direction.z))
		var mouth := direction * scale_to_edge

		var gate := Node3D.new()
		gate.position = mouth
		holder.add_child(gate)

		var side := Vector3(-direction.z, 0.0, direction.x).normalized()
		for sign_index in [-1.0, 1.0]:
			var pillar := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.5, 5.0, 0.5)
			pillar.mesh = box
			pillar.material_override = _neon_magenta
			pillar.position = side * (2.6 * sign_index) + Vector3.UP * 2.5
			gate.add_child(pillar)

		var lamp := OmniLight3D.new()
		lamp.light_color = NEON_MAGENTA
		lamp.light_energy = 6.0
		lamp.omni_range = 16.0
		lamp.position = Vector3.UP * 4.0
		gate.add_child(lamp)

		# Spawn just inside the wall so enemies are immediately reachable.
		plan.spawn_points.append(mouth - direction * 2.5)


func _build_cover() -> void:
	var holder := Node3D.new()
	holder.name = "Cover"
	add_child(holder)
	var extent := layout.plaza_extent

	for _i in layout.cover_count:
		if layout.cover_models.is_empty():
			break
		var spot := _open_spot(extent * 0.78, 10.0)
		var path: String = layout.cover_models[_rng.randi_range(0, layout.cover_models.size() - 1)]
		var node := _spawn_model(holder, path, spot)
		if node == null:
			continue
		node.scale = Vector3.ONE * ModelUtils.scale_to_height(node, _rng.randf_range(1.4, 2.6))
		node.rotation.y = _rng.randf() * TAU
		_add_prop_collider(holder, node, spot)

	for _i in layout.car_count:
		if layout.car_models.is_empty():
			break
		var spot := _open_spot(extent * 0.88, 16.0)
		var path: String = layout.car_models[_rng.randi_range(0, layout.car_models.size() - 1)]
		var node := _spawn_model(holder, path, spot)
		if node == null:
			continue
		node.scale = Vector3.ONE * ModelUtils.scale_to_footprint(node, 4.3)
		node.rotation.y = _rng.randf() * TAU
		_add_prop_collider(holder, node, spot)


func _add_prop_collider(holder: Node3D, node: Node3D, spot: Vector3) -> void:
	var box := ModelUtils.local_aabb(node)
	var factor: float = node.scale.x
	var body := StaticBody3D.new()
	body.position = spot
	body.rotation.y = node.rotation.y
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = box.size * factor
	shape.shape = box_shape
	shape.position = (box.position + box.size * 0.5) * factor
	body.add_child(shape)
	holder.add_child(body)


func _build_atmosphere() -> void:
	var embers := VfxDirector.make_embers(layout.plaza_extent)
	embers.name = "Embers"
	embers.position = Vector3(0.0, 3.0, 0.0)
	embers.emitting = true
	add_child(embers)

	for _i in layout.steam_vents:
		var vent := VfxDirector.make_steam()
		vent.position = _open_spot(layout.plaza_extent * 0.8, 12.0)
		vent.emitting = true
		add_child(vent)


# --- helpers -----------------------------------------------------------------

## A point inside the plaza that is not on top of the player's spawn.
func _open_spot(limit: float, keep_clear: float) -> Vector3:
	for _attempt in 24:
		var spot := Vector3(
			_rng.randf_range(-limit, limit), 0.0, _rng.randf_range(-limit, limit)
		)
		if spot.length() > keep_clear:
			return spot
	return Vector3(limit, 0.0, limit)


func _spawn_model(holder: Node3D, path: String, spot: Vector3) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("ArenaBuilder: cannot load %s" % path)
		return null
	var node := scene.instantiate() as Node3D
	node.position = spot
	holder.add_child(node)
	return node


func _side_offset(side: int) -> Vector3:
	match side:
		0: return Vector3.FORWARD
		1: return Vector3.RIGHT
		2: return Vector3.BACK
		_: return Vector3.LEFT
