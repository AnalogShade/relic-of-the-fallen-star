@tool
extends Node3D
## Keep one shared PackedScene loaded with the world. Uploading its textures
## mid-walk stalls the Compatibility renderer even with threaded loading.
## Only instantiate skeletons, meshes and animation players near the actor.
signal attached(model: Node3D)
signal detached

@export var model_scene: PackedScene
const PREFETCH := 30.0
const RELEASE := 55.0
var model: Node3D

func _ready() -> void:
	if Engine.is_editor_hint() and model_scene:
		update_distance(0.0, 0.0)

func update_distance(distance: float, visible_range: float) -> void:
	if model:
		if distance > visible_range + RELEASE:
			detached.emit()
			model.queue_free()
			model = null
	elif distance <= visible_range + PREFETCH:
		model = model_scene.instantiate()
		add_child(model)
		attached.emit(model)
