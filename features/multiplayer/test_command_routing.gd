extends TestCase
## A host and clients on real loopback ENet; commands flow through GameSession.submit.

const NM := "res://features/multiplayer/network_manager.gd"
const SESSION := "res://app/game_session.gd"
const PORT: int = 47951
const TIMEOUT_MS: int = 4000

func _peer() -> Dictionary:
	var net: Node = load(NM).new()
	var api := SceneMultiplayer.new()
	api.root_path = ^"/root"
	net.bind(api)
	var s: Node = load(SESSION).new()
	s.connect_network(net)
	return {"net": net, "s": s}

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

func _table(clients: int) -> Array:
	var h := _peer()
	h["s"].new_game(5, 40, 40)
	h["s"].state.money = 1000000
	h["s"].state.grid.terrain.fill(Defs.Terrain.GRASS)
	assert_eq(h["net"].host(PORT), "")
	var peers: Array = [h]
	for i in clients:
		var c := _peer()
		var welcomed: Array = []
		c["s"].lobby.welcomed.connect(func() -> void: welcomed.append(1))
		c["net"].join("127.0.0.1", PORT)
		peers.append(c)
		assert_true(_pump(peers, func() -> bool: return not welcomed.is_empty()), "client %d joined" % i)
	return peers

func _free(peers: Array) -> void:
	for p: Dictionary in peers:
		p["net"].free()
		p["s"].free()

func _road(y: int) -> Dictionary:
	return {"type": Commands.ROAD_LINE, "ax": 1, "ay": y, "bx": 30, "by": y}

func _settled(peers: Array, seq: int) -> bool:
	return _pump(peers, func() -> bool:
		for p: Dictionary in peers:
			if p["s"].router.last_seq < seq:
				return false
		return true)

func _assert_in_sync(peers: Array) -> void:
	var sum: String = peers[0]["s"].state.checksum()
	for p: Dictionary in peers:
		assert_eq(p["s"].state.checksum(), sum, "checksum")

func test_client_command_reaches_everyone() -> void:
	var p := _table(2)
	assert_eq(p[1]["s"].submit(_road(5)), "")
	assert_true(not p[1]["s"].state.grid.is_road(5, 5), "waits for the host")
	assert_true(_settled(p, 1), "applied everywhere")
	for peer: Dictionary in p:
		assert_true(peer["s"].state.grid.is_road(5, 5))
	_assert_in_sync(p)
	_free(p)

func test_host_command_reaches_clients() -> void:
	var p := _table(1)
	assert_eq(p[0]["s"].submit(_road(7)), "")
	assert_true(p[0]["s"].state.grid.is_road(5, 7), "immediate on the host")
	assert_true(_settled(p, 1))
	assert_true(p[1]["s"].state.grid.is_road(5, 7))
	_assert_in_sync(p)
	_free(p)

func test_many_commands_from_everyone_stay_in_order() -> void:
	var p := _table(2)
	var rejected: Array = []
	for peer: Dictionary in p:
		peer["s"].command_rejected.connect(func(r: String, _c: Dictionary) -> void: rejected.append(r))
	var c := 0
	var sent := 0
	for y in range(1, 37, 3):
		p[c % 3]["s"].submit(_road(y))
		c += 1
		# Same-tile conflicts: a road and a bulldoze from different players.
		p[(c + 1) % 3]["s"].submit({"type": Commands.BULLDOZE_RECT, "x": 10, "y": y, "w": 2, "h": 1})
		sent += 2
	# A bulldoze validated before its road reached the host is refused. That is certain when the host
	# bulldozes a client's road, and a race when one client bulldozes the other's. So the number
	# refused varies, but every command gets exactly one answer.
	var host: CommandRouter = p[0]["s"].router
	assert_true(_pump(p, func() -> bool: return host.last_seq + rejected.size() == sent),
		"all answered (%d applied, %d refused of %d)" % [host.last_seq, rejected.size(), sent])
	for why: String in rejected:
		assert_eq(why, "Nothing to bulldoze")
	# Certain: 12 roads, and 4 bulldozes of the host's own roads. They make the checksum depend on order.
	assert_true(host.last_seq >= 16, "some bulldozes accepted (%d applied)" % host.last_seq)
	assert_true(_settled(p, host.last_seq), "all arrive (%d)" % host.last_seq)
	_assert_in_sync(p)
	for peer: Dictionary in p:
		assert_eq(peer["s"].router.last_seq, host.last_seq)
		assert_eq(peer["s"].router.out_of_order, 0)
	_free(p)

func test_rejection_goes_only_to_the_requester() -> void:
	var p := _table(2)
	var a: Array = []
	var b: Array = []
	var h: Array = []
	p[1]["s"].command_rejected.connect(func(r: String, _c: Dictionary) -> void: a.append(r))
	p[2]["s"].command_rejected.connect(func(r: String, _c: Dictionary) -> void: b.append(r))
	p[0]["s"].command_rejected.connect(func(r: String, _c: Dictionary) -> void: h.append(r))
	p[1]["s"].submit({"type": Commands.ROAD_LINE, "ax": 90, "ay": 1, "bx": 95, "by": 1})
	assert_true(_pump(p, func() -> bool: return not a.is_empty()), "requester told")
	assert_eq(a, ["Out of bounds"])
	assert_eq(b.size(), 0)
	assert_eq(h.size(), 0)
	_free(p)

func test_player_id_cannot_be_spoofed() -> void:
	var p := _table(1)
	var c: Dictionary = p[1]
	var seen: Array = []
	p[0]["s"].command_applied.connect(func(cmd: Dictionary) -> void: seen.append(cmd))
	c["net"].send(1, {"type": CommandRouter.MSG_REQUEST, "cmd": {"type": Commands.ROAD_LINE,
		"player_id": 1, "ax": 1, "ay": 3, "bx": 4, "by": 3}})
	assert_true(_pump(p, func() -> bool: return not seen.is_empty()))
	assert_eq(seen[0]["player_id"], c["net"].local_id())
	_free(p)

func test_clients_cannot_change_tax_or_speed() -> void:
	var p := _table(1)
	var why: Array = []
	p[1]["s"].command_rejected.connect(func(r: String, _c: Dictionary) -> void: why.append(r))
	var before: int = p[0]["s"].state.tax_rate
	p[1]["s"].submit({"type": Commands.SET_TAX, "rate": 20})
	assert_true(_pump(p, func() -> bool: return not why.is_empty()))
	assert_eq(why, [CommandRouter.REJECT_HOST_ONLY])
	assert_eq(p[0]["s"].state.tax_rate, before)
	_free(p)

func test_host_tax_change_reaches_clients() -> void:
	var p := _table(1)
	p[0]["s"].submit({"type": Commands.SET_TAX, "rate": 15})
	assert_true(_settled(p, 1))
	assert_eq(p[1]["s"].state.tax_rate, 15)
	_free(p)

func test_late_joiner_starts_from_the_right_number() -> void:
	var p := _table(1)
	p[0]["s"].submit(_road(5))
	p[0]["s"].submit(_road(9))
	assert_true(_settled(p, 2))
	var late := _peer()
	var welcomed: Array = []
	late["s"].lobby.welcomed.connect(func() -> void: welcomed.append(1))
	late["net"].join("127.0.0.1", PORT)
	p.append(late)
	assert_true(_pump(p, func() -> bool: return not welcomed.is_empty()))
	assert_eq(late["s"].router.last_seq, 2)
	p[1]["s"].submit(_road(12))
	assert_true(_settled(p, 3))
	assert_eq(late["s"].router.out_of_order, 0)
	_assert_in_sync(p)
	_free(p)

func test_is_safe() -> void:
	var ok := {"type": "road_line", "ax": 1, "ay": 2.0, "vertical_first": true}
	assert_true(CommandRouter.is_safe(ok))
	assert_true(not CommandRouter.is_safe({"ax": 1}), "no type")
	assert_true(not CommandRouter.is_safe({"type": 5}), "type not text")
	assert_true(not CommandRouter.is_safe({"type": "x", "ax": [1, 2]}), "nested")
	assert_true(not CommandRouter.is_safe({"type": "x", "bx": 2000000000}), "huge line")
	assert_true(not CommandRouter.is_safe({"type": "x", "ax": NAN}), "NaN")
	assert_true(not CommandRouter.is_safe({"type": "x", "s": "y".repeat(500)}), "long text")
	assert_true(not CommandRouter.is_safe({"type": "x", 7: 1}), "odd key")

func test_malformed_requests_cannot_hurt_the_host() -> void:
	var p := _table(1)
	var c: Dictionary = p[1]
	var why: Array = []
	c["s"].command_rejected.connect(func(r: String, _x: Dictionary) -> void: why.append(r))
	c["net"].send(1, {"type": CommandRouter.MSG_REQUEST, "cmd": {"type": Commands.ROAD_LINE, "ax": 0, "ay": 0, "bx": 2000000000, "by": 0}})
	c["net"].send(1, {"type": CommandRouter.MSG_REQUEST, "cmd": "oops"})
	assert_true(_pump(p, func() -> bool: return why.size() == 2), "both refused")
	assert_eq(why, [CommandRouter.REJECT_INVALID, CommandRouter.REJECT_INVALID])
	assert_eq(p[0]["s"].router.last_seq, 0)
	_free(p)

func test_offline_submit_is_unchanged() -> void:
	var s: Node = load(SESSION).new()
	s.new_game(5, 32, 32)
	s.state.grid.terrain.fill(Defs.Terrain.GRASS)
	assert_eq(s.submit(_road(5)), "")
	assert_true(s.state.grid.is_road(5, 5))
	s.free()
