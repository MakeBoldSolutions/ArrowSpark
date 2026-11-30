extends SceneTree
## Headless isolated-project check for PuzzleGenerator: deterministic for a
## profile and seed, solvable and in range when it reports success, the
## initial-playable cap enforced on the result, bounded work, and profiles
## with detectable contradictions rejected before any search. Profiles stay
## small so the gate stays fast. Run via tests/run_puzzle_regressions.py.

var failures: int = 0

func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

const SMALL := {
	"width": 7, "height": 6,
	"arrows": [5, 7],
	"density": [0.2, 0.9],
	"placement": {"layering": "center_out", "arrow_length": [2, 5]},
	"attempts": 40,
}

func _version(result: Dictionary) -> String:
	return "" if result["definition"] == null else PuzzleContentVersion.of(result["definition"])

func _check_determinism() -> void:
	var versions: Array[String] = []
	for i in range(3):
		versions.append(_version(PuzzleGenerator.generate(SMALL, 11)))
	check(not versions[0].is_empty() and versions[0] == versions[1] and versions[1] == versions[2],
		"the same profile and seed give the same board three times (%s)" % versions[0])
	check(_version(PuzzleGenerator.generate(SMALL, 12)) != versions[0], "a different seed gives a different board")
	var uniform := SMALL.duplicate(true)
	uniform["placement"]["layering"] = "uniform"
	check(_version(PuzzleGenerator.generate(uniform, 11)) == _version(PuzzleGenerator.generate(uniform, 11)),
		"uniform layering is deterministic too")

func _check_reachable_profile() -> void:
	var result := PuzzleGenerator.generate(SMALL, 11)
	var definition: PuzzleDefinition = result["definition"]
	check(result["ok"] and result["misses"].is_empty(), "a reachable profile reports success")
	check(definition != null and definition.is_valid(), "the generated board is valid")
	check(definition != null and PuzzleSolver.analyze(definition)["solvable"], "the generated board is solvable")
	var analysis := PuzzleAnalyzer.analyze(definition)
	var arrows: int = analysis["board"]["arrow_count"]
	var density: float = analysis["board"]["density"]
	check(arrows >= 5 and arrows <= 7 and density >= 0.2 and density <= 0.9,
		"the generated board is within its profiled ranges (%d arrows, density %.2f)" % [arrows, density])
	check(result["metrics"]["arrows"] == arrows, "reported metrics come from the analyzer")
	check(result["attempts_used"] >= 1 and result["attempts_used"] <= 40, "attempts stay within the budget")

## The cap is an acceptance rule, not a preference: across several seeds no
## result is reported ok with more playable arrows than the cap, and a result
## that exceeds it carries an initial_playable_cap miss.
func _check_playable_cap() -> void:
	var capped := {
		"width": 6, "height": 6,
		"arrows": [8, 10],
		"placement": {"initial_playable_cap": 2, "arrow_length": [2, 6]},
		"attempts": 30,
	}
	var ok_seen := false
	for level_seed in [1, 2, 3, 4, 5]:
		var result := PuzzleGenerator.generate(capped, level_seed)
		if result["definition"] == null:
			check(false, "seed %d: the capped profile builds a board" % level_seed)
			continue
		var playable: int = PuzzleAnalyzer.analyze(result["definition"])["legal_move_structure"]["initial_legal_count"]
		var cap_missed: bool = result["misses"].any(func(m): return m["metric"] == "initial_playable_cap")
		check(not (result["ok"] and playable > 2), "seed %d: never ok with %d playable arrows over a cap of 2" % [level_seed, playable])
		check(playable <= 2 or (not result["ok"] and cap_missed), "seed %d: exceeding the cap is reported as a miss" % level_seed)
		ok_seen = ok_seen or result["ok"]
	check(ok_seen, "the capped profile is reachable for at least one seed")

	var impossible := {
		"width": 4, "height": 4,
		"arrows": [12, 12],
		"placement": {"initial_playable_cap": 1, "arrow_length": [1, 1]},
		"attempts": 10,
	}
	var result := PuzzleGenerator.generate(impossible, 7)
	var cap_missed: bool = result["misses"].any(func(m): return m["metric"] == "initial_playable_cap")
	check(not result["ok"] and cap_missed, "an unreachable cap ends as a reported miss, even with no initial_playable range")

func _check_unreachable_profile() -> void:
	var result := PuzzleGenerator.generate({"width": 5, "height": 5, "arrows": [4, 6], "depth": [40, 50], "attempts": 10}, 3)
	check(not result["ok"], "an unreachable structural profile is not reported ok")
	check(result["profile_errors"].is_empty(), "an unreachable profile is not rejected up front")
	check(result["misses"].any(func(m): return m["metric"] == "depth" and m["min"] == 40 and m["max"] == 50),
		"the miss names the metric, its value and its range")

func _check_bounded_work() -> void:
	var started := Time.get_ticks_msec()
	var result := PuzzleGenerator.generate({"width": 6, "height": 6, "arrows": [9, 9], "placement": {"arrow_length": [4, 4]}, "attempts": 20}, 5)
	check(result["attempts_used"] <= 20, "a profile whose arrows rarely fit still stops within its budget")
	check(Time.get_ticks_msec() - started < 20000, "and returns promptly")

func _expect_rejected(profile: Dictionary, needle: String, description: String) -> void:
	var result := PuzzleGenerator.generate(profile, 1)
	var errors: Array = result["profile_errors"]
	check(not result["ok"] and result["attempts_used"] == 0 and result["definition"] == null, "%s: rejected before any search" % description)
	check(errors.any(func(e): return e.contains(needle)), "%s: the message names the problem (%s)" % [description, "; ".join(errors)])

func _check_rejections() -> void:
	_expect_rejected({"width": 6, "height": 6, "arrows": [5, 2]}, "arrows", "a minimum above its maximum")
	_expect_rejected({"width": 1, "height": 6}, "width", "a board dimension under 2")
	_expect_rejected({"width": 6, "height": 6, "density": [0.0, 0.5]}, "density", "a density outside (0, 1]")
	_expect_rejected({"width": 6, "height": 6, "placement": {"arrow_length": [0, 3]}}, "arrow_length", "an arrow length under 1")
	_expect_rejected({"width": 6, "height": 6, "placement": {"initial_playable_cap": 0}}, "initial_playable_cap", "a cap under 1")
	_expect_rejected({"width": 6, "height": 6, "attempts": 0}, "attempts", "an attempt budget of 0")
	_expect_rejected({"width": 6, "height": 6, "placement": {"layering": "spiral"}}, "layering", "an unknown layering")
	_expect_rejected({"width": 6, "height": 6, "depht": [1, 2]}, "depht", "an unknown profile key")
	_expect_rejected({"width": 3, "height": 3, "arrows": [10, 10], "placement": {"arrow_length": [1, 1]}}, "no board size",
		"no permitted board size can hold the minimum arrows")

func _check_feasible_sizes() -> void:
	var ranged := {"width": [2, 6], "height": [2, 6], "arrows": [10, 10], "placement": {"arrow_length": [2, 2]}, "attempts": 3}
	var all_feasible := true
	for level_seed in [1, 2, 3, 4, 5, 6]:
		var definition: PuzzleDefinition = PuzzleGenerator.generate(ranged, level_seed)["definition"]
		if definition == null or definition.width * definition.height < 20:
			all_feasible = false
	check(all_feasible, "a ranged board size only draws sizes able to hold 10 arrows of length 2")

## depth_bias (gen2) builds longer dependency chains, is deterministic, is
## validated, and leaves a profile that does not use it on the gen1 scheme.
func _check_depth_bias() -> void:
	var base := {"width": 14, "height": 12, "arrows": [30, 34], "attempts": 1,
		"placement": {"layering": "center_out", "arrow_length": [2, 5]}}
	var biased := base.duplicate(true)
	biased["placement"]["depth_bias"] = 0.8
	var plain_total := 0
	var biased_total := 0
	for level_seed in [1, 2, 3, 4, 5, 6]:
		var plain := PuzzleGenerator.generate(base, level_seed)
		var chained := PuzzleGenerator.generate(biased, level_seed)
		check(chained["definition"] != null, "seed %d: a depth-biased board is built" % level_seed)
		var analysis := PuzzleAnalyzer.analyze(chained["definition"])
		check(analysis["valid"] and analysis["solvable"], "seed %d: a depth-biased board is valid and solvable" % level_seed)
		plain_total += PuzzleAnalyzer.analyze(plain["definition"])["dependency_graph"]["depth"]
		biased_total += analysis["dependency_graph"]["depth"]
	check(biased_total > plain_total, "depth_bias raises dependency depth (total %d against %d without it)" % [biased_total, plain_total])
	var again := PuzzleGenerator.generate(biased, 3)
	var first := PuzzleGenerator.generate(biased, 3)
	check(PuzzleContentVersion.of(again["definition"]) == PuzzleContentVersion.of(first["definition"]),
		"the same depth-biased profile and seed give the same board")
	check(PuzzleGenerator.scheme_for(base) == "gen1", "a profile without depth_bias stays on the gen1 scheme")
	check(PuzzleGenerator.scheme_for(biased) == PuzzleGenerator.SCHEME_V2 and PuzzleGenerator.SCHEME_V2 == "gen2",
		"a profile with depth_bias is recorded as gen2")
	_expect_rejected({"width": 6, "height": 6, "placement": {"depth_bias": 1.5}}, "depth_bias", "a depth_bias above 1")
	_expect_rejected({"width": 6, "height": 6, "placement": {"depth_bias": "high"}}, "depth_bias", "a non-numeric depth_bias")

## Knot ranges: measured only when profiled, reported from the analyzer,
## steering which candidate is kept, and validated up front.
func _check_knot_ranges() -> void:
	check(not PuzzleGenerator.generate(SMALL, 11)["metrics"].has("knot_open_average"),
		"a profile without knot ranges does not measure the knot")
	var base := {"width": 10, "height": 9, "arrows": [18, 22], "attempts": 1,
		"placement": {"layering": "center_out", "arrow_length": [2, 5], "depth_bias": 0.9}}
	var wide := base.duplicate(true)
	wide["knot_open_average"] = [0.0, 1000.0]
	var measured := PuzzleGenerator.generate(wide, 4)
	var knot := PuzzleAnalyzer.measure_knot(measured["definition"])
	check(measured["ok"] and is_equal_approx(measured["metrics"]["knot_open_average"], knot["open_average"]),
		"a knot range is measured with PuzzleAnalyzer.measure_knot")
	# With every other range always met, the kept candidate can only score
	# better than the first one (the same board the unranged profile returns)
	# by being tighter.
	var open_arrows := base.duplicate(true)
	open_arrows["arrows"] = [1, 90]
	var first_try := PuzzleAnalyzer.measure_knot(PuzzleGenerator.generate(open_arrows, 4)["definition"])
	var tight := open_arrows.duplicate(true)
	tight["attempts"] = 12
	tight["knot_tight_share"] = [0.95, 1.0]
	var steered := PuzzleGenerator.generate(tight, 4)
	var kept := PuzzleAnalyzer.measure_knot(steered["definition"])
	check(kept["tight_share"] >= first_try["tight_share"],
		"a knot range keeps the tightest candidate it finds (%.2f against %.2f on the first try)" % [kept["tight_share"], first_try["tight_share"]])
	check(steered["ok"] or steered["misses"].any(func(m): return m["metric"] == "knot_tight_share"),
		"a knot range that is not reached is reported as a miss")
	check(PuzzleGenerator.scheme_for(tight) == PuzzleGenerator.scheme_for(base), "knot ranges do not change the scheme")
	_expect_rejected({"width": 6, "height": 6, "knot_tight_share": [0.5, 1.5]}, "knot_tight_share", "a tight share above 1")
	_expect_rejected({"width": 6, "height": 6, "knot_open_average": [-1.0, 3.0]}, "knot_open_average", "a negative open average")

## The knot method (gen3): every shape builds a valid, solvable board whose
## arrows stay inside the shape and within the length range, the same seed
## gives the same board, it is tighter than spread placement on the same
## board, it is recorded as gen3, and its options are validated.
func _check_knot_method() -> void:
	var size := Vector2i(16, 14)
	for shape in PuzzleGenerator.SHAPES:
		var mask := PuzzleGenerator.shape_mask(shape, size)
		if shape == "rectangle":
			check(mask.size() == size.x * size.y, "the rectangle shape covers the whole board")
		else:
			check(mask.size() > size.x * size.y / 5 and mask.size() < size.x * size.y,
				"the %s shape covers part of the board (%d of %d cells)" % [shape, mask.size(), size.x * size.y])
		var profile := {"width": size.x, "height": size.y, "attempts": 1,
			"placement": {"method": "knot", "shape": shape, "arrow_length": [2, 6]}}
		var definition: PuzzleDefinition = PuzzleGenerator.generate(profile, 21)["definition"]
		check(definition != null, "%s: a knot board is built" % shape)
		if definition == null:
			continue
		var analysis := PuzzleAnalyzer.analyze(definition)
		check(analysis["valid"] and analysis["solvable"], "%s: the knot board is valid and solvable" % shape)
		var inside := true
		var lengths_ok := true
		var cells := 0
		for head in definition.arrows.keys():
			var body: Array = [head]
			body.append_array(definition.tails[head])
			cells += body.size()
			lengths_ok = lengths_ok and body.size() >= 2 and body.size() <= 6
			for cell in body:
				inside = inside and mask.has(cell)
		check(inside, "%s: every arrow stays inside the shape" % shape)
		check(lengths_ok, "%s: every arrow is 2 to 6 cells long" % shape)
		check(float(cells) / mask.size() >= 0.7, "%s: the knot fills most of its shape (%d of %d cells)" % [shape, cells, mask.size()])
	var heart := {"width": 16, "height": 14, "attempts": 1, "placement": {"method": "knot", "shape": "heart"}}
	check(_version(PuzzleGenerator.generate(heart, 5)) == _version(PuzzleGenerator.generate(heart, 5)),
		"the same knot profile and seed give the same board")
	check(_version(PuzzleGenerator.generate(heart, 5)) != _version(PuzzleGenerator.generate(heart, 6)),
		"a different seed gives a different knot")
	var capped := heart.duplicate(true)
	capped["arrows"] = [1, 5]
	check(PuzzleGenerator.generate(capped, 5)["definition"].arrows.size() <= 5, "a knot stops at the arrow maximum")

	# On the same board, knots leave fewer arrows open per move than spread placement.
	var spread := {"width": 18, "height": 15, "arrows": [100, 135], "attempts": 1,
		"placement": {"layering": "center_out", "arrow_length": [2, 8], "depth_bias": 1.0}}
	var knot := {"width": 18, "height": 15, "attempts": 1,
		"placement": {"method": "knot", "shape": "rectangle", "arrow_length": [2, 8]}}
	var spread_open := 0.0
	var knot_open := 0.0
	for level_seed in [1, 2, 3]:
		spread_open += PuzzleAnalyzer.measure_knot(PuzzleGenerator.generate(spread, level_seed)["definition"])["open_average"]
		knot_open += PuzzleAnalyzer.measure_knot(PuzzleGenerator.generate(knot, level_seed)["definition"])["open_average"]
	check(knot_open < spread_open, "knots are tighter than spread placement (%.1f against %.1f open per move over three seeds)" % [knot_open / 3.0, spread_open / 3.0])

	check(PuzzleGenerator.scheme_for(knot) == "gen3" and PuzzleGenerator.GENERATOR_SCHEME == "gen3",
		"a knot profile is recorded as gen3")
	_expect_rejected({"width": 6, "height": 6, "placement": {"method": "weave"}}, "method", "an unknown method")
	_expect_rejected({"width": 6, "height": 6, "placement": {"method": "knot", "shape": "moon"}}, "shape", "an unknown shape")
	_expect_rejected({"width": 6, "height": 6, "placement": {"method": "knot", "depth_bias": 0.5}}, "depth_bias", "a spread option on a knot")
	_expect_rejected({"width": 6, "height": 6, "placement": {"shape": "heart"}}, "shape", "a knot option on spread placement")
	_expect_rejected({"width": 6, "height": 6, "placement": {"method": "knot", "arrow_length": [1, 4]}}, "arrow_length", "one-cell knot arrows")
	_expect_rejected({"width": 6, "height": 6, "placement": {"method": "knot", "greedy": 0}}, "greedy", "a greedy sample of 0")
	_expect_rejected({"width": 6, "height": 6, "placement": {"method": "knot", "jitter": -1}}, "jitter", "a negative jitter")
	_expect_rejected({"width": 6, "height": 6, "arrows": [20, 30], "placement": {"method": "knot", "shape": "star"}}, "no board size",
		"a shape too small for the minimum arrows")

func _initialize() -> void:
	_check_knot_method()
	_check_knot_ranges()
	_check_determinism()
	_check_depth_bias()
	_check_reachable_profile()
	_check_playable_cap()
	_check_unreachable_profile()
	_check_bounded_work()
	_check_rejections()
	_check_feasible_sizes()
	print("PUZZLE_GENERATOR_FAILURES=", failures)
	quit(1 if failures else 0)
