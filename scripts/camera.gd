extends Camera3D

@onready var rotation_x = rotation_degrees.x
@onready var rotation_y = rotation_degrees.y
@onready var start_y = rotation_degrees.y
@onready var is_taken = false
@onready var viewpoint = $InspectPoint

var coords: Transform3D
var target_item_rotation_x: float = 0.0
var target_item_rotation_y: float = 0.0
var curr_item_rotation_x: float = 0.0
var curr_item_rotation_y: float = 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	# Добавлена проверка Game.item != null
	if Input.is_action_just_pressed("PickUp") and Game.item != null:
		if not is_taken:
			pick_up()
		else:
			put_back()
			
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
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if (
		event is InputEventMouseMotion
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and is_taken == false
	):
		rotation_y = clamp(rotation_y - event.relative.x * 0.05, start_y - 45.0, start_y + 45.0)
		rotation_x = clamp(rotation_x - event.relative.y * 0.05, -60.0, 60.0)
	elif (
		event is InputEventMouseMotion
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and is_taken == true
	):
		target_item_rotation_x += event.relative.y * 0.003
		target_item_rotation_y += event.relative.x * 0.003
