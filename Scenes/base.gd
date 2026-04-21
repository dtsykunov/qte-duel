extends Node

@export var timed_button_scene: PackedScene = load("res://Scenes/timed_button.tscn")
@export var button_sequence_scene: PackedScene = load("res://Scenes/button_sequence.tscn")

@onready var _score_label: Label = %ScoreLabel
@onready var _score_label_p2: Label = %ScoreLabelP2
@onready var _p1_seq_container: CenterContainer = %P1SequenceContainer
@onready var _p2_seq_container: CenterContainer = %P2SequenceContainer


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


func _spawn_multiplayer_sequence(player_id: int) -> void:
	var sequence: ButtonSequence = button_sequence_scene.instantiate()
	sequence.player_id = player_id
	var container := _p1_seq_container if player_id == 0 else _p2_seq_container
	sequence.completed.connect(_on_multiplayer_sequence_completed.bind(player_id, sequence))
	container.add_child(sequence)
	sequence.start()


func _on_start_button_pressed() -> void:
	%MainMenu.hide()
	_spawn_button()


func _on_start_seq_button_pressed() -> void:
	%MainMenu.hide()
	_spawn_sequence()


func _on_start_multiplayer_button_pressed() -> void:
	%MainMenu.hide()
	_spawn_multiplayer_sequence(0)
	_spawn_multiplayer_sequence(1)


func _on_timed_button_hit(score: float) -> void:
	var new_score := Global.increase_score(score, 0)
	_score_label.text = str(new_score)


func _on_sequence_completed(score: float, _total: int, sequence: ButtonSequence) -> void:
	var new_score := Global.increase_score(score, 0)
	_score_label.text = str(new_score)
	sequence.queue_free()
	_spawn_sequence()


func _on_multiplayer_sequence_completed(score: float, _total: int, player_id: int, sequence: ButtonSequence) -> void:
	var new_score := Global.increase_score(score, player_id)
	var label := _score_label if player_id == 0 else _score_label_p2
	label.text = str(new_score)
	sequence.queue_free()
	_spawn_multiplayer_sequence(player_id)
