extends Camera3D

@onready var rotation_x = rotation_degrees.x
@onready var rotation_y = rotation_degrees.y
@onready var start_y = rotation_degrees.y
@onready var is_taken = false
@onready var viewpoint = $InspectPoint

var is_looking := false
var coords: Transform3D
var target_item_rotation_x: float = 0.0
var target_item_rotation_y: float = 0.0
var curr_item_rotation_x: float = 0.0
var curr_item_rotation_y: float = 0.0
var _hovered_item: Node3D


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	_update_item_hover()

	if is_looking:
		rotation_degrees.y = lerp(rotation_degrees.y, rotation_y, 12.0 * delta)
		rotation_degrees.x = lerp(rotation_degrees.x, rotation_x, 12.0 * delta)

	if is_taken and Game.item != null:
		var next_x = lerp(curr_item_rotation_x, target_item_rotation_x, 12.0 * delta)
		var next_y = lerp(curr_item_rotation_y, target_item_rotation_y, 12.0 * delta)
		Game.item.rotate(global_transform.basis.y.normalized(), next_y - curr_item_rotation_y)
		Game.item.rotate(global_transform.basis.x.normalized(), next_x - curr_item_rotation_x)
		curr_item_rotation_x = next_x
		curr_item_rotation_y = next_y


func pick_up():
	# Запоминаем координаты прямо в момент взятия со стола
	coords = Game.item.global_transform

	target_item_rotation_x = 0.0
	target_item_rotation_y = 0.0
	curr_item_rotation_x = 0.0
	curr_item_rotation_y = 0.0
	is_taken = true

	Game.item.reparent(viewpoint)
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(Game.item, "position", Vector3.ZERO, 0.4)
	tween.tween_property(Game.item, "rotation", Vector3.ZERO, 0.4)


func put_back():
	is_taken = false
	Game.item.reparent(get_tree().current_scene)
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(Game.item, "global_transform", coords, 0.4)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		is_looking = event.pressed
		Input.mouse_mode = (
			Input.MOUSE_MODE_CAPTURED if is_looking else Input.MOUSE_MODE_VISIBLE
		)
		if not is_looking:
			rotation_x = rotation_degrees.x
			rotation_y = rotation_degrees.y
	elif (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed
		and not is_looking
	):
		_try_click_item(event.position)
	if (
		event is InputEventMouseMotion
		and is_looking
		and is_taken == false
	):
		rotation_y = clamp(rotation_y - event.relative.x * 0.05, start_y - 160.0, start_y + 160.0)
		rotation_x = clamp(rotation_x - event.relative.y * 0.05, -60.0, 60.0)
	elif (
		event is InputEventMouseMotion
		and is_looking
		and is_taken == true
	):
		target_item_rotation_x += event.relative.y * 0.003
		target_item_rotation_y += event.relative.x * 0.003


func _try_click_item(mouse_position: Vector2) -> void:
	var clicked_item := _item_under_mouse(mouse_position)
	if clicked_item == null:
		return

	clicked_item.call("interact")
	get_viewport().set_input_as_handled()


func _update_item_hover() -> void:
	var next_hovered_item: Node3D
	if not is_looking and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		next_hovered_item = _item_under_mouse(get_viewport().get_mouse_position())

	if next_hovered_item == _hovered_item:
		return

	if is_instance_valid(_hovered_item):
		_hovered_item.call("set_hovered", false)
	_hovered_item = next_hovered_item
	if is_instance_valid(_hovered_item):
		_hovered_item.call("set_hovered", true)


func _item_under_mouse(mouse_position: Vector2) -> Node3D:
	if Game.item == null:
		return null

	var item := Game.item as Node3D
	var click_detector := item.get_node_or_null("ClickDetector") as Area3D
	if click_detector == null:
		return null

	var ray_origin := project_ray_origin(mouse_position)
	var ray_end := ray_origin + project_ray_normal(mouse_position) * 1000.0
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.get("collider") == click_detector:
		return item
	return null
