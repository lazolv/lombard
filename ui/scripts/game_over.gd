extends Control

@onready var net_income_label: Label = $CenterContainer/Panel/MarginContainer/VBoxContainer/NetIncome
@onready var accepted_items_label: Label = $CenterContainer/Panel/MarginContainer/VBoxContainer/AcceptedItems
@onready var rejected_items_label: Label = $CenterContainer/Panel/MarginContainer/VBoxContainer/RejectedItems
@onready var clients_serviced_label: Label = $CenterContainer/Panel/MarginContainer/VBoxContainer/ClientsServiced


func set_statistics(
	net_income: int, accepted_items: int, rejected_items: int, clients_serviced: int
) -> void:
	net_income_label.text = "Чистый доход за 5 дней: %d ₽" % net_income
	accepted_items_label.text = "Принято предметов: %d" % accepted_items
	rejected_items_label.text = "Отклонено предметов: %d" % rejected_items
	clients_serviced_label.text = "Обслужено клиентов: %d" % clients_serviced
