extends Node
## Autoload: the ENet connection. Knows who is connected and reports it; it never touches
## CityState. Hosting is a listen server, so the host is also a player (peer id 1).

signal hosting_started
signal joined_server                     ## connected to a host
signal join_failed(reason: String)       ## the connection attempt didn't succeed
signal server_lost                       ## was connected, and the host went away
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)

enum State { OFFLINE, HOSTING, CONNECTING, CONNECTED }

const HOST_ID: int = 1
const ERR_NO_ADDRESS := "Enter the host's address"
const ERR_BAD_ADDRESS := "That address doesn't look right"
const ERR_BAD_PORT := "Port must be between 1 and 65535"
const ERR_BUSY := "Already connected"
const MSG_JOIN_FAILED := "Couldn't reach that host"

var state: int = State.OFFLINE
## Tests give each instance its own API so a host and client can share one process.
var api: MultiplayerAPI = null
var _peers: Array[int] = []

func _ready() -> void:
	bind(multiplayer)

func bind(new_api: MultiplayerAPI) -> void:
	api = new_api
	api.peer_connected.connect(_on_peer_connected)
	api.peer_disconnected.connect(_on_peer_disconnected)
	api.connected_to_server.connect(_on_connected)
	api.connection_failed.connect(_on_connection_failed)
	api.server_disconnected.connect(_on_server_disconnected)

func is_online() -> bool:
	return state != State.OFFLINE

func is_host() -> bool:
	return state == State.HOSTING

func local_id() -> int:
	return api.get_unique_id() if is_online() else HOST_ID

## Ids of the other connected peers, sorted.
func peers() -> Array[int]:
	return _peers.duplicate()

## Returns "" on success, else a reason for the player.
func host(port: int = Defs.DEFAULT_PORT, max_clients: int = Defs.MAX_CLIENTS) -> String:
	if is_online():
		return ERR_BUSY
	var port_err := validate_port(port)
	if port_err != "":
		return port_err
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, max_clients)
	if err != OK:
		return "Couldn't open port %d. Is it already in use?" % port
	api.multiplayer_peer = peer
	state = State.HOSTING
	hosting_started.emit()
	return ""

## Starts connecting; "" means the attempt began. The result arrives as joined_server or
## join_failed.
func join(address: String, port: int = Defs.DEFAULT_PORT) -> String:
	if is_online():
		return ERR_BUSY
	var addr := address.strip_edges()
	var addr_err := validate_address(addr)
	if addr_err != "":
		return addr_err
	var port_err := validate_port(port)
	if port_err != "":
		return port_err
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(addr, port)
	if err != OK:
		return MSG_JOIN_FAILED
	api.multiplayer_peer = peer
	state = State.CONNECTING
	return ""

## Safe to call at any time, including when already offline.
func shutdown() -> void:
	_peers.clear()
	state = State.OFFLINE
	if api == null or api.multiplayer_peer == null:
		return
	api.multiplayer_peer.close()
	api.multiplayer_peer = null

## These signals are emitted by the peer itself, so freeing it now would pull it out from
## under its own emission. It's released a moment later, unless it has been replaced by then.
func _go_offline_from_signal() -> void:
	_peers.clear()
	state = State.OFFLINE
	_release_peer.call_deferred(api.multiplayer_peer)

func _release_peer(peer: MultiplayerPeer) -> void:
	if peer != null:
		peer.close()
	if api != null and api.multiplayer_peer == peer:
		api.multiplayer_peer = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		shutdown()

static func validate_port(port: int) -> String:
	return "" if port >= 1 and port <= 65535 else ERR_BAD_PORT

static func validate_address(address: String) -> String:
	if address.is_empty():
		return ERR_NO_ADDRESS
	if address.is_valid_ip_address():
		return ""
	# Otherwise it must be usable as a host name, e.g. a Tailscale machine name.
	var host_name := RegEx.create_from_string("^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$")
	return "" if host_name.search(address) != null else ERR_BAD_ADDRESS

func _on_peer_connected(id: int) -> void:
	if not _peers.has(id):
		_peers.append(id)
		_peers.sort()
	peer_joined.emit(id)

func _on_peer_disconnected(id: int) -> void:
	_peers.erase(id)
	peer_left.emit(id)

func _on_connected() -> void:
	state = State.CONNECTED
	joined_server.emit()

func _on_connection_failed() -> void:
	_go_offline_from_signal()
	join_failed.emit(MSG_JOIN_FAILED)

func _on_server_disconnected() -> void:
	_go_offline_from_signal()
	server_lost.emit()
