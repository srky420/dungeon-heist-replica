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


## Blocks arrows and sight. Ledges and pits only stop feet.
func opaque(c: Vector2i) -> bool:
	return gen.val(c) == DungeonGen.ROCK or blocked.has(c)


func opaque_at(p: Vector2) -> bool:
	return opaque(cell(p))


func pit_at(p: Vector2) -> bool:
	return gen.val(cell(p)) == DungeonGen.PIT


func region_at(p: Vector2) -> int:
	var c := cell(p)
	if c.x < 0 or c.y < 0 or c.x >= gen.w or c.y >= gen.h:
		return -1
	return gen.region[c.y * gen.w + c.x]


func room_at(p: Vector2) -> DungeonGen.Room:
	var r := region_at(p)
	return gen.rooms[r] if r >= 0 and r < 100 else null


func _bad(p: Vector2, fly: bool) -> bool:
	var c := cell(p)
	return solid(c) and not (fly and gen.val(c) == DungeonGen.PIT)


func _box_free(p: Vector2, r: float, fly: bool) -> bool:
	return not (_bad(p + Vector2(-r, -r), fly) or _bad(p + Vector2(r, -r), fly) or _bad(p + Vector2(-r, r), fly) or _bad(p + Vector2(r, r), fly))


## Slide a small box through the world. Returns [new position, hit x, hit y]. `fly` crosses pits.
func move(p: Vector2, motion: Vector2, r := 5.0, fly := false) -> Array:
	r = minf(r, 7.0)
	var steps := maxi(1, ceili(motion.length() / 6.0))
	var s := motion / steps
	var hx := false
	var hy := false
	for i in steps:
		var stuck := not _box_free(p, r, fly)
		var nx := p + Vector2(s.x, 0)
		if _box_free(nx, r, fly) or stuck and not _bad(nx, fly): p = nx
		else: hx = true
		var ny := p + Vector2(0, s.y)
		if _box_free(ny, r, fly) or stuck and not _bad(ny, fly): p = ny
		else: hy = true
	return [p, hx, hy]


## Can an arrow get from a to b?
func sees(a: Vector2, b: Vector2) -> bool:
	return _line(a, b, false)


## Can someone walk straight from a to b?
func walkable(a: Vector2, b: Vector2) -> bool:
	return _line(a, b, true)


func _line(a: Vector2, b: Vector2, feet: bool) -> bool:
	var d := b - a
	var n := ceili(d.length() / 7.0)
	for i in range(1, n):
		var c := cell(a + d * (float(i) / n))
		if solid(c) if feet else opaque(c):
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


## The pack's stone is five browns. Each theme swaps them for its own ramp, so one tileset gives very different places.
const STONE := {"222222": 0, "333333": 1, "483b3a": 2, "775c55": 3, "aa8d7a": 4, "d3bfa9": 5}
var _sheet: Image


func _recolor(names: Array, ramp: Array) -> void:
	for n: String in names:
		var r := _src(n)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var k := _sheet.get_pixel(x, y)
				if k.a > 0.5:
					var i: int = STONE.get(k.to_html(false), -1)
					if i >= 0: _sheet.set_pixel(x, y, Color(ramp[i]))


func _tint(names: Array, col: Color) -> void:
	for n: String in names:
		var r := _src(n)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var k := _sheet.get_pixel(x, y)
				if k.a > 0.5:
					_sheet.set_pixel(x, y, col if k.v < 0.55 else col.lightened(0.3))


func _dull(n: String) -> void:
	var r := _src(n)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var k := _sheet.get_pixel(x, y)
			if k.a > 0.5: _sheet.set_pixel(x, y, Color.from_hsv(k.h, k.s * 0.8, k.v * 0.5, k.a))


func _put(im: Image, n: String, p: Vector2i) -> void:
	var r := _src(n)
	im.blend_rect(_sheet, r, p)


func _paint() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = gen.rng.seed + 7
	_sheet = Art.image.duplicate()
	var floors := ["floor_1", "floor_2", "floor_3", "floor_4", "floor_5", "floor_6", "floor_7", "floor_8"]
	var ramp: Array = theme.stone
	_recolor(floors + ["wall_mid", "wall_hole_1", "wall_hole_2", "wall_top_mid", "edge_down", "stairs_1", "stairs_red_carpet_mid_1", "stairs_red_carpet_left_1",
		"stairs_red_carpet_right_1", "wall_pipe", "wall_sewer"], ramp)
	var growth := ["goo_overlay_top", "goo_overlay_left", "goo_overlay_right", "goo_overlay_bottom"]
	if theme.has("growth"): _tint(growth, Color(theme.growth))
	for n: String in AtlasData.R: # the pack's carpets glow under torchlight, so mute them
		if "_carpet_" in n and not n.begins_with("stairs"): _dull(n)
	var ground := Image.create_empty(gen.w * T, gen.h * T, false, Image.FORMAT_RGBA8)
	var over := Image.create_empty(gen.w * T, gen.h * T, false, Image.FORMAT_RGBA8)
	var rim: Array[Color] = [Color(ramp[5]), Color(ramp[4]), Color(ramp[4]), Color(ramp[0])]
	for y in gen.h:
		for x in gen.w:
			var c := Vector2i(x, y)
			var p := c * T
			match gen.val(c):
				DungeonGen.FLOOR:
					if gen.stairs.has(c):
						ground.blit_rect(_sheet, _src("stairs_1"), p)
						continue
					var f: String = floors[0] if rng.randf() < 0.87 else floors[rng.randi_range(1, 7)]
					ground.blit_rect(_sheet, _src(f), p)
					var up := gen.val(c + Vector2i.UP)
					if up == DungeonGen.ROCK or up == DungeonGen.LEDGE: # soft shadow under walls
						for sy in 5:
							for sx in T:
								var q := p + Vector2i(sx, sy)
								ground.set_pixelv(q, ground.get_pixelv(q).darkened(0.4 - sy * 0.07))
				DungeonGen.LEDGE:
					ground.blit_rect(_sheet, _src("wall_mid"), p)
					for k in 3: # a bright lip makes the drop read at a glance
						ground.fill_rect(Rect2i(p + Vector2i(0, k), Vector2i(T, 1)), [Color(ramp[5]), Color(ramp[4]), Color(ramp[0])][k])
				DungeonGen.PIT:
					ground.fill_rect(Rect2i(p, Vector2i(T, T)), Color("07060a"))
					if gen.val(c + Vector2i.UP) != DungeonGen.PIT:
						ground.blit_rect(_sheet, _src("wall_mid"), p)
						for sy in T:
							for sx in T:
								var q := p + Vector2i(sx, sy)
								ground.set_pixelv(q, ground.get_pixelv(q).lerp(Color("07060a"), clampf(0.25 + sy / 13.0, 0, 1)))
						ground.fill_rect(Rect2i(p, Vector2i(T, 1)), Color(ramp[4]))
					for side: int in [-1, 1]:
						if gen.val(c + Vector2i(side, 0)) != DungeonGen.PIT:
							ground.fill_rect(Rect2i(p + Vector2i(0 if side < 0 else T - 1, 0), Vector2i(1, T)), Color(ramp[3]))
				_:
					if gen.val(c + Vector2i.DOWN) != DungeonGen.ROCK:
						var r := rng.randf()
						var n := "wall_mid"
						if r < 0.05: n = "wall_hole_1"
						elif r < 0.09: n = "wall_hole_2"
						elif theme.get("pipes", false) and r < 0.16: n = "wall_pipe"
						elif theme.get("pipes", false) and r < 0.2: n = "wall_sewer"
						ground.blit_rect(_sheet, _src(n), p)
					else:
						_paint_void(over, c, rim)
	_dress(ground, rng, growth)
	_chunks(ground, -20)
	overhead = _chunks(over, 5)


## Moss, frost or soot creeping in from the walls, and carpets where someone once cared.
func _dress(im: Image, rng: RandomNumberGenerator, growth: Array) -> void:
	if theme.has("growth"):
		var amount: float = theme.get("growth_amount", 0.12)
		for y in range(1, gen.h - 2):
			for x in range(1, gen.w - 2):
				var c := Vector2i(x, y)
				if not gen.at(c) or gen.stairs.has(c) or rng.randf() > amount: continue
				if not gen.at(c + Vector2i.UP) and gen.at(c + Vector2i(1, 0)) and gen.at(c + Vector2i(0, 1)) and gen.at(c + Vector2i(1, 1)): _put(im, growth[0], c * T)
				elif not gen.at(c + Vector2i.LEFT) and gen.at(c + Vector2i(1, 0)) and gen.at(c + Vector2i(0, 1)) and gen.at(c + Vector2i(1, 1)): _put(im, growth[1], c * T)
				elif not gen.at(c + Vector2i.DOWN) and gen.at(c + Vector2i(1, 0)) and gen.at(c + Vector2i(0, -1)) and gen.at(c + Vector2i(1, -1)): _put(im, growth[3], (c + Vector2i.UP) * T)
				elif not gen.at(c + Vector2i.RIGHT) and gen.at(c + Vector2i(-1, 0)) and gen.at(c + Vector2i(0, 1)) and gen.at(c + Vector2i(-1, 1)): _put(im, growth[2], (c + Vector2i.LEFT) * T)
	for r in gen.rooms:
		var m := r.center()
		var red: bool = theme.get("carpet", "gray") == "red"
		match r.type:
			"start": _carpet(im, Rect2i(m - Vector2i(2, 2), Vector2i(5, 5)), "red" if red else "gray")
			"camp": _carpet(im, Rect2i(m + Vector2i(-6, -4), Vector2i(4, 3)), "red")
			"treasure": _carpet(im, Rect2i(m - Vector2i(1, 1), Vector2i(3, 3)), "red")
			"fight":
				if red: _carpet(im, Rect2i(r.rect.position.x + 1, m.y - 1, r.rect.size.x - 2, 3), "red")
			"boss":
				if gen.stairs.is_empty() or not red: continue
				_carpet(im, Rect2i(m.x - 1, r.rect.position.y + 1, 3, r.rect.size.y - 2), "red")


func _carpet(im: Image, r: Rect2i, col: String) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, y)
			if not gen.at(c): continue
			if gen.stairs.has(c):
				if col == "red": im.blit_rect(_sheet, _src("stairs_red_carpet_%s_1" % ("left" if x == r.position.x else ("right" if x == r.end.x - 1 else "mid"))), c * T)
				continue
			var v := "top" if y == r.position.y else ("bottom" if y == r.end.y - 1 else "mid")
			var u := "_left" if x == r.position.x else ("_right" if x == r.end.x - 1 else "_mid")
			var n := "%s_carpet_%s%s" % [col, v, u]
			if v == "mid" and u == "_mid": n = col + "_carpet_middle"
			_put(im, n, c * T)


func _paint_void(im: Image, c: Vector2i, rim: Array[Color]) -> void:
	var near := false
	var o := {}
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var d := Vector2i(dx, dy)
			o[d] = gen.val(c + d) != DungeonGen.ROCK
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
				im.set_pixel(p.x + x, p.y + y, rim[k])
			elif k == 4:
				im.set_pixel(p.x + x, p.y + y, rim[3])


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
