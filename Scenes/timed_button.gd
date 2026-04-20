extends Node2D

signal hit
signal missed
signal activated
signal deactivated
signal expired

@export var arrows: Array[Dictionary] = [
	{"action": "ui_down", "texture": preload("res://Textures/down_arrow.tres") },
	{"action": "ui_up", "texture": preload("res://Textures/up_arrow.tres") },
	{"action": "ui_left", "texture": preload("res://Textures/left_arrow.tres") },
	{"action": "ui_right", "texture": preload("res://Textures/right_arrow.tres") },
]
const ALL_ACTIONS: Array[String] = ["ui_down", "ui_up", "ui_left", "ui_right" ]

@onready var _anticipate_timer: Timer = %AnticipateTimer
@onready var _press_timer: Timer = %PressTimer
@onready var _dead_timer: Timer = %DeadTimer
@onready var _sprite: Sprite2D = $Sprite2D

var _selected_arrow: Dictionary
var _active: bool = false
var _anticipate_tween: Tween

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_selected_arrow = arrows.pick_random()

	_sprite.texture = _selected_arrow.texture

	_anticipate_tween = get_tree().create_tween()
	_anticipate_tween.tween_property(self, "modulate", Color.YELLOW, _anticipate_timer.wait_time)


func _input(event: InputEvent) -> void:
	if _is_arrow_action_just_pressed(event):
		if _active and event.is_action_pressed(_selected_arrow.action):
			hit.emit()
			_on_hit()
			return

		missed.emit()
		_on_miss()


func _is_arrow_action_just_pressed(event: InputEvent) -> bool:
	for action in ALL_ACTIONS:
		if event.is_action_pressed(action):
			return true
	return false


func _on_anticipate_timer_timeout() -> void:
	modulate = Color.GREEN
	_press_timer.start()

	_active = true
	activated.emit()

func _on_hit() -> void:
	_press_timer.stop()
	_anticipate_tween.stop()
	modulate = Color.PURPLE
	_on_press_timer_timeout()

func _on_miss() -> void:
	_press_timer.stop()
	_anticipate_tween.stop()
	modulate = Color.RED
	_on_press_timer_timeout()


func _on_press_timer_timeout() -> void:
	_dead_timer.start()
	_active = false
	deactivated.emit()


func _on_dead_timer_timeout() -> void:
	expired.emit()
	queue_free()
