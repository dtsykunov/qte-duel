class_name ButtonSequence
extends HBoxContainer

signal completed(score: float, total: int)
signal button_resolved(index: int, was_hit: bool, score: float)

var button_scenes: Array[PackedScene] = [
	# load("res://Scenes/timed_button.tscn"),
	load("res://Scenes/normal_button.tscn"),
	# load("res://Scenes/hold_button.tscn"),
]

@export var length: int = 4
@export var player_id: int = 0
## 0 = keyboard, 1 = joypad, -1 = ghost (no input)
@export var input_device: int = 0
## Non-zero seeds the button order and arrow selection for deterministic sequences.
@export var rng_seed: int = 0
## When true, buttons are not started; advance via ghost_resolve_current() instead.
@export var is_ghost: bool = false

var _buttons: Array[QteButton] = []
var _current_index: int = 0
var _score: float = 0.0
var _last_was_hit: bool = false
var _last_score: float = 0.0
var _resolving: bool = false


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	for i in length:
		var button_scene: PackedScene = button_scenes[rng.randi() % button_scenes.size()]
		var button: QteButton = button_scene.instantiate()
		button.auto_free = false
		button.player_id = player_id
		button.input_device = input_device
		button.rng_seed = rng.randi()
		button.hit.connect(_on_button_hit)
		button.expired.connect(_advance)
		add_child(button)
		_buttons.append(button)


func start() -> void:
	_current_index = 0
	_score = 0.0
	_last_was_hit = false
	_last_score = 0.0
	if not is_ghost:
		_buttons[0].start()


## Called via RPC on the ghost sequence to advance it without keyboard input.
func ghost_resolve_current(was_hit: bool, score: float) -> void:
	if _resolving or _current_index >= _buttons.size():
		return
	_resolving = true
	_score += score
	_buttons[_current_index].modulate = Color.PURPLE if was_hit else Color.RED
	await get_tree().create_timer(0.3).timeout
	if not is_inside_tree():
		return
	_resolving = false
	_advance()


func _on_button_hit(score: float) -> void:
	_score += score
	_last_was_hit = true
	_last_score = score


func _advance() -> void:
	var resolved_index := _current_index
	button_resolved.emit(resolved_index, _last_was_hit, _last_score)
	_last_was_hit = false
	_last_score = 0.0
	_current_index += 1
	if _current_index >= _buttons.size():
		completed.emit(_score, length)
	elif not is_ghost:
		_buttons[_current_index].start()
