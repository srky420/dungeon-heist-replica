class_name DungeonGen
extends RefCounted
## Builds a level from a seed. Pure data, no nodes, so the same seed always gives the same dungeon.
##
## The shape follows a plan, not chance:  start -> gentle fight -> harder fight -> camp (rest, shop) -> boss
## Optional rooms (treasure, shrine, challenge) hang off the main path: a detour is always a choice, and it always pays.

const CELL := Vector2i(30, 22)
const GRID := Vector2i(5, 4)
enum { ROCK, FLOOR, LEDGE, PIT }

class Room:
	var id := 0
	var cell := Vector2i.ZERO
	var rect := Rect2i()
	var type := "fight" ## start fight camp boss treasure shrine challenge
	var tier := 1
	var links: Array[int] = []
	var gates: Array = [] ## each: Array[Vector2i] of floor cells across one doorway
	var side := false
	var visited := false
	var cleared := false

	func center() -> Vector2i:
		return rect.position + rect.size / 2

	func locks() -> bool: ## has gates that can shut
		return type in ["fight", "boss", "challenge"]

var w := CELL.x * GRID.x + 6
var h := CELL.y * GRID.y + 8
var floor_map := PackedByteArray()
var region := PackedInt32Array() ## room id, or 100+n for corridors, -1 for rock
var rooms: Array[Room] = []
var stairs := {} ## cells drawn as steps
var decor: Array = [] ## [kind, cell, room id] for pillars, crates, spikes and torches
var corridors := 0
var rng := RandomNumberGenerator.new()


func val(c: Vector2i) -> int:
	return floor_map[c.y * w + c.x] if c.x >= 0 and c.y >= 0 and c.x < w and c.y < h else ROCK


func at(c: Vector2i) -> bool:
	return val(c) == FLOOR


func generate(seed_value: int, plan: Dictionary, last: bool) -> DungeonGen:
	rng.seed = seed_value
	floor_map.resize(w * h)
	region.resize(w * h)
	region.fill(-1)
	var main := ["start"]
	for i in plan.fights: main.append("fight")
	if plan.fights > 0: main.append("camp")
	main.append("boss")
	_layout(main, plan.side)
	for r in rooms:
		_carve_room(r, last)
	var done := {}
	for r in rooms:
		for l in r.links:
			var k := Vector2i(mini(r.id, l), maxi(r.id, l))
			if not done.has(k):
				done[k] = true
				_carve_corridor(rooms[k.x], rooms[k.y])
	for r in rooms:
		_find_gates(r)
	return self


func _layout(main: Array, side: int) -> void:
	var dirs: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
	var kinds := ["treasure", "challenge", "shrine"]
	if main.size() <= 2: kinds = ["treasure"]
	for attempt in 200: # keep trying until the path and every side room fit
		rooms.clear()
		var used := {}
		var path: Array[Vector2i] = [Vector2i(rng.randi() % GRID.x, rng.randi() % GRID.y)]
		while path.size() < main.size():
			var opts: Array[Vector2i] = []
			for d in dirs:
				var n := path[-1] + d
				if Rect2i(Vector2i.ZERO, GRID).has_point(n) and not path.has(n): opts.append(n)
			if opts.is_empty(): break
			path.append(opts[rng.randi() % opts.size()])
		if path.size() < main.size(): continue
		var fights := 0
		for i in path.size():
			var r := _add_room(path[i], used, main[i])
			if main[i] == "fight":
				fights += 1
				r.tier = mini(fights, 2)
			if i > 0: _link(rooms[i - 1], r)
		var pool := kinds.duplicate()
		var made := 0
		for t in 60:
			if made >= side: break
			var from: Room = rooms[rng.randi() % main.size()]
			if from.type in ["boss", "camp"]: continue # the camp stays quiet
			var n := from.cell + dirs[rng.randi() % 4]
			if not Rect2i(Vector2i.ZERO, GRID).has_point(n) or used.has(n): continue
			if pool.is_empty(): pool = kinds.duplicate()
			var kind: String = pool.pop_front()
			var r := _add_room(n, used, kind)
			r.side = true
			r.tier = 2
			_link(from, r)
			made += 1
		if made >= side: return


func _add_room(cell: Vector2i, used: Dictionary, type: String) -> Room:
	var r := Room.new()
	r.id = rooms.size()
	r.cell = cell
	r.type = type
	used[cell] = r.id
	rooms.append(r)
	return r


func _link(a: Room, b: Room) -> void:
	a.links.append(b.id)
	b.links.append(a.id)


var _recent: Array[String] = []

func _pick_fight(tier: int) -> Array:
	var opts := Rooms.FIGHTS.filter(func(f: Dictionary) -> bool: return f.tier == tier and not _recent.has(f.n))
	if opts.is_empty(): opts = Rooms.FIGHTS
	var f: Dictionary = opts[rng.randi() % opts.size()]
	_recent.append(f.n)
	return Rooms.mirrored(f.map, rng)


func _carve_room(r: Room, last: bool) -> void:
	var map: Array
	match r.type:
		"start": map = Rooms.START
		"camp": map = Rooms.CAMP
		"treasure": map = Rooms.TREASURE
		"shrine": map = Rooms.SHRINE
		"boss": map = Rooms.VAULT if last else Rooms.mirrored(Rooms.BOSS[rng.randi() % Rooms.BOSS.size()], rng)
		_: map = _pick_fight(r.tier)
	var size := Vector2i((map[0] as String).length(), map.size())
	var c := Vector2i(3, 5) + r.cell * CELL + CELL / 2
	if r.type != "boss":
		c += Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
	r.rect = Rect2i(c - size / 2, size)
	for y in size.y:
		for x in size.x:
			var p := r.rect.position + Vector2i(x, y)
			var ch: String = map[y][x]
			var v := FLOOR
			match ch:
				"#": continue
				"=": v = LEDGE
				"o": v = PIT
				"s": stairs[p] = true
				"P": decor.append(["pillar", p, r.id])
				"c": decor.append(["crate", p, r.id])
				"^": decor.append(["spikes", p, r.id])
				"t": decor.append(["torch", p, r.id])
			floor_map[p.y * w + p.x] = v
			region[p.y * w + p.x] = r.id


func _fill(r: Rect2i, reg: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := y * w + x
			if floor_map[i] == ROCK:
				floor_map[i] = FLOOR
				region[i] = reg


func _carve_corridor(a: Room, b: Room) -> void:
	var reg := 100 + corridors
	corridors += 1
	if a.cell.y == b.cell.y:
		var l := a if a.cell.x < b.cell.x else b
		var r := b if l == a else a
		var y := l.center().y # rooms on a row line up within a couple of tiles, so halls stay straight
		_fill(Rect2i(l.rect.end.x, y - 1, r.rect.position.x - l.rect.end.x, 3), reg)
	else:
		var t := a if a.cell.y < b.cell.y else b
		var m := b if t == a else a
		var x := t.center().x
		var y1 := t.rect.end.y
		var y2 := m.rect.position.y
		_fill(Rect2i(x - 1, y1, 3, y2 - y1), reg)
		if y2 - y1 >= 5: # long drops become a flight of stairs
			for k in 3:
				for dx in [-1, 0, 1]:
					stairs[Vector2i(x + dx, (y1 + y2) / 2 - 1 + k)] = true


func _find_gates(r: Room) -> void:
	var ring := r.rect.grow(1)
	var sides := [[], [], [], []]
	for x in range(ring.position.x + 1, ring.end.x - 1):
		if at(Vector2i(x, ring.position.y)): sides[0].append(Vector2i(x, ring.position.y))
		if at(Vector2i(x, ring.end.y - 1)): sides[1].append(Vector2i(x, ring.end.y - 1))
	for y in range(ring.position.y + 1, ring.end.y - 1):
		if at(Vector2i(ring.position.x, y)): sides[2].append(Vector2i(ring.position.x, y))
		if at(Vector2i(ring.end.x - 1, y)): sides[3].append(Vector2i(ring.end.x - 1, y))
	for s: Array in sides:
		if not s.is_empty():
			r.gates.append(s)
