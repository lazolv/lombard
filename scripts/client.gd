extends Node3D

const CHARACTER_SCENES: Array[PackedScene] = [
	preload("res://models/man.gltf"),
	preload("res://models/girl.gltf"),
	preload("res://models/gg.gltf"),
]

var names = [
	"Вася",
	"Виталик",
	"Витёк",
	"Саня",
	"Серёга",
	"Колян",
	"Димон",
	"Макс",
	"Лёха",
	"Андрюха",
	"Жека",
	"Паша",
	"Игорёк",
	"Борис",
	"Гена",
	"Фёдор",
	"Толик",
	"Валера",
	"Руслан",
	"Тимур",
	"Костя",
	"Миша",
	"Олег",
	"Стас",
	"Захар"
]

var surnames = [
	"Танкист",
	"Волоткин",
	"Таксист",
	"Пузырёв",
	"Лысый",
	"Кузнецов",
	"Бородач",
	"Петров",
	"Электрик",
	"Сидоров",
	"Крот",
	"Гвоздев",
	"слесарь",
	"Лапшин",
	"Молчун",
	"Соколов",
	"Дальнобойщик",
	"Бубнов",
	"Зубов",
	"Рыбак",
	"Ершов",
	"Хмурый",
	"Колбасов",
	"Тракторист",
	"Мельников"
]

var fullname = names.pick_random() + " " + surnames.pick_random()
var summ = randi_range(500, 100000)
@onready var item = preload("res://items/collateral_item.tscn")
@onready var period
@onready var barged_money
@onready var chance_of_returning = 100

signal new_offer(amount: int, name: String)
signal is_accepted(accepted: bool)


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var character := CHARACTER_SCENES.pick_random().instantiate() as Node3D
	character.scale *= 2.0
	add_child(character)
	Game.request.connect(_on_offer)


const MIN_RATIO := 0.3


func _on_offer(value: float, date1: bool, date2: bool) -> void:
	var ratio := value / float(summ)
	chance_of_returning = clampi(int(100.0 * (1.0 - ratio)), 0, 100)
	if date1:
		period = 1
	if date2:
		period = 3
	if ratio < MIN_RATIO:
		is_accepted.emit(false)
	elif ratio >= 1.0 or randf() < ratio * ratio:
		barged_money = value
		is_accepted.emit(true)
	else:
		var new_summ := int(summ * 0.8)
		summ = new_summ
		new_offer.emit(new_summ)
