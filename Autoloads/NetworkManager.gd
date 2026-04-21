extends Node

signal peer_connected
signal connection_failed

const PORT := 7777

## 0 = server/host, 1 = client, -1 = offline
var local_player_id: int = -1


func is_online() -> bool:
	return local_player_id >= 0


func start_server() -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_event.bind(true))
	multiplayer.peer_disconnected.connect(_on_peer_event.bind(false))
	local_player_id = 0
	return OK


func connect_to_server(ip: String) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, PORT)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(func(): peer_connected.emit())
	multiplayer.connection_failed.connect(_on_connection_failed)
	local_player_id = 1
	return OK


func _on_peer_event(_id: int, connected: bool) -> void:
	if connected:
		peer_connected.emit()


func _on_connection_failed() -> void:
	local_player_id = -1
	connection_failed.emit()
