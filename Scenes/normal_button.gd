class_name NormalButton
extends QteButton

var _start_tween: Tween


func _on_started() -> void:
	modulate = Color.WHITE
	activated.emit()
	_start_tween = get_tree().create_tween()
	_start_tween.tween_property(self, "modulate", Color.GREEN, 0.2)


func _on_arrow_pressed(action: String) -> void:
	_start_tween.kill()
	if action == _selected_arrow.action:
		hit.emit(1.0)
		_resolve(Color.PURPLE)
	else:
		missed.emit()
		_resolve(Color.RED)
