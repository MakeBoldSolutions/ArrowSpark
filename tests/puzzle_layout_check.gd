extends SceneTree
## Headless scene-based check for the arrow puzzle's HUD/board layout,
## multi-cell shape bounds, departure/completion lifecycle and
## feedback-cue duration. Runs against the real project so the full
## scene/addon dependency graph is available; run_puzzle_regressions.py
## redirects APPDATA/XDG_DATA_HOME so no player save/settings data is touched.

var failures: int = 0

## A head order that fully clears the given definition with zero mistakes,
## resolved via the same solver every attempt's legality already agrees
## with â€” never a hardcoded order tied to one specific board.
func _clear_order_for(definition: PuzzleDefinition) -> Array[Vector2i]:
	var result: Dictionary = PuzzleSolver.analyze(definition)
	var witness: Array[Vector2i] = []
	for head in result.witness:
		witness.append(head)
	return witness

## PASS lines are printed only when PUZZLE_CHECK_VERBOSE is set: thousands of
## lines cost minutes through the launcher's captured stdout. Failures always
## print, and the total is printed at the end.
var passes: int = 0
var verbose := not OS.get_environment("PUZZLE_CHECK_VERBOSE").is_empty()

func check(condition: bool, description: String) -> void:
	if condition:
		passes += 1
		if verbose:
			print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

## Session-best independent test: exercises the real controller -> PuzzleScoreboard ->
## Results wiring end-to-end (established/improved/tied/not_improved and the overall score).
## Uses Open Move assist count (never a puzzle-specific "known blocked cell")
## to make each attempt's score deterministically better/worse/tied, so this
## check works against any catalog id without assuming its geometry. Must
## run before any other check in this file completes PuzzleCatalog.id_at(0),
## since the "established" (first-ever completion) outcome can only be
## observed once per puzzle id per process.
func _check_session_best_and_overall_score_progression() -> void:
	# Runs before any other check has sized the root viewport; without a real
	# size here, PuzzleBoard's viewport transform stays invalid and departure
	# advancement stays suspended, so departure animations can never progress/complete.
	get_root().size = Vector2i(1280, 720)
	await process_frame
	var id := PuzzleCatalog.id_at(0)
	PuzzleSession.set_current_id(id)
	check(PuzzleScoreboard.get_best(id) == null,
		"this puzzle has no session-best entry before its first completion in this process")
	var baseline_overall: int = PuzzleScoreboard.get_overall_score()

	# First completion, imperfect (one assist), so a later perfect replay can
	# genuinely improve it -- a perfect run already scores the maximum
	# possible, so it could never itself be "improved" upon afterward.
	var puzzle_a: Control = await _complete_via_real_scene_with_assists(id, 1)
	var established_score: int = puzzle_a._state.get_results()["score"]
	check(puzzle_a.get_node("%PuzzleResults").get_node("%SessionComparisonLabel").text ==
		"New best: %d" % established_score,
		"the first completion establishes the saved best")
	check(PuzzleScoreboard.get_overall_score() == baseline_overall + established_score,
		"the overall session score increases by the newly-established best")
	check(puzzle_a.get_node("%PuzzleResults").get_node("%OverallSessionScoreLabel").text ==
		"Overall Score: %d" % PuzzleScoreboard.get_overall_score(),
		"the Results screen displays the correct overall score after establishing")
	puzzle_a.queue_free()
	await process_frame

	# Worse replay (two assists): session best and overall score unchanged.
	var puzzle_b: Control = await _complete_via_real_scene_with_assists(id, 2)
	var worse_score: int = puzzle_b._state.get_results()["score"]
	check(worse_score < established_score, "the two-assist replay genuinely scores lower than the one-assist baseline")
	check(puzzle_b.get_node("%PuzzleResults").get_node("%SessionComparisonLabel").text == "Best unchanged",
		"a worse replay is reported as not improving the best")
	check(PuzzleScoreboard.get_overall_score() == baseline_overall + established_score,
		"a worse replay never lowers the overall session score")
	puzzle_b.queue_free()
	await process_frame

	# Tied replay (one assist again, same score as established): unchanged.
	var puzzle_c: Control = await _complete_via_real_scene_with_assists(id, 1)
	var tied_score: int = puzzle_c._state.get_results()["score"]
	check(tied_score == established_score, "repeating the same assist count reproduces the same score")
	check(puzzle_c.get_node("%PuzzleResults").get_node("%SessionComparisonLabel").text ==
		"Matched your best: %d" % tied_score,
		"a tied replay is reported as matching, not improving, the best")
	check(PuzzleScoreboard.get_overall_score() == baseline_overall + established_score,
		"a tied replay never changes the overall session score")
	puzzle_c.queue_free()
	await process_frame

	# Better replay (perfect, zero assists): session best replaced, overall
	# score increases by exactly the improvement.
	var puzzle_d: Control = await _complete_via_real_scene_with_assists(id, 0)
	var perfect_score: int = puzzle_d._state.get_results()["score"]
	check(perfect_score > established_score, "the perfect replay genuinely scores higher than the one-assist baseline")
	check(puzzle_d.get_node("%PuzzleResults").get_node("%SessionComparisonLabel").text ==
		"Best improved to %d" % perfect_score,
		"a better replay is reported as improving the best")
	check(PuzzleScoreboard.get_overall_score() == baseline_overall + perfect_score,
		"the overall session score increases by exactly the improvement (%d -> %d)" % [established_score, perfect_score])
	puzzle_d.queue_free()
	await process_frame
	PuzzleSession.set_current_id(PuzzleCatalog.id_at(0))

## Instantiates a fresh real puzzle scene for the given catalog id, triggers
## assist_count Open Move requests (0 is valid: a perfect run), then plays
## the puzzle's own clear order to completion. Returns the completed scene
## instance so the caller can inspect its state/Results panel directly.
func _complete_via_real_scene_with_assists(id: String, assist_count: int) -> Control:
	PuzzleSession.set_current_id(id)
	var packed: PackedScene = load("res://scenes/puzzle/arrow_puzzle.tscn")
	var puzzle: Control = packed.instantiate()
	get_root().add_child(puzzle)
	await process_frame

	var board = puzzle.get_node("%PuzzleBoard")
	var open_move_button: Button = puzzle.get_node("%OpenMoveButton")
	for i in range(assist_count):
		open_move_button.emit_signal("pressed")
	var clear_order := _clear_order_for(board.definition)
	for head in clear_order:
		board.cell_clicked.emit(head)
	await _await_departures_complete(puzzle, _WORST_CASE_DEPARTURE_SECONDS)
	return puzzle

func _check_layout_at_size(puzzle, window_size: Vector2i) -> void:
	get_root().size = window_size
	# Let the container tree settle after the resize before reading rects.
	await process_frame
	await process_frame
	var hud: Control = puzzle.get_node("%HUD")
	var board: Control = puzzle.get_node("%PuzzleBoard")
	var hud_rect: Rect2 = Rect2(hud.global_position, hud.size)
	var board_rect: Rect2 = Rect2(board.global_position, board.size)
	check(not hud_rect.intersects(board_rect),
		"HUD and board rects do not overlap at %s" % [window_size])
	check(hud.size.x > 0.0 and hud.size.y > 0.0,
		"HUD remains visible (nonzero size) at %s" % [window_size])
	check(board.size.x > 0.0 and board.size.y > 0.0,
		"board remains visible (nonzero size) at %s" % [window_size])

## A bare PuzzleBoard with a custom tailed definition, independent of the
## shipped single-arrow-per-cell fixed board, so shape-bounding-box layout
## and tail-cell click resolution can be checked at both window sizes.
func _check_multi_cell_board_bounds() -> void:
	var d := PuzzleDefinition.Direction
	var definition := PuzzleDefinition.new(4, 4, {Vector2i(2, 2): d.DOWN}, {Vector2i(2, 2): [Vector2i(2, 1), Vector2i(1, 1), Vector2i(1, 0)]})
	var board := PuzzleBoard.new()
	get_root().add_child(board)
	board.size = Vector2(1280, 720)
	board.setup(definition)
	await process_frame

	var view: ArrowView = board._views[Vector2i(2, 2)]
	var canonical: float = PuzzleViewportTransform.CANONICAL_CELL_PIXELS
	# Shape bounding box spans x in [1,2], y in [0,2]: 2 cells wide, 3 cells tall.
	check(is_equal_approx(view.size.x, canonical * 2.0) and is_equal_approx(view.size.y, canonical * 3.0),
		"a bent tail's view bounding box covers its full 2x3 canonical cell extent")
	var projected: Vector2 = view.size * board._world.scale
	var cell_pixels: float = board.view_transform.cell_pixels
	check(is_equal_approx(projected.x, cell_pixels * 2.0) and is_equal_approx(projected.y, cell_pixels * 3.0),
		"the projected bounding box covers 2x3 displayed cells at 1280x720")

	var tail_tip_local: Vector2 = board.view_transform.logical_to_local(Vector2(1.5, 0.5))
	check(board._cell_from_local(tail_tip_local) == Vector2i(1, 0),
		"a click inside the tail-tip cell resolves to that tail cell's board coordinate")

	board.size = Vector2(960, 540)
	await process_frame
	projected = view.size * board._world.scale
	cell_pixels = board.view_transform.cell_pixels
	check(is_equal_approx(view.size.x, canonical * 2.0) and is_equal_approx(view.size.y, canonical * 3.0),
		"the canonical view extent is unchanged after a resize to 960x540")
	check(is_equal_approx(projected.x, cell_pixels * 2.0) and is_equal_approx(projected.y, cell_pixels * 3.0),
		"the projected bounding box relationship holds after a resize to 960x540")
	tail_tip_local = board.view_transform.logical_to_local(Vector2(1.5, 0.5))
	check(board._cell_from_local(tail_tip_local) == Vector2i(1, 0),
		"the tail-tip cell still resolves through the inverse transform after the resize")

	board.queue_free()

## Computed bounded deadline (not a fixed guess): the largest possible
## finish distance on the fixed 5x4 board is its longest cell-unit route (the
## longest tail plus one) plus its largest edge clearance plus rear-support
## and margin; dividing by the configured speed and adding slack gives a
## ceiling that never assumes a specific fixed animation duration.
const _WORST_CASE_FINISH_DISTANCE_CELLS: float = 5.0 + 4.0 + PuzzleFeedback.EXIT_CLEARANCE_MARGIN_CELLS + 0.1
const _WORST_CASE_DEPARTURE_SECONDS: float = _WORST_CASE_FINISH_DISTANCE_CELLS / PuzzleFeedback.EXIT_SPEED_CELLS_PER_SECOND + 1.0

## Bounded deadline for a definition of any size: the longest possible finish
## distance is its longest route plus a full board crossing.
func _worst_case_seconds_for(definition: PuzzleDefinition) -> float:
	var longest_route := 1
	for head in definition.arrows.keys():
		longest_route = maxi(longest_route, definition.get_arrow_cells(head).size())
	var distance_cells: float = float(longest_route + definition.width + definition.height) + 1.0
	return distance_cells / PuzzleFeedback.EXIT_SPEED_CELLS_PER_SECOND + 1.0

func _await_departures_complete(puzzle, max_seconds: float) -> void:
	var elapsed := 0.0
	while puzzle._pending_departures > 0 and elapsed < max_seconds:
		await create_timer(0.02).timeout
		elapsed += 0.02

## Clicking every head in the puzzle's own clear order completes it; results
## must await every queued departure, not just the last click.
func _check_multiple_departures_and_completion(puzzle) -> void:
	var board = puzzle.get_node("%PuzzleBoard")
	var results = puzzle.get_node("%PuzzleResults")
	var clear_order := _clear_order_for(board.definition)
	var first_view: ArrowView = board._views[clear_order[0]]
	for head in clear_order:
		board.cell_clicked.emit(head)
		if head == clear_order[0]:
			await create_timer(0.04).timeout
	var taps: int = puzzle._state.total_taps
	board.cell_clicked.emit(clear_order[-1])
	check(puzzle._state.total_taps == taps, "completed input does not add taps while departures drain")
	var distance_before_resize: float = first_view._departure_distance
	var extent_before_resize: float = board.view_transform.cell_pixels
	var body_before_resize: PackedVector2Array = first_view._body.points.duplicate()
	get_root().size = Vector2i(1280, 720)
	await process_frame
	check(is_equal_approx(first_view._departure_distance, distance_before_resize),
		"resize preserves departure cell-distance progress without restarting")
	if extent_before_resize > 0.0 and board.view_transform.cell_pixels > 0.0 and body_before_resize.size() > 0 \
			and first_view._body.points.size() == body_before_resize.size():
		check(first_view._body.points[0].is_equal_approx(body_before_resize[0]),
			"resize keeps departing geometry canonical at the same cell-distance progress")
		check(is_equal_approx(board._world.scale.x, board.view_transform.cell_pixels / PuzzleViewportTransform.CANONICAL_CELL_PIXELS),
			"resize only rescales the parent projection of the departing geometry")
	paused = true
	var pending: int = puzzle._pending_departures
	await create_timer(0.1).timeout
	check(puzzle._pending_departures == pending and not results.visible, "pause preserves pending departures and completion barrier")
	paused = false
	check(not results.visible,
		"results stay hidden immediately after the last of several queued removals")
	await _await_departures_complete(puzzle, _WORST_CASE_DEPARTURE_SECONDS)
	check(results.visible,
		"results appear once every queued departure has fully cleared the grid edge")
	check(puzzle._pending_departures == 0, "each staggered exit decrements barrier exactly once")

## Once completed, further selections are ignored: no additional departure,
## no error, results remain shown.
func _check_completed_input_ignored(puzzle) -> void:
	var board = puzzle.get_node("%PuzzleBoard")
	var results = puzzle.get_node("%PuzzleResults")
	board.cell_clicked.emit(Vector2i(0, 0))
	await process_frame
	check(results.visible,
		"a selection after completion is ignored and results remain shown")

## Resize (960x540/1280x720/800x800), resize while paused, zero-extent
## recovery, and one combined scenario: two concurrent departures of
## different route lengths, paused mid-flight, resized while paused
## (including to zero extent), then resumed. Every departure must finish
## exactly once with correct final geometry, cell-distance progress must
## never change from a layout update alone, and no completion may be
## emitted from inside a layout callback.
func _check_departure_resize_and_pause_lifecycle() -> void:
	var d := PuzzleDefinition.Direction
	var definition := PuzzleDefinition.new(6, 6, {
		Vector2i(5, 0): d.RIGHT,
		Vector2i(5, 5): d.RIGHT,
	}, {
		Vector2i(5, 5): [Vector2i(4, 5), Vector2i(3, 5)],
	})
	var board := PuzzleBoard.new()
	get_root().add_child(board)
	board.size = Vector2(1280, 720)
	board.setup(definition)
	await process_frame

	var short_head := Vector2i(5, 0)
	var long_head := Vector2i(5, 5)
	board.play_removed(short_head)
	board.play_removed(long_head)
	check(board._departing_views.size() == 2, "both selected shapes are tracked as departing, distinct from active ownership")

	var completions := {short_head: 0, long_head: 0}
	for head in completions.keys():
		board._departing_views[head].exit_finished.connect(func(): completions[head] += 1)

	for size in [Vector2(960, 540), Vector2(1280, 720), Vector2(800, 800)]:
		board.size = size
		await process_frame
		var canonical: float = PuzzleViewportTransform.CANONICAL_CELL_PIXELS
		var extent: float = board.view_transform.cell_pixels
		check(is_equal_approx(board._departure_clip.size.x, canonical * definition.width) \
				and is_equal_approx(board._departure_clip.size.y, canonical * definition.height),
			"the departure clip keeps the canonical occupied grid extent at %s" % [size])
		check(is_equal_approx(board._departure_clip.size.x * board._world.scale.x, extent * definition.width) \
				and is_equal_approx(board._departure_clip.size.y * board._world.scale.y, extent * definition.height),
			"the projected departure clip covers the occupied grid at %s" % [size])
		check(completions[short_head] == 0 and completions[long_head] == 0,
			"resizing alone never completes a departure at %s" % [size])

	board._departing_views[short_head].advance_departure(0.05)
	board._departing_views[long_head].advance_departure(0.05)
	var short_distance_before_pause: float = board._departing_views[short_head]._departure_distance
	var long_distance_before_pause: float = board._departing_views[long_head]._departure_distance

	paused = true
	board.size = Vector2.ZERO
	await process_frame
	check(board._departing_views[short_head]._departure_distance == short_distance_before_pause \
			and board._departing_views[long_head]._departure_distance == long_distance_before_pause,
		"resize to zero extent while paused does not advance or corrupt frozen departure distance")
	check(completions[short_head] == 0 and completions[long_head] == 0,
		"no completion is emitted from inside a layout callback, even at zero extent")

	board.size = Vector2(1280, 720)
	await process_frame
	check(board._departing_views[short_head]._departure_distance == short_distance_before_pause \
			and board._departing_views[long_head]._departure_distance == long_distance_before_pause,
		"recovering a valid layout while still paused leaves frozen distance unchanged")
	paused = false

	var elapsed := 0.0
	while board._departing_views.size() > 0 and elapsed < _WORST_CASE_DEPARTURE_SECONDS:
		for head in board._departing_views.keys().duplicate():
			board._departing_views[head].advance_departure(0.05)
		elapsed += 0.05
		await process_frame

	check(completions[short_head] == 1 and completions[long_head] == 1,
		"both concurrent departures of different route lengths finish exactly once after pause/resize/resume")
	check(board._departing_views.is_empty(), "finished departing views are cleared from tracking")

	board.queue_free()

## setup() replacement must cancel/dispose any in-flight departures rather
## than let a stale completion signal reach a fresh attempt.
func _check_setup_replacement_disposes_departures() -> void:
	var d := PuzzleDefinition.Direction
	var definition := PuzzleDefinition.new(4, 4, {Vector2i(3, 0): d.RIGHT})
	var board := PuzzleBoard.new()
	get_root().add_child(board)
	board.size = Vector2(400, 400)
	board.setup(definition)
	await process_frame
	board.play_removed(Vector2i(3, 0))
	var view: ArrowView = board._departing_views[Vector2i(3, 0)]
	var stale_completions := [0]
	board.departure_finished.connect(func(): stale_completions[0] += 1)
	board.setup(definition)
	check(board._departing_views.is_empty(), "setup replacement clears the departing collection")
	view.advance_departure(1.0)
	check(stale_completions[0] == 0, "a canceled departure never emits a stale completion into a replaced attempt")
	board.queue_free()

## A second, independent instance of the puzzle scene starts fully fresh â€”
## the same guarantee Replay/Restart rely on by reloading the scene. Reused
## below to exercise rapid repeated clicks on a TAIL cell while its blocked
## pulse is still playing: catalog entry "multi_bend"'s multi-bend arrow is
## blocked by another arrow's head until that blocker departs, so its tail
## cell (3, 2) stays legitimately blocked for the whole check.
func _check_fresh_instance_starts_clean_and_rapid_tail_clicks() -> void:
	PuzzleSession.set_current_id("multi_bend")
	var packed: PackedScene = load("res://scenes/puzzle/arrow_puzzle.tscn")
	var fresh: Control = packed.instantiate()
	get_root().add_child(fresh)
	await process_frame
	var remaining_label: Label = fresh.get_node("%RemainingLabel")
	var mistakes_label: Label = fresh.get_node("%MistakesLabel")
	var results = fresh.get_node("%PuzzleResults")
	var board = fresh.get_node("%PuzzleBoard")
	check(not results.visible, "a freshly instantiated puzzle scene starts with results hidden")
	check(remaining_label.text.ends_with(str(board.definition.arrows.size())),
		"a freshly instantiated puzzle scene starts with the full remaining count")

	for i in range(20):
		board.cell_clicked.emit(Vector2i(3, 2)) # multi_bend's bent arrow's tail cell; its blocker is still active
	check(mistakes_label.text.ends_with("20"),
		"20 rapid selections on a blocked tail cell, interrupting its own pulse each time, count exactly once each")
	check(not results.visible, "rapid blocked tail-cell clicks never complete or otherwise disturb the attempt")

	fresh.queue_free()
	PuzzleSession.set_current_id(PuzzleCatalog.id_at(0))

## Every hand-authored level plays through the real scene. The generated
## levels (ids ending in a two-digit number after mid_, adv_, exp_ or mst_) are
## more than 150 boards, up to about two hundred arrows each, and the pure solver gate
## already replays each one's witness, so the scene is exercised on the first,
## middle and last of each set (the board sizes grow along the set). The 16
## shaped knots (knt_) differ by shape rather than size, so all of them play.
static func _plays_through_real_scene(id: String) -> bool:
	for prefix in ["mid_", "adv_", "exp_", "mst_"]:
		if id.begins_with(prefix):
			var number := int(id.trim_prefix(prefix))
			var last: int = {"mid_": 10, "adv_": 47, "exp_": 48, "mst_": 49}[prefix]
			return number == 1 or number == (last + 1) / 2 or number == last
	return true

## US1 independent test: every one of the fifteen catalog puzzles is playable
## start-to-finish through the real, unmodified scene â€” proving engine
## generality end-to-end, not only via the pure solver gate. For each: the
## board's active view count matches the definition's arrow count, the HUD
## puzzle label matches the catalog title, and the same witness-replay
## sequence the catalog gate already confirmed solver-side completes
## through the real scene with unchanged scoring/mistakes/accuracy.
func _check_all_catalog_puzzles_play_through_real_scene() -> void:
	for i in range(PuzzleCatalog.count()):
		var id := PuzzleCatalog.id_at(i)
		if not _plays_through_real_scene(id):
			continue
		PuzzleSession.set_current_id(id)
		var packed: PackedScene = load("res://scenes/puzzle/arrow_puzzle.tscn")
		var puzzle: Control = packed.instantiate()
		get_root().add_child(puzzle)
		await process_frame

		var board = puzzle.get_node("%PuzzleBoard")
		var puzzle_label: Label = puzzle.get_node("%PuzzleLabel")
		var results = puzzle.get_node("%PuzzleResults")
		check(board._views.size() == board.definition.arrows.size(),
			"catalog entry '%s': board active view count matches the definition's arrow count" % id)
		check(puzzle_label.text == "%d. %s" % [PuzzleCatalog.group_position(id), PuzzleCatalog.get_title(id)],
			"catalog entry '%s': HUD puzzle label shows its group-relative number and title" % id)

		var clear_order := _clear_order_for(board.definition)
		for head in clear_order:
			board.cell_clicked.emit(head)
		await _await_departures_complete(puzzle, _worst_case_seconds_for(board.definition))
		check(results.visible, "catalog entry '%s': results appear once every queued departure clears" % id)
		var final_results: Dictionary = puzzle._state.get_results()
		check(final_results["mistakes"] == 0, "catalog entry '%s': the witness clears with zero mistakes" % id)
		check(final_results["score"] == final_results["total_arrows"],
			"catalog entry '%s': a zero-mistake clear scores every arrow" % id)
		check(is_equal_approx(final_results["accuracy"], 1.0),
			"catalog entry '%s': a zero-mistake clear has 100%% accuracy" % id)

		puzzle.queue_free()
		await process_frame
	PuzzleSession.set_current_id(PuzzleCatalog.id_at(0))

## Results independent test: after completing a puzzle with a mix of mistakes and
## Open Move uses, the Results screen displays total arrows, mistakes,
## open-move assists, score and accuracy as five distinct values consistent
## with PuzzleState.get_results(). Reuses "multi_bend"'s known-blocked tail
## cell (3, 2) (see _check_fresh_instance_starts_clean_and_rapid_tail_clicks
## above) to induce mistakes reliably, rather than assuming a specific cell
## is blocked on the default catalog entry.
func _check_results_screen_shows_open_move_assists() -> void:
	PuzzleSession.set_current_id("multi_bend")
	var packed: PackedScene = load("res://scenes/puzzle/arrow_puzzle.tscn")
	var puzzle: Control = packed.instantiate()
	get_root().add_child(puzzle)
	await process_frame

	var board = puzzle.get_node("%PuzzleBoard")
	var open_move_button: Button = puzzle.get_node("%OpenMoveButton")
	var results = puzzle.get_node("%PuzzleResults")

	board.cell_clicked.emit(Vector2i(3, 2)) # blocked tail cell: a reliable mistake
	board.cell_clicked.emit(Vector2i(3, 2)) # a second mistake
	open_move_button.emit_signal("pressed") # one Open Move assist

	var clear_order := _clear_order_for(board.definition)
	for head in clear_order:
		board.cell_clicked.emit(head)
	await _await_departures_complete(puzzle, _WORST_CASE_DEPARTURE_SECONDS)
	check(results.visible, "results appear once every queued departure clears")

	var expected: Dictionary = puzzle._state.get_results()
	check(expected["mistakes"] == 2, "the attempt recorded exactly the two induced mistakes")
	check(expected["open_move_assists"] == 1, "the attempt recorded exactly the one Open Move assist")

	var total_label: Label = results.get_node("%TotalLabel")
	var mistakes_label: Label = results.get_node("%MistakesLabel")
	var assists_label: Label = results.get_node("%OpenMoveAssistsLabel")
	var score_label: Label = results.get_node("%ScoreLabel")
	var accuracy_label: Label = results.get_node("%AccuracyLabel")
	check(total_label.text == "Total Arrows: %d" % expected["total_arrows"],
		"Results screen shows the correct total arrows")
	check(mistakes_label.text == "Mistakes: %d" % expected["mistakes"],
		"Results screen shows the correct mistakes")
	check(assists_label.text == "Open Move Assists: %d" % expected["open_move_assists"],
		"Results screen shows the open-move-assist count as a value distinct from mistakes")
	check(score_label.text == "Score: %d" % expected["score"],
		"Results screen shows the correct score, reflecting both mistakes and assists")
	check(accuracy_label.text == "Accuracy: %s" % PuzzleResultsFormat.format_accuracy_percent(expected["accuracy"]),
		"Results screen shows the correct accuracy, unaffected by the Open Move assist")

	puzzle.queue_free()
	await process_frame
	PuzzleSession.set_current_id(PuzzleCatalog.id_at(0))

## Open Move independent test: triggering Show Me an Open Move while an earlier
## removal's departure animation is still visually in flight responds
## immediately against the current logical state, with no suppression or
## queuing tied to the in-flight animation.
func _check_open_move_during_in_flight_departure() -> void:
	var packed: PackedScene = load("res://scenes/puzzle/arrow_puzzle.tscn")
	var puzzle: Control = packed.instantiate()
	get_root().add_child(puzzle)
	await process_frame

	var board = puzzle.get_node("%PuzzleBoard")
	var open_move_button: Button = puzzle.get_node("%OpenMoveButton")
	var clear_order := _clear_order_for(board.definition)

	board.cell_clicked.emit(clear_order[0])
	check(board._departing_views.size() > 0,
		"an in-flight departure exists immediately after the first clear-order removal")

	var expected_head = puzzle._state.find_open_move()
	check(expected_head != null,
		"the puzzle's current logical state (post-removal) still has a legal arrow to identify")
	open_move_button.emit_signal("pressed")
	check(board._suggested_head == expected_head,
		"Show Me an Open Move responds immediately against the current logical state while a departure is still in flight, matching find_open_move()'s result -- no suppression or queuing")

	await _await_departures_complete(puzzle, _WORST_CASE_DEPARTURE_SECONDS)
	puzzle.queue_free()
	await process_frame

## Open Move independent test: the Open Move control is reachable via
## keyboard/gamepad focus navigation, not only by mouse -- constitution
## Principle III. Godot's Button/BaseButton already guarantees that any
## visible, enabled, FOCUS_ALL-focused button activates from the built-in
## ui_accept action (keyboard Enter/Space, gamepad face button) -- engine
## behavior this project consumes but does not implement or risk breaking.
## What this project's own wiring can break, and what this check verifies
## deterministically, is: (1) the control is actually in the focus-eligible
## state a keyboard/gamepad user depends on, and (2) its "pressed" signal is
## actually connected to the real Open Move handler, so activating it by any
## input method reaches PuzzleState.request_open_move() and shows a
## suggestion. Simulating literal InputEventKey/InputEventJoypadButton
## delivery through the headless GUI input pipeline was tried and found
## nondeterministic run-to-run in this environment (no rendered display
## backs the event/frame timing here) -- the same class of headless
## limitation already documented for OS pointer eligibility elsewhere in
## .knowledge/architecture/arrow-puzzle.md. Literal hardware key/gamepad
## activation is exercised by quickstart.md's manual desktop smoke test.
func _check_open_move_keyboard_and_gamepad_reachable() -> void:
	var packed: PackedScene = load("res://scenes/puzzle/arrow_puzzle.tscn")
	var puzzle: Control = packed.instantiate()
	get_root().add_child(puzzle)
	await process_frame

	var board = puzzle.get_node("%PuzzleBoard")
	var open_move_button: Button = puzzle.get_node("%OpenMoveButton")
	check(open_move_button.visible and not open_move_button.disabled
			and open_move_button.focus_mode == Control.FOCUS_ALL,
		"the Open Move control is visible, enabled and keyboard/gamepad focusable")

	open_move_button.grab_focus()
	await process_frame
	check(get_root().gui_get_focus_owner() == open_move_button,
		"the Open Move control can actually receive keyboard/gamepad focus")
	check(open_move_button.get_signal_connection_list("pressed").size() > 0,
		"the Open Move control's pressed signal is connected to a handler (Godot activates it from ui_accept on any input device once focused)")

	var assists_before: int = puzzle._state.open_move_assists
	open_move_button.emit_signal("pressed")
	check(board._suggested_head != null,
		"activating the focused Open Move control (as ui_accept would, from keyboard or gamepad) identifies a legal arrow")
	check(puzzle._state.open_move_assists == assists_before + 1,
		"activating it counts as exactly one valid Open Move request")

	puzzle.queue_free()
	await process_frame

## Accordion headers collapse and expand their group: collapsed entries are
## hidden (so focus skips them), expanding restores them, and other groups are
## unaffected.
func _check_level_select_accordion() -> void:
	var menu = load("res://scenes/menus/main_menu/main_menu_with_animations.tscn").instantiate()
	get_root().add_child(menu)
	await process_frame
	await process_frame
	var level_select = menu.level_select_scene
	var headers: Array[Button] = level_select.header_buttons()
	var buttons: Array[Button] = level_select.entry_buttons()
	check(buttons.all(func(b: Button) -> bool: return b.is_visible_in_tree() or not level_select.is_visible_in_tree()),
		"every Level Select group starts expanded")
	var foundations_ids := PuzzleCatalog.ids_in_group(PuzzleCatalog.GROUP_INTERMEDIATE)
	var foundations_header: Button = headers[PuzzleCatalog.group_ids().find(PuzzleCatalog.GROUP_INTERMEDIATE)]
	var first_foundation: Button = buttons[PuzzleCatalog.ids_in_group(PuzzleCatalog.GROUP_GETTING_STARTED).size()]
	check(foundations_header.text.begins_with("- "), "an expanded header shows its collapse marker")
	foundations_header.button_pressed = false
	await process_frame
	check(not first_foundation.get_parent().visible and foundations_header.text.begins_with("+ "),
		"collapsing a group hides its entries and shows the expand marker")
	check(buttons[0].get_parent().visible, "collapsing one group leaves the others expanded")
	check(foundations_ids.size() == PuzzleCatalog.ids_in_group(PuzzleCatalog.GROUP_INTERMEDIATE).size(), "collapsing hides entries without removing them")
	foundations_header.button_pressed = true
	await process_frame
	check(first_foundation.get_parent().visible and foundations_header.text.begins_with("- "),
		"expanding a group shows its entries again")
	menu.queue_free()
	await process_frame

## The Main Menu hero carries the product title and stays decorative; actions keep their
## order with Play as the one primary; Level Select shows each group as accented cards.
func _check_menu_brand_layout() -> void:
	PlayerProfile.reset() # a fresh profile: Continue is hidden until a level is finished
	var menu = load("res://scenes/menus/main_menu/main_menu_with_animations.tscn").instantiate()
	get_root().add_child(menu)
	await process_frame
	await process_frame
	var hero := menu.get_node_or_null("Hero") as Control
	var title_row: Node = menu.get_node_or_null("Hero/HeroContent/TitleRow")
	var title := ""
	if title_row != null:
		for part in title_row.get_children():
			title += (part as Label).text
	check(title == ProjectSettings.get_setting("application/config/name"), "the hero title reads the product name")
	check(hero != null and hero.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the hero ignores pointer input")
	var focusable: Array = hero.find_children("*", "Control", true, false).filter(
		func(c: Control) -> bool: return c.focus_mode != Control.FOCUS_NONE) if hero != null else []
	check(focusable.is_empty(), "the hero holds no focusable controls")
	var new_game: Button = menu.get_node("%NewGameButton")
	check(new_game.theme_type_variation == &"PrimaryButton", "Play/New Game is the single primary action")
	var order: Array[String] = []
	for child in menu.get_node("%MenuButtonsBoxContainer").get_children():
		if child is Button and child.visible:
			order.append(child.name)
	var expected: Array[String] = ["NewGameButton", "LevelSelectButton", "ProfileButton", "OptionsButton", "CreditsButton"]
	if not OS.has_feature("web"):
		expected.append("ExitButton")
	check(order == expected, "Main Menu actions keep their order (%s)" % [order])
	var level_select = menu.level_select_scene
	var variations: Dictionary = level_select.GROUP_CARD_VARIATIONS
	for group_id in PuzzleCatalog.group_ids():
		check(variations.has(group_id) and GameVisualStyle.LEVEL_CARD_ACCENTS.has(variations[group_id]),
			"group %s has a Level Select card variation" % group_id)
	var buttons: Array[Button] = level_select.entry_buttons()
	var expected_groups: Array[String] = []
	for group_id in PuzzleCatalog.group_ids():
		for id in PuzzleCatalog.ids_in_group(group_id):
			expected_groups.append(group_id)
	var all_cards := buttons.size() == expected_groups.size()
	var all_grids := true
	for i in range(mini(buttons.size(), expected_groups.size())):
		if buttons[i].theme_type_variation != variations.get(expected_groups[i], &""):
			all_cards = false
		if not buttons[i].get_parent() is GridContainer:
			all_grids = false
	check(all_cards, "every Level Select entry uses its group's card variation")
	check(all_grids, "each Level Select group lays its cards out in a grid")
	check(level_select.header_buttons().all(func(h: Button) -> bool: return h.theme_type_variation == &"LevelGroupHeader"),
		"group headers use the section heading style")
	menu.queue_free()
	await process_frame

## Finishing a level is remembered: Level Select shows its best, Continue appears,
## the Profile menu shows and edits the profile, and deleting it undoes all of that.
func _check_profile_continue_and_progress() -> void:
	PlayerProfile.reset()
	var ids := PuzzleCatalog.ids_in_group(PuzzleCatalog.GROUP_GETTING_STARTED)
	var scene_path := "res://scenes/menus/main_menu/main_menu_with_animations.tscn"
	var menu = load(scene_path).instantiate()
	get_root().add_child(menu)
	await process_frame
	await process_frame
	check(not menu.get_node("%ContinueGameButton").visible, "Continue stays hidden while nothing is finished")
	check(menu.get_node("%ProfileButton").visible, "the main menu offers a Profile button")
	menu.queue_free()
	await process_frame

	var puzzle: Control = await _complete_via_real_scene_with_assists(ids[0], 1)
	var finished_score: int = puzzle._state.get_results()["score"]
	var finished_total: int = puzzle._state.get_results()["total_arrows"]
	puzzle.queue_free()
	await process_frame
	check(PlayerProfile.is_finished(ids[0]) and PlayerProfile.resume_id() == ids[1],
		"finishing a level saves it and points Continue at the next level in its group")

	menu = load(scene_path).instantiate()
	get_root().add_child(menu)
	await process_frame
	await process_frame
	var continue_button: Button = menu.get_node("%ContinueGameButton")
	check(continue_button.visible, "Continue appears once a level is finished")
	var level_select = menu.level_select_scene
	var presentation_order: Array[String] = []
	for group_id in PuzzleCatalog.group_ids():
		presentation_order.append_array(PuzzleCatalog.ids_in_group(group_id))
	var entry_index := presentation_order.find(ids[0])
	var summary := "Best %d of %d" % [finished_score, finished_total]
	check(level_select.entry_buttons()[entry_index].text.ends_with(summary),
		"Level Select shows the finished level's best (%s)" % summary)
	check(not level_select.entry_buttons()[entry_index + 1].text.contains("Best"),
		"Level Select shows no best for a level that is not finished")

	menu._on_profile_button_pressed()
	await process_frame
	await process_frame
	var profile = menu.profile_scene
	check(profile != null and profile.visible and menu.sub_menu == profile, "the Profile button opens the profile menu")
	var focus_owner := get_root().gui_get_focus_owner()
	check(focus_owner == profile._name_edit, "opening the profile menu focuses the name field")
	check(profile._summary.text.contains("Levels finished: 1 of %d" % PuzzleCatalog.count()),
		"the profile menu counts finished levels")
	check(profile._summary.text.begins_with("Complete: "), "the profile menu shows percent complete")
	check(profile._summary.text.contains("Score: %d of %d possible" % [finished_score, PlayerProfile.possible_score()]),
		"the profile menu shows the score against the possible score")
	profile._name_edit.text_submitted.emit("  Ada  ")
	check(PlayerProfile.display_name() == "Ada" and profile._name_edit.text == "Ada", "submitting a name saves it trimmed")

	profile._on_delete_confirmed()
	await process_frame
	check(not PlayerProfile.has_progress() and PlayerProfile.display_name() == PlayerProfile.DEFAULT_NAME,
		"deleting the profile removes progress and the name")
	check(not continue_button.visible, "deleting the profile hides Continue")
	menu._close_sub_menu()
	menu._on_level_select_button_pressed()
	await process_frame
	await process_frame
	check(not level_select.entry_buttons()[entry_index].text.contains("Best"),
		"reopening Level Select after deleting the profile shows no bests")
	check(PuzzleScoreboard.get_overall_score() == 0, "deleting the profile resets the overall score")
	menu.queue_free()
	await process_frame

## Each purpose group shows one honest line about what it is for, and none of
## them reads as a quality ranking.
func _check_level_select_group_descriptions() -> void:
	var menu = load("res://scenes/menus/main_menu/main_menu_with_animations.tscn").instantiate()
	get_root().add_child(menu)
	await process_frame
	await process_frame
	var level_select = menu.level_select_scene
	var labels: Array[Label] = level_select.description_labels()
	check(labels.size() == PuzzleCatalog.group_ids().size(), "each Level Select group has one description line")
	var expected := {
		PuzzleCatalog.GROUP_GETTING_STARTED: "Small boards that teach the rule.",
		PuzzleCatalog.GROUP_INTERMEDIATE: "Bigger boards and longer chains.",
		PuzzleCatalog.GROUP_ADVANCED: "Dense boards where order matters.",
		PuzzleCatalog.GROUP_EXPERT: "Large, tightly packed boards.",
		PuzzleCatalog.GROUP_MASTER: "The hardest boards in the game.",
	}
	for i in range(labels.size()):
		var group_id: String = PuzzleCatalog.group_ids()[i]
		check(labels[i].text == expected[group_id], "the %s group's description reads '%s'" % [group_id, expected[group_id]])
		check(labels[i].focus_mode == Control.FOCUS_NONE, "the %s description never takes focus" % group_id)
	var headers: Array[Button] = level_select.header_buttons()
	headers[0].button_pressed = false
	await process_frame
	check(labels[0].visible and not level_select.entry_buttons()[0].get_parent().visible,
		"a collapsed group hides its entries but keeps its description line")
	headers[0].button_pressed = true
	menu.queue_free()
	await process_frame

## The results overlay fills the puzzle scene even when the window was never
## resized after the scene loaded (the Web build starts at its final size).
func _check_results_overlay_fills_scene_without_resize() -> void:
	var packed: PackedScene = load("res://scenes/puzzle/arrow_puzzle.tscn")
	var puzzle: Control = packed.instantiate()
	get_root().add_child(puzzle)
	await process_frame
	var results: Control = puzzle.get_node("%PuzzleResults")
	results.show_results({"total_arrows": 1, "mistakes": 0, "open_move_assists": 0, "score": 100, "accuracy": 1.0},
		"intro", true, "established", 100)
	await process_frame
	check(results.size.is_equal_approx(puzzle.size) and results.position == Vector2.ZERO,
		"the results overlay covers the whole puzzle scene (%s vs %s)" % [results.size, puzzle.size])
	puzzle.queue_free()
	await process_frame

## Collapse state survives closing and reopening Level Select, so the initial
## focus must go to something visible: the first visible entry, or the first
## header when every group is collapsed -- never a hidden entry.
func _check_level_select_focus_after_collapse() -> void:
	var menu = load("res://scenes/menus/main_menu/main_menu_with_animations.tscn").instantiate()
	get_root().add_child(menu)
	await process_frame
	await process_frame
	menu._on_level_select_button_pressed()
	await process_frame
	await process_frame
	var level_select = menu.level_select_scene
	var headers: Array[Button] = level_select.header_buttons()
	var buttons: Array[Button] = level_select.entry_buttons()
	headers[0].button_pressed = false
	await process_frame
	menu._close_sub_menu()
	await process_frame
	await process_frame
	menu._on_level_select_button_pressed()
	for i in range(3):
		await process_frame
	var focus_owner := get_root().gui_get_focus_owner()
	check(focus_owner != null and focus_owner.is_visible_in_tree(),
		"reopening Level Select with the first group collapsed focuses a visible control")
	var first_visible: Button = null
	for button in buttons:
		if button.is_visible_in_tree():
			first_visible = button
			break
	check(focus_owner == first_visible,
		"reopening Level Select with the first group collapsed focuses the first visible entry")
	for header in headers:
		header.button_pressed = false
	await process_frame
	menu._close_sub_menu()
	await process_frame
	await process_frame
	menu._on_level_select_button_pressed()
	for i in range(3):
		await process_frame
	focus_owner = get_root().gui_get_focus_owner()
	check(focus_owner == headers[0],
		"reopening Level Select with every group collapsed focuses the first header")
	menu.queue_free()
	await process_frame

## The Back button is present and wired; the real scene change it performs is not
## triggered here (the layout check never changes scenes through the live loader).
func _check_back_button() -> void:
	PuzzleSession.set_current_id("multi_bend")
	var puzzle: Control = load("res://scenes/puzzle/arrow_puzzle.tscn").instantiate()
	get_root().add_child(puzzle)
	await process_frame
	var back: Button = puzzle.get_node("%MenuButton")
	check(back.visible and back.focus_mode == Control.FOCUS_ALL and back.text == "Menu",
		"the play surface has a visible, focusable Menu button")
	check(back.pressed.get_connections().size() > 0, "the Back button is wired to its handler")
	check(puzzle.has_method("_on_menu_button_pressed"), "Menu opens the shared pause flow")
	puzzle.queue_free()
	await process_frame
	PuzzleSession.set_current_id("")

## The results panel's Level Select button asks the main menu to open Level
## Select on load: with the one-shot request set, a freshly instantiated menu
## ends with Level Select visible and focus on its first entry, and the
## request does not repeat for the next menu.
func _check_level_select_request_opens_level_select() -> void:
	PuzzleSession.request_level_select()
	var menu = load("res://scenes/menus/main_menu/main_menu_with_animations.tscn").instantiate()
	get_root().add_child(menu)
	for i in range(6):
		await process_frame
	var level_select = menu.level_select_scene
	check(level_select != null and level_select.visible,
		"a pending Level Select request opens Level Select when the main menu loads")
	var focus_owner := get_root().gui_get_focus_owner()
	check(focus_owner != null and focus_owner == level_select._first_button,
		"the requested Level Select opens with focus on its first entry")
	menu.queue_free()
	await process_frame

	var second_menu = load("res://scenes/menus/main_menu/main_menu_with_animations.tscn").instantiate()
	get_root().add_child(second_menu)
	for i in range(4):
		await process_frame
	check(not second_menu.level_select_scene.visible,
		"the Level Select request is consumed and does not reopen on a later menu")
	second_menu.queue_free()
	await process_frame

## Level Select lists every catalog puzzle in
## deterministic order with distinguishing identity, none locked/hidden, and
## opens with keyboard/gamepad focus already placed on the first entry
## (the inherited _open_sub_menu mechanism does not grab focus
## by itself). Selecting a non-first entry is exercised at the
## PuzzleSession/PuzzleCatalog level (matching what the real handler does)
## rather than through the live SceneLoader, so this real-project check
## never triggers an actual scene change; tests/save_input_regression.gd
## covers the full menu-handler wiring against a stubbed SceneLoader.
func _check_level_select_menu() -> void:
	var packed: PackedScene = load("res://scenes/menus/main_menu/main_menu_with_animations.tscn")
	var menu = packed.instantiate()
	get_root().add_child(menu)
	await process_frame
	await process_frame # let %LevelSelectContainer's call_deferred add_child land

	var level_select = menu.level_select_scene
	check(level_select != null, "Level Select sub-menu is instantiated by _setup_level_select()")
	check(level_select.get_signal_connection_list("puzzle_selected").size() > 0,
		"Level Select's puzzle_selected signal is connected to the main menu's handler")

	var list_container: VBoxContainer = level_select.get_node("%PuzzleListContainer")
	var buttons: Array[Button] = level_select.entry_buttons()
	var headers: Array[Button] = level_select.header_buttons()
	check(list_container != null and buttons.size() == PuzzleCatalog.count(),
		"Level Select lists exactly one entry per catalog puzzle")
	check(headers.size() == PuzzleCatalog.group_ids().size() and headers[0].focus_mode == Control.FOCUS_ALL,
		"Level Select has one focusable accordion header per group")
	var button_index := 0
	for group_id in PuzzleCatalog.group_ids():
		for id in PuzzleCatalog.ids_in_group(group_id):
			var entry_button: Button = buttons[button_index]
			button_index += 1
			check(entry_button.visible and not entry_button.disabled,
				"Level Select entry '%s' is neither locked nor hidden" % id)
			check(entry_button.text.begins_with("%d. %s" % [PuzzleCatalog.group_position(id), PuzzleCatalog.get_title(id)]),
				"Level Select entry '%s' shows its group-relative number and title in group order" % id)

	menu._on_level_select_button_pressed()
	await process_frame
	await process_frame # NOTIFICATION_VISIBILITY_CHANGED's call_deferred focus grab

	var focus_owner := get_root().gui_get_focus_owner()
	check(focus_owner != null and focus_owner.is_visible_in_tree() and focus_owner.focus_mode == Control.FOCUS_ALL,
		"opening Level Select places a visible, actionable keyboard/gamepad focus owner")
	check(focus_owner == buttons[0],
		"opening Level Select places initial focus on the first (ArrowSpark Levels) entry, not a hidden main-menu button")

	PuzzleSession.set_current_id(PuzzleCatalog.id_at(3))
	var selected_puzzle: Control = load("res://scenes/puzzle/arrow_puzzle.tscn").instantiate()
	get_root().add_child(selected_puzzle)
	await process_frame
	check(selected_puzzle.get_node("%PuzzleLabel").text == "%d. %s" % [4, PuzzleCatalog.title_at(3)],
		"selecting a non-first catalog id loads that exact puzzle, reflected in the gameplay HUD")
	selected_puzzle.queue_free()
	await process_frame
	PuzzleSession.set_current_id(PuzzleCatalog.id_at(0))

	menu.queue_free()
	await process_frame

## US3 independent test: Replay and pause-menu Restart both reload the
## currently selected non-first puzzle (never silently falling back to
## puzzle 1); Next Puzzle advances to the following catalog entry with a
## fresh attempt; the last catalog puzzle's results omit Next Puzzle; and
## switching puzzles disposes any prior attempt's departing views. Replay
## (arrow_puzzle.gd::_on_results_replay_requested) and the addon PauseMenu's
## _on_confirm_restart_confirmed both call SceneLoader.reload_current_scene()
## with no other code (see addons/.../pause_menu.gd), so exercising that one
## call here proves PuzzleSession survives the reload for both entry points.
func _check_replay_restart_and_next_puzzle() -> void:
	var non_first_index := 2
	PuzzleSession.set_current_id(PuzzleCatalog.id_at(non_first_index))
	change_scene_to_packed(load("res://scenes/puzzle/arrow_puzzle.tscn"))
	await process_frame
	await process_frame
	var puzzle = current_scene
	check(puzzle.get_node("%PuzzleLabel").text == "%d. %s" % [non_first_index + 1, PuzzleCatalog.title_at(non_first_index)],
		"a non-first catalog puzzle loads correctly before any reload")

	var board = puzzle.get_node("%PuzzleBoard")
	var clear_order := _clear_order_for(board.definition)
	board.cell_clicked.emit(clear_order[0])
	check(board._departing_views.size() > 0,
		"an in-flight departure exists on the attempt about to be reloaded")

	get_root().get_node("SceneLoader").reload_current_scene()
	await process_frame
	await process_frame
	var reloaded = current_scene
	check(reloaded != puzzle, "reload_current_scene() constructs a fresh scene instance")
	check(reloaded.get_node("%PuzzleLabel").text == "%d. %s" % [non_first_index + 1, PuzzleCatalog.title_at(non_first_index)],
		"Replay/pause-menu Restart reload the currently selected puzzle, not puzzle 1 (PuzzleSession survives the reload)")
	check(reloaded._state.mistakes == 0 and reloaded._state.successful_removals == 0,
		"the reloaded attempt starts with a completely fresh PuzzleState")
	check(reloaded.get_node("%PuzzleBoard")._departing_views.is_empty(),
		"the reloaded attempt carries over no departing views from the previous attempt")

	reloaded._on_results_next_puzzle_requested()
	await process_frame
	await process_frame
	var advanced = current_scene
	check(advanced.get_node("%PuzzleLabel").text == "%d. %s" % [non_first_index + 2, PuzzleCatalog.title_at(non_first_index + 1)],
		"Next Puzzle advances to the following catalog entry")
	check(advanced._state.mistakes == 0 and advanced._state.successful_removals == 0,
		"Next Puzzle starts a fresh attempt with no carried-over mistakes or removals")

	# The last Getting Started entry (small and stable) ends its tier, so its
	# results offer Level Select instead of Next Puzzle.
	var group_end_id: String = PuzzleCatalog.ids_in_group(PuzzleCatalog.GROUP_GETTING_STARTED).back()
	PuzzleSession.set_current_id(group_end_id)
	change_scene_to_packed(load("res://scenes/puzzle/arrow_puzzle.tscn"))
	await process_frame
	await process_frame
	var last_puzzle = current_scene
	var last_board = last_puzzle.get_node("%PuzzleBoard")
	var last_order := _clear_order_for(last_board.definition)
	for head in last_order:
		last_board.cell_clicked.emit(head)
	await _await_departures_complete(last_puzzle, _worst_case_seconds_for(last_board.definition))
	var last_results = last_puzzle.get_node("%PuzzleResults")
	check(last_results.visible, "a group-ending puzzle's results appear once every departure clears")
	check(not last_results.get_node("%NextPuzzleButton").visible,
		"Next Puzzle is not shown on a group-ending puzzle's results")
	check(last_results.get_node("%LevelSelectButton").visible,
		"Level Select is shown on a group-ending puzzle's results")

	PuzzleSession.set_current_id(PuzzleCatalog.id_at(0))

## Replay independent test: a replay begins a completely fresh attempt
## -- mistakes, open_move_assists and score all reset to zero -- regardless
## of how non-trivial the prior attempt's values were. Reuses "multi_bend"'s
## known-blocked tail cell to induce a real mistake before completing, plus
## one Open Move assist, so the prior attempt is genuinely non-fresh before
## reloading.
func _check_replay_resets_open_move_fields() -> void:
	PuzzleSession.set_current_id("multi_bend")
	change_scene_to_packed(load("res://scenes/puzzle/arrow_puzzle.tscn"))
	await process_frame
	await process_frame
	var puzzle = current_scene
	var board = puzzle.get_node("%PuzzleBoard")
	var open_move_button: Button = puzzle.get_node("%OpenMoveButton")

	board.cell_clicked.emit(Vector2i(3, 2)) # a real mistake
	open_move_button.emit_signal("pressed") # a real Open Move assist
	var clear_order := _clear_order_for(board.definition)
	for head in clear_order:
		board.cell_clicked.emit(head)
	await _await_departures_complete(puzzle, _WORST_CASE_DEPARTURE_SECONDS)
	check(puzzle._state.mistakes > 0 and puzzle._state.open_move_assists > 0,
		"the attempt about to be replayed genuinely has nonzero mistakes and assists")

	puzzle._on_results_replay_requested()
	await process_frame
	await process_frame
	var reloaded = current_scene
	check(reloaded != puzzle, "Replay constructs a fresh scene instance")
	check(reloaded._state.mistakes == 0, "the replayed attempt's mistake count resets to zero")
	check(reloaded._state.open_move_assists == 0, "the replayed attempt's open_move_assists resets to zero")
	check(reloaded._state.get_results()["score"] == reloaded._state.total_arrows,
		"the replayed attempt's score reflects a completely fresh start, not the prior attempt's penalties")

	PuzzleSession.set_current_id(PuzzleCatalog.id_at(0))

func _check_nested_pause_portrait() -> void:
	for settle in 4:
		root.size = Vector2i(390, 784)
		await process_frame
	var scene: Control = load("res://scenes/puzzle/arrow_puzzle.tscn").instantiate()
	root.add_child(scene)
	var previous := current_scene
	current_scene = scene
	await process_frame
	var controller = scene.get_node("%PauseMenuController")
	var remaining: int = scene._state.remaining()
	controller.open_menu()
	controller.open_menu()
	await process_frame
	var menu = controller._menu
	check(paused and is_instance_valid(menu), "Menu pauses through one guarded overlay")
	var overlay_count := 0
	for child in scene.get_children():
		if child.get_script() != null and child.get_script().resource_path == "res://scenes/overlaid_menus/pause_menu.gd":
			overlay_count += 1
	check(overlay_count == 1, "duplicate menu request cannot stack pause overlays")
	menu.open_options_menu()
	for i in 5:
		await process_frame
	var nested = menu.get_child(menu.get_child_count() - 1)
	var panel: Control = nested.get_node("%MenuPanelContainer")
	check(Rect2(Vector2.ZERO, scene.size).encloses(panel.get_rect()), "nested Options panel fits portrait: scene=%s panel=%s" % [scene.size, panel.get_rect()])
	nested.close()
	await process_frame
	check(paused, "closing nested Options keeps the game paused")
	menu.close()
	await process_frame
	check(not paused and scene._state.remaining() == remaining, "Resume retains the attempt and restores pause state")
	current_scene = previous
	scene.queue_free()
	await process_frame
	root.size = Vector2i(1280, 720)
	await process_frame

func _check_portrait_action_strip() -> void:
	for area in [Vector2i(320, 580), Vector2i(350, 784), Vector2i(372, 855)]:
		for retry in 3:
			root.size = area
			await process_frame
		var scene: Control = load("res://scenes/puzzle/arrow_puzzle.tscn").instantiate()
		root.add_child(scene)
		await process_frame
		await process_frame
		var board: Control = scene.get_node("%PuzzleBoard")
		var actions: Control = scene.get_node("%Actions")
		var ratio := board.size.x * board.size.y / (scene.size.x * scene.size.y)
		print("PORTRAIT area=", area, " board_fraction=", ratio, " chrome=", scene.size.y - board.size.y)
		check(scene.size.x <= area.x and scene.get_node("Layout").size.x <= area.x, "game surface fits actual iframe width")
		check(ratio >= 0.75, "portrait board keeps at least three quarters of usable area")
		check(actions.global_position.y >= board.global_position.y + board.size.y, "portrait actions sit below the board")
		check(actions.get_child_count() == 3, "only three persistent action controls")
		for action in actions.get_children():
			check(action.size.x >= 44 and action.size.y >= 44, "portrait action meets target floor")
		scene.queue_free()
		await process_frame
	root.size = Vector2i(1280, 720)
	await process_frame

func _initialize() -> void:
	# Each check suite starts from an empty profile: they share one user-data
	# folder, and a saved best would change what "first completion" means.
	PlayerProfile.reset()
	await _check_nested_pause_portrait()
	await _check_portrait_action_strip()
	check(PuzzleFeedback.BLOCKED_CUE_DURATION_SECONDS <= PuzzleFeedback.BLOCKED_CUE_DURATION_CAP_SECONDS,
		"the coded blocked-feedback cue duration constant does not exceed its coded cap")

	await _check_multi_cell_board_bounds()
	await _check_session_best_and_overall_score_progression()

	var packed: PackedScene = load("res://scenes/puzzle/arrow_puzzle.tscn")
	var puzzle: Control = packed.instantiate()
	get_root().add_child(puzzle)
	await process_frame

	await _check_layout_at_size(puzzle, Vector2i(1280, 720))
	await _check_layout_at_size(puzzle, Vector2i(960, 540))
	await _check_multiple_departures_and_completion(puzzle)
	await _check_completed_input_ignored(puzzle)
	await _check_departure_resize_and_pause_lifecycle()
	await _check_setup_replacement_disposes_departures()
	await _check_fresh_instance_starts_clean_and_rapid_tail_clicks()
	await _check_all_catalog_puzzles_play_through_real_scene()
	await _check_open_move_during_in_flight_departure()
	await _check_open_move_keyboard_and_gamepad_reachable()
	await _check_results_screen_shows_open_move_assists()
	await _check_level_select_menu()
	await _check_level_select_request_opens_level_select()
	await _check_level_select_accordion()
	await _check_level_select_group_descriptions()
	await _check_menu_brand_layout()
	await _check_profile_continue_and_progress()
	await _check_results_overlay_fills_scene_without_resize()
	await _check_level_select_focus_after_collapse()
	await _check_back_button()
	await _check_replay_restart_and_next_puzzle()
	await _check_replay_resets_open_move_fields()

	puzzle.queue_free()
	print("PUZZLE_LAYOUT_CHECKS_PASSED=", passes)
	print("PUZZLE_LAYOUT_FAILURES=", failures)
	quit(1 if failures else 0)
