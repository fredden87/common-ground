extends TestCase
## Two or three real ENet peers on loopback, each with its own session and lobby.

const NM := "res://features/multiplayer/network_manager.gd"
const SESSION := "res://app/game_session.gd"
const PORT: int = 47941
const TIMEOUT_MS: int = 4000

func _peer(player_name: String, color: int) -> Dictionary:
	var net: Node = load(NM).new()
	var api := SceneMultiplayer.new()
	api.root_path = ^"/root"  # packets need one; the game's own API already has it
	net.bind(api)
	var s: Node = load(SESSION).new()
	s.profile.set_display_name(player_name)
	s.profile.set_color_index(color)
	return {"net": net, "session": s, "lobby": Lobby.new(net, s)}

func _host(player_name: String = "Hana") -> Dictionary:
	var h := _peer(player_name, 0)
	h["session"].new_game(5, 32, 32)
	h["session"].state.money = 12345
	assert_eq(h["net"].host(PORT), "")
	return h

func _pump(peers: Array, done: Callable) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < TIMEOUT_MS:
		for p: Dictionary in peers:
			if p["net"].api.multiplayer_peer != null:
				p["net"].api.poll()
		if done.call():
			return true
		OS.delay_msec(5)
	return false

func _free(peers: Array) -> void:
	for p: Dictionary in peers:
		p["net"].free()
		p["session"].free()

func _join(c: Dictionary, others: Array) -> bool:
	var got: Array = []
	c["lobby"].welcomed.connect(func() -> void: got.append(1))
	c["net"].join("127.0.0.1", PORT)
	return _pump(others + [c], func() -> bool: return not got.is_empty())

func test_snapshot_roundtrip_matches() -> void:
	var s := CityState.create(9, 48, 48)
	s.money = 777
	s.add_building(Defs.BType.RES, Rect2i(3, 3, 1, 1), {"pop": 6})
	var data := Lobby.encode_snapshot(s)
	assert_true(data["bytes"].size() < data["size"], "compressed")
	assert_eq(Lobby.decode_snapshot(data["bytes"], data["size"]).checksum(), s.checksum())

func test_bad_snapshots_are_refused() -> void:
	var s := CityState.create(9, 32, 32)
	var data := Lobby.encode_snapshot(s)
	assert_true(Lobby.decode_snapshot(data["bytes"], Lobby.MAX_SNAPSHOT_BYTES + 1) == null, "absurd size")
	assert_true(Lobby.decode_snapshot(data["bytes"], 0) == null)
	var raw := var_to_bytes({"hello": 1})
	assert_true(Lobby.decode_snapshot(raw.compress(Lobby.SNAPSHOT_COMPRESSION), raw.size()) == null, "not a city")

func test_free_color() -> void:
	var taken := {1: {"color": 0}, 2: {"color": 1}}
	assert_eq(Lobby.free_color(3, taken), 3, "free stays")
	assert_eq(Lobby.free_color(0, taken), 2, "next free")
	assert_eq(Lobby.free_color(99, {}), 99 % Defs.PLAYER_COLORS.size(), "out of range wraps")

func test_client_receives_identical_city_and_players() -> void:
	var h := _host()
	var c := _peer("Cleo", 3)
	assert_true(_join(c, [h]), "welcomed")
	assert_eq(c["session"].state.checksum(), h["session"].state.checksum())
	assert_eq(c["session"].state.money, 12345)
	var id: int = c["net"].local_id()
	assert_eq(h["lobby"].players[id]["name"], "Cleo")
	assert_eq(c["lobby"].players[1]["name"], "Hana")
	assert_eq(c["lobby"].players[id]["color"], 3)
	_free([h, c])

func test_colour_clash_gets_a_free_one() -> void:
	var h := _host()
	var c := _peer("Cleo", 0)
	assert_true(_join(c, [h]))
	assert_true(h["lobby"].players[c["net"].local_id()]["color"] != 0)
	_free([h, c])

func test_wrong_version_is_rejected_with_a_message() -> void:
	var h := _host()
	var c := _peer("Cleo", 1)
	var why: Array = []
	c["lobby"].rejected.connect(func(r: String) -> void: why.append(r))
	# Stand in for an old build: send our own hello with another version.
	c["net"].joined_server.disconnect(c["lobby"]._on_joined_server)
	c["net"].joined_server.connect(func() -> void:
		c["net"].send(1, {"type": Lobby.MSG_HELLO, "version": Defs.PROTOCOL_VERSION + 1, "name": "x", "color": 0}))
	c["net"].join("127.0.0.1", PORT)
	assert_true(_pump([h, c], func() -> bool: return not why.is_empty()), "told why")
	assert_eq(why, [Lobby.REJECT_VERSION])
	assert_true(not c["session"].has_city(), "no city received")
	assert_true(not c["net"].is_online())
	assert_eq(h["lobby"].players.size(), 1, "never joined the list")
	_free([h, c])

func test_others_hear_about_joins_and_leaves() -> void:
	var h := _host()
	var a := _peer("Ana", 1)
	assert_true(_join(a, [h]))
	var b := _peer("Bo", 2)
	assert_true(_join(b, [h, a]))
	var b_id: int = b["net"].local_id()
	assert_true(_pump([h, a, b], func() -> bool: return a["lobby"].players.has(b_id)), "Ana sees Bo")
	assert_eq(b["lobby"].players.size(), 3)
	b["net"].shutdown()
	assert_true(_pump([h, a], func() -> bool: return not a["lobby"].players.has(b_id)), "Ana sees Bo leave")
	assert_true(not h["lobby"].players.has(b_id))
	_free([h, a, b])

func test_going_offline_clears_players() -> void:
	var h := _host()
	assert_eq(h["lobby"].players.size(), 1)
	h["net"].shutdown()
	assert_eq(h["lobby"].players.size(), 0)
	_free([h])

func test_malformed_messages_are_ignored() -> void:
	var h := _host()
	var l: Lobby = h["lobby"]
	l._on_message(7, {"type": 42})
	l._on_message(7, {"nonsense": true})
	l._on_message(7, {"type": Lobby.MSG_WELCOME, "players": "x"})
	assert_eq(l.players.size(), 1, "the host ignores client-only messages")
	var c := _peer("Cleo", 1)
	c["net"].state = c["net"].State.CONNECTED
	var why: Array = []
	c["lobby"].rejected.connect(func(r: String) -> void: why.append(r))
	c["lobby"]._on_message(1, {"type": Lobby.MSG_WELCOME, "players": 3, "snapshot": 4, "size": "x"})
	assert_eq(why.size(), 1, "bad welcome refused without crashing")
	c["lobby"]._on_message(9, {"type": Lobby.MSG_REJECT, "reason": "spoof"})
	assert_eq(why.size(), 1, "only the host can reject us")
	_free([h, c])
