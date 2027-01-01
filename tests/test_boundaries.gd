extends TestCase
## The dependency rules (tools/boundary_rules.gd): each kind of violation must be reported.

const BASE: Dictionary = {
	"core/grid.gd": "# layer: sim\nclass_name Grid\nextends RefCounted\n",
	"core/mesh_util.gd": "class_name MeshUtil\nextends RefCounted\n",
	"app/commands.gd": "# layer: sim\nclass_name Commands\nextends RefCounted\n",
	"app/simulation.gd": "# layer: sim\nclass_name Simulation\nextends RefCounted\n",
	"app/game_session.gd": "extends Node\n",
	"features/roads/road_view.gd": "class_name RoadView\nextends Node3D\n",
	"features/zoning/zone_view.gd": "class_name ZoneView\nextends Node3D\n",
}

## Problems when `path` holds `text`, in an otherwise correct project.
func _problems(path: String, text: String) -> Array:
	return _check({path: text})

func _check(changes: Dictionary) -> Array:
	var files := BASE.duplicate()
	files.merge(changes, true)
	return load("res://tools/boundary_rules.gd").new().check(files, {"GameSession": "app/game_session.gd"})

func _assert_reported(problems: Array, wanted: String) -> void:
	assert_eq(problems.size(), 1, str(problems))
	assert_true(not problems.is_empty() and str(problems[0]).contains(wanted), "%s mentions %s" % [problems, wanted])

func test_allowed_uses() -> void:
	assert_eq(_check({}), [])
	assert_eq(_problems("features/roads/a.gd", "extends Node\nvar g: Grid\nvar c := Commands.X\nvar s := GameSession\nvar z: ZoneView\n"), [])
	assert_eq(_problems("app/main.gd", "extends Node\nvar r: RoadView\n"), [])

func test_comments_strings_and_members_are_not_uses() -> void:
	assert_eq(_problems("core/a.gd", "extends Node\n# RoadView\nvar s := \"RoadView # \" # ZoneView\nvar t := s.RoadView\n"), [])

func test_core_uses_no_feature_or_app() -> void:
	_assert_reported(_problems("core/a.gd", "extends Node\nvar r: RoadView\n"), "core must not use features/roads/road_view.gd")
	_assert_reported(_problems("core/a.gd", "extends Node\nvar s := GameSession\n"), "core must not use app/game_session.gd")
	_assert_reported(_problems("core/a.tscn", "[ext_resource path=\"res://features/roads/road_view.gd\" id=\"1\"]"), "core must not use")

func test_features_use_only_two_things_from_app() -> void:
	_assert_reported(_problems("features/roads/a.gd", "extends Node\nvar s := Simulation.new()\n"), "only use GameSession and Commands")
	_assert_reported(_problems("features/roads/a.gd", "extends Node\nvar h := preload(\"res://app/hud.gd\")\n"), "not app/hud.gd")

func test_features_have_no_cycles() -> void:
	var direct := _check({"features/roads/a.gd": "extends Node\nvar z: ZoneView\n", "features/zoning/b.gd": "extends Node\nvar r: RoadView\n"})
	_assert_reported(direct, "features depend on each other")
	var through := _check({"features/roads/a.gd": "extends Node\nvar z: ZoneView\n",
		"features/zoning/b.gd": "extends Node\nvar p: Park\n",
		"features/parks/park.gd": "class_name Park\nextends Node\nvar r: RoadView\n"})
	_assert_reported(through, "features/parks/park.gd uses features/roads/road_view.gd")

func test_tests_may_use_app_but_not_close_a_cycle() -> void:
	assert_eq(_problems("features/roads/test_a.gd", "extends TestCase\nvar s := Simulation.new()\n"), [])
	assert_eq(_problems("core/test_a.gd", "extends TestCase\nvar r: RoadView\n"), [])
	var closing := _check({"features/roads/test_a.gd": "extends TestCase\nvar z: ZoneView\n", "features/zoning/b.gd": "extends Node\nvar r: RoadView\n"})
	_assert_reported(closing, "features depend on each other")

func test_paths_must_be_visible_to_the_check() -> void:
	_assert_reported(_problems("core/a.gd", "extends Node\nvar h := preload(\"uid://abc\")\n"), "use res:// paths")
	_assert_reported(_problems("core/a.gd", "extends Node\nvar h := load(\"../app/hud.gd\")\n"), "use res:// paths")
	_assert_reported(_problems("core/a.gd", "extends Node\nvar h := ResourceLoader.load(\"app/hud.gd\")\n"), "use res:// paths")
	_assert_reported(_problems("core/a.gd", "extends \"../app/hud.gd\"\n"), "use res:// paths")
	assert_eq(_problems("core/a.gd", "extends Node\nvar m := load(\"res://core/mesh_util.gd\")\nvar n := get_node(\"../Sibling\")\n"), [])

func test_simulation_is_pure() -> void:
	var head := "# layer: sim\nextends RefCounted\n"
	assert_eq(_problems("features/roads/a.gd", head + "var g: Grid\nvar r := RandomNumberGenerator.new()\n"), [])
	_assert_reported(_problems("features/roads/a.gd", "# layer: sim\nextends Object\n"), "must extend RefCounted")
	_assert_reported(_problems("features/roads/a.gd", head + "var n: Node\n"), "engine class Node")
	_assert_reported(_problems("features/roads/a.gd", head + "var m := ArrayMesh.new()\n"), "engine class ArrayMesh")
	_assert_reported(_problems("features/roads/a.gd", head + "var p: ENetMultiplayerPeer\n"), "engine class ENetMultiplayerPeer")
	_assert_reported(_problems("features/roads/a.gd", head + "var x := Input.is_key_pressed(1)\n"), "engine class Input")
	_assert_reported(_problems("features/roads/a.gd", head + "var s := GameSession\n"), "isn't marked")
	_assert_reported(_problems("features/roads/a.gd", head + "var m: MeshUtil\n"), "isn't marked")
	_assert_reported(_problems("features/roads/a.gd", head + "var f := randf()\n"), "must not use randf")
	_assert_reported(_problems("features/roads/a.gd", head + "var t := Time.get_ticks_msec()\n"), "engine class Time")
	_assert_reported(_problems("features/roads/a.gd", head + "func f(a: Array) -> void:\n\ta.shuffle()\n"), "array method shuffle")
	_assert_reported(_problems("features/roads/a.gd", head + "func f(a: Array) -> int:\n\treturn a.pick_random()\n"), "array method pick_random")
	assert_eq(_problems("features/roads/a.gd", head + "func f(rng, a: Array) -> void:\n\trng.shuffle(a)\n"), [])

func test_simulation_and_commands_must_be_marked() -> void:
	_assert_reported(_problems("app/commands.gd", "class_name Commands\nextends RefCounted\n"), "Commands must be marked")
