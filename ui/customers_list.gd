extends Control

@onready var list = $CenterContainer2/CenterContainer/Panel/MarginContainer/VBoxContainer

var _entries_by_deal_id: Dictionary = {}


func _ready() -> void:
	Game.offer_accepted.connect(_on_acceptance)
	Game.deal_resolved.connect(_on_deal_resolved)


func _on_acceptance(
	deal_id: int, client_name: String, value: int, date: int, item_name: String
) -> void:
	var label = Label.new()
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color.DARK_BLUE)
	label.text = (
		"%s, ссуда: %d, на %d дней.\nПредмет: %s\nСтатус выкупа: ожидается"
		% [client_name, value, date, item_name]
	)
	list.add_child(label)
	_entries_by_deal_id[deal_id] = label


func _on_deal_resolved(deal_id: int, bought_back: bool, payout: int) -> void:
	if not _entries_by_deal_id.has(deal_id):
		push_warning("Missing history entry for deal %d" % deal_id)
		return

	var label := _entries_by_deal_id[deal_id] as Label
	if not is_instance_valid(label):
		push_warning("History entry for deal %d is no longer available" % deal_id)
		_entries_by_deal_id.erase(deal_id)
		return

	var outcome := "выкупил за %d ₽" % payout if bought_back else "не выкупил"
	label.text = label.text.replace(
		"Статус выкупа: ожидается",
		"Статус выкупа: %s" % outcome
	)
