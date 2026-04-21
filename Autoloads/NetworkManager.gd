extends Node

signal peer_connected
signal peer_disconnected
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
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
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
	# server_disconnected fires on the CLIENT when the server drops
	multiplayer.server_disconnected.connect(func(): peer_disconnected.emit())
	local_player_id = 1
	return OK


## Cleanly shuts down the ENet peer and resets state.
func close() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	local_player_id = -1


func _on_peer_connected(_id: int) -> void:
	peer_connected.emit()


func _on_peer_disconnected(_id: int) -> void:
	peer_disconnected.emit()


func _on_connection_failed() -> void:
	local_player_id = -1
	connection_failed.emit()
