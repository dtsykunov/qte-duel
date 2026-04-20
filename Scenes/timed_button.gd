extends Node2D

signal hit
signal missed
signal activated
signal deactivated
signal expired

@export var arrows: Array[Dictionary] = [
	{ "action": "ui_down", "texture": preload("res://Textures/down_arrow.tres") },
	{ "action": "ui_up", "texture": preload("res://Textures/up_arrow.tres") },
	{ "action": "ui_left", "texture": preload("res://Textures/left_arrow.tres") },
	{ "action": "ui_right", "texture": preload("res://Textures/right_arrow.tres") },
]

var _selected_arrow: Dictionary
var _active: bool = false
var _anticipate_tween: Tween

@onready var _anticipate_timer: Timer = %AnticipateTimer
@onready var _press_timer: Timer = %PressTimer
@onready var _dead_timer: Timer = %DeadTimer
@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	_selected_arrow = arrows.pick_random()
	_sprite.texture = _selected_arrow.texture

	_anticipate_tween = get_tree().create_tween()
	_anticipate_tween.tween_property(self, "modulate", Color.YELLOW, _anticipate_timer.wait_time)


func _input(event: InputEvent) -> void:
	if not _is_arrow_action_just_pressed(event):
		return
	if _active and event.is_action_pressed(_selected_arrow.action):
		_on_hit()
	else:
		_on_miss()


func _is_arrow_action_just_pressed(event: InputEvent) -> bool:
	return arrows.any(func(a): return event.is_action_pressed(a.action))


func _on_hit() -> void:
	hit.emit()
	_resolve(Color.PURPLE)


func _on_miss() -> void:
	missed.emit()
	_resolve(Color.RED)


func _resolve(color: Color) -> void:
	_press_timer.stop()
	_anticipate_tween.stop()
	modulate = color
	_active = false
	_dead_timer.start()
	deactivated.emit()


func _on_anticipate_timer_timeout() -> void:
	modulate = Color.GREEN
	_active = true
	_press_timer.start()
	activated.emit()


func _on_press_timer_timeout() -> void:
	_active = false
	_dead_timer.start()
	deactivated.emit()


func _on_dead_timer_timeout() -> void:
	expired.emit()
	queue_free()
