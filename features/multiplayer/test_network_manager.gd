extends TestCase
## Real ENet over loopback: each manager has its own API, pumped by hand.

const NM := "res://features/multiplayer/network_manager.gd"
const PORT: int = 47931
const TIMEOUT_MS: int = 4000

func _nm() -> Node:
	var n: Node = load(NM).new()
	n.bind(SceneMultiplayer.new())
	return n

func _pump(nodes: Array, done: Callable) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < TIMEOUT_MS:
		for n: Node in nodes:
			if n.api.multiplayer_peer != null:
				n.api.poll()
		if done.call():
			return true
		OS.delay_msec(5)
	return false

func _connected_pair() -> Array:
	var h := _nm()
	var c := _nm()
	assert_eq(h.host(PORT), "")
	assert_eq(c.join("127.0.0.1", PORT), "")
	var ok := _pump([h, c], func() -> bool: return not h.peers().is_empty() and c.state == c.State.CONNECTED)
	assert_true(ok, "connected over loopback")
	return [h, c]

func _free(nodes: Array) -> void:
	for n: Node in nodes:
		n.free()

func test_address_validation() -> void:
	var s: Script = load(NM)
	assert_eq(s.validate_address(""), s.ERR_NO_ADDRESS)
	assert_eq(s.validate_address("192.168.1.20"), "")
	assert_eq(s.validate_address("my-pc.tailnet.ts.net"), "")
	assert_eq(s.validate_address("bad host"), s.ERR_BAD_ADDRESS)
	assert_eq(s.validate_address("http://x"), s.ERR_BAD_ADDRESS)

func test_port_validation() -> void:
	var s: Script = load(NM)
	assert_eq(s.validate_port(7777), "")
	assert_eq(s.validate_port(0), s.ERR_BAD_PORT)
	assert_eq(s.validate_port(70000), s.ERR_BAD_PORT)

func test_room_for_four_players() -> void:
	assert_eq(load(NM).MAX_CLIENTS + 1, 4)

func test_bad_input_is_reported_without_connecting() -> void:
	var n := _nm()
	assert_eq(n.join("", PORT), n.ERR_NO_ADDRESS)
	assert_eq(n.host(0), n.ERR_BAD_PORT)
	assert_true(not n.is_online())
	_free([n])

func test_host_and_join_exchange_ids() -> void:
	var r := _connected_pair()
	var h: Node = r[0]
	var c: Node = r[1]
	assert_true(h.is_host())
	assert_true(not c.is_host())
	assert_eq(h.local_id(), h.HOST_ID)
	assert_true(c.local_id() != h.HOST_ID)
	assert_eq(h.peers(), [c.local_id()] as Array[int])
	_pump([h, c], func() -> bool: return not c.peers().is_empty())
	assert_eq(c.peers(), [h.HOST_ID] as Array[int])
	_free(r)

func test_signals_fire() -> void:
	var h := _nm()
	var c := _nm()
	var got: Array = []
	h.hosting_started.connect(func() -> void: got.append("hosting"))
	h.peer_joined.connect(func(_id: int) -> void: got.append("peer"))
	c.joined_server.connect(func() -> void: got.append("joined"))
	h.host(PORT)
	c.join("127.0.0.1", PORT)
	_pump([h, c], func() -> bool: return got.has("peer") and got.has("joined"))
	assert_true(got.has("hosting"))
	assert_true(got.has("peer"))
	assert_true(got.has("joined"))
	_free([h, c])

func test_port_in_use_is_reported() -> void:
	var a := _nm()
	var b := _nm()
	assert_eq(a.host(PORT), "")
	assert_true(str(b.host(PORT)).contains("in use"))
	assert_true(not b.is_online())
	_free([a, b])

func test_cannot_host_twice() -> void:
	var a := _nm()
	a.host(PORT)
	assert_eq(a.host(PORT + 1), a.ERR_BUSY)
	_free([a])

func test_client_leaving_is_seen_by_host() -> void:
	var r := _connected_pair()
	var h: Node = r[0]
	var c: Node = r[1]
	var id: int = c.local_id()
	var left: Array = []
	h.peer_left.connect(func(p: int) -> void: left.append(p))
	c.shutdown()
	assert_true(not c.is_online())
	assert_true(_pump([h], func() -> bool: return not left.is_empty()), "host notices")
	assert_eq(left, [id])
	assert_eq(h.peers().size(), 0)
	_free(r)

func test_host_leaving_is_seen_by_client() -> void:
	var r := _connected_pair()
	var h: Node = r[0]
	var c: Node = r[1]
	var lost: Array = []
	c.server_lost.connect(func() -> void: lost.append(1))
	h.shutdown()
	assert_true(_pump([c], func() -> bool: return not lost.is_empty()), "client notices")
	assert_true(not c.is_online(), "client back offline")
	assert_eq(c.join("127.0.0.1", PORT + 1), "", "can try again straight away")
	_free(r)

func test_shutdown_twice_is_safe_and_port_is_freed() -> void:
	var a := _nm()
	a.host(PORT)
	a.shutdown()
	a.shutdown()
	assert_eq(a.host(PORT), "", "same port usable again")
	_free([a])
