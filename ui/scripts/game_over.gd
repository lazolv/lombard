extends Control

@onready var net_income_label: Label = $CenterContainer/Panel/MarginContainer/VBoxContainer/NetIncome
@onready var subtitle_label: Label = $CenterContainer/Panel/MarginContainer/VBoxContainer/Subtitle
@onready var accepted_items_label: Label = $CenterContainer/Panel/MarginContainer/VBoxContainer/AcceptedItems
@onready var rejected_items_label: Label = $CenterContainer/Panel/MarginContainer/VBoxContainer/RejectedItems
@onready var clients_serviced_label: Label = $CenterContainer/Panel/MarginContainer/VBoxContainer/ClientsServiced
@onready var main_menu_button: Button = $CenterContainer/Panel/MarginContainer/VBoxContainer/MainMenuButton


func _ready() -> void:
	main_menu_button.pressed.connect(_on_main_menu_pressed)


func set_statistics(
	net_income: int,
	accepted_items: int,
	rejected_items: int,
	clients_serviced: int,
	end_reason: String = "Итоги за 5 дней"
) -> void:
	subtitle_label.text = end_reason
	net_income_label.text = "Чистый доход: %d ₽" % net_income
	accepted_items_label.text = "Принято предметов: %d" % accepted_items
	rejected_items_label.text = "Отклонено предметов: %d" % rejected_items
	clients_serviced_label.text = "Обслужено клиентов: %d" % clients_serviced


func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	var error := get_tree().change_scene_to_file("res://ui/main_menu.tscn")
	if error != OK:
		push_error("Could not return to the main menu: %s" % error_string(error))
