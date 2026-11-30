class_name PuzzleGenerator
extends RefCounted
## Seeded, deterministic level generator for developer tooling (the pack-build
## tool); the shipped game never generates levels. It only proposes boards:
## validity, solvability and every measured metric come from
## PuzzleDefinition, PuzzleSolver and PuzzleAnalyzer, never from rules of its
## own.
##
## Arrows are placed in reverse solve order. A new arrow is accepted only if
## its forward ray is clear of every cell already placed, so the last arrow
## placed can always leave first and the board is solvable by construction.
## Its tail may cross earlier arrows' rays; that is what creates dependencies.
##
## A profile (see generate()) sets board size, target ranges over analyzer
## metrics (including the knot measure, PuzzleAnalyzer.measure_knot) and
## placement options. Knot ranges change only which candidate is chosen,
## never how candidates are proposed, so they do not change the scheme. Candidates are scored by how far their
## metrics fall outside the ranges; the first perfect candidate, or the best
## within the attempt budget, is returned.

## Names the generation algorithm. Recorded in generated provenance, so a
## change to how boards are proposed is visible next to each pinned content
## version. Bump it whenever the same profile and seed would give a
## different board.
##
## gen2 adds the optional placement.depth_bias (chain building). A profile
## without it is proposed exactly as gen1 proposed it, so scheme_for() keeps
## reporting "gen1" for those and existing pinned boards stay reproducible.
##
## gen3 adds placement.method "knot": long-line knots inside a shape (see
## _build_knot). Profiles without it are proposed exactly as before, so they
## keep reporting gen1 or gen2.
const GENERATOR_SCHEME := "gen3"
const SCHEME_V2 := "gen2"
const SCHEME_V1 := "gen1"
const CHAIN_HEAD_TRIES := 8
const MAX_HEAD_TRIES := 64
const MAX_ATTEMPTS := 5000
const DEFAULT_ATTEMPTS := 200
const DEFAULT_ARROW_LENGTH := Vector2i(1, 8)
const CENTER_JITTER := 1.5
const LAYERINGS := ["center_out", "uniform"]

## Profile metric key -> [analyzer section, analyzer key, whole numbers only].
const METRICS := {
	"arrows": ["board", "arrow_count", true],
	"density": ["board", "density", false],
	"initial_playable": ["legal_move_structure", "initial_legal_count", true],
	"depth": ["dependency_graph", "depth", true],
	"components": ["dependency_graph", "component_count", true],
	"bends": ["geometry", "total_bends", true],
	"max_length": ["geometry", "max_length", true],
	"average_length": ["geometry", "average_length", false],
	# Knot measure (PuzzleAnalyzer.measure_knot): open arrows per move across
	# seeded random plays, and the share of moves with three or fewer open.
	# Measured only when a profile ranges one of them, since it replays the board.
	"knot_open_average": ["knot", "open_average", false],
	"knot_tight_share": ["knot", "tight_share", false],
}
const KNOT_METRICS := ["knot_open_average", "knot_tight_share"]
const PROFILE_KEYS := ["width", "height", "placement", "attempts"]
const PLACEMENT_KEYS := ["method", "layering", "initial_playable_cap", "arrow_length", "depth_bias",
	"shape", "greedy", "jitter"]

## Placement methods. "spread" is the gen1/gen2 placement; "knot" (gen3)
## builds long-line knots inside a shape.
const METHODS := ["spread", "knot"]
const SPREAD_ONLY_KEYS := ["layering", "initial_playable_cap", "depth_bias"]
const KNOT_ONLY_KEYS := ["shape", "greedy", "jitter"]
## Shapes for the knot method. Arrows use only cells inside the shape; the
## rest of the board stays empty, so no rule or pack format change is needed.
const SHAPES := ["rectangle", "heart", "diamond", "star", "circle", "hexagon", "cross", "arrowhead"]
## Knot arrow lengths: the first arrows take the maximum, the last gaps fill
## down to the minimum. One-cell arrows are not allowed in a knot.
const KNOT_DEFAULT_LENGTH := Vector2i(2, 14)
const KNOT_MIN_LENGTH := 2
const KNOT_DEFAULT_GREEDY := 30
const KNOT_DEFAULT_JITTER := 10.0
const KNOT_TAIL_TRIES := 10
const STEPS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]

## The scheme that proposes boards for this profile (recorded in provenance).
static func scheme_for(profile: Dictionary) -> String:
	var placement = profile.get("placement", {})
	if placement is Dictionary and placement.get("method") == "knot":
		return GENERATOR_SCHEME
	if placement is Dictionary and placement.has("depth_bias"):
		return SCHEME_V2
	return SCHEME_V1

## Generates one board for a profile and seed. Returns:
## ok (bool), profile_errors (Array[String]; non-empty means the profile was
## rejected and nothing was searched), definition (best PuzzleDefinition or
## null), metrics (profiled metric -> measured value), misses (Array of
## {metric, value, min, max}), score (0.0 when ok), attempts_used (int).
static func generate(profile: Dictionary, level_seed: int) -> Dictionary:
	var spec := _resolve_profile(profile)
	if not spec["errors"].is_empty():
		return _result(false, spec["errors"], null, {}, [], INF, 0)

	var rng := RandomNumberGenerator.new()
	rng.seed = level_seed
	var sizes: Array = spec["sizes"]
	var arrows_range: Vector2i = spec["arrows"]
	var best: Dictionary = {}
	var attempts_used := 0
	for attempt in range(spec["attempts"]):
		attempts_used = attempt + 1
		var size: Vector2i = sizes[rng.randi_range(0, sizes.size() - 1)]
		var definition: PuzzleDefinition = null
		if spec["method"] == "knot":
			# A knot fills its shape until no arrow fits, or until the arrow maximum.
			definition = _build_knot(size, arrows_range.y, spec, rng)
		else:
			var target := mini(rng.randi_range(arrows_range.x, arrows_range.y), size.x * size.y)
			definition = _build_candidate(size, target, spec, rng)
		if definition == null:
			continue
		var scored := _score(definition, spec)
		if scored.is_empty():
			continue
		if best.is_empty() or scored["score"] < best["score"]:
			best = scored
			best["definition"] = definition
		if best["misses"].is_empty():
			break
	if best.is_empty():
		return _result(false, [] as Array[String], null, {}, [], INF, attempts_used)
	return _result(best["misses"].is_empty(), [] as Array[String], best["definition"], best["metrics"],
		best["misses"], best["score"], attempts_used)

static func _result(ok: bool, errors: Array[String], definition, metrics: Dictionary, misses: Array,
		score: float, attempts_used: int) -> Dictionary:
	return {
		"ok": ok,
		"profile_errors": errors,
		"definition": definition,
		"metrics": metrics,
		"misses": misses,
		"score": score,
		"attempts_used": attempts_used,
	}

## Validates a profile and resolves it into what the search needs. Rejects
## only detectable contradictions: an inverted range, a value outside its
## allowed range, an unknown key, or no permitted board size large enough for
## the minimum arrow count at the minimum arrow length.
static func _resolve_profile(profile: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	for key in profile.keys():
		if not PROFILE_KEYS.has(key) and not METRICS.has(key):
			errors.append("unknown profile key '%s'" % key)
	var width := _int_range(profile.get("width"), "width", 2, errors, true)
	var height := _int_range(profile.get("height"), "height", 2, errors, true)

	var ranges := {}
	for key in METRICS.keys():
		if not profile.has(key):
			continue
		var whole: bool = METRICS[key][2]
		var bounds := _number_range(profile[key], key, whole, errors)
		if bounds.is_empty():
			continue
		if key == "density" and (bounds[0] <= 0.0 or bounds[1] > 1.0):
			errors.append("'density' must lie within (0, 1]")
		elif key == "knot_tight_share" and (bounds[0] < 0.0 or bounds[1] > 1.0):
			errors.append("'knot_tight_share' must lie within [0, 1]")
		elif bounds[0] < 0:
			errors.append("'%s' cannot be negative" % key)
		ranges[key] = bounds

	var placement = profile.get("placement", {})
	if not (placement is Dictionary):
		errors.append("'placement' must be an object")
		placement = {}
	for key in placement.keys():
		if not PLACEMENT_KEYS.has(key):
			errors.append("unknown placement key '%s'" % key)
	var method = placement.get("method", "spread")
	if not METHODS.has(method):
		errors.append("'placement.method' must be one of %s" % [METHODS])
		method = "spread"
	for key in (KNOT_ONLY_KEYS if method == "spread" else SPREAD_ONLY_KEYS):
		if placement.has(key):
			errors.append("'placement.%s' does not apply to the %s method" % [key, method])
	var shape = placement.get("shape", "rectangle")
	if not SHAPES.has(shape):
		errors.append("'placement.shape' must be one of %s" % [SHAPES])
		shape = "rectangle"
	var greedy := KNOT_DEFAULT_GREEDY
	if placement.has("greedy"):
		var value = _whole(placement["greedy"])
		if value == null or value < 1:
			errors.append("'placement.greedy' must be a whole number of at least 1")
		else:
			greedy = value
	var jitter := KNOT_DEFAULT_JITTER
	if placement.has("jitter"):
		var value = placement["jitter"]
		if not _is_number(value) or value < 0.0:
			errors.append("'placement.jitter' must be a number of at least 0")
		else:
			jitter = float(value)
	var layering = placement.get("layering", "center_out")
	if not LAYERINGS.has(layering):
		errors.append("'placement.layering' must be one of %s" % [LAYERINGS])
	var arrow_length := DEFAULT_ARROW_LENGTH if method == "spread" else KNOT_DEFAULT_LENGTH
	if placement.has("arrow_length"):
		arrow_length = _int_range(placement["arrow_length"], "placement.arrow_length", 1, errors, false)
	var cap := -1
	if placement.has("initial_playable_cap"):
		var value = _whole(placement["initial_playable_cap"])
		if value == null or value < 1:
			errors.append("'placement.initial_playable_cap' must be a whole number of at least 1")
		else:
			cap = value
	var depth_bias := 0.0
	if placement.has("depth_bias"):
		var value = placement["depth_bias"]
		if not _is_number(value) or value < 0.0 or value > 1.0:
			errors.append("'placement.depth_bias' must be a number from 0 to 1")
		else:
			depth_bias = float(value)
	var attempts := DEFAULT_ATTEMPTS
	if profile.has("attempts"):
		var value = _whole(profile["attempts"])
		if value == null or value < 1 or value > MAX_ATTEMPTS:
			errors.append("'attempts' must be a whole number from 1 to %d" % MAX_ATTEMPTS)
		else:
			attempts = value

	var arrows_range := Vector2i(1, 1 << 30)
	if ranges.has("arrows"):
		arrows_range = Vector2i(int(ranges["arrows"][0]), int(ranges["arrows"][1]))
		if arrows_range.x < 1:
			errors.append("'arrows' minimum must be at least 1")

	if method == "knot" and errors.is_empty() and arrow_length.x < KNOT_MIN_LENGTH:
		errors.append("'placement.arrow_length' must be at least %d for the knot method" % KNOT_MIN_LENGTH)

	var sizes: Array[Vector2i] = []
	if errors.is_empty():
		var shortest: int = arrow_length.x
		var needed := arrows_range.x * shortest
		for h in range(height.x, height.y + 1):
			for w in range(width.x, width.y + 1):
				var room := w * h if method == "spread" else shape_mask(shape, Vector2i(w, h)).size()
				if room >= needed:
					sizes.append(Vector2i(w, h))
		if sizes.is_empty():
			errors.append("no board size allowed by 'width' and 'height' can hold %d arrows of at least %d cells" % [arrows_range.x, shortest])

	return {
		"errors": errors,
		"sizes": sizes,
		"ranges": ranges,
		"arrows": arrows_range,
		"method": method,
		"shape": shape,
		"greedy": greedy,
		"jitter": jitter,
		"layering": layering,
		"arrow_length": arrow_length,
		"cap": cap,
		"depth_bias": depth_bias,
		"attempts": attempts,
	}

## A whole number, or an inclusive [min, max] range of them when `allow_single`.
static func _int_range(value, name: String, minimum: int, errors: Array[String], allow_single: bool) -> Vector2i:
	if value == null:
		errors.append("'%s' is required" % name)
		return Vector2i(minimum, minimum)
	var single = _whole(value) if allow_single else null
	if single != null:
		value = [single, single]
	if not (value is Array) or value.size() != 2 or _whole(value[0]) == null or _whole(value[1]) == null:
		errors.append("'%s' must be %s" % [name, "a whole number or [min, max]" if allow_single else "[min, max] whole numbers"])
		return Vector2i(minimum, minimum)
	var bounds := Vector2i(_whole(value[0]), _whole(value[1]))
	if bounds.x > bounds.y:
		errors.append("'%s' minimum %d is above its maximum %d" % [name, bounds.x, bounds.y])
	elif bounds.x < minimum:
		errors.append("'%s' must be at least %d" % [name, minimum])
	return bounds

static func _number_range(value, name: String, whole: bool, errors: Array[String]) -> Array:
	if not (value is Array) or value.size() != 2 or not _is_number(value[0]) or not _is_number(value[1]):
		errors.append("'%s' must be [min, max]" % name)
		return []
	if whole and (_whole(value[0]) == null or _whole(value[1]) == null):
		errors.append("'%s' must be whole numbers" % name)
		return []
	if value[0] > value[1]:
		errors.append("'%s' minimum %s is above its maximum %s" % [name, value[0], value[1]])
		return []
	return [value[0], value[1]]

static func _is_number(value) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _whole(value) -> Variant:
	if value is int:
		return value
	if value is float and is_finite(value) and value == floorf(value):
		return int(value)
	return null

## One candidate board, or null if no arrow could be placed. Construction is
## bounded: candidate head cells are visited in one fixed order, a cell that
## fails is never retried (occupancy only grows, so it cannot start to fit),
## and each arrow gets at most MAX_HEAD_TRIES head cells.
static func _build_candidate(size: Vector2i, target: int, spec: Dictionary, rng: RandomNumberGenerator) -> PuzzleDefinition:
	var order := _head_order(size, spec["layering"], rng)
	var occupied := {}
	var arrows := {}
	var tails := {}
	var cursor := 0
	var bias: float = spec["depth_bias"]
	var chain := {"up": {}, "cover": {}}
	while arrows.size() < target:
		var placed := false
		var tries := 0
		if bias > 0.0 and not arrows.is_empty() and rng.randf() < bias:
			placed = _try_chain_place(size, occupied, arrows, tails, chain, spec, rng)
			if placed:
				continue
		while not placed and tries < MAX_HEAD_TRIES and cursor < order.size():
			var head: Vector2i = order[cursor]
			cursor += 1
			if occupied.has(head):
				continue
			tries += 1
			placed = _try_place(head, size, occupied, arrows, tails, spec, rng)
			if placed and bias > 0.0:
				_note_chain(head, size, arrows, tails, chain)
		if not placed:
			break
	if arrows.is_empty():
		return null
	return PuzzleDefinition.new(size.x, size.y, arrows, tails)

## Chain building (gen2). `chain.up[head]` is the longest run of arrows that
## wait on that arrow, directly or through others. It is final when the arrow
## is placed, because everything waiting on it was placed earlier.
## `chain.cover[cell]` lists the arrows whose forward ray passes the cell.
## A new arrow whose cells lie on an earlier arrow's ray blocks it.
static func _note_chain(head: Vector2i, size: Vector2i, arrows: Dictionary, tails: Dictionary, chain: Dictionary) -> void:
	var up: Dictionary = chain["up"]
	var cover: Dictionary = chain["cover"]
	var level := 0
	var cells: Array = [head]
	cells.append_array(tails[head])
	for cell in cells:
		for blocked in cover.get(cell, []):
			level = maxi(level, int(up[blocked]) + 1)
	up[head] = level
	for cell in _ray(head, arrows[head], size):
		if not cover.has(cell):
			cover[cell] = []
		cover[cell].append(head)

## Places an arrow with its head on the forward ray of a chain tip (an arrow
## with the longest wait chain), so the chain grows by one. False when no
## head on that ray works; the caller then places normally.
static func _try_chain_place(size: Vector2i, occupied: Dictionary, arrows: Dictionary, tails: Dictionary,
		chain: Dictionary, spec: Dictionary, rng: RandomNumberGenerator) -> bool:
	var up: Dictionary = chain["up"]
	var best := -1
	var tips: Array = []
	for head in arrows.keys():
		var level: int = up[head]
		if level > best:
			best = level
			tips = [head]
		elif level == best:
			tips.append(head)
	var tip: Vector2i = tips[rng.randi_range(0, tips.size() - 1)]
	var cells: Array = _ray(tip, arrows[tip], size).filter(func(cell): return not occupied.has(cell))
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = cells[i]
		cells[i] = cells[j]
		cells[j] = swap
	for k in range(mini(cells.size(), CHAIN_HEAD_TRIES)):
		var head: Vector2i = cells[k]
		if _try_place(head, size, occupied, arrows, tails, spec, rng):
			_note_chain(head, size, arrows, tails, chain)
			return true
	return false

## Every cell once: nearest the centre first (with seeded jitter) for
## center_out, or a seeded shuffle for uniform.
static func _head_order(size: Vector2i, layering: String, rng: RandomNumberGenerator) -> Array:
	var cells: Array = []
	for y in range(size.y):
		for x in range(size.x):
			cells.append(Vector2i(x, y))
	if layering == "uniform":
		for i in range(cells.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var swap = cells[i]
			cells[i] = cells[j]
			cells[j] = swap
		return cells
	var center := Vector2((size.x - 1) / 2.0, (size.y - 1) / 2.0)
	var keyed: Array = []
	for cell in cells:
		keyed.append([Vector2(cell).distance_to(center) + rng.randf() * CENTER_JITTER, cell])
	keyed.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and PuzzleDefinition.head_less_than(a[1], b[1])))
	return keyed.map(func(item): return item[1])

## Tries every direction (in a seeded order) for one head cell: the forward
## ray must be clear of all placed cells, then a tail is walked behind the
## head. Places the arrow and returns true on the first that works.
static func _try_place(head: Vector2i, size: Vector2i, occupied: Dictionary, arrows: Dictionary,
		tails: Dictionary, spec: Dictionary, rng: RandomNumberGenerator) -> bool:
	var directions := [PuzzleDefinition.Direction.UP, PuzzleDefinition.Direction.DOWN,
		PuzzleDefinition.Direction.LEFT, PuzzleDefinition.Direction.RIGHT]
	for i in range(directions.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = directions[i]
		directions[i] = directions[j]
		directions[j] = swap
	var arrow_length: Vector2i = spec["arrow_length"]
	for direction in directions:
		var ray := _ray(head, direction, size)
		if ray.any(func(cell): return occupied.has(cell)):
			continue
		var length := rng.randi_range(arrow_length.x, arrow_length.y)
		var tail := _walk_tail(head, direction, length, size, occupied, ray, arrows, spec, rng)
		if tail.size() + 1 < arrow_length.x:
			continue
		arrows[head] = direction
		tails[head] = tail
		occupied[head] = true
		for cell in tail:
			occupied[cell] = true
		return true
	return false

## A random walk behind the head through empty cells, never onto the arrow's
## own forward ray or back onto itself, stopping at `length` cells (head
## included) or a dead end. While more arrows are playable than the cap
## allows, steps that land on a currently playable arrow's ray are preferred,
## which blocks it; the cap itself is enforced on the measured result.
static func _walk_tail(head: Vector2i, direction: int, length: int, size: Vector2i, occupied: Dictionary,
		own_ray: Array[Vector2i], arrows: Dictionary, spec: Dictionary, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var tail: Array[Vector2i] = []
	var first := head - PuzzleDefinition.direction_vector(direction)
	if length < 2 or not _free(first, size, occupied) :
		return tail
	var blocked_rays := {}
	for cell in own_ray:
		blocked_rays[cell] = true
	var steer := _playable_rays(arrows, occupied, size, spec["cap"])
	var shape := {head: true}
	var current := first
	tail.append(current)
	shape[current] = true
	while tail.size() + 1 < length:
		var options: Array[Vector2i] = []
		for step in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var next: Vector2i = current + step
			if _free(next, size, occupied) and not shape.has(next) and not blocked_rays.has(next):
				options.append(next)
		if options.is_empty():
			break
		var preferred := options.filter(func(cell): return steer.has(cell))
		var pool: Array = preferred if not preferred.is_empty() else options
		current = pool[rng.randi_range(0, pool.size() - 1)]
		tail.append(current)
		shape[current] = true
	return tail

## Cells on the rays of arrows that are currently playable, when more of them
## are playable than the cap allows; empty otherwise (no steering needed).
static func _playable_rays(arrows: Dictionary, occupied: Dictionary, size: Vector2i, cap: int) -> Dictionary:
	if cap < 0:
		return {}
	var rays := {}
	var playable := 0
	for head in arrows.keys():
		var ray := _ray(head, arrows[head], size)
		if ray.any(func(cell): return occupied.has(cell)):
			continue
		playable += 1
		for cell in ray:
			rays[cell] = true
	return rays if playable > cap else {}

static func _ray(head: Vector2i, direction: int, size: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var step := PuzzleDefinition.direction_vector(direction)
	var cell := head + step
	while cell.x >= 0 and cell.x < size.x and cell.y >= 0 and cell.y < size.y:
		cells.append(cell)
		cell += step
	return cells

static func _free(cell: Vector2i, size: Vector2i, occupied: Dictionary) -> bool:
	return cell.x >= 0 and cell.x < size.x and cell.y >= 0 and cell.y < size.y and not occupied.has(cell)

## Cells of a board of `size` that lie inside `shape`, as a set, in row order.
## The shape is centred on the board and stretched to fill it.
static func shape_mask(shape: String, size: Vector2i) -> Dictionary:
	var polygon := _shape_polygon(shape)
	var cells := {}
	for y in range(size.y):
		for x in range(size.x):
			# Cell centre in [-1, 1] on both axes, y pointing up.
			var p := Vector2((x + 0.5) / size.x * 2.0 - 1.0, 1.0 - (y + 0.5) / size.y * 2.0)
			var inside := false
			match shape:
				"rectangle":
					inside = true
				"diamond":
					inside = absf(p.x) + absf(p.y) <= 1.0
				"circle":
					inside = p.length_squared() <= 1.0
				"heart":
					var hx := p.x * 1.25
					var hy := p.y * 1.3 + 0.25
					inside = pow(hx * hx + hy * hy - 1.0, 3.0) - hx * hx * hy * hy * hy <= 0.0
				"cross":
					inside = absf(p.x) <= 0.36 or absf(p.y) <= 0.36
				_:
					inside = Geometry2D.is_point_in_polygon(p, polygon)
			if inside:
				cells[Vector2i(x, y)] = true
	return cells

## Outline of the polygon shapes, in the same [-1, 1] space; empty otherwise.
static func _shape_polygon(shape: String) -> PackedVector2Array:
	var points := PackedVector2Array()
	match shape:
		"star":
			for i in range(10):
				var radius := 1.0 if i % 2 == 0 else 0.45
				var angle := PI / 2.0 + i * PI / 5.0
				points.append(Vector2(cos(angle), sin(angle)) * radius + Vector2(0.0, -0.08))
		"hexagon":
			for i in range(6):
				var angle := i * PI / 3.0
				points.append(Vector2(cos(angle), sin(angle) / 0.866))
		"arrowhead":
			points = PackedVector2Array([Vector2(0.0, 1.0), Vector2(0.9, -0.75), Vector2(0.0, -0.25), Vector2(-0.9, -0.75)])
	return points

## Knot placement (gen3). Arrows are still placed in reverse solve order with
## a clear forward ray, so the board is solvable by construction, but:
## - arrows use only cells inside the shape;
## - long arrows come first: the length starts at arrow_length's maximum and
##   steps down one cell only when no arrow of that length fits anywhere,
##   down to its minimum, so the gaps fill with short arrows last;
## - each arrow is chosen from `greedy` free heads, innermost first (with
##   seeded jitter), as the one whose best tail blocks the most free arrows,
##   then hugs placed cells and the shape edge most.
## Growing from the centre out keeps the outer cells' lines to the edge clear.
## Null if no arrow could be placed.
static func _build_knot(size: Vector2i, limit: int, spec: Dictionary, rng: RandomNumberGenerator) -> PuzzleDefinition:
	var mask := shape_mask(spec["shape"], size)
	var center := Vector2((size.x - 1) / 2.0, (size.y - 1) / 2.0)
	var jitter: float = spec["jitter"]
	var greedy: int = spec["greedy"]
	var lengths: Vector2i = spec["arrow_length"]
	var occupied := {}
	var arrows := {}
	var tails := {}
	# head -> the length it failed at; it keeps failing at that length or more,
	# since occupancy only grows.
	var dead := {}
	var length: int = lengths.y
	while length >= lengths.x and arrows.size() < limit:
		var keyed: Array = []
		for cell in mask.keys():
			if not occupied.has(cell) and int(dead.get(cell, length + 1)) > length:
				keyed.append([Vector2(cell).distance_to(center) + rng.randf() * jitter, cell])
		keyed.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and PuzzleDefinition.head_less_than(a[1], b[1])))
		var free_rays := _free_rays(arrows, occupied, size)
		var best: Dictionary = {}
		var tried := 0
		for item in keyed:
			var head: Vector2i = item[1]
			var proposal := _propose_knot(head, length, size, mask, occupied, free_rays, rng)
			if proposal.is_empty():
				dead[head] = length
				continue
			tried += 1
			if best.is_empty() or proposal["key"] > best["key"]:
				best = proposal
			if tried >= greedy:
				break
		if best.is_empty():
			length -= 1
			continue
		var head: Vector2i = best["head"]
		arrows[head] = best["direction"]
		tails[head] = best["tail"]
		occupied[head] = true
		for cell in best["tail"]:
			occupied[cell] = true
	if arrows.is_empty():
		return null
	return PuzzleDefinition.new(size.x, size.y, arrows, tails)

## The best arrow of exactly `length` cells with its head here:
## {key, head, direction, tail}, or {} when none fits.
static func _propose_knot(head: Vector2i, length: int, size: Vector2i, mask: Dictionary, occupied: Dictionary,
		free_rays: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var best: Dictionary = {}
	for direction in [PuzzleDefinition.Direction.UP, PuzzleDefinition.Direction.DOWN,
			PuzzleDefinition.Direction.LEFT, PuzzleDefinition.Direction.RIGHT]:
		var ray := _ray(head, direction, size)
		if ray.any(func(cell): return occupied.has(cell)):
			continue
		var own_ray := {}
		for cell in ray:
			own_ray[cell] = true
		for attempt in range(KNOT_TAIL_TRIES):
			var tail := _walk_knot_tail(head, direction, length, mask, occupied, own_ray, free_rays, rng)
			if tail.size() + 1 < length:
				continue
			var blocked := {}
			var cells: Array[Vector2i] = [head]
			cells.append_array(tail)
			for cell in cells:
				for owner in free_rays.get(cell, []):
					blocked[owner] = true
			var hug := 0
			for cell in tail:
				for step in STEPS:
					var neighbour: Vector2i = cell + step
					if not mask.has(neighbour) or occupied.has(neighbour):
						hug += 1
			var key := blocked.size() * 100000.0 + hug * 10.0 + rng.randf()
			if best.is_empty() or key > best["key"]:
				best = {"key": key, "head": head, "direction": direction, "tail": tail}
	return best

## A weighted random walk behind the head inside the shape, never onto the
## arrow's own ray or itself. Steps onto a free arrow's ray (blocking it) and
## steps next to placed cells or the shape edge are preferred.
static func _walk_knot_tail(head: Vector2i, direction: int, length: int, mask: Dictionary, occupied: Dictionary,
		own_ray: Dictionary, free_rays: Dictionary, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var tail: Array[Vector2i] = []
	var current: Vector2i = head - PuzzleDefinition.direction_vector(direction)
	if not mask.has(current) or occupied.has(current):
		return tail
	var body := {head: true, current: true}
	tail.append(current)
	while tail.size() + 1 < length:
		var options: Array[Vector2i] = []
		var weights: Array[float] = []
		var total := 0.0
		for step in STEPS:
			var next: Vector2i = current + step
			if not mask.has(next) or occupied.has(next) or body.has(next) or own_ray.has(next):
				continue
			var weight := 1.0
			if free_rays.has(next):
				weight += 4.0
			for around in STEPS:
				var neighbour: Vector2i = next + around
				if not mask.has(neighbour) or occupied.has(neighbour):
					weight += 1.0
			options.append(next)
			weights.append(weight)
			total += weight
		if options.is_empty():
			break
		var pick := rng.randf() * total
		var index := 0
		while index < options.size() - 1 and pick > weights[index]:
			pick -= weights[index]
			index += 1
		current = options[index]
		tail.append(current)
		body[current] = true
	return tail

## cell -> heads of the arrows that are free now and whose ray crosses it.
static func _free_rays(arrows: Dictionary, occupied: Dictionary, size: Vector2i) -> Dictionary:
	var rays := {}
	for head in arrows.keys():
		var ray := _ray(head, arrows[head], size)
		if ray.any(func(cell): return occupied.has(cell)):
			continue
		for cell in ray:
			if not rays.has(cell):
				rays[cell] = []
			rays[cell].append(head)
	return rays

## Measures a candidate with the analyzer. Empty when the board is invalid or
## unsolvable (never expected, since construction guarantees both). Each
## profiled metric outside its range adds its distance, relative to the
## bound, to the score; exceeding the playable cap is scored the same way.
static func _score(definition: PuzzleDefinition, spec: Dictionary) -> Dictionary:
	var analysis := PuzzleAnalyzer.analyze(definition)
	if not analysis["valid"] or not analysis["solvable"]:
		return {}
	var metrics := {}
	var misses: Array = []
	var score := 0.0
	var ranges: Dictionary = spec["ranges"]
	if KNOT_METRICS.any(func(key): return ranges.has(key)):
		analysis["knot"] = PuzzleAnalyzer.measure_knot(definition)
	for key in METRICS.keys():
		if not ranges.has(key) and not (key == "initial_playable" and spec["cap"] >= 0):
			continue
		var value = analysis[METRICS[key][0]][METRICS[key][1]]
		metrics[key] = value
		if ranges.has(key):
			var low = ranges[key][0]
			var high = ranges[key][1]
			if value < low or value > high:
				var bound = low if value < low else high
				score += absf(float(value) - float(bound)) / maxf(1.0, absf(float(bound)))
				misses.append({"metric": key, "value": value, "min": low, "max": high})
	var cap: int = spec["cap"]
	if cap >= 0 and metrics["initial_playable"] > cap:
		score += float(metrics["initial_playable"] - cap) / float(cap)
		misses.append({"metric": "initial_playable_cap", "value": metrics["initial_playable"], "min": 1, "max": cap})
	return {"metrics": metrics, "misses": misses, "score": score}
