extends Node

signal peer_connected
signal peer_disconnected
signal connection_failed
signal waiting_for_peer

const STUN_SERVERS = [{"urls": ["stun:stun.l.google.com:19302"]}]
const HOST_PEER_ID := 1
const CLIENT_PEER_ID := 2

## 0 = host, 1 = client, -1 = offline
var local_player_id: int = -1

var _ws: WebSocketPeer
var _rtc: WebRTCPeerConnection
var _mp: WebRTCMultiplayerPeer
var _peer_emitted := false


func is_online() -> bool:
	return local_player_id >= 0


func connect_to_signaling(url: String) -> Error:
	url = _normalize_url(url)
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(url)
	if err != OK:
		_ws = null
		return err
	_peer_emitted = false
	set_process(true)
	return OK


func close() -> void:
	set_process(false)
	if _ws:
		_ws.close()
		_ws = null
	if _mp:
		_mp.close()
		multiplayer.multiplayer_peer = null
		_mp = null
	_rtc = null
	local_player_id = -1
	_peer_emitted = false


func _process(_delta: float) -> void:
	if _ws:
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
		_mp.poll()


func _handle_signaling(msg: Dictionary) -> void:
	match msg.get("type", ""):
		"role":
			local_player_id = 0 if msg.get("role") == "host" else 1
			_setup_rtc()
		"waiting":
			waiting_for_peer.emit()
		"peer_joined":
			if local_player_id == 0:
				_rtc.create_offer()
		"offer":
			_rtc.set_remote_description("offer", msg.get("sdp", ""))
		"answer":
			_rtc.set_remote_description("answer", msg.get("sdp", ""))
		"candidate":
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
	_rtc.connection_state_changed.connect(_on_rtc_state_changed)

	_mp = WebRTCMultiplayerPeer.new()
	if local_player_id == 0:
		_mp.create_server()
		_mp.add_peer(_rtc, CLIENT_PEER_ID)
	else:
		_mp.create_client(HOST_PEER_ID)
		_mp.add_peer(_rtc, HOST_PEER_ID)
	multiplayer.multiplayer_peer = _mp


func _on_sdp_created(type: String, sdp: String) -> void:
	_rtc.set_local_description(type, sdp)
	_send_ws({"type": type, "sdp": sdp})


func _on_ice_candidate(media: String, index: int, name: String) -> void:
	_send_ws({"type": "candidate", "media": media, "index": index, "name": name})


func _on_rtc_state_changed(state: int) -> void:
	match state:
		WebRTCPeerConnection.STATE_CONNECTED:
			if not _peer_emitted:
				_peer_emitted = true
				peer_connected.emit()
		WebRTCPeerConnection.STATE_DISCONNECTED, \
		WebRTCPeerConnection.STATE_FAILED, \
		WebRTCPeerConnection.STATE_CLOSED:
			peer_disconnected.emit()


func _send_ws(msg: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(msg))


func _normalize_url(url: String) -> String:
	if url.begins_with("ws://") or url.begins_with("wss://"):
		return url
	return "ws://" + url
