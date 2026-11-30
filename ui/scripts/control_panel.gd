extends Control

@onready var money_label = $MarginContainer/VBoxContainer/HSlider/HBoxContainer/Label2
@onready var money_slider = $MarginContainer/VBoxContainer/HSlider
@onready var v1_button = $MarginContainer/VBoxContainer/HBoxContainer2/Button
@onready var v2_button = $MarginContainer/VBoxContainer/HBoxContainer2/Button2
@onready var offer_label = $CenterContainer/Label
@onready var is_pressed1 = false
@onready var is_pressed2 = false
@onready var start_style = v1_button.modulate
@onready var yes = $MarginContainer/VBoxContainer/HBoxContainer3/Button
@onready var no = $MarginContainer/VBoxContainer/HBoxContainer3/Button2
@onready var normal
@onready var contents = $MarginContainer
var fade_time = 1.5


signal offer(amount: int, date1: bool, date2: bool)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	await get_tree().process_frame
	normal = offer_label.get_theme_stylebox("normal")
	Game.client_offer.connect(_on_new_offer)

func _on_new_offer(value: int) -> void:
	offer_label.visible = false
	offer_label.add_theme_stylebox_override("normal", normal)
	offer_label.text = "Может за " + str(value) + " ₽"
	offer_label.modulate.a = 1.0
	offer_label.visible = true

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	money_slider.max_value = Game.money
	if fade_time > 0.0:
		fade_time -= delta
		if fade_time < 0.5:
			offer_label.modulate.a = max(fade_time / 0.5, 0.0) # плавное затухание

func _on_h_slider_value_changed(value: float) -> void:
	money_label.text = str(money_slider.value) + " ₽"


func _on_button_2_pressed() -> void:
	v2_button.modulate = Color.GREEN
	v1_button.modulate = start_style
	is_pressed2 = true
	is_pressed1 = false


func _on_button_pressed() -> void:
	v1_button.modulate = Color.GREEN
	v2_button.modulate = start_style
	is_pressed1 = true
	is_pressed2 = false


func _on_yes_button_pressed() -> void:
	if (is_pressed1 or is_pressed2) and money_slider.value > 0:
		offer.emit(money_slider.value, is_pressed1, is_pressed2)


func _on_no_button_pressed() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.828, 0.252, 0.225, 1.0)
	offer_label.text = "Ну и ладно"
	offer_label.modulate.a = 1.0
	offer_label.visible = true
	offer_label.add_theme_stylebox_override("normal", style)
	fade_time = 1.5
	Game.dismiss_client(false)

func _on_label_2_text_submitted(new_text: String) -> void:
	money_label.text = new_text + ' ₽'
	money_slider.value = int(new_text)
