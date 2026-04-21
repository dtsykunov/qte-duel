extends Node

signal peer_connected
signal peer_disconnected
signal connection_failed
signal waiting_for_peer

# Free public STUN server — discovers our external IP so WebRTC can punch through NAT.
# For strict NATs (e.g. most mobile connections) a TURN relay would also be needed.
const STUN_SERVERS = [{"urls": ["stun:stun.l.google.com:19302"]}]

# Godot's multiplayer convention: peer ID 1 is always the server/authority.
const HOST_PEER_ID := 1
const CLIENT_PEER_ID := 2

## 0 = host, 1 = client, -1 = offline
var local_player_id: int = -1

var _ws: WebSocketPeer           # WebSocket connection to the signaling server
var _rtc: WebRTCPeerConnection   # The actual peer-to-peer WebRTC connection
var _mp: WebRTCMultiplayerPeer   # Wraps _rtc so Godot's @rpc system works over it

# Stored so they can be disconnected in close() — multiplayer is a singleton that
# survives scene reloads, so lambdas pile up without explicit cleanup.
var _cb_peer_connected: Callable
var _cb_peer_disconnected: Callable


func is_online() -> bool:
	return local_player_id >= 0


func connect_to_signaling(url: String) -> Error:
	url = _normalize_url(url)
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(url)
	if err != OK:
		_ws = null
		return err
	set_process(true)
	return OK


func close() -> void:
	set_process(false)
	if _ws:
		_ws.close()
		_ws = null
	# Disconnect stored lambdas before clearing _mp; otherwise the singleton
	# multiplayer object keeps firing them into the next session.
	if _cb_peer_connected.is_valid():
		multiplayer.peer_connected.disconnect(_cb_peer_connected)
		_cb_peer_connected = Callable()
	if _cb_peer_disconnected.is_valid():
		multiplayer.peer_disconnected.disconnect(_cb_peer_disconnected)
		_cb_peer_disconnected = Callable()
	if _mp:
		_mp.close()
		multiplayer.multiplayer_peer = null
		_mp = null
	_rtc = null
	local_player_id = -1


func _process(_delta: float) -> void:
	if _ws:
		# WebSocketPeer is not event-driven — must poll every frame to advance state.
		_ws.poll()
		match _ws.get_ready_state():
			WebSocketPeer.STATE_OPEN:
				while _ws.get_available_packet_count() > 0:
					var raw := _ws.get_packet().get_string_from_utf8()
					var msg = JSON.parse_string(raw)
					if msg is Dictionary:
						_handle_signaling(msg)
			WebSocketPeer.STATE_CLOSED:
				_ws = null
				if not is_online():
					connection_failed.emit()

	if _mp:
		# Also required to keep WebRTC data channels ticking.
		_mp.poll()


func _handle_signaling(msg: Dictionary) -> void:
	match msg.get("type", ""):
		"role":
			# Signaling server tells us whether we arrived first (host) or second (client).
			local_player_id = 0 if msg.get("role") == "host" else 1
			_setup_rtc()
		"waiting":
			waiting_for_peer.emit()
		"peer_joined":
			# Only the host creates the SDP offer; client waits to receive it.
			if local_player_id == 0:
				_rtc.create_offer()
		"offer":
			_rtc.set_remote_description("offer", msg.get("sdp", ""))
		"answer":
			_rtc.set_remote_description("answer", msg.get("sdp", ""))
		"candidate":
			# ICE candidates describe potential network paths; both sides exchange them.
			_rtc.add_ice_candidate(
				msg.get("media", ""),
				msg.get("index", 0),
				msg.get("name", "")
			)
		"peer_disconnected":
			peer_disconnected.emit()
		"error":
			connection_failed.emit()


func _setup_rtc() -> void:
	_rtc = WebRTCPeerConnection.new()
	_rtc.initialize({"iceServers": STUN_SERVERS})
	_rtc.session_description_created.connect(_on_sdp_created)
	_rtc.ice_candidate_created.connect(_on_ice_candidate)

	_mp = WebRTCMultiplayerPeer.new()
	# Host becomes the multiplayer server (peer ID 1); client connects to it.
	# create_client(CLIENT_PEER_ID) sets our own local ID — must be ≥ 2.
	if local_player_id == 0:
		_mp.create_server()
		_mp.add_peer(_rtc, CLIENT_PEER_ID)
	else:
		_mp.create_client(CLIENT_PEER_ID)
		_mp.add_peer(_rtc, HOST_PEER_ID)
	multiplayer.multiplayer_peer = _mp

	# Use multiplayer signals (not WebRTCPeerConnection.connection_state_changed)
	# so we only emit after the data channel is open and RPCs are usable.
	_cb_peer_connected = func(_id): peer_connected.emit()
	_cb_peer_disconnected = func(_id): peer_disconnected.emit()
	multiplayer.peer_connected.connect(_cb_peer_connected)
	multiplayer.peer_disconnected.connect(_cb_peer_disconnected)


func _on_sdp_created(type: String, sdp: String) -> void:
	# Commit our side of the SDP, then relay it to the peer via signaling.
	_rtc.set_local_description(type, sdp)
	_send_ws({"type": type, "sdp": sdp})


func _on_ice_candidate(media: String, index: int, name: String) -> void:
	_send_ws({"type": "candidate", "media": media, "index": index, "name": name})


func _send_ws(msg: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(msg))


func _normalize_url(url: String) -> String:
	if url.begins_with("ws://") or url.begins_with("wss://"):
		return url
	return "ws://" + url
