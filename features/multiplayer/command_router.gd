class_name CommandRouter
extends RefCounted
## Carries player commands between peers. Clients ask; the host validates, applies and
## tells everyone, numbering commands so all peers apply them in the same order.

const MSG_REQUEST := "request_command"
const MSG_APPLY := "apply_command"
const MSG_REJECTED := "command_rejected"
const REJECT_INVALID := "Invalid command"
const REJECT_HOST_ONLY := "Only the host can do that"
const HOST_ONLY: Array[String] = [Commands.SET_TAX, Commands.SET_SPEED]
const MAX_FIELD_NUMBER: float = 4096.0  ## bounds drag lengths: a line is built tile by tile
const MAX_FIELD_TEXT: int = 32

var net: Node
var session: Node
var last_seq: int = 0     ## newest command number applied here
var out_of_order: int = 0 ## commands that arrived with a gap in the numbering

func _init(network: Node, game_session: Node) -> void:
	net = network
	session = game_session
	net.message_received.connect(_on_message)

## A client's request to the host.
func request(cmd: Dictionary) -> void:
	net.send(net.HOST_ID, {"type": MSG_REQUEST, "cmd": cmd})

## Host only: a command was just applied here; have every joined player apply it too.
func broadcast(cmd: Dictionary) -> void:
	last_seq += 1
	for id: int in session.lobby.players:
		if id != net.HOST_ID:
			net.send(id, {"type": MSG_APPLY, "seq": last_seq, "cmd": cmd})

func _on_message(from: int, msg: Dictionary) -> void:
	var kind: Variant = msg.get("type")
	if not (kind is String):
		return
	if net.is_host():
		if kind == MSG_REQUEST:
			_on_request(from, msg)
	elif from == net.HOST_ID:
		match kind:
			MSG_APPLY: _on_apply(msg)
			MSG_REJECTED: _on_rejected(msg)

func _on_request(from: int, msg: Dictionary) -> void:
	if not session.lobby.players.has(from):
		return  # still in the handshake: it has no city to act on
	var cmd: Variant = msg.get("cmd")
	if not (cmd is Dictionary):
		_reject(from, REJECT_INVALID, {})
		return
	var c: Dictionary = cmd.duplicate()
	c.erase("player_id")  # never taken from the client; stamped below from the connection
	if not is_safe(c):
		_reject(from, REJECT_INVALID, {})
		return
	if HOST_ONLY.has(str(c.get("type", ""))):
		_reject(from, REJECT_HOST_ONLY, c)
		return
	c["player_id"] = from  # whatever the client claimed, it's this peer
	var err: String = Commands.validate(session.state, c)
	if err != "":
		_reject(from, err, c)
		return
	session.apply_and_announce(c)
	broadcast(c)

func _reject(to: int, reason: String, cmd: Dictionary) -> void:
	net.send(to, {"type": MSG_REJECTED, "reason": reason, "cmd": cmd})

func _on_apply(msg: Dictionary) -> void:
	if not session.has_city() or not (msg.get("cmd") is Dictionary) or not (msg.get("seq") is int):
		return
	var seq: int = msg["seq"]
	if seq <= last_seq:
		return  # already part of the snapshot we were given
	if seq != last_seq + 1:
		out_of_order += 1  # 4.4's checksum finds and repairs the damage
	last_seq = seq
	session.apply_and_announce(msg["cmd"])

func _on_rejected(msg: Dictionary) -> void:
	var cmd: Variant = msg.get("cmd")
	session.command_rejected.emit(str(msg.get("reason", REJECT_INVALID)), cmd if cmd is Dictionary else {})

## Commands off the network must be flat dictionaries of small scalars before any sim code,
## which assumes well-formed input, gets to see them.
static func is_safe(cmd: Dictionary) -> bool:
	if not (cmd.get("type") is String):
		return false
	for key: Variant in cmd:
		var value: Variant = cmd[key]
		if not (key is String):
			return false
		match typeof(value):
			TYPE_BOOL:
				pass
			TYPE_INT, TYPE_FLOAT:
				if not absf(float(value)) <= MAX_FIELD_NUMBER:  # written this way so NaN fails
					return false
			TYPE_STRING:
				if (value as String).length() > MAX_FIELD_TEXT:
					return false
			_:
				return false
	return true
