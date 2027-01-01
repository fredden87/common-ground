class_name Lobby
extends RefCounted
## The join handshake and the player list. A client introduces itself; the host checks the
## protocol version and replies with who's here and a full copy of the city.

signal players_changed
signal rejected(reason: String)   ## the host refused us
signal welcomed                   ## we hold the host's city now

const PROTOCOL_VERSION: int = 1  ## bump when peers of different builds can't play together
const MSG_HELLO := "hello"
const MSG_WELCOME := "welcome"
const MSG_REJECT := "reject"
const MSG_PLAYER_JOINED := "player_joined"
const MSG_PLAYER_LEFT := "player_left"
const REJECT_VERSION := "Version mismatch: the host is running a different build of the game."
const SNAPSHOT_COMPRESSION := FileAccess.COMPRESSION_ZSTD
const MAX_SNAPSHOT_BYTES: int = 64 * 1024 * 1024

var net: Node
var session: Node
var players: Dictionary = {}  ## peer id -> {name, color}

func _init(network: Node, game_session: Node) -> void:
	net = network
	session = game_session
	net.hosting_started.connect(_on_hosting_started)
	net.joined_server.connect(_on_joined_server)
	net.peer_left.connect(_on_peer_left)
	net.went_offline.connect(_on_offline)
	net.message_received.connect(_on_message)

func _on_hosting_started() -> void:
	players = {net.HOST_ID: {"name": session.profile.display_name, "color": session.profile.color_index}}
	players_changed.emit()

func _on_joined_server() -> void:
	net.send(net.HOST_ID, {"type": MSG_HELLO, "version": PROTOCOL_VERSION,
		"name": session.profile.display_name, "color": session.profile.color_index})

func _on_offline() -> void:
	players.clear()
	players_changed.emit()

func _on_peer_left(id: int) -> void:
	if net.is_host() and players.has(id):
		players.erase(id)
		_broadcast({"type": MSG_PLAYER_LEFT, "id": id})
		players_changed.emit()

## Every field comes off the network, so types are checked rather than assumed.
func _on_message(from: int, msg: Dictionary) -> void:
	var kind: Variant = msg.get("type")
	if not (kind is String):
		return
	if net.is_host():
		if kind == MSG_HELLO:
			_on_hello(from, msg)
	elif from == net.HOST_ID:
		match kind:
			MSG_WELCOME: _on_welcome(msg)
			MSG_REJECT: _on_reject(msg)
			MSG_PLAYER_JOINED: _on_remote_join(msg)
			MSG_PLAYER_LEFT: _on_remote_leave(msg)

func _last_seq() -> int:
	return session.router.last_seq if session.router != null else 0

# --- Host ---------------------------------------------------------------------------------
func _on_hello(from: int, msg: Dictionary) -> void:
	if players.has(from):
		return
	if not (msg.get("version") is int) or msg["version"] != PROTOCOL_VERSION:
		net.send(from, {"type": MSG_REJECT, "reason": REJECT_VERSION})
		net.kick_after_flush(from)
		return
	var wanted: int = msg["color"] if msg.get("color") is int else 0
	var info := {
		"name": PlayerProfile.clean_name(str(msg.get("name", ""))),
		"color": free_color(wanted, players),
	}
	players[from] = info
	var data := encode_snapshot(session.state)
	net.send(from, {"type": MSG_WELCOME, "players": players, "snapshot": data["bytes"], "size": data["size"],
		"seq": _last_seq()})
	for id: int in net.peers():
		if id != from:
			net.send(id, {"type": MSG_PLAYER_JOINED, "id": from, "info": info})
	players_changed.emit()

func _broadcast(msg: Dictionary) -> void:
	for id: int in net.peers():
		net.send(id, msg)

## The requested colour if nobody has it, otherwise the first free one.
static func free_color(wanted: int, taken_by: Dictionary) -> int:
	var count: int = Defs.PLAYER_COLORS.size()
	var taken: Array = []
	for p: Dictionary in taken_by.values():
		taken.append(p["color"])
	var first: int = posmod(wanted, count)
	for step in count:
		var candidate: int = (first + step) % count
		if not taken.has(candidate):
			return candidate
	return first

# --- Client -------------------------------------------------------------------------------
func _on_welcome(msg: Dictionary) -> void:
	if not (msg.get("players") is Dictionary and msg.get("snapshot") is PackedByteArray and msg.get("size") is int):
		rejected.emit("The host sent an invalid city.")
		net.shutdown()
		return
	var city := decode_snapshot(msg["snapshot"], msg["size"])
	if city == null:
		rejected.emit("The host sent an invalid city.")
		net.shutdown()
		return
	players = msg["players"]
	session.install_city(city)
	if session.router != null and msg.get("seq") is int:
		session.router.last_seq = msg["seq"]
	players_changed.emit()
	welcomed.emit()

func _on_reject(msg: Dictionary) -> void:
	rejected.emit(str(msg.get("reason", "The host refused the connection.")))
	net.shutdown()

func _on_remote_join(msg: Dictionary) -> void:
	if msg.get("id") is int and msg.get("info") is Dictionary:
		players[msg["id"]] = msg["info"]
		players_changed.emit()

func _on_remote_leave(msg: Dictionary) -> void:
	if msg.get("id") is int:
		players.erase(msg["id"])
		players_changed.emit()

# --- Snapshots ----------------------------------------------------------------------------
## {bytes, size}: size is the uncompressed length, which decompressing needs.
static func encode_snapshot(state: CityState) -> Dictionary:
	var raw := var_to_bytes(state.to_dict())
	return {"bytes": raw.compress(SNAPSHOT_COMPRESSION), "size": raw.size()}

## The city, or null if the data can't be a valid one.
static func decode_snapshot(bytes: PackedByteArray, size: int) -> CityState:
	if size <= 0 or size > MAX_SNAPSHOT_BYTES:
		return null
	var raw := bytes.decompress(size, SNAPSHOT_COMPRESSION)
	if raw.size() != size:
		return null
	var value: Variant = bytes_to_var(raw)
	if not (value is Dictionary):
		return null
	return SaveSystem.city_from_dict(value)
