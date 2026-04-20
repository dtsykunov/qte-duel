extends Node

@export var timed_button_scene: PackedScene = load("res://Scenes/timed_button.tscn")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass


func _spawn_button() -> void:
	var button := timed_button_scene.instantiate()
	button.expired.connect(_spawn_button)
	%SpawnPoint.add_child(button)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_start_button_pressed() -> void:
	$UI.hide()
	_spawn_button()

