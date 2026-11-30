extends Node3D


func _ready() -> void:
	Game.start_game_scene(self)


func _exit_tree() -> void:
	Game.stop_game_scene(self)
