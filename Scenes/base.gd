extends Node

@export var timed_button_scene: PackedScene = load("res://Scenes/timed_button.tscn")
@export var button_sequence_scene: PackedScene = load("res://Scenes/button_sequence.tscn")

@onready var _score_label: Label = %ScoreLabel


func _ready() -> void:
	%StartButton.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action("ui_cancel"):
		Global.reset()
		get_tree().reload_current_scene()


func _spawn_button() -> void:
	var button: QteButton = timed_button_scene.instantiate()
	button.expired.connect(_spawn_button)
	button.hit.connect(_on_timed_button_hit)
	%SpawnPoint.add_child(button)
	button.start()


func _spawn_sequence() -> void:
	var sequence: ButtonSequence = button_sequence_scene.instantiate()
	sequence.completed.connect(_on_sequence_completed.bind(sequence))
	%SequenceContainer.add_child(sequence)
	sequence.start()


func _on_start_button_pressed() -> void:
	%MainMenu.hide()
	_spawn_button()


func _on_start_seq_button_pressed() -> void:
	%MainMenu.hide()
	_spawn_sequence()


func _on_timed_button_hit(score: float) -> void:
	var new_score := Global.increase_score(score)
	_score_label.text = str(new_score)


func _on_sequence_completed(score: float, _total: int, sequence: ButtonSequence) -> void:
	var new_score := Global.increase_score(score)
	_score_label.text = str(new_score)
	sequence.queue_free()
	_spawn_sequence()
