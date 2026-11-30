extends Control

const GAME_SCENE_PATH := "res://scenes/main.tscn"

@onready var play_button: Button = $CenterContainer/Panel/MarginContainer/VBoxContainer/PlayButton
@onready var rules_button: Button = $CenterContainer/Panel/MarginContainer/VBoxContainer/RulesButton
@onready var exit_button: Button = $CenterContainer/Panel/MarginContainer/VBoxContainer/ExitButton
@onready var rules_panel: PanelContainer = $RulesPanel


func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	rules_button.pressed.connect(_on_rules_pressed)
	exit_button.pressed.connect(_on_exit_pressed)


func _on_rules_pressed() -> void:
	rules_panel.visible = not rules_panel.visible
	rules_button.text = "Скрыть правила" if rules_panel.visible else "Правила"


func _on_play_pressed() -> void:
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(GAME_SCENE_PATH)
	if error != OK:
		push_error("Could not start the game: %s" % error_string(error))


func _on_exit_pressed() -> void:
	get_tree().quit()
