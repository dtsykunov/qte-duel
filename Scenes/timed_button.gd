extends Node2D

signal activated
signal deactivated
signal expired

@export var arrows: Array[Texture2D] = [
	preload("res://Textures/down_arrow.tres"),
	preload("res://Textures/up_arrow.tres"),
	preload("res://Textures/left_arrow.tres"),
	preload("res://Textures/right_arrow.tres"),
]

@onready var _anticipate_timer: Timer = %AnticipateTimer
@onready var _press_timer: Timer = %PressTimer
@onready var _dead_timer: Timer = %DeadTimer
@onready var _sprite: Sprite2D = $Sprite2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_sprite.texture = arrows.pick_random()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_anticipate_timer_timeout() -> void:
	modulate = Color.GREEN
	_press_timer.start()

	activated.emit()


func _on_press_timer_timeout() -> void:
	modulate = Color.RED
	_dead_timer.start()

	deactivated.emit()


func _on_dead_timer_timeout() -> void:
	expired.emit()
	queue_free()
