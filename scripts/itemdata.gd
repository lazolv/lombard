extends Node3D

@export var model = [preload("res://models/ring/ring.tscn"), preload("res://models/clock/clock.tscn")].pick_random()
@export var n: String
@export var base_value: int
@export var is_fake: bool = [false, true].pick_random()
@export var is_stolen: bool = [false, true].pick_random()
@export var quality: float = roundf(randf_range(0.0, 1.0))

var average_value: int = 0

func _ready() -> void:
	if model == preload("res://models/ring/ring.tscn"):
		base_value = 50000
		n = "Кольцо с бриллиантом"
	if model == preload("res://models/clock/clock.tscn"):
		base_value = 25000
		n = "Часы"
	add_child(model.instantiate())
	average_value = calc_value()

func calc_value() -> int:
	var v := float(base_value)
	if is_fake:
		v *= 0.1
	v *= quality
	return roundi(v)
