class_name ModelUtils
##
## Stateless helpers for working with imported glTF models.
##
## Kenney's packs are authored at wildly different scales — a Blocky Character
## is 9 units tall while a City Kit building is 1.3 units tall. Rather than
## hand-tuning a magic scale per model (which breaks the moment you swap a
## model), we measure the mesh bounds at load time and derive the scale.
##
## Extends nothing on purpose: this is a namespace of static functions, not a
## node and not a resource. Nothing to instantiate, nothing to free.
##


## Combined bounding box of every MeshInstance3D under `root`, expressed in
## `root`'s local space. Safe to call before the node enters the tree, which is
## why it walks local transforms instead of reading global_transform.
static func local_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var found := false
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var box: AABB = _relative_transform(root, mesh_instance) * mesh_instance.mesh.get_aabb()
		if found:
			result = result.merge(box)
		else:
			result = box
			found = true
	return result


## Uniform scale that makes `root` exactly `target_height` units tall.
static func scale_to_height(root: Node3D, target_height: float) -> float:
	var size := local_aabb(root).size
	if size.y <= 0.0:
		return 1.0
	return target_height / size.y


## Uniform scale that makes `root`'s widest horizontal axis fit `target_width`.
static func scale_to_footprint(root: Node3D, target_width: float) -> float:
	var size := local_aabb(root).size
	var widest := maxf(size.x, size.z)
	if widest <= 0.0:
		return 1.0
	return target_width / widest


static func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var walker: Node3D = node
	while walker != null and walker != root:
		result = walker.transform * result
		walker = walker.get_parent() as Node3D
	return result
