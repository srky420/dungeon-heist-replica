class_name DealPicker
extends Control
## Shown between levels. Everyone chooses at the same time, each with their own controls.

signal done

const TIME := 25.0
var game: Game
var offers := {} ## slot index -> three deals
var row := {}
var picked := {}
var prev := {}
var bot_t := {}
var t := 0.0
var end_t := -1.0
var last_mouse := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_PAUSABLE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Session.floor_seed(), "deals"])
	Session.curse = 0 # the last deal's trouble is behind us
	for s: Session.Slot in Session.players():
		offers[s.index] = Deals.offer(rng, Session.players().size() == 1)
		row[s.index] = 0
		prev[s.index] = 0xffff # ignore whatever is still held down from the stairs
		bot_t[s.index] = randf_range(1.0, 2.6)
	Sfx.play("relic", 0.6)


func _physics_process(d: float) -> void:
	t += d
	for p in game.players:
		var s := p.slot
		var i := s.index
		if picked.has(i):
			continue
		if s.device == "bot":
			bot_t[i] -= d
			if bot_t[i] <= 0.0:
				row[i] = randi() % 3
				_take(s)
			continue
		var f := s.source.sample(p)
		var bits := f.buttons
		if f.move.y < -0.5: bits |= 1 << 12
		if f.move.y > 0.5: bits |= 1 << 13
		var hit: int = bits & ~int(prev[i])
		prev[i] = bits
		if hit & (1 << 12): _step(i, -1)
		if hit & (1 << 13): _step(i, 1)
		if s.device == "kbm":
			var m := get_local_mouse_position()
			for k in 3:
				if _card(i, k).has_point(m) and m != last_mouse and row[i] != k:
					row[i] = k
					Sfx.play("ui_move", 0.5)
			last_mouse = m
			if hit & InputFrame.ATTACK and not _card(i, row[i]).has_point(m): hit &= ~InputFrame.ATTACK
		if hit & (InputFrame.ATTACK | InputFrame.INTERACT | InputFrame.DASH):
			_take(s)
		elif t > TIME:
			row[i] = 0
			_take(s)
	if picked.size() == game.players.size():
		if end_t < 0.0: end_t = 1.1
		end_t -= d
		if end_t <= 0.0:
			set_physics_process(false)
			done.emit()
	queue_redraw()


func _step(i: int, n: int) -> void:
	row[i] = wrapi(row[i] + n, 0, 3)
	Sfx.play("ui_move", 0.6)


func _take(s: Session.Slot) -> void:
	var o: Dictionary = offers[s.index][row[s.index]]
	picked[s.index] = true
	Deals.take(s, o)
	Sfx.play({"fair": "equip", "crew": "revive", "selfish": "coins_big"}[o.kind], 0.7)


func _x(i: int) -> float:
	var ps := Session.players()
	var k := ps.find(Session.slots[i])
	return size.x / 2.0 - (ps.size() * 154.0 - 8.0) / 2.0 + k * 154.0


func _card(i: int, k: int) -> Rect2:
	return Rect2(_x(i), 92 + k * 74, 146, 68)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Art.VOID)
	var cx := size.x / 2
	Art.text(self, Vector2(cx, 34), "MAKE A DEAL", Art.GOLD, 24, 1, 6, true)
	Art.text(self, Vector2(cx, 48), "EVERYONE SEES WHAT YOU PICK", Color(0.75, 0.71, 0.8), 8, 1)
	var solo := Session.players().size() == 1
	for s: Session.Slot in Session.players():
		var i := s.index
		var o := Vector2(_x(i), 60)
		draw_rect(Rect2(o, Vector2(146, 26)), Color(0.10, 0.085, 0.14))
		draw_rect(Rect2(o, Vector2(146, 2)), s.color())
		Art.hero(self, Heroes.LIST[s.hero].spr, o + Vector2(14, 25), 0.9, false, t * 6.0)
		Art.text(self, o + Vector2(28, 16), s.name, s.color())
		for h in ceili(s.max_hp / 2.0):
			draw_rect(Rect2(o + Vector2(140 - 6 * 9 + (h % 9) * 6, (8 if s.max_hp > 18 else 11) + h / 9 * 6), Vector2(4, 4)), Color("da4e38") if s.hp > h * 2 else Color(0.3, 0.25, 0.3))
		for k in 3:
			var r := _card(i, k)
			var d: Array = Deals.describe(offers[i][k], solo)
			var on: bool = row[i] == k
			var dim: float = 1.0 if on or not picked.has(i) else 0.25
			draw_rect(r, Color(0.16, 0.135, 0.21, dim) if on else Color(0.10, 0.085, 0.14, dim))
			if on: draw_rect(r, s.color(), false, 2.0 if picked.has(i) else 1.0)
			draw_rect(Rect2(r.position, Vector2(3, r.size.y)), Color(d[4], dim))
			Art.text(self, r.position + Vector2(10, 12), d[0], Color(d[4], dim))
			var tx := Art.t(d[3])
			draw_texture_rect(tx, Rect2(r.position + Vector2(10, 19), tx.get_size() * 2.0), false, Color(1, 1, 1, dim))
			Art.text(self, r.position + Vector2(36, 31), d[1], Color(Art.CREAM, dim))
			var y := 46.0
			for line: String in Art.wrap(d[2], 132): 
				Art.text(self, r.position + Vector2(10, y), line, Color(0.78, 0.74, 0.84, dim))
				y += 10
			if on and picked.has(i): Art.text(self, r.position + Vector2(138, 12), "TAKEN", s.color(), 8, 2)
	if picked.size() < game.players.size():
		Art.text(self, Vector2(cx, size.y - 14), "UP / DOWN TO CHOOSE, ATTACK OR USE TO TAKE IT     %d" % ceili(maxf(TIME - t, 0)), Color(0.75, 0.71, 0.8), 8, 1)
