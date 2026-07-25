class_name ScenePool
extends RefCounted
##
## Fixed-size ring buffer of pre-instantiated nodes.
##
## Deliberately NOT an acquire/release pool. Everything pooled here is
## fire-and-forget with a bounded lifetime (a bullet that expires, a particle
## burst that finishes), so handing out the next slot in a ring and letting it
## wrap is both simpler and impossible to leak or exhaust: there is no "give it
## back" call for a caller to forget.
##
## Size the ring above peak concurrency and wrap-around never steals a live
## object. Example: 8 shots/second with a 1.6 s bullet lifetime peaks at ~13
## bullets, so a ring of 48 leaves 3x headroom.
##

var _items: Array[Node] = []
var _cursor: int = 0


## Pool of instances of a .tscn.
static func of_scene(scene: PackedScene, size: int, parent: Node) -> ScenePool:
	var pool := ScenePool.new()
	assert(scene != null, "ScenePool.of_scene needs a scene")
	for _i in size:
		pool._adopt(scene.instantiate(), parent)
	return pool


## Pool of nodes built by a callable — for effects configured in code rather
## than saved as a scene file.
static func of_factory(factory: Callable, size: int, parent: Node) -> ScenePool:
	var pool := ScenePool.new()
	for _i in size:
		pool._adopt(factory.call() as Node, parent)
	return pool


## Next slot in the ring. Never null once the pool is filled.
func next() -> Node:
	if _items.is_empty():
		return null
	var item := _items[_cursor]
	_cursor = (_cursor + 1) % _items.size()
	return item


func size() -> int:
	return _items.size()


func _adopt(item: Node, parent: Node) -> void:
	if item == null:
		return
	parent.add_child(item)
	_items.append(item)
