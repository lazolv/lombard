extends Node

const DAY_LENGTH := 30.0
const MAX_DAYS := 5
const STARTING_MONEY := 100000
const RATE_1_DAY := 1.18
const RATE_3_DAYS := 1.42
const GAME_OVER_SCENE: PackedScene = preload("res://ui/game_over.tscn")

const LAWS := [
	{
		"name": "Субсидия малому бизнесу",
		"desc": "Государство выплачивает 5000 ₽.",
		"good": true,
		"money": 5000
	},
	{
		"name": "Золотая эра ростовщиков",
		"desc": "Выплаты по залогам на 20% выше (3 дня).",
		"good": true,
		"days": 3,
		"rate_mult": 1.2
	},
	{
		"name": "Досрочный возврат",
		"desc": "Клиенты возвращают долги на день раньше.",
		"good": true,
		"early_return": true
	},
	{
		"name": "Потолок процентов",
		"desc": "Ставка не выше 1.1 (3 дня).",
		"good": false,
		"days": 3,
		"rate_cap": 1.1
	},
	{"name": "Налоговая проверка", "desc": "Штраф 3000 ₽.", "good": false, "money": - 3000},
]

var client_scene: PackedScene = preload("res://scenes/client.tscn")
var camera
var spawn: Marker3D
var client_spawn_point: Marker3D
var inventory_case
var canvas: CanvasLayer
var clock_label: Label

var deal_ui
var list

var clients = []

var item: Node3D
var coords: Transform3D

var current_client: Node3D = null

signal money_changed(new_amount: int)
signal request(new_amount: float, date1: bool, date2: bool)
signal client_offer(value: int)
signal offer_accepted(name: String, value: int, date: int, item: String)
signal law_started(law: Dictionary)

var offered = 0

var current_day := 1
var day_timer := 0.0
var day_running := false
var active_laws: Array = []
var last_law := ""
var accepted_items := 0
var rejected_items := 0
var clients_serviced := 0


func _process(delta: float) -> void:
	if not day_running:
		return
	day_timer += delta
	_update_clock_label()
	if day_timer >= DAY_LENGTH:
		end_day()


func _ready() -> void:
	await get_tree().process_frame

	var main_scene = get_tree().current_scene
	spawn = main_scene.get_node("SpawnPoint")
	client_spawn_point = main_scene.get_node("ClientSpawnPoint")
	inventory_case = main_scene.get_node("InventoryCase")
	clock_label = main_scene.get_node("CanvasLayer/ClockLabel")
	deal_ui = main_scene.get_node("CanvasLayer/ControlPanel")
	camera = main_scene.get_node("Player/Camera3D")
	list = main_scene.get_node("CanvasLayer/List")
	canvas = main_scene.get_node("CanvasLayer")
	deal_ui.offer.connect(offer)
	spawn_client()

	day_running = true
	_update_clock_label()
	show_popup("День %d" % current_day, Color.WHITE, 1.2)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("spawn_client"):
		if current_client != null:
			spawn_client()
	if event.is_action_pressed("open_list"):
		list.visible = !list.visible


func spawn_client() -> void:
	assert(not current_client)
	current_client = client_scene.instantiate()
	current_client.new_offer.connect(_on_new_offer)
	current_client.is_accepted.connect(_on_accepted)
	get_tree().current_scene.add_child(current_client)
	current_client.global_position = client_spawn_point.global_position
	current_client.global_rotation = client_spawn_point.global_rotation
	deal_ui.contents.visible = true
	spawn_item()


func offer(value: int, date1: bool, date2: bool) -> void:
	if not day_running:
		return
	offered = value
	request.emit(value, date1, date2)


func _on_new_offer(value: int) -> void:
	client_offer.emit(value)
	if value != 0:
		deal_ui.money_slider.max_value = value


func _on_accepted(value: bool) -> void:
	if value:
		deal_ui.offer_label.visible = false
		money -= offered
		var date := 1 if deal_ui.is_pressed1 else 3
		var acquired_item := item.get_child(0) as Node3D
		var display_item: RigidBody3D = inventory_case.add_item(
			acquired_item, item.collision_data
		)
		offer_accepted.emit(current_client.fullname, offered, date, item.n)
		(
			clients
			.append(
				{
					"name": current_client.fullname,
					"item": item.n,
					"value": offered,
					"term": date,
					"days_left": date,
					"chance_of_returning": current_client.chance_of_returning,
					"display_item": display_item,
				}
			)
		)
		dismiss_client(true)
	else:
		deal_ui._on_no_button_pressed()
		deal_ui.offer_label.text = "Пожалуй, откажусь"


func spawn_item() -> void:
	item = current_client.item.instantiate()
	get_tree().current_scene.add_child(item)
	item.global_transform = spawn.global_transform
	coords = item.global_transform


func remove_inventory_item(display_item: RigidBody3D) -> void:
	if is_instance_valid(display_item):
		inventory_case.remove_item(display_item)


func dismiss_client(accepted: bool) -> void:
	assert(current_client)
	clients_serviced += 1
	if accepted:
		accepted_items += 1
	else:
		rejected_items += 1

	current_client.queue_free()
	current_client = null

	deal_ui.contents.visible = false
	camera.put_back()
	item.queue_free()
	item = null

	await get_tree().create_timer(1.5).timeout
	spawn_client()


func end_day() -> void:
	day_running = false
	show_popup("День %d завершён" % current_day, Color.WHITE, 1.5)
	await get_tree().create_timer(1.5).timeout

	await tick_clients(1)

	for law in active_laws:
		law.days_left -= 1
	active_laws = active_laws.filter(func(l): return l.days_left > 0)

	if current_day >= MAX_DAYS:
		_show_game_over()
		return

	await apply_new_law()

	current_day += 1
	day_timer = 0.0
	_update_clock_label()
	show_popup("День %d" % current_day, Color.WHITE, 1.2)
	day_running = true


func _show_game_over() -> void:
	deal_ui.hide()
	list.hide()

	var game_over := GAME_OVER_SCENE.instantiate()
	canvas.add_child(game_over)
	game_over.set_statistics(
		money - STARTING_MONEY, accepted_items, rejected_items, clients_serviced
	)
	get_tree().paused = true


func _update_clock_label() -> void:
	var hour := mini(floori(day_timer * 24.0 / DAY_LENGTH), 23)
	clock_label.text = "День %d | %02d:00" % [current_day, hour]


func tick_clients(step: int) -> void:
	var due := []
	for c in clients:
		c.days_left -= step
		if c.days_left <= 0:
			due.append(c)

	for c in due:
		clients.erase(c)
		if randi_range(1, 100) <= c.chance_of_returning:
			var payout := roundi(c.value * get_rate(c.term))
			remove_inventory_item(c.display_item)
			money += payout
			show_popup(
				"%s вернул «%s»: +%d ₽" % [c.name, c.item, payout],
				Color.LIME_GREEN,
				1.2
			)
		else:
			show_popup(
				"%s не выкупил «%s»" % [c.name, c.item],
				Color.ORANGE_RED,
				1.2
			)
		await get_tree().create_timer(0.8).timeout


func get_rate(term: int) -> float:
	var rate := RATE_1_DAY if term == 1 else RATE_3_DAYS
	for law in active_laws:
		rate *= law.get("rate_mult", 1.0)
	for law in active_laws:
		if law.has("rate_cap"):
			rate = minf(rate, law.rate_cap)
	return rate


func apply_new_law() -> void:
	var pool := LAWS.filter(func(l): return l.name != last_law)
	var law: Dictionary = pool.pick_random().duplicate()
	last_law = law.name

	var color := Color.LIME_GREEN if law.good else Color.ORANGE_RED
	show_popup("Новый закон: %s\n%s" % [law.name, law.desc], color, 3.0)
	law_started.emit(law)

	if law.has("money"):
		money = maxi(0, money + law.money)

	if law.has("days"):
		law.days_left = law.days
		active_laws.append(law)

	await get_tree().create_timer(3.0).timeout

	if law.has("early_return"):
		await tick_clients(1)


func show_popup(text: String, color: Color = Color.WHITE, hold: float = 1.2) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 32)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.position.y = 100

	var tween := create_tween()
	tween.tween_property(label, "position:y", 60.0, hold + 0.6)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.6).set_delay(hold)
	tween.tween_callback(label.queue_free)


var money: int = STARTING_MONEY:
	set(value):
		money = value
		money_changed.emit(money)


func add_money(amount: int) -> void:
	money += amount


func spend_money(amount: int) -> bool:
	if money >= amount:
		money -= amount
		return true
	return false
