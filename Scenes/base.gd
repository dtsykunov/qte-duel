extends Node

@export var timed_button_scene: PackedScene = load("res://Scenes/timed_button.tscn")
@export var button_sequence_scene: PackedScene = load("res://Scenes/button_sequence.tscn")

@onready var _score_label: Label = %ScoreLabel
@onready var _score_label_p2: Label = %ScoreLabelP2
@onready var _p1_seq_container: CenterContainer = %P1SequenceContainer
@onready var _p2_seq_container: CenterContainer = %P2SequenceContainer
@onready var _menu_buttons: VBoxContainer = %MenuButtons
@onready var _ip_line_edit: LineEdit = %IpLineEdit
@onready var _connect_button: Button = %ConnectButton
@onready var _online_status_label: Label = %OnlineStatusLabel

var _online_local_seq: ButtonSequence
var _online_ghost_seq: ButtonSequence
# Prevents _handle_disconnect and _input ESC from racing each other.
var _leaving: bool = false


func _ready() -> void:
	%StartButton.grab_focus()
	_ip_line_edit.hide()
	_connect_button.hide()
	_online_status_label.hide()
	_ip_line_edit.text_submitted.connect(func(_t): _on_connect_button_pressed())
	NetworkManager.peer_connected.connect(_on_network_peer_connected)
	NetworkManager.peer_disconnected.connect(_on_network_peer_disconnected)
	NetworkManager.connection_failed.connect(_on_network_connection_failed)
	NetworkManager.waiting_for_peer.connect(_on_network_waiting_for_peer)


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or _leaving:
		return
	_leaving = true
	if NetworkManager.is_online():
		# Best-effort notify; peer will also detect the drop via peer_disconnected signal.
		_rpc_opponent_left.rpc()
		await get_tree().process_frame  # give WebRTC one frame to flush the packet
	_return_to_menu()


# ── Single-player ──────────────────────────────────────────────────────────────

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
	var new_score := Global.increase_score(score, 0)
	_score_label.text = str(new_score)


func _on_sequence_completed(score: float, _total: int, sequence: ButtonSequence) -> void:
	var new_score := Global.increase_score(score, 0)
	_score_label.text = str(new_score)
	sequence.queue_free()
	_spawn_sequence()


# ── Local multiplayer ──────────────────────────────────────────────────────────

func _spawn_multiplayer_sequence(player_id: int) -> void:
	var sequence: ButtonSequence = button_sequence_scene.instantiate()
	sequence.player_id = player_id
	sequence.input_device = player_id  # 0=keyboard, 1=joypad
	var container := _p1_seq_container if player_id == 0 else _p2_seq_container
	sequence.completed.connect(_on_multiplayer_sequence_completed.bind(player_id, sequence))
	container.add_child(sequence)
	sequence.start()


func _on_start_multiplayer_button_pressed() -> void:
	%MainMenu.hide()
	_spawn_multiplayer_sequence(0)
	_spawn_multiplayer_sequence(1)


func _on_multiplayer_sequence_completed(score: float, _total: int, player_id: int, sequence: ButtonSequence) -> void:
	var new_score := Global.increase_score(score, player_id)
	var label := _score_label if player_id == 0 else _score_label_p2
	label.text = str(new_score)
	sequence.queue_free()
	_spawn_multiplayer_sequence(player_id)


# ── Online networking UI ───────────────────────────────────────────────────────

func _on_play_online_button_pressed() -> void:
	_hide_all_menu_items()
	_ip_line_edit.show()
	_connect_button.show()
	_ip_line_edit.grab_focus()


func _on_connect_button_pressed() -> void:
	var url := _ip_line_edit.text.strip_edges()
	if url.is_empty():
		url = "ws://127.0.0.1:9090"
	var err := NetworkManager.connect_to_signaling(url)
	if err != OK:
		_show_online_status("Failed to connect to signaling server.")
		return
	_show_online_status("Connecting to %s..." % url)


func _hide_all_menu_items() -> void:
	for child in _menu_buttons.get_children():
		child.hide()


func _show_online_status(msg: String) -> void:
	_hide_all_menu_items()
	_online_status_label.text = msg
	_online_status_label.show()


func _on_network_waiting_for_peer() -> void:
	_show_online_status("Waiting for opponent...")


func _on_network_peer_connected() -> void:
	_show_online_status("Connected! Starting game...")
	# Only the host picks the seed and broadcasts it; call_local means host runs it too.
	if NetworkManager.local_player_id == 0:
		_rpc_start_game.rpc(randi())


func _on_network_connection_failed() -> void:
	_show_online_status("Connection failed. Press ESC to return to menu.")


# ── Disconnection ──────────────────────────────────────────────────────────────

func _on_network_peer_disconnected() -> void:
	# Fires when WebRTC detects the peer is gone (crash, closed app, lost connection).
	_handle_disconnect("Opponent disconnected.")


@rpc("any_peer", "call_remote", "reliable")
func _rpc_opponent_left() -> void:
	# Intentional ESC — arrives before the WebRTC timeout, so the message is more specific.
	_handle_disconnect("Opponent left the game.")


func _handle_disconnect(message: String) -> void:
	if _leaving:
		return
	_leaving = true

	if _online_local_seq:
		_online_local_seq.queue_free()
		_online_local_seq = null
	if _online_ghost_seq:
		_online_ghost_seq.queue_free()
		_online_ghost_seq = null

	%MainMenu.show()
	_show_online_status(message + "\nReturning to menu in 3 seconds...")

	await get_tree().create_timer(3.0).timeout
	if not is_inside_tree():
		return
	_return_to_menu()


func _return_to_menu() -> void:
	Global.reset()
	NetworkManager.close()
	get_tree().reload_current_scene()


# ── Online game ────────────────────────────────────────────────────────────────

@rpc("authority", "call_local", "reliable")
func _rpc_start_game(game_seed: int) -> void:
	%MainMenu.hide()
	_spawn_online_sequences(game_seed)


func _spawn_online_sequences(game_seed: int) -> void:
	var my_id := NetworkManager.local_player_id
	var opp_id := 1 - my_id
	var my_container := _p1_seq_container if my_id == 0 else _p2_seq_container
	var ghost_container := _p2_seq_container if my_id == 0 else _p1_seq_container

	_online_local_seq = _make_sequence(my_id, 0, game_seed, false)
	_online_local_seq.button_resolved.connect(_on_online_local_button_resolved)
	_online_local_seq.completed.connect(_on_online_local_completed.bind(_online_local_seq))
	my_container.add_child(_online_local_seq)
	_online_local_seq.start()

	# Ghost uses the same seed so it generates the identical button layout,
	# but input_device=-1 means it never reads keyboard — driven by RPCs instead.
	_online_ghost_seq = _make_sequence(opp_id, -1, game_seed, true)
	_online_ghost_seq.completed.connect(_on_online_ghost_completed.bind(_online_ghost_seq))
	ghost_container.add_child(_online_ghost_seq)


func _make_sequence(p_id: int, device: int, seed_val: int, ghost: bool) -> ButtonSequence:
	var seq: ButtonSequence = button_sequence_scene.instantiate()
	seq.player_id = p_id
	seq.input_device = device
	seq.rng_seed = seed_val
	seq.is_ghost = ghost
	return seq


func _score_label_for(p_id: int) -> Label:
	return _score_label if p_id == 0 else _score_label_p2


func _on_online_local_button_resolved(_index: int, was_hit: bool, score: float) -> void:
	var my_id := NetworkManager.local_player_id
	var new_score := Global.increase_score(score, my_id)
	_score_label_for(my_id).text = str(new_score)
	# Tell the opponent how our button resolved so they can advance their ghost sequence.
	_rpc_ghost_resolve.rpc(was_hit, score)


func _on_online_local_completed(_score: float, _total: int, seq: ButtonSequence) -> void:
	seq.queue_free()
	_online_local_seq = null
	# Pick a new seed locally and sync it; both sides must use the same seed
	# so the next sequence is identical on both machines.
	var new_seed := randi()
	_rpc_respawn_ghost.rpc(new_seed)
	_respawn_local_sequence(new_seed)


func _on_online_ghost_completed(_ghost_score: float, _total: int, seq: ButtonSequence) -> void:
	seq.queue_free()
	_online_ghost_seq = null


func _respawn_local_sequence(new_seed: int) -> void:
	var my_id := NetworkManager.local_player_id
	var container := _p1_seq_container if my_id == 0 else _p2_seq_container
	_online_local_seq = _make_sequence(my_id, 0, new_seed, false)
	_online_local_seq.button_resolved.connect(_on_online_local_button_resolved)
	_online_local_seq.completed.connect(_on_online_local_completed.bind(_online_local_seq))
	container.add_child(_online_local_seq)
	_online_local_seq.start()


func _respawn_ghost_sequence(new_seed: int) -> void:
	var my_id := NetworkManager.local_player_id
	var opp_id := 1 - my_id
	var container := _p2_seq_container if my_id == 0 else _p1_seq_container
	_online_ghost_seq = _make_sequence(opp_id, -1, new_seed, true)
	_online_ghost_seq.completed.connect(_on_online_ghost_completed.bind(_online_ghost_seq))
	container.add_child(_online_ghost_seq)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ghost_resolve(was_hit: bool, score: float) -> void:
	if _online_ghost_seq:
		_online_ghost_seq.ghost_resolve_current(was_hit, score)
	var opp_id := 1 - NetworkManager.local_player_id
	var new_score := Global.increase_score(score, opp_id)
	_score_label_for(opp_id).text = str(new_score)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_respawn_ghost(new_seed: int) -> void:
	if _online_ghost_seq:
		_online_ghost_seq.queue_free()
		_online_ghost_seq = null
	_respawn_ghost_sequence(new_seed)
