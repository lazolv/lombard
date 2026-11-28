extends Control

@onready var list = $CenterContainer2/CenterContainer/Panel/MarginContainer/VBoxContainer
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Game.offer_accepted.connect(_on_acceptance)

func _on_acceptance(n: String, value: int, date: int, itemName: String):
	var label = Label.new()
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color.DARK_BLUE)
	label.text = n + ', ссуда: ' + str(value) + ', на ' + str(date) + ' дней.\nПредмет: ' + itemName
	list.add_child(label)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
