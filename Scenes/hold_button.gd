class_name HoldButton
extends QteButton

## Half-width of the perfect-score release window as a fraction of hold_duration.
## e.g. 0.15 means releasing between t=0.35 and t=0.65 of the hold scores 1.0.
const PERFECT_DELTA: float = 0.15

@export var hold_duration: float = 1.0

var _active: bool = false
var _holding: bool = false
var _anticipate_tween: Tween
var _hold_ring_tween: Tween

@onready var _anticipate_timer: Timer = %AnticipateTimer
@onready var _hold_timer: Timer = %HoldTimer
@onready var _hold_ring: TextureRect = $HoldRingRect


func _setup() -> void:
	_anticipate_timer.timeout.connect(_on_anticipate_timer_timeout)
	_hold_timer.timeout.connect(_on_hold_timer_timeout)


func _on_started() -> void:
	_anticipate_tween = get_tree().create_tween()
	_anticipate_tween.tween_property(self, "modulate", Color.YELLOW, _anticipate_timer.wait_time - 0.1)
	_anticipate_timer.start()


func _on_arrow_pressed(action: String) -> void:
	if _holding:
		return
	if not _active or action != _selected_arrow.action:
		_cleanup_active()
		missed.emit()
		_resolve(Color.RED)
	else:
		_holding = true
		_hold_timer.stop()
		_hold_timer.wait_time = hold_duration
		_hold_timer.start()
		modulate = Color.CYAN
		_show_hold_ring()


func _on_arrow_released(action: String) -> void:
	if not _holding or action != _selected_arrow.action:
		return
	var score := _calculate_release_score()
	_cleanup_active()
	hit.emit(score)
	_resolve(Color.PURPLE)


func _calculate_release_score() -> float:
	var elapsed := hold_duration - _hold_timer.time_left
	var t := elapsed / hold_duration
	var dist := absf(t - 0.5)
	if dist <= PERFECT_DELTA:
		return 1.0
	return 1.0 - (dist - PERFECT_DELTA) / (0.5 - PERFECT_DELTA)


func _show_hold_ring() -> void:
	_hold_ring.scale = Vector2.ZERO
	_hold_ring.visible = true
	_hold_ring_tween = get_tree().create_tween()
	_hold_ring_tween.tween_property(_hold_ring, "scale", Vector2(2.0, 2.0), hold_duration)


func _hide_hold_ring() -> void:
	if _hold_ring_tween:
		_hold_ring_tween.kill()
		_hold_ring_tween = null
	_hold_ring.scale = Vector2.ZERO
	_hold_ring.visible = false


func _cleanup_active() -> void:
	_active = false
	_holding = false
	_anticipate_timer.stop()
	_hold_timer.stop()
	_anticipate_tween.kill()
	_hide_hold_ring()


func _on_anticipate_timer_timeout() -> void:
	_anticipate_tween.kill()
	modulate = Color.GREEN
	_active = true
	_hold_timer.wait_time = hold_duration
	_hold_timer.start()
	activated.emit()


func _on_hold_timer_timeout() -> void:
	_cleanup_active()
	missed.emit()
	_resolve(Color.RED)
