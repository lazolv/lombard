extends Node3D

const ITEM_MODELS := [
	{
		"scene": preload("res://models/ring/ring.tscn"),
		"collision_data": preload("res://models/ring/ring_collision_data.tres"),
		"name": "Кольцо с бриллиантом",
		"base_value": 50000,
		"is_fake": false,
	},
	{
		"scene": preload("res://models/ring/ring_fake.tscn"),
		"collision_data": preload("res://models/ring/ring_collision_data.tres"),
		"name": "Кольцо с бриллиантом",
		"base_value": 50000,
		"is_fake": true,
	},
	{
		"scene": preload("res://models/clock/clock.tscn"),
		"collision_data": preload("res://models/clock/clock_collision_data.tres"),
		"name": "Часы",
		"base_value": 25000,
		"is_fake": false,
	},
	{
		"scene": preload("res://models/clock/clock_fake.tscn"),
		"collision_data": preload("res://models/clock/clock_collision_data.tres"),
		"name": "Часы",
		"base_value": 25000,
		"is_fake": true,
	},
]

@export var model: PackedScene
var collision_data: ItemCollisionData
@export var n: String
@export var base_value: int
var is_fake: bool = false
@export var is_stolen: bool = [false, true].pick_random()
@export_range(0.0, 1.0, 0.01) var quality: float = randf_range(0.0, 1.0)

var true_value: int = 0
var _highlight_material: StandardMaterial3D
var _hovered := false
var _mesh_instances: Array[MeshInstance3D] = []
var _original_material_overlays: Array[Material] = []


func _ready() -> void:
	var item_definition: Dictionary = ITEM_MODELS.pick_random()
	model = item_definition["scene"]
	collision_data = item_definition["collision_data"]
	n = item_definition["name"]
	base_value = item_definition["base_value"]
	is_fake = item_definition["is_fake"]
	var item_model := model.instantiate() as Node3D
	add_child(item_model)
	_cache_model_meshes(item_model)
	_create_highlight_material()
	_add_click_detector(item_model)
	true_value = calc_true_value()


func _cache_model_meshes(item_model: Node3D) -> void:
	if item_model is MeshInstance3D:
		_store_mesh_overlay(item_model as MeshInstance3D)

	for node in item_model.find_children("*", "MeshInstance3D", true, false):
		_store_mesh_overlay(node as MeshInstance3D)


func _store_mesh_overlay(mesh_instance: MeshInstance3D) -> void:
	_mesh_instances.append(mesh_instance)
	_original_material_overlays.append(mesh_instance.material_overlay)


func _create_highlight_material() -> void:
	_highlight_material = StandardMaterial3D.new()
	_highlight_material.albedo_color = Color(1.0, 0.78, 0.18, 0.42)
	_highlight_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _add_click_detector(item_model: Node3D) -> void:
	var click_detector := Area3D.new()
	click_detector.name = "ClickDetector"
	click_detector.input_ray_pickable = true
	click_detector.collision_mask = 0
	add_child(click_detector)

	var model_bounds := _get_model_bounds(item_model)
	var hitbox := BoxShape3D.new()
	hitbox.size = (model_bounds.size * 1.8).max(Vector3(0.45, 0.45, 0.45))
	var collision := CollisionShape3D.new()
	collision.shape = hitbox
	collision.position = model_bounds.get_center()
	click_detector.add_child(collision)


func _get_model_bounds(item_model: Node3D) -> AABB:
	var visual_nodes := item_model.find_children("*", "VisualInstance3D", true, false)
	if item_model is VisualInstance3D:
		visual_nodes.push_front(item_model)

	var bounds := AABB()
	var has_bounds := false
	var item_inverse := item_model.global_transform.affine_inverse()
	for node in visual_nodes:
		var visual := node as VisualInstance3D
		var visual_transform := item_inverse * visual.global_transform
		var visual_bounds: AABB = visual.get_aabb() * visual_transform
		if has_bounds:
			bounds = bounds.merge(visual_bounds)
		else:
			bounds = visual_bounds
			has_bounds = true

	if not has_bounds:
		return AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)
	return bounds


func set_hovered(hovered: bool) -> void:
	if _hovered == hovered:
		return

	_hovered = hovered
	for index in _mesh_instances.size():
		var mesh_instance := _mesh_instances[index]
		if is_instance_valid(mesh_instance):
			mesh_instance.material_overlay = (
				_highlight_material if hovered else _original_material_overlays[index]
			)


func interact() -> void:
	if Game.camera == null or Game.camera.is_looking or Game.item != self:
		return

	if Game.camera.is_taken:
		Game.camera.put_back()
	else:
		Game.camera.pick_up()
		Game.inspect_current_item()


func calc_true_value() -> int:
	var value := float(base_value) * quality
	if is_fake:
		value *= 0.1
	return roundi(value)
