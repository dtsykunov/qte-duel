class_name TimedButton
extends Control

signal hit(score: float)
signal missed
signal activated
signal deactivated
signal expired

enum Arrow {
	LEFT,
	RIGHT,
	UP,
	DOWN,
}

## Half-width of the perfect-score window as a fraction of the press duration.
## e.g. 0.15 means the range [0.35, 0.65] of the press window scores 1.0.
const PERFECT_DELTA: float = 0.15

@export var arrows: Array[Dictionary] = [
	{ "action": "ui_down", "texture": preload("res://Textures/down_arrow.tres") },
	{ "action": "ui_up", "texture": preload("res://Textures/up_arrow.tres") },
	{ "action": "ui_left", "texture": preload("res://Textures/left_arrow.tres") },
	{ "action": "ui_right", "texture": preload("res://Textures/right_arrow.tres") },
]
@export var auto_free: bool = true

var _selected_arrow: Dictionary
var _active: bool = false
var _started: bool = false
var _anticipate_tween: Tween
var _press_ring_tween: Tween

@onready var _anticipate_timer: Timer = %AnticipateTimer
@onready var _press_timer: Timer = %PressTimer
@onready var _dead_timer: Timer = %DeadTimer
@onready var _arrow_rect: TextureRect = $ArrowRect
@onready var _press_ring: TextureRect = $PressRingRect


func _ready() -> void:
	_selected_arrow = arrows.pick_random()
	_arrow_rect.texture = _selected_arrow.texture

	_anticipate_timer.timeout.connect(_on_anticipate_timer_timeout)
	_press_timer.timeout.connect(_on_press_timer_timeout)
	_dead_timer.timeout.connect(_on_dead_timer_timeout)


func start() -> void:
	_started = true
	_anticipate_tween = get_tree().create_tween()
	_anticipate_tween.tween_property(self, "modulate", Color.YELLOW, _anticipate_timer.wait_time - 0.1)
	_anticipate_timer.start()


func _input(event: InputEvent) -> void:
	if not _started or not _is_arrow_action_just_pressed(event):
		return
	if _active and event.is_action_pressed(_selected_arrow.action):
		_on_hit()
	else:
		_on_miss()


func _is_arrow_action_just_pressed(event: InputEvent) -> bool:
	return arrows.any(func(a): return event.is_action_pressed(a.action))


## Returns a score in [0.0, 1.0] based on how close the press was to the
## center of the press window. Score is 1.0 within PERFECT_DELTA of center,
## falling off linearly to 0.0 at the window edges.
func _calculate_score() -> float:
	var elapsed := _press_timer.wait_time - _press_timer.time_left
	var t := elapsed / _press_timer.wait_time
	var dist := absf(t - 0.5)
	if dist <= PERFECT_DELTA:
		return 1.0
	return 1.0 - (dist - PERFECT_DELTA) / (0.5 - PERFECT_DELTA)


func _show_press_ring() -> void:
	_press_ring.scale = Vector2(2.0, 2.0)
	_press_ring.visible = true
	_press_ring_tween = get_tree().create_tween()
	_press_ring_tween.tween_property(_press_ring, "scale", Vector2.ZERO, _press_timer.wait_time)


func _hide_press_ring() -> void:
	if _press_ring_tween:
		_press_ring_tween.kill()
		_press_ring_tween = null
	_press_ring.scale = Vector2(2.0, 2.0)
	_press_ring.visible = false


func _on_hit() -> void:
	hit.emit(_calculate_score())
	_resolve(Color.PURPLE)


func _on_miss() -> void:
	missed.emit()
	_resolve(Color.RED)


func _resolve(color: Color) -> void:
	_started = false
	_active = false
	_anticipate_timer.stop()
	_press_timer.stop()
	_anticipate_tween.kill()
	_hide_press_ring()
	modulate = color
	_dead_timer.start()
	deactivated.emit()


func _on_anticipate_timer_timeout() -> void:
	modulate = Color.GREEN
	_active = true
	_press_timer.start()
	_show_press_ring()
	activated.emit()


func _on_press_timer_timeout() -> void:
	_started = false
	_active = false
	_anticipate_tween.kill()
	_hide_press_ring()
	modulate = Color.RED
	_dead_timer.start()
	deactivated.emit()


func _on_dead_timer_timeout() -> void:
	_started = false
	expired.emit()
	if auto_free:
		queue_free()
