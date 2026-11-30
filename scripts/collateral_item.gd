extends Node3D

const ITEM_MODELS := [
	{
		"scene": preload("res://models/ring/ring.tscn"),
		"collision_data": preload("res://models/ring/ring_collision_data.tres"),
		"name": "Кольцо с бриллиантом",
		"base_value": 50000,
	},
	{
		"scene": preload("res://models/clock/clock.tscn"),
		"collision_data": preload("res://models/clock/clock_collision_data.tres"),
		"name": "Часы",
		"base_value": 25000,
	},
]

@export var model: PackedScene
var collision_data: ItemCollisionData
@export var n: String
@export var base_value: int
@export var is_fake: bool = [false, true].pick_random()
@export var is_stolen: bool = [false, true].pick_random()
@export var quality: float = roundf(randf_range(0.0, 1.0))

var average_value: int = 0


func _ready() -> void:
	var item_definition: Dictionary = ITEM_MODELS.pick_random()
	model = item_definition["scene"]
	collision_data = item_definition["collision_data"]
	n = item_definition["name"]
	base_value = item_definition["base_value"]
	add_child(model.instantiate())
	average_value = calc_value()


func calc_value() -> int:
	var v := float(base_value)
	if is_fake:
		v *= 0.1
	v *= quality
	return roundi(v)
