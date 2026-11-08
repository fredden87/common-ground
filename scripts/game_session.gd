extends Node
## Autoload hub: owns the CityState, runs ticks, routes actions as commands, and tells
## the world/UI what changed. Local-only for now; Phase 4 routes submit() through the net.

signal city_changed                            ## a whole new city: rebuild everything
signal tiles_changed(rect: Rect2i)
signal stats_changed
signal buildings_edited                        ## a command may have added/removed buildings
signal ticked(delta: Dictionary)               ## buildings added/updated/removed etc.
signal command_applied(cmd: Dictionary)
signal command_rejected(reason: String, cmd: Dictionary)
signal milestone_reached(milestone_name: String)

var state: CityState = null
var profile := PlayerProfile.new()
var settings := GameSettings.new()
var lobby: Lobby = null
var net: Node = null             ## stays null in single-instance tests
var router: CommandRouter = null
var _accumulator: float = 0.0
var _speed_before_pause: int = 1

func _ready() -> void:
	profile = PlayerProfile.load_from()
	settings = GameSettings.load_from()
	connect_network(NetworkManager)

func connect_network(network: Node) -> void:
	net = network
	lobby = Lobby.new(net, self)
	router = CommandRouter.new(net, self)

func _is_client() -> bool:
	return net != null and net.is_online() and not net.is_host()

func has_city() -> bool:
	return state != null

func new_game(seed_value: int = Defs.DEFAULT_SEED, w: int = Defs.MAP_SIZE, h: int = Defs.MAP_SIZE) -> void:
	_install(CityState.create(seed_value, w, h))

## Returns "" on success, else a reason. Current city is untouched on failure.
func load_game(save_name: String, dir: String = SaveSystem.DEFAULT_DIR) -> String:
	var loaded := SaveSystem.load_city(save_name, dir)
	if loaded == null:
		return "Couldn't load \"%s\"" % save_name
	_install(loaded)
	return ""

func save_game(save_name: String, dir: String = SaveSystem.DEFAULT_DIR) -> String:
	if state == null:
		return "No city to save"
	return SaveSystem.save(state, save_name, dir)

## Replaces the city with one received from the host.
func install_city(city: CityState) -> void:
	_install(city)

func _install(new_state: CityState) -> void:
	state = new_state
	_accumulator = 0.0
	Utilities.recompute(state)
	Demand.update(state)
	Happiness.compute_layers(state)
	city_changed.emit()
	stats_changed.emit()

## Every player action goes through here. Returns "" if applied, else the reason.
func submit(cmd: Dictionary) -> String:
	if state == null:
		return "No city"
	var c := cmd.duplicate()
	if _is_client():
		router.request(c)  # the answer arrives as an applied command, or command_rejected
		return ""
	c["player_id"] = Defs.LOCAL_PLAYER_ID
	var err := Commands.validate(state, c)
	if err != "":
		command_rejected.emit(err, c)
		return err
	apply_and_announce(c)
	if net != null and net.is_host():
		router.broadcast(c)
	return ""

## Apply an already-accepted command and tell the world and UI.
func apply_and_announce(c: Dictionary) -> void:
	var changed := Commands.apply(state, c)
	if changed.has_area():
		tiles_changed.emit(changed)
		buildings_edited.emit()
	command_applied.emit(c)
	stats_changed.emit()

func toggle_pause() -> void:
	if state == null:
		return
	if state.speed == 0:
		submit({"type": Commands.SET_SPEED, "speed": _speed_before_pause})
	else:
		_speed_before_pause = state.speed
		submit({"type": Commands.SET_SPEED, "speed": 0})

func _process(delta: float) -> void:
	advance(delta)

## Advance game time by real seconds; returns how many ticks ran.
func advance(delta: float) -> int:
	if state == null or state.speed <= 0:
		_accumulator = 0.0
		return 0
	var interval: float = Defs.TICK_SECONDS / state.speed
	_accumulator += delta
	var ticks := 0
	while _accumulator >= interval and ticks < Defs.MAX_TICKS_PER_FRAME:
		_accumulator -= interval
		_run_tick()
		ticks += 1
	if _accumulator >= interval:
		_accumulator = 0.0  # too far behind: drop the backlog
	return ticks

func _run_tick() -> void:
	var delta := Simulation.tick(state)
	var dirty: Array = delta["dirty"]
	if dirty.size() == 4:
		tiles_changed.emit(Rect2i(dirty[0], dirty[1], dirty[2], dirty[3]))
	ticked.emit(delta)
	stats_changed.emit()
	for m in delta["milestones"]:
		milestone_reached.emit(m)
