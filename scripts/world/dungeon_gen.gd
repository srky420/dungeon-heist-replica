class_name DungeonGen
extends RefCounted
## Builds a floor from a seed. Pure data, no nodes, so the same seed always gives the same dungeon.
## Rooms sit on a coarse grid. A main path runs start -> boss, then side rooms (treasure, shop, elite) hang off it.

const CELL := Vector2i(32, 23)
const GRID := Vector2i(5, 4)

class Room:
	var id := 0
	var cell := Vector2i.ZERO
	var rect := Rect2i()
	var type := "combat" ## start combat elite treasure shop boss
	var links: Array[int] = []
	var gates: Array = [] ## each: Array[Vector2i] of floor cells across one doorway
	var depth := 0
	var visited := false
	var cleared := false

	func center() -> Vector2i:
		return rect.position + rect.size / 2

var w := CELL.x * GRID.x + 6
var h := CELL.y * GRID.y + 8
var floor_map := PackedByteArray()
var region := PackedInt32Array() ## room id, or 100+n for corridors, -1 for rock
var rooms: Array[Room] = []
var corridors := 0
var rng := RandomNumberGenerator.new()


func at(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h and floor_map[c.y * w + c.x] == 1


func generate(seed_value: int, floor_num: int, plan: Dictionary) -> DungeonGen:
	rng.seed = seed_value
	floor_map.resize(w * h)
	region.resize(w * h)
	region.fill(-1)
	if plan.path > 0:
		_layout(plan.path, plan.side)
	else:
		_layout(5 + mini(floor_num, 2), 3 + mini(floor_num, 2))
	for r in rooms:
		_carve_room(r)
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


func _layout(path_len: int, branches: int) -> void:
	var used := {}
	var path: Array[Vector2i] = []
	while path.size() < path_len: # random self-avoiding walk, retried until it fits
		path = [Vector2i(rng.randi() % GRID.x, rng.randi() % GRID.y)]
		while path.size() < path_len:
			var opts: Array[Vector2i] = []
			for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
				var n: Vector2i = path[-1] + d
				if Rect2i(Vector2i.ZERO, GRID).has_point(n) and not path.has(n):
					opts.append(n)
			if opts.is_empty():
				break
			path.append(opts[rng.randi() % opts.size()])
	for i in path.size():
		var r := _add_room(path[i], used)
		r.depth = i
		r.type = "start" if i == 0 else ("boss" if i == path.size() - 1 else "combat")
		if i > 0:
			_link(rooms[i - 1], r)
	var kinds := ["treasure", "shop", "elite", "combat", "treasure"]
	var tries := 0
	var made := 0
	while made < branches and tries < 200:
		tries += 1
		var from: Room = rooms[rng.randi() % rooms.size()]
		if from.type in ["boss", "treasure", "shop"]:
			continue
		var d: Vector2i = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN][rng.randi() % 4]
		var n := from.cell + d
		if not Rect2i(Vector2i.ZERO, GRID).has_point(n) or used.has(n):
			continue
		var r := _add_room(n, used)
		r.type = kinds[made]
		r.depth = from.depth + 1
		_link(from, r)
		made += 1
	for r in rooms: # a few loops, so there is more than one way round
		for o in rooms:
			if o.id > r.id and (o.cell - r.cell).length_squared() == 1 and not r.links.has(o.id):
				if r.type in ["combat", "elite", "start"] and o.type in ["combat", "elite", "start"] and rng.randf() < 0.3:
					_link(r, o)


func _add_room(cell: Vector2i, used: Dictionary) -> Room:
	var r := Room.new()
	r.id = rooms.size()
	r.cell = cell
	used[cell] = r.id
	rooms.append(r)
	return r


func _link(a: Room, b: Room) -> void:
	a.links.append(b.id)
	b.links.append(a.id)


func _carve_room(r: Room) -> void:
	var size := Vector2i(rng.randi_range(17, 23), rng.randi_range(11, 15))
	match r.type:
		"start", "shop", "treasure": size = Vector2i(rng.randi_range(13, 15), rng.randi_range(9, 11))
		"boss": size = Vector2i(25, 17)
	var c := Vector2i(3, 5) + r.cell * CELL + CELL / 2
	c += Vector2i(rng.randi_range(-2, 2), rng.randi_range(-1, 1)) if r.type != "boss" else Vector2i.ZERO
	r.rect = Rect2i(c - size / 2, size)
	_fill(r.rect, 1, r.id)
	if r.type in ["start", "shop", "treasure", "boss"]:
		if r.type == "boss":
			_cut_corners(r.rect, 2)
		return
	match rng.randi() % 7:
		0: _cut_corners(r.rect, 3)
		1: # four pillars
			for p: Vector2i in [Vector2i(4, 3), Vector2i(size.x - 6, 3), Vector2i(4, size.y - 5), Vector2i(size.x - 6, size.y - 5)]:
				_fill(Rect2i(r.rect.position + p, Vector2i(2, 2)), 0, -1)
		2: # central block
			_fill(Rect2i(r.center() - Vector2i(2, 1), Vector2i(5, 3)), 0, -1)
		3: # two walls
			_fill(Rect2i(r.rect.position + Vector2i(5, size.y / 2 - 1), Vector2i(3, 2)), 0, -1)
			_fill(Rect2i(r.rect.position + Vector2i(size.x - 8, size.y / 2 - 1), Vector2i(3, 2)), 0, -1)
		4:
			_cut_corners(r.rect, 2)
			_fill(Rect2i(r.center() - Vector2i(1, 1), Vector2i(2, 2)), 0, -1)
		5: # L blocks
			_fill(Rect2i(r.rect.position + Vector2i(4, 3), Vector2i(4, 2)), 0, -1)
			_fill(Rect2i(r.rect.end - Vector2i(8, 5), Vector2i(4, 2)), 0, -1)


func _cut_corners(r: Rect2i, k: int) -> void:
	for y in k:
		for x in k:
			if x + y < k:
				for c: Vector2i in [r.position + Vector2i(x, y), Vector2i(r.end.x - 1 - x, r.position.y + y),
						Vector2i(r.position.x + x, r.end.y - 1 - y), r.end - Vector2i(1 + x, 1 + y)]:
					_fill(Rect2i(c, Vector2i.ONE), 0, -1)


func _fill(r: Rect2i, v: int, reg: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := y * w + x
			if v == 1 and floor_map[i] == 1:
				continue
			floor_map[i] = v
			region[i] = reg


func _carve_corridor(a: Room, b: Room) -> void:
	var reg := 100 + corridors
	corridors += 1
	if a.cell.y == b.cell.y:
		var l := a if a.cell.x < b.cell.x else b
		var r := b if l == a else a
		var y1 := l.center().y
		var y2 := r.center().y
		var x1 := l.rect.end.x
		var x2 := r.rect.position.x - 1
		var mid := (x1 + x2) / 2
		if absi(y1 - y2) <= 2:
			y2 = y1
		_fill(Rect2i(x1, y1 - 1, mid - x1 + 2, 3), 1, reg)
		_fill(Rect2i(mid - 1, mini(y1, y2) - 1, 3, absi(y1 - y2) + 3), 1, reg)
		_fill(Rect2i(mid - 1, y2 - 1, x2 - mid + 2, 3), 1, reg)
	else:
		var t := a if a.cell.y < b.cell.y else b
		var m := b if t == a else a
		var x1 := t.center().x
		var x2 := m.center().x
		if absi(x1 - x2) <= 4:
			x2 = x1
		var y1 := t.rect.end.y
		var y2 := m.rect.position.y - 1
		var mid := (y1 + y2) / 2
		_fill(Rect2i(x1 - 1, y1, 3, mid - y1 + 2), 1, reg)
		_fill(Rect2i(mini(x1, x2) - 1, mid - 1, absi(x1 - x2) + 3, 3), 1, reg)
		_fill(Rect2i(x2 - 1, mid - 1, 3, y2 - mid + 2), 1, reg)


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
