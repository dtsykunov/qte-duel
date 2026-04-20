class_name AnticipateButton
extends QteButton

## Half-width of the perfect-score window as a fraction of the press duration.
## e.g. 0.15 means the range [0.35, 0.65] of the press window scores 1.0.
const PERFECT_DELTA: float = 0.15

var _active: bool = false
var _anticipate_tween: Tween
var _press_ring_tween: Tween

@onready var _anticipate_timer: Timer = %AnticipateTimer
@onready var _press_timer: Timer = %PressTimer
@onready var _press_ring: TextureRect = $PressRingRect


func _setup() -> void:
	_anticipate_timer.timeout.connect(_on_anticipate_timer_timeout)
	_press_timer.timeout.connect(_on_press_timer_timeout)


func _on_started() -> void:
	_anticipate_tween = get_tree().create_tween()
	_anticipate_tween.tween_property(self, "modulate", Color.YELLOW, _anticipate_timer.wait_time - 0.1)
	_anticipate_timer.start()


func _on_arrow_pressed(action: String) -> void:
	if _active and action == _selected_arrow.action:
		var score := _calculate_score()
		_cleanup_active()
		hit.emit(score)
		_resolve(Color.PURPLE)
	else:
		_cleanup_active()
		missed.emit()
		_resolve(Color.RED)


func _calculate_score() -> float:
	var elapsed := _press_timer.wait_time - _press_timer.time_left
	var t := elapsed / _press_timer.wait_time
	var dist := absf(t - 0.5)
	if dist <= PERFECT_DELTA:
		return 1.0
	return 1.0 - (dist - PERFECT_DELTA) / (0.5 - PERFECT_DELTA)


func _cleanup_active() -> void:
	_active = false
	_anticipate_timer.stop()
	_press_timer.stop()
	_anticipate_tween.kill()
	_hide_press_ring()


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


func _on_anticipate_timer_timeout() -> void:
	modulate = Color.GREEN
	_active = true
	_press_timer.start()
	_show_press_ring()
	activated.emit()


func _on_press_timer_timeout() -> void:
	_cleanup_active()
	_resolve(Color.RED)
