extends TestCase

func test_chimneys_only_on_smoky_buildings() -> void:
	assert_eq(AmbientView.chimney_tops(Defs.BType.RES, 3).size(), 0)
	assert_eq(AmbientView.chimney_tops(Defs.BType.IND, 1).size(), 0)
	assert_eq(AmbientView.chimney_tops(Defs.BType.IND, 3).size(), 2)
	assert_eq(AmbientView.chimney_tops(Defs.BType.POWER_PLANT, 1).size(), 3)

func test_chimney_tops_are_at_the_top_of_the_mesh() -> void:
	for level in [2, 3]:
		var aabb: AABB = BuildingFactory.mesh_for(Defs.BType.IND, level, 0).get_aabb()
		var tallest: float = 0.0
		for top: Vector3 in AmbientView.chimney_tops(Defs.BType.IND, level):
			tallest = maxf(tallest, top.y)
		assert_true(absf(tallest - aabb.end.y) < 0.6, "level %d smoke at %f, mesh top %f" % [level, tallest, aabb.end.y])

func test_abandoned_factories_stop_smoking() -> void:
	var s := CityState.new()
	s.buildings[1] = {"id": 1, "type": Defs.BType.IND, "level": 3, "x": 1, "y": 1, "w": 1, "h": 1, "abandoned": 0, "seed": 0}
	assert_eq(AmbientView.smoke_sources(s).size(), 2)
	s.buildings[1]["abandoned"] = 1
	assert_eq(AmbientView.smoke_sources(s).size(), 0)
