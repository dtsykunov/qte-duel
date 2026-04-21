class_name QteButton
extends Control

signal hit(score: float)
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
@export var auto_free: bool = true
## 0 = keyboard, 1 = joypad
@export var player_id: int = 0

var _selected_arrow: Dictionary
var _started: bool = false

@onready var _dead_timer: Timer = %DeadTimer
@onready var _arrow_rect: TextureRect = $ArrowRect


func _ready() -> void:
	_selected_arrow = arrows.pick_random()
	_arrow_rect.texture = _selected_arrow.texture
	_dead_timer.timeout.connect(_on_dead_timer_timeout)
	_setup()


## Override to connect subclass-specific timers and perform one-time setup.
func _setup() -> void:
	pass


func start() -> void:
	_started = true
	_on_started()


## Override to begin the button's lifecycle (start timers, tweens, etc.).
func _on_started() -> void:
	pass


func _input(event: InputEvent) -> void:
	if not _started:
		return
	if player_id == 0 and not event is InputEventKey:
		return
	if player_id == 1 and not event is InputEventJoypadButton:
		return
	for arrow in arrows:
		if event.is_action_pressed(arrow.action):
			_on_arrow_pressed(arrow.action)
			return
		if event.is_action_released(arrow.action):
			_on_arrow_released(arrow.action)
			return


## Called when any mapped arrow key is pressed. Override to handle hit/miss logic.
func _on_arrow_pressed(_action: String) -> void:
	pass


## Called when any mapped arrow key is released. Override for hold detection.
func _on_arrow_released(_action: String) -> void:
	pass


func _resolve(color: Color) -> void:
	_started = false
	modulate = color
	_dead_timer.start()
	deactivated.emit()


func _on_dead_timer_timeout() -> void:
	expired.emit()
	if auto_free:
		queue_free()
