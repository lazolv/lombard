extends Node3D

const DROP_HEIGHT := 2.0
const DROP_SPACING := 1.0
const ITEM_SCALE := 4.21875
const REFERENCE_ITEM_MASS := 0.5
const HOP_INTERVAL_MIN := 0.25
const HOP_INTERVAL_MAX := 2.0
const HOP_IMPULSE_SCALE := 5.0
const HOP_HORIZONTAL_IMPULSE_SCALE := HOP_IMPULSE_SCALE * 30.0
const HOP_ANGULAR_IMPULSE_SCALE := 50.0

var stored_items: Array[RigidBody3D] = []
var slippery_physics_material: PhysicsMaterial
@onready var case_model: Node3D = $OpenCase
@onready var floor_collision: CollisionShape3D = get_parent().get_node(
	"WorldFloor/CollisionShape3D"
)


func _ready() -> void:
	slippery_physics_material = PhysicsMaterial.new()
	slippery_physics_material.friction = 0.0
	slippery_physics_material.rough = false
	var world_floor := floor_collision.get_parent() as StaticBody3D
	assert(world_floor != null)
	world_floor.physics_material_override = slippery_physics_material
	_create_storefront_collisions()


func add_item(item_model: Node3D, collision_data: ItemCollisionData) -> RigidBody3D:
	assert(is_instance_valid(item_model))
	assert(collision_data != null)
	assert(collision_data.shapes.size() == collision_data.transforms.size())

	var dropped_item := RigidBody3D.new()
	dropped_item.name = "DroppedPawnItem"
	dropped_item.mass = collision_data.mass
	dropped_item.physics_material_override = slippery_physics_material
	assert(dropped_item.mass > 0.0, "Item mass must be positive.")
	dropped_item.gravity_scale = 6.0
	dropped_item.linear_damp = 0.05
	dropped_item.angular_damp = 0.5
	dropped_item.continuous_cd = true

	item_model.reparent(dropped_item, false)
	item_model.position = Vector3.ZERO
	item_model.scale = Vector3.ONE * ITEM_SCALE

	get_tree().current_scene.add_child(dropped_item)
	dropped_item.global_position = _drop_position(stored_items.size())
	_add_item_collisions(dropped_item, item_model, collision_data)
	_apply_scatter_impulse(dropped_item)
	_start_idle_hopping(dropped_item)
	stored_items.append(dropped_item)
	return dropped_item


func remove_item(dropped_item: RigidBody3D) -> bool:
	var index := stored_items.find(dropped_item)
	if index == -1:
		return false

	stored_items.remove_at(index)
	dropped_item.queue_free()
	return true


func _drop_position(index: int) -> Vector3:
	var column := index % 3
	var row := floori(float(index) / 3.0)
	var position := case_model.global_position
	position.x += (column - 1) * DROP_SPACING
	position.z += row * DROP_SPACING
	position.y = _floor_height() + DROP_HEIGHT + row * 0.25
	return position


func _floor_height() -> float:
	var box_shape := floor_collision.shape as BoxShape3D
	assert(box_shape != null)
	return floor_collision.global_position.y + box_shape.size.y * 0.5


func _add_item_collisions(
	dropped_item: RigidBody3D, item_model: Node3D, collision_data: ItemCollisionData
) -> void:
	assert(not collision_data.shapes.is_empty(), "Item collision data has no shapes.")
	var item_to_body := dropped_item.global_transform.affine_inverse() * item_model.global_transform

	for shape_index in collision_data.shapes.size():
		var collision := CollisionShape3D.new()
		collision.shape = collision_data.shapes[shape_index]
		collision.transform = item_to_body * collision_data.transforms[shape_index]
		dropped_item.add_child(collision)


func _create_storefront_collisions() -> void:
	var storefront: Node3D = get_parent().get_node("Storefront")
	var scene_root := get_parent() as Node3D
	var faces := PackedVector3Array()

	for node in storefront.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue

		var transform_to_root := scene_root.global_transform.affine_inverse() * mesh_instance.global_transform
		for surface_index in mesh_instance.mesh.get_surface_count():
			if mesh_instance.mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
				continue

			var surface_arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = surface_arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = surface_arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for vertex in vertices:
					faces.append(transform_to_root * vertex)
			else:
				for vertex_index in indices:
					faces.append(transform_to_root * vertices[vertex_index])

	assert(not faces.is_empty())
	var storefront_shape := ConcavePolygonShape3D.new()
	storefront_shape.backface_collision = true
	storefront_shape.set_faces(faces)

	var storefront_body := StaticBody3D.new()
	storefront_body.name = "StorefrontCollision"

	var storefront_collision := CollisionShape3D.new()
	storefront_collision.shape = storefront_shape
	storefront_body.add_child(storefront_collision)
	scene_root.call_deferred("add_child", storefront_body)


func _apply_scatter_impulse(dropped_item: RigidBody3D) -> void:
	var mass_scale := dropped_item.mass / REFERENCE_ITEM_MASS
	var angle := randf_range(0.0, TAU)
	var horizontal_direction := Vector3(cos(angle), 0.0, sin(angle))
	var impulse := (
		horizontal_direction * randf_range(2.5, 5.0)
		+ Vector3.UP * randf_range(0.25, 0.65)
	)
	dropped_item.apply_central_impulse(impulse * mass_scale)
	dropped_item.apply_torque_impulse(
		Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0)
		)
		* randf_range(1.0, 2.0)
		* mass_scale
	)


func _start_idle_hopping(dropped_item: RigidBody3D) -> void:
	var hop_timer := Timer.new()
	hop_timer.name = "IdleHopTimer"
	hop_timer.one_shot = true
	hop_timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	dropped_item.add_child(hop_timer)
	hop_timer.timeout.connect(_on_idle_hop_timeout.bind(dropped_item, hop_timer))
	hop_timer.start(randf_range(HOP_INTERVAL_MIN, HOP_INTERVAL_MAX))


func _on_idle_hop_timeout(dropped_item: RigidBody3D, hop_timer: Timer) -> void:
	if not is_instance_valid(dropped_item) or dropped_item.is_queued_for_deletion():
		return

	var mass_scale := dropped_item.mass / REFERENCE_ITEM_MASS
	var hop_impulse := Vector3(
		randf_range(-0.1, 0.1) * HOP_HORIZONTAL_IMPULSE_SCALE,
		randf_range(1.0, 1.5) * HOP_IMPULSE_SCALE,
		randf_range(-0.1, 0.1) * HOP_HORIZONTAL_IMPULSE_SCALE
	)
	dropped_item.apply_central_impulse(hop_impulse * mass_scale)
	dropped_item.apply_torque_impulse(
		Vector3(
			randf_range(-0.1, 0.1) * HOP_ANGULAR_IMPULSE_SCALE,
			randf_range(-0.1, 0.1) * HOP_ANGULAR_IMPULSE_SCALE,
			randf_range(-0.1, 0.1) * HOP_ANGULAR_IMPULSE_SCALE
		)
		* mass_scale
	)
	hop_timer.start(randf_range(HOP_INTERVAL_MIN, HOP_INTERVAL_MAX))
