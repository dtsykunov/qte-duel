class_name ButtonSequence
extends HBoxContainer

signal completed(score: float, total: int)

var button_scenes: Array[PackedScene] = [
	# load("res://Scenes/timed_button.tscn"),
	load("res://Scenes/normal_button.tscn"),
	# load("res://Scenes/hold_button.tscn"),
]

@export var length: int = 4
@export var player_id: int = 0

var _buttons: Array[QteButton] = []
var _current_index: int = 0
var _score: float = 0.0


func _ready() -> void:
	for i in length:
		var button_scene: PackedScene = button_scenes.pick_random()
		var button: QteButton = button_scene.instantiate()
		button.auto_free = false
		button.player_id = player_id
		button.hit.connect(_on_button_hit)
		button.expired.connect(_advance)
		add_child(button)
		_buttons.append(button)


func start() -> void:
	_current_index = 0
	_score = 0.0
	_buttons[0].start()


func _on_button_hit(score: float) -> void:
	_score += score


func _advance() -> void:
	_current_index += 1
	if _current_index >= _buttons.size():
		completed.emit(_score, length)
	else:
		_buttons[_current_index].start()
