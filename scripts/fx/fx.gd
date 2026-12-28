class_name Fx
extends Node2D
## Blood, sparks, shattering sprites, slashes, rings, damage numbers. Purely visual: never changes gameplay.

class Bit:
	var p := Vector2.ZERO
	var v := Vector2.ZERO
	var z := 0.0
	var vz := 0.0
	var c := Color.WHITE
	var s := 2.0
	var life := 1.0
	var drag := 2.0
	var grav := 420.0
	var stain := false
	var bounce := 0.4

class Layer extends Node2D:
	var bits: Array[Bit] = []
	var fx: Fx
	var limit := 1400

	func _process(d: float) -> void:
		if bits.is_empty():
			return
		var keep: Array[Bit] = []
		for b in bits:
			b.life -= d
			b.vz -= b.grav * d
			b.z += b.vz * d
			b.p += b.v * d
			b.v *= maxf(1.0 - b.drag * d, 0.0)
			if b.z <= 0.0 and b.vz < 0.0:
				b.z = 0.0
				if b.vz < -45.0 and b.bounce > 0.0:
					b.vz *= -b.bounce
					b.v *= 0.6
				else:
					b.vz = 0.0
					b.v *= 0.8
					if b.stain:
						fx.stain(b.p, b.s, b.c)
						continue
			if b.life > 0.0:
				keep.append(b)
		if keep.size() > limit:
			keep = keep.slice(keep.size() - limit)
		bits = keep
		queue_redraw()

	func _draw() -> void:
		for b in bits:
			var s := b.s if b.life > 0.15 else b.s * b.life / 0.15
			draw_rect(Rect2(b.p.x - s * 0.5, b.p.y - b.z - s * 0.5, s, s), b.c)


class StainChunk extends Node2D:
	var rects: Array[Rect2] = []
	var cols: Array[Color] = []

	func _draw() -> void:
		for i in rects.size():
			draw_rect(rects[i], cols[i])


class Overlay extends Node2D:
	## Things that are drawn as shapes: slashes, rings, lines, numbers.
	var items: Array[Dictionary] = []

	func _process(d: float) -> void:
		if items.is_empty():
			return
		for i in items:
			i.t += d
		items = items.filter(func(i: Dictionary) -> bool: return i.t < i.d)
		queue_redraw()

	func _draw() -> void:
		for i in items:
			var k: float = i.t / i.d
			match i.k:
				"slash": _slash(i, k)
				"thrust":
					var q: Vector2 = i.p
					var dir := Vector2.from_angle(i.a)
					var n := dir.orthogonal()
					var tip: Vector2 = q + dir * i.r * minf(0.7 + k, 1.05)
					var wd: float = 5.0 * (1.0 - k)
					draw_colored_polygon(PackedVector2Array([q + dir * (4.0 + i.r * 0.6 * k), q + dir * i.r * 0.7 + n * wd, tip, q + dir * i.r * 0.7 - n * wd]) if wd > 0.3 else PackedVector2Array([q, q + n, q + dir]), Color(i.c, 0.9 * (1.0 - k)))
				"ring":
					var e := 1.0 - pow(1.0 - k, 3.0)
					draw_arc(i.p, maxf(i.r * e, 1.0), 0, TAU, 40, Color(i.c, 1.0 - k), maxf(i.w * (1.0 - k), 0.5))
				"warn":
					draw_circle(i.p, i.r, Color(i.c, 0.12 + 0.08 * sin(i.t * 30.0)))
					draw_circle(i.p, maxf(i.r * k, 0.5), Color(i.c, 0.22))
					draw_arc(i.p, i.r, 0, TAU, 36, Color(i.c, 0.8), 1.0)
				"line":
					draw_line(i.p, i.q, Color(i.c, (0.25 + 0.5 * k) if i.warn else 1.0 - k), i.w if i.warn else i.w * (1.0 - k) + 0.5)
				"bolt":
					var pts: PackedVector2Array = i.pts
					draw_polyline(pts, Color(i.c, 1.0 - k), 3.0 * (1.0 - k) + 1.0)
					draw_polyline(pts, Color(1, 1, 1, 1.0 - k), 1.0)
				"star":
					var len_: float = i.r * (1.0 - k)
					for a in 4:
						var dv := Vector2.from_angle(i.a + a * PI / 2) * len_ * (1.0 if a % 2 == 0 else 0.45)
						var nn := dv.orthogonal().normalized() * 1.8 * (1.0 - k)
						if nn.length() > 0.2:
							draw_colored_polygon(PackedVector2Array([i.p + dv, i.p + nn, i.p - nn]), i.c)
				"ghost":
					draw_set_transform(i.p, 0, Vector2(-1 if i.f else 1, 1))
					draw_texture(i.tex, i.o, Color(i.c, 0.5 * (1.0 - k)))
					draw_set_transform(Vector2.ZERO)

	func _slash(i: Dictionary, k: float) -> void:
		var a0: float = i.a - i.arc * 0.5 * i.s
		var sweep: float = i.arc * i.s
		var head := 1.0 - pow(1.0 - minf(k * 2.4, 1.0), 2.0)
		var tail := clampf((k - 0.25) / 0.75, 0.0, 1.0)
		if head - tail < 0.03:
			return
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var n := 12
		for j in n + 1:
			var f := lerpf(tail, head, float(j) / n)
			var ang := a0 + sweep * f
			var th: float = i.r * 0.42 * sin(PI * clampf(float(j) / n, 0.02, 0.98)) * (1.0 - k * 0.6)
			outer.append(i.p + Vector2.from_angle(ang) * (i.r + 2.0))
			inner.append(i.p + Vector2.from_angle(ang) * (i.r + 2.0 - th - 0.4))
		for j in n:
			draw_primitive(PackedVector2Array([outer[j], outer[j + 1], inner[j + 1], inner[j]]), PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.95), Color(i.c, 0.55), Color(i.c, 0.55)]), PackedVector2Array())


class Texts extends Node2D:
	var items: Array[Dictionary] = []

	func _process(d: float) -> void:
		if items.is_empty():
			return
		for i in items:
			i.t += d
			i.p += i.v * d
			i.v *= maxf(1.0 - 4.0 * d, 0.0)
		items = items.filter(func(i: Dictionary) -> bool: return i.t < i.d)
		queue_redraw()

	func _draw() -> void:
		for i in items:
			var pop: float = 1.0 + 0.7 * maxf(1.0 - i.t * 9.0, 0.0)
			draw_set_transform(i.p, 0, Vector2(pop, pop) * i.sc)
			Art.text(self, Vector2.ZERO, i.s, Color(i.c, clampf((i.d - i.t) * 5.0, 0, 1)), i.z, 1)
		draw_set_transform(Vector2.ZERO)


var _solid := Layer.new()
var _bright := Layer.new()
var _over := Overlay.new()
var _under := Overlay.new()
var _texts := Texts.new()
var _stains: Array[StainChunk] = []
var _stain_root := Node2D.new()


func _ready() -> void:
	_stain_root.z_index = -17
	_under.z_index = -12
	_solid.z_index = 6
	_over.z_index = 7
	_bright.z_index = 8
	_texts.z_index = 21
	for l in [_solid, _bright]:
		l.fx = self
	for u: CanvasItem in [_under, _over, _bright, _texts]:
		u.material = Art.unshaded
	for n in [_stain_root, _under, _solid, _over, _bright, _texts]:
		add_child(n)


func clear() -> void:
	_solid.bits.clear()
	_bright.bits.clear()
	_over.items.clear()
	_under.items.clear()
	_texts.items.clear()
	for s in _stains:
		s.queue_free()
	_stains.clear()


func stain(p: Vector2, s: float, c: Color) -> void:
	if _stains.is_empty() or _stains[-1].rects.size() > 260:
		var ch := StainChunk.new()
		_stain_root.add_child(ch)
		_stains.append(ch)
		if _stains.size() > 22:
			_stains.pop_front().queue_free()
	var last := _stains[-1]
	last.rects.append(Rect2(p.round() - Vector2(s, s) * 0.5, Vector2(s, s * 0.8)))
	last.cols.append(c.darkened(0.3))
	last.queue_redraw()


func _bit(bright: bool, p: Vector2, z: float, v: Vector2, vz: float, c: Color, s: float, life: float) -> Bit:
	var b := Bit.new()
	b.p = p
	b.z = z
	b.v = v
	b.vz = vz
	b.c = c
	b.s = s
	b.life = life
	(_bright if bright else _solid).bits.append(b)
	return b


func blood(p: Vector2, dir: Vector2, c: Color, n: int, force := 90.0) -> void:
	for i in n:
		var d := dir.rotated(randf_range(-0.7, 0.7)) if dir != Vector2.ZERO else Vector2.from_angle(randf() * TAU)
		var b := _bit(false, p, randf_range(5, 12), d * force * randf_range(0.2, 1.3), randf_range(20, 110), c.darkened(randf() * 0.25), [1.0, 2.0, 2.0, 3.0][randi() % 4], 2.0)
		b.stain = true
		b.bounce = 0.0


func sparks(p: Vector2, c: Color, n := 8, force := 110.0, dir := Vector2.ZERO) -> void:
	for i in n:
		var d := dir.rotated(randf_range(-0.6, 0.6)) if dir != Vector2.ZERO else Vector2.from_angle(randf() * TAU)
		var b := _bit(true, p, 2.0, d * force * randf_range(0.3, 1.2), randf_range(0, 60), c.lerp(Color.WHITE, randf() * 0.5), randf_range(1, 2.2), randf_range(0.15, 0.45))
		b.drag = 5.0
		b.grav = 160.0


func embers(p: Vector2, c: Color, n := 1) -> void:
	for i in n:
		var b := _bit(true, p + Vector2(randf_range(-5, 5), randf_range(-3, 3)), randf_range(2, 10), Vector2(randf_range(-8, 8), 0), randf_range(15, 45), c, randf_range(1, 2), randf_range(0.3, 0.7))
		b.grav = -20.0


func dust(p: Vector2, n := 3) -> void:
	for i in n:
		var b := _bit(false, p + Vector2(randf_range(-4, 4), 0), 1.0, Vector2.from_angle(randf() * TAU) * randf_range(8, 30), randf_range(8, 26), Color(0.62, 0.55, 0.5, 0.6), randf_range(1.5, 3), randf_range(0.2, 0.45))
		b.grav = 30.0
		b.drag = 4.0


## Break a sprite into its own pixels and throw them. This is what makes kills feel good.
func shatter(tex: Texture2D, feet: Vector2, flip: bool, dir: Vector2, force: float, step := 2, stains := true) -> void:
	var a := tex as AtlasTexture
	if a == null:
		return
	var r := Rect2i(a.region)
	var im := Art.image
	for y in range(0, r.size.y, step):
		for x in range(0, r.size.x, step):
			var c := im.get_pixel(r.position.x + x, r.position.y + y)
			if c.a < 0.5:
				continue
			var lx := (r.size.x - 1 - x if flip else x) - r.size.x * 0.5
			var out := Vector2(lx, (y - r.size.y * 0.5) * 0.4).normalized()
			var v := dir * force * randf_range(0.35, 1.25) + out * force * randf_range(0.1, 0.55)
			var b := _bit(false, feet + Vector2(lx, randf_range(-3, 3)), float(r.size.y - y), v, randf_range(20, 150), c, float(step), randf_range(1.2, 2.4))
			b.drag = 2.4
			b.bounce = 0.45
			b.stain = stains and randf() < 0.45


func slash(p: Vector2, ang: float, r: float, arc: float, side: float, c: Color) -> void:
	_over.items.append({"k": "slash", "p": p, "a": ang, "r": r, "arc": arc, "s": side, "c": c, "t": 0.0, "d": 0.2})


func thrust(p: Vector2, ang: float, r: float, c: Color) -> void:
	_over.items.append({"k": "thrust", "p": p, "a": ang, "r": r, "c": c, "t": 0.0, "d": 0.16})


func star(p: Vector2, c := Color.WHITE, r := 16.0) -> void:
	_over.items.append({"k": "star", "p": p, "a": randf() * TAU, "r": r, "c": c, "t": 0.0, "d": 0.13})


func ring(p: Vector2, c: Color, r := 40.0, w := 4.0, d := 0.4) -> void:
	_over.items.append({"k": "ring", "p": p, "r": r, "w": w, "c": c, "t": 0.0, "d": d})


func warn(p: Vector2, r: float, secs: float, c := Color("ff4a3a")) -> void:
	_under.items.append({"k": "warn", "p": p, "r": r, "c": c, "t": 0.0, "d": secs})


func line(p: Vector2, q: Vector2, c: Color, w: float, secs: float, is_warn := false) -> void:
	(_under if is_warn else _over).items.append({"k": "line", "p": p, "q": q, "w": w, "c": c, "t": 0.0, "d": secs, "warn": is_warn})


func bolt(p: Vector2, q: Vector2, c := Color("9fd8ff")) -> void:
	var pts := PackedVector2Array([p])
	var n := maxi(3, int(p.distance_to(q) / 9.0))
	for i in range(1, n):
		pts.append(p.lerp(q, float(i) / n) + Vector2(randf_range(-5, 5), randf_range(-5, 5)))
	pts.append(q)
	_over.items.append({"k": "bolt", "pts": pts, "c": c, "t": 0.0, "d": 0.22})


func ghost(tex: Texture2D, p: Vector2, o: Vector2, flip: bool, c: Color) -> void:
	_under.items.append({"k": "ghost", "tex": tex, "p": p, "o": o, "f": flip, "c": c, "t": 0.0, "d": 0.28})


## Kill streaks share one label that keeps moving to the latest kill.
func streak(p: Vector2, s: String) -> void:
	_texts.items = _texts.items.filter(func(i: Dictionary) -> bool: return not i.has("streak"))
	_texts.items.append({"p": p, "v": Vector2(0, -30), "s": s, "c": Art.GOLD, "z": 16, "sc": 0.75, "t": 0.0, "d": 0.9, "streak": true})


func text(p: Vector2, s: String, c := Art.CREAM, size := 8, dur := 0.7) -> void:
	_texts.items.append({"p": p + Vector2(randf_range(-5, 5), 0), "v": Vector2(randf_range(-14, 14), -52), "s": s, "c": c, "z": size, "sc": 0.75, "t": 0.0, "d": dur})
