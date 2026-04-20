class_name ButtonSequence
extends HBoxContainer

signal completed(hits: int, total: int)

@export var timed_button_scene: PackedScene = load("res://Scenes/timed_button.tscn")
@export var length: int = 4

var _buttons: Array[TimedButton] = []
var _current_index: int = 0
var _hits: int = 0


func _ready() -> void:
	for i in length:
		var button: TimedButton = timed_button_scene.instantiate()
		button.auto_free = false
		button.hit.connect(_on_button_hit)
		button.expired.connect(_advance)
		add_child(button)
		_buttons.append(button)


func start() -> void:
	_current_index = 0
	_hits = 0
	_buttons[0].start()


func _on_button_hit() -> void:
	_hits += 1


func _advance() -> void:
	_current_index += 1
	if _current_index >= _buttons.size():
		completed.emit(_hits, length)
	else:
		_buttons[_current_index].start()
