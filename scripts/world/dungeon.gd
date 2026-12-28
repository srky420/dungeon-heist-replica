class_name Dungeon
extends Node2D
## Draws a generated floor, answers collision and path queries, and handles fog of war.

const T := 16
var gen: DungeonGen
var theme: Dictionary
var blocked := {} ## extra solid cells: closed gates, crates
var astar := AStarGrid2D.new()
var overhead: Node2D
var _fog_img: Image
var _fog_tex: ImageTexture
var _fog: Sprite2D
var _fading := {}
var _regions := {} ## region id -> Array[Vector2i]
var revealed := {}


func build(g: DungeonGen, th: Dictionary) -> void:
	gen = g
	theme = th
	for i in gen.region.size():
		var r := gen.region[i]
		if r >= 0:
			if not _regions.has(r):
				_regions[r] = []
			_regions[r].append(Vector2i(i % gen.w, i / gen.w))
	_paint()
	astar.region = Rect2i(0, 0, gen.w, gen.h)
	astar.cell_size = Vector2(T, T)
	astar.offset = Vector2(T, T) / 2
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in gen.h:
		for x in gen.w:
			if not gen.at(Vector2i(x, y)):
				astar.set_point_solid(Vector2i(x, y))
	_fog_img = Image.create_empty(gen.w, gen.h, false, Image.FORMAT_RGBA8)
	_fog_img.fill(Art.VOID)
	_fog_tex = ImageTexture.create_from_image(_fog_img)
	_fog = Sprite2D.new()
	_fog.texture = _fog_tex
	_fog.centered = false
	_fog.scale = Vector2(T, T)
	_fog.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fog.z_index = 20
	_fog.material = Art.unshaded
	add_child(_fog)


# --- queries ---------------------------------------------------------------

func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / T), floori(p.y / T))


func pos_of(c: Vector2i) -> Vector2:
	return Vector2(c) * T + Vector2(T, T) / 2


func solid(c: Vector2i) -> bool:
	return not gen.at(c) or blocked.has(c)


func solid_at(p: Vector2) -> bool:
	return solid(cell(p))


func region_at(p: Vector2) -> int:
	var c := cell(p)
	if c.x < 0 or c.y < 0 or c.x >= gen.w or c.y >= gen.h:
		return -1
	return gen.region[c.y * gen.w + c.x]


func room_at(p: Vector2) -> DungeonGen.Room:
	var r := region_at(p)
	return gen.rooms[r] if r >= 0 and r < 100 else null


func _box_free(p: Vector2, r: float) -> bool:
	return not (solid_at(p + Vector2(-r, -r)) or solid_at(p + Vector2(r, -r)) or solid_at(p + Vector2(-r, r)) or solid_at(p + Vector2(r, r)))


## Slide a small box through the world. Returns [new position, hit x, hit y].
func move(p: Vector2, motion: Vector2, r := 5.0) -> Array:
	r = minf(r, 7.0)
	var steps := maxi(1, ceili(motion.length() / 6.0))
	var s := motion / steps
	var hx := false
	var hy := false
	for i in steps:
		var nx := p + Vector2(s.x, 0)
		if _box_free(nx, r) or not _box_free(p, r) and not solid_at(nx): p = nx
		else: hx = true
		var ny := p + Vector2(0, s.y)
		if _box_free(ny, r) or not _box_free(p, r) and not solid_at(ny): p = ny
		else: hy = true
	return [p, hx, hy]


func sees(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var n := ceili(d.length() / 7.0)
	for i in range(1, n):
		if solid_at(a + d * (float(i) / n)):
			return false
	return true


func block(c: Vector2i, on: bool) -> void:
	if on: blocked[c] = true
	else: blocked.erase(c)
	if gen.at(c):
		astar.set_point_solid(c, on)


func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	return astar.get_point_path(nearest_free(cell(a)), nearest_free(cell(b)), true)


func nearest_free(c: Vector2i) -> Vector2i:
	if not solid(c):
		return c
	for r in range(1, 6):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if not solid(c + Vector2i(x, y)):
					return c + Vector2i(x, y)
	return Vector2i(clampi(c.x, 0, gen.w - 1), clampi(c.y, 0, gen.h - 1))


func random_spot(room: DungeonGen.Room, rng: RandomNumberGenerator, margin := 2) -> Vector2:
	var r := room.rect.grow(-margin)
	for i in 60:
		var c := Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1))
		if not solid(c) and not solid(c + Vector2i.UP) and not solid(c + Vector2i.DOWN):
			return pos_of(c)
	return pos_of(nearest_free(room.center()))


# --- fog -------------------------------------------------------------------

func reveal(region: int) -> void:
	if region < 0 or revealed.has(region):
		return
	revealed[region] = true
	for c: Vector2i in _regions.get(region, []):
		for y in range(-3, 2):
			for x in range(-1, 2):
				_fading[c + Vector2i(x, y)] = true


func _process(delta: float) -> void:
	if _fading.is_empty():
		return
	var done := []
	for c: Vector2i in _fading:
		if c.x < 0 or c.y < 0 or c.x >= gen.w or c.y >= gen.h:
			done.append(c)
			continue
		var col := _fog_img.get_pixelv(c)
		col.a = maxf(col.a - delta * 3.5, 0.0)
		_fog_img.set_pixelv(c, col)
		if col.a <= 0.0:
			done.append(c)
	for c in done:
		_fading.erase(c)
	_fog_tex.update(_fog_img)


# --- drawing ---------------------------------------------------------------

func _src(n: String) -> Rect2i:
	var r: Array = AtlasData.R[n]
	return Rect2i(r[0], r[1], r[2], r[3])


func _paint() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = gen.rng.seed + 7
	var ground := Image.create_empty(gen.w * T, gen.h * T, false, Image.FORMAT_RGBA8)
	var over := Image.create_empty(gen.w * T, gen.h * T, false, Image.FORMAT_RGBA8)
	var floors := ["floor_1", "floor_2", "floor_3", "floor_4", "floor_5", "floor_6", "floor_7", "floor_8"]
	# The rim colours come straight from the tileset's wall tops.
	var rim: Array[Color] = []
	for i in 4:
		rim.append(Art.image.get_pixel(40, 12 + i))
	for y in gen.h:
		for x in gen.w:
			var c := Vector2i(x, y)
			var p := c * T
			if gen.at(c):
				var f: String = floors[0] if rng.randf() < 0.87 else floors[rng.randi_range(1, 7)]
				ground.blit_rect(Art.image, _src(f), p)
				if not gen.at(c + Vector2i.UP): # soft shadow under walls
					for sy in 5:
						for sx in T:
							var q := p + Vector2i(sx, sy)
							ground.set_pixelv(q, ground.get_pixelv(q).darkened(0.4 - sy * 0.07))
			elif gen.at(c + Vector2i.DOWN):
				var r := rng.randf()
				var n := "wall_mid"
				if r < 0.05: n = "wall_hole_1"
				elif r < 0.09: n = "wall_hole_2"
				ground.blit_rect(Art.image, _src(n), p)
			else:
				_paint_void(over, c, rim)
	_chunks(ground, -20)
	overhead = _chunks(over, 5)


func _open(c: Vector2i) -> bool: # floor or a wall face
	return gen.at(c) or gen.at(c + Vector2i.DOWN)


func _paint_void(im: Image, c: Vector2i, rim: Array[Color]) -> void:
	var near := false
	var o := {}
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var d := Vector2i(dx, dy)
			o[d] = _open(c + d)
			near = near or o[d]
	var p := c * T
	im.fill_rect(Rect2i(p, Vector2i(T, T)), Art.VOID)
	if not near:
		return
	for y in T:
		for x in T:
			var k := 99
			if o[Vector2i(0, 1)]: k = mini(k, T - 1 - y)
			if o[Vector2i(0, -1)]: k = mini(k, y)
			if o[Vector2i(1, 0)]: k = mini(k, T - 1 - x)
			if o[Vector2i(-1, 0)]: k = mini(k, x)
			if o[Vector2i(1, 1)]: k = mini(k, maxi(T - 1 - x, T - 1 - y))
			if o[Vector2i(-1, 1)]: k = mini(k, maxi(x, T - 1 - y))
			if o[Vector2i(1, -1)]: k = mini(k, maxi(T - 1 - x, y))
			if o[Vector2i(-1, -1)]: k = mini(k, maxi(x, y))
			if k < 4:
				im.set_pixel(p.x + x, p.y + y, rim[3 - k])
			elif k == 4:
				im.set_pixel(p.x + x, p.y + y, Art.INK)


## Split into chunks because a 2D item can only be lit by a limited number of lights.
func _chunks(im: Image, z: int) -> Node2D:
	var root := Node2D.new()
	root.z_index = z
	add_child(root)
	var tex := ImageTexture.create_from_image(im)
	var s := 192
	for y in range(0, im.get_height(), s):
		for x in range(0, im.get_width(), s):
			var r := Rect2i(x, y, mini(s, im.get_width() - x), mini(s, im.get_height() - y))
			if z < 0 and not im.get_region(r).get_used_rect().has_area():
				continue
			var sp := Sprite2D.new()
			sp.texture = tex
			sp.region_enabled = true
			sp.region_rect = r
			sp.centered = false
			sp.position = Vector2(x, y)
			root.add_child(sp)
	return root
