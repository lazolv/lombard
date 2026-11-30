extends Node

const DAY_LENGTH := 60.0
const MAX_DAYS := 5
const STARTING_MONEY := 100000
const DAILY_RENT := 25000
const RATE_1_DAY := 1.18
const RATE_2_DAYS := 1.40
const GAME_OVER_SCENE: PackedScene = preload("res://ui/game_over.tscn")
const HARDWARE_RAYTRACING := preload("res://addons/hardware_raytracing/raytracing_compositor_effect.gd")
const ACCEPT_SOUND: AudioStream = preload("res://accept.mp3")
const DENY_SOUND: AudioStream = preload("res://deny.mp3")
const CLIENT_ARRIVE_SOUND: AudioStream = preload("res://client-arrive.mp3")
const SKY_NIGHT_TOP := Color(0.015, 0.025, 0.08)
const SKY_NIGHT_HORIZON := Color(0.1, 0.12, 0.2)
const SKY_DAY_TOP := Color(0.16, 0.36, 0.65)
const SKY_DAY_HORIZON := Color(0.72, 0.78, 0.84)
const SKY_TWILIGHT := Color(0.82, 0.34, 0.2)
const SUN_NIGHT_COLOR := Color(0.3, 0.38, 0.58)
const SUN_DAY_COLOR := Color(1.0, 0.9, 0.72)
const SUN_TWILIGHT_COLOR := Color(1.0, 0.48, 0.25)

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
var sunlight: DirectionalLight3D
var environment: Environment
var sky_material: ProceduralSkyMaterial
var hardware_raytracing
var accept_player: AudioStreamPlayer
var deny_player: AudioStreamPlayer
var client_arrive_player: AudioStreamPlayer

var deal_ui
var list

var clients = []
var abandoned_items: Array[Dictionary] = []

var item: Node3D
var coords: Transform3D

var current_client: Node3D = null

signal money_changed(new_amount: int)
signal request(new_amount: float, date1: bool, date2: bool)
signal client_offer(value: int)
signal offer_accepted(deal_id: int, client_name: String, value: int, date: int, item: String)
signal deal_resolved(deal_id: int, bought_back: bool, payout: int)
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
var _next_deal_id := 0
var _client_spawn_pending := false
var _active_game_scene: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	accept_player = AudioStreamPlayer.new()
	accept_player.name = "AcceptSound"
	accept_player.stream = ACCEPT_SOUND
	add_child(accept_player)

	deny_player = AudioStreamPlayer.new()
	deny_player.name = "DenySound"
	deny_player.stream = DENY_SOUND
	add_child(deny_player)

	client_arrive_player = AudioStreamPlayer.new()
	client_arrive_player.name = "ClientArriveSound"
	client_arrive_player.stream = CLIENT_ARRIVE_SOUND
	add_child(client_arrive_player)


func _process(delta: float) -> void:
	if not day_running or get_tree().paused:
		return
	day_timer += delta
	_update_clock_label()
	_update_day_night_cycle()
	if hardware_raytracing != null:
		hardware_raytracing.sync_scene(get_tree().current_scene)
	if day_timer >= DAY_LENGTH:
		end_day()


func start_game_scene(main_scene: Node) -> void:
	if main_scene == _active_game_scene:
		return
	get_tree().paused = false
	_release_game_scene()
	_reset_run_state()
	_active_game_scene = main_scene
	spawn = main_scene.get_node("SpawnPoint")
	client_spawn_point = main_scene.get_node("ClientSpawnPoint")
	inventory_case = main_scene.get_node("InventoryCase")
	clock_label = main_scene.get_node("CanvasLayer/ClockLabel")
	sunlight = main_scene.get_node("WarmSunlight") as DirectionalLight3D
	environment = (main_scene.get_node("WarmEnvironment") as WorldEnvironment).environment
	sky_material = environment.sky.sky_material as ProceduralSkyMaterial
	deal_ui = main_scene.get_node("CanvasLayer/ControlPanel")
	camera = main_scene.get_node("Player/Camera3D")
	list = main_scene.get_node("CanvasLayer/List")
	canvas = main_scene.get_node("CanvasLayer")
	deal_ui.offer.connect(offer)
	spawn_client()

	hardware_raytracing = HARDWARE_RAYTRACING.new()
	if hardware_raytracing.initialize(camera, main_scene):
		hardware_raytracing.configure(true, true, 0)
		_update_rt_lighting()
	elif DisplayServer.get_name() != "headless":
		push_warning("Hardware ray tracing unavailable; standard Forward+ rendering remains active.")

	day_running = true
	_update_clock_label()
	_update_day_night_cycle()
	show_popup("День %d" % current_day, Color.WHITE, 1.2)


func _release_game_scene() -> void:
	day_running = false
	if hardware_raytracing != null:
		hardware_raytracing.close(camera)
	hardware_raytracing = null
	_active_game_scene = null
	camera = null
	spawn = null
	client_spawn_point = null
	inventory_case = null
	clock_label = null
	sunlight = null
	environment = null
	sky_material = null
	deal_ui = null
	list = null
	canvas = null
	current_client = null
	item = null
	clients.clear()
	abandoned_items.clear()
	_client_spawn_pending = false


func stop_game_scene(main_scene: Node) -> void:
	if main_scene == _active_game_scene:
		_release_game_scene()
		_reset_run_state()


func _reset_run_state() -> void:
	money = STARTING_MONEY
	offered = 0
	current_day = 1
	day_timer = 0.0
	day_running = false
	active_laws.clear()
	last_law = ""
	accepted_items = 0
	rejected_items = 0
	clients_serviced = 0
	_next_deal_id = 0
	_client_spawn_pending = false
	clients.clear()
	abandoned_items.clear()
	current_client = null
	item = null
	coords = Transform3D.IDENTITY


func _exit_tree() -> void:
	if hardware_raytracing != null:
		hardware_raytracing.close(camera)


func _input(event: InputEvent) -> void:
	if not day_running:
		return
	if event.is_action_pressed("spawn_client"):
		if current_client == null and not _client_spawn_pending:
			spawn_client()
	if event.is_action_pressed("open_list"):
		toggle_history_book()


func toggle_history_book() -> void:
	if not day_running or list == null:
		return
	list.visible = not list.visible


func spawn_client() -> void:
	assert(not current_client)
	client_arrive_player.play()
	current_client = client_scene.instantiate()
	current_client.new_offer.connect(_on_new_offer)
	current_client.is_accepted.connect(_on_accepted)
	_active_game_scene.add_child(current_client)
	current_client.global_position = client_spawn_point.global_position
	current_client.global_rotation = client_spawn_point.global_rotation
	deal_ui.set_client_demand(current_client.summ)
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
		var date := 1 if deal_ui.is_pressed1 else 2
		var acquired_item := item.get_child(0) as Node3D
		var display_item: RigidBody3D = inventory_case.add_item(
			acquired_item, item.collision_data
		)
		var return_chance := 0
		if item.true_value > 0:
			var offer_to_value_ratio := float(offered) / float(item.true_value)
			return_chance = clampi(int(100.0 * (1.0 - offer_to_value_ratio)), 0, 100)
		var deal_id := _next_deal_id
		_next_deal_id += 1
		(
			clients
			.append(
				{
					"deal_id": deal_id,
					"name": current_client.fullname,
					"item": item.n,
					"value": offered,
					"true_value": item.true_value,
					"term": date,
					"days_left": date,
					"chance_of_returning": return_chance,
					"display_item": display_item,
				}
			)
		)
		offer_accepted.emit(deal_id, current_client.fullname, offered, date, item.n)
		dismiss_client(true)
	else:
		deal_ui._on_no_button_pressed()
		deal_ui.offer_label.text = "Пожалуй, откажусь"


func spawn_item() -> void:
	item = current_client.item.instantiate()
	_active_game_scene.add_child(item)
	item.global_transform = spawn.global_transform
	coords = item.global_transform


func remove_inventory_item(display_item: RigidBody3D) -> void:
	if is_instance_valid(display_item):
		inventory_case.remove_item(display_item)


func dismiss_client(accepted: bool) -> void:
	assert(current_client)
	if accepted:
		accept_player.play()
	else:
		deny_player.play()
	var gameplay_scene := get_tree().current_scene
	clients_serviced += 1
	if accepted:
		accepted_items += 1
	else:
		rejected_items += 1

	current_client.queue_free()
	current_client = null

	deal_ui.contents.visible = false
	camera.put_back()
	camera.is_taken = false
	item.queue_free()
	item = null

	_client_spawn_pending = true
	await get_tree().create_timer(1.5, false).timeout
	if get_tree().current_scene != gameplay_scene:
		return
	_client_spawn_pending = false
	if not day_running:
		return
	if current_client == null:
		spawn_client()


func end_day() -> void:
	var gameplay_scene := _active_game_scene
	day_running = false
	show_popup("День %d завершён" % current_day, Color.WHITE, 1.5)
	await get_tree().create_timer(1.5, false).timeout
	if gameplay_scene != _active_game_scene:
		return

	await tick_clients(1)
	if gameplay_scene != _active_game_scene:
		return

	for law in active_laws:
		law.days_left -= 1
	active_laws = active_laws.filter(func(l): return l.days_left > 0)

	if current_day >= MAX_DAYS:
		_sell_abandoned_items()
		_show_game_over()
		return

	await apply_new_law()
	if gameplay_scene != _active_game_scene:
		return
	_sell_abandoned_items()

	var next_day := current_day + 1
	if money < DAILY_RENT:
		_show_game_over("Не удалось оплатить аренду за день %d" % next_day)
		return

	current_day = next_day
	money -= DAILY_RENT
	day_timer = 0.0
	_update_clock_label()
	_update_day_night_cycle()
	show_popup(
		"День %d\nАренда: -%d ₽" % [current_day, DAILY_RENT],
		Color.ORANGE_RED,
		1.2
	)
	day_running = true
	if current_client == null and not _client_spawn_pending:
		spawn_client()


func _show_game_over(end_reason: String = "Итоги за 5 дней") -> void:
	deal_ui.hide()
	list.hide()

	var game_over := GAME_OVER_SCENE.instantiate()
	canvas.add_child(game_over)
	game_over.set_statistics(
		money - STARTING_MONEY,
		accepted_items,
		rejected_items,
		clients_serviced,
		end_reason
	)
	get_tree().paused = true


func _update_clock_label() -> void:
	var hour := mini(floori(day_timer * 24.0 / DAY_LENGTH), 23)
	clock_label.text = "День %d | %02d:00" % [current_day, hour]


func _update_day_night_cycle() -> void:
	var hour := fposmod(day_timer * 24.0 / DAY_LENGTH, 24.0)
	var daylight := maxf(0.0, sin(deg_to_rad((hour - 6.0) * 15.0)))
	var twilight_distance := minf(absf(hour - 6.0), absf(hour - 18.0))
	var twilight := clampf(1.0 - twilight_distance / 2.0, 0.0, 1.0)

	sunlight.rotation = Vector3(
		deg_to_rad((hour - 18.0) * 15.0),
		deg_to_rad((hour - 12.0) * 15.0),
		0.0
	)
	sunlight.light_color = SUN_NIGHT_COLOR.lerp(SUN_DAY_COLOR, daylight).lerp(
		SUN_TWILIGHT_COLOR, twilight
	)
	sunlight.light_energy = 1.25 * daylight

	sky_material.sky_top_color = SKY_NIGHT_TOP.lerp(SKY_DAY_TOP, daylight)
	sky_material.sky_horizon_color = SKY_NIGHT_HORIZON.lerp(
		SKY_DAY_HORIZON, daylight
	).lerp(SKY_TWILIGHT, twilight)
	sky_material.ground_bottom_color = SKY_NIGHT_TOP.lerp(SKY_DAY_TOP, daylight)
	sky_material.ground_horizon_color = SKY_NIGHT_HORIZON.lerp(
		SKY_DAY_HORIZON, daylight
	).lerp(SKY_TWILIGHT, twilight)
	environment.ambient_light_color = SUN_NIGHT_COLOR.lerp(
		SUN_DAY_COLOR, daylight
	).lerp(SUN_TWILIGHT_COLOR, twilight)
	environment.ambient_light_energy = lerpf(0.2, 0.8, daylight)
	environment.fog_light_color = SKY_NIGHT_HORIZON.lerp(
		SKY_DAY_HORIZON, daylight
	).lerp(SKY_TWILIGHT, twilight)
	_update_rt_lighting()


func _update_rt_lighting() -> void:
	if hardware_raytracing == null or not hardware_raytracing.active:
		return

	hardware_raytracing.set_lighting(
		sunlight.global_transform.basis.z,
		sunlight.light_color,
		sunlight.light_energy,
		clampf(sunlight.light_energy / 1.25, 0.0, 1.0),
		sky_material.sky_top_color,
		sky_material.sky_horizon_color,
		sky_material.ground_horizon_color,
		environment.ambient_light_energy,
		0.0
	)


func inspect_current_item() -> void:
	if item == null:
		return

	var authenticity := "подделка" if item.is_fake else "оригинал"
	var quality_percent := roundi(item.quality * 100.0)
	var text := (
		"Проверка: %s\nКачество: %d%%\nИстинная стоимость: %d ₽"
		% [authenticity, quality_percent, item.true_value]
	)
	if item.is_fake:
		show_popup(text, Color.ORANGE_RED, 2.0)
	else:
		show_popup(text, Color.LIME_GREEN, 2.0)


func tick_clients(step: int) -> void:
	var gameplay_scene := _active_game_scene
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
			deal_resolved.emit(c.deal_id, true, payout)
			show_popup(
				"%s вернул «%s»: +%d ₽" % [c.name, c.item, payout],
				Color.LIME_GREEN,
				1.2
			)
		else:
			deal_resolved.emit(c.deal_id, false, 0)
			abandoned_items.append(
				{
					"display_item": c.display_item,
					"item": c.item,
					"true_value": c.true_value,
				}
			)
			show_popup(
				"%s не выкупил «%s»" % [c.name, c.item],
				Color.ORANGE_RED,
				1.2
			)
		await get_tree().create_timer(0.8, false).timeout
		if gameplay_scene != _active_game_scene:
			return


func _sell_abandoned_items() -> void:
	var sale_total := 0
	var sold_count := 0
	var unsold_items: Array[Dictionary] = []

	for abandoned in abandoned_items:
		var display_item := abandoned.display_item as RigidBody3D
		if not is_instance_valid(display_item):
			push_warning("Cannot sell an abandoned item that no longer exists.")
			continue
		if not inventory_case.remove_item(display_item):
			push_warning("Cannot sell an abandoned item missing from case inventory.")
			unsold_items.append(abandoned)
			continue

		sale_total += roundi(int(abandoned.true_value) * 0.8)
		sold_count += 1

	abandoned_items = unsold_items
	if sold_count == 0:
		return

	money += sale_total
	show_popup(
		"Продано предметов: %d\nВыручка: %d ₽" % [sold_count, sale_total],
		Color.LIME_GREEN,
		1.5
	)


func get_rate(term: int) -> float:
	var rate := RATE_1_DAY if term == 1 else RATE_2_DAYS
	for law in active_laws:
		rate *= law.get("rate_mult", 1.0)
	for law in active_laws:
		if law.has("rate_cap"):
			rate = minf(rate, law.rate_cap)
	return rate


func apply_new_law() -> void:
	var gameplay_scene := _active_game_scene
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

	await get_tree().create_timer(3.0, false).timeout
	if gameplay_scene != _active_game_scene:
		return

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
