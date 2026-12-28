class_name Props
## Small world objects: gates, crates, spikes, wall torches and fountains, chests, stairs and the exit.


class Gate extends Node2D:
	var cells: Array = []
	var game: Game
	var up := 0.0
	var closed := false

	func setup(g: Game, c: Array) -> void:
		game = g
		cells = c
		var mid := Vector2.ZERO
		for q: Vector2i in cells:
			mid += g.dungeon.pos_of(q)
		position = mid / cells.size() + Vector2(0, 8)

	func set_closed(v: bool) -> void:
		if v == closed:
			return
		closed = v
		for q: Vector2i in cells:
			game.dungeon.block(q, v)
		var tw := create_tween()
		tw.tween_property(self, "up", 1.0 if v else 0.0, 0.16 if v else 0.35).set_trans(Tween.TRANS_BACK if v else Tween.TRANS_QUAD)
		tw.tween_callback(func() -> void:
			if v:
				for q: Vector2i in cells: game.fx.dust(game.dungeon.pos_of(q) + Vector2(0, 6), 4))

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if up <= 0.01:
			return
		for q: Vector2i in cells:
			var o := Vector2(q) * 16.0 - position
			for i in 3:
				var x := o.x + 1 + i * 5.5
				var hh := 21.0 * up
				draw_rect(Rect2(x - 1, o.y + 15 - hh, 5, hh), Art.INK)
				draw_rect(Rect2(x, o.y + 16 - hh, 3, hh - 2), Color("9aa5b1"))
				draw_rect(Rect2(x, o.y + 16 - hh, 1, hh - 2), Color("dfe7ea"))
				draw_rect(Rect2(x, o.y + 14 - hh, 3, 2), Color("dfe7ea"))
			draw_rect(Rect2(o.x, o.y + 15 - 12 * up, 16, 3 * up), Art.INK)
			draw_rect(Rect2(o.x, o.y + 16 - 12 * up, 16, 1), Color("9aa5b1"))


class Crate extends Node2D:
	var game: Game
	var hp := 1
	var radius := 8.0
	var cell := Vector2i.ZERO

	func setup(g: Game, c: Vector2i) -> void:
		game = g
		cell = c
		position = g.dungeon.pos_of(c) + Vector2(0, 7)
		g.dungeon.block(c, true)
		var s := Sprite2D.new()
		s.texture = Art.t("crate")
		s.offset = Vector2(0, -11)
		add_child(s)

	func center() -> Vector2:
		return position + Vector2(0, -7)

	func smash(dir: Vector2) -> void:
		if hp <= 0:
			return
		hp = 0
		game.dungeon.block(cell, false)
		game.props.erase(self)
		game.fx.shatter(Art.t("crate"), position, false, dir, 90.0, 2, false)
		game.fx.dust(center(), 5)
		Sfx.play("wood", 0.7)
		Juice.shake(0.12, dir * 0.4)
		var r := game.rng.randf()
		if r < 0.42: game.drop_coins(center(), game.rng.randi_range(1, 3))
		elif r < 0.48: game.drop(center(), "heart", {})
		queue_free()


class Spikes extends Node2D:
	var game: Game
	var t := 0.0
	var tick := 0.0

	func setup(g: Game, p: Vector2, phase: float) -> void:
		game = g
		position = p
		t = phase
		z_index = -15
		var s := Sprite2D.new()
		s.name = "S"
		s.texture = Art.t("floor_spikes_anim_f0")
		add_child(s)

	func _physics_process(d: float) -> void:
		t = fmod(t + d, 2.6)
		tick -= d
		var f := 0
		if t > 1.5: f = 1
		if t > 1.9: f = 3
		if t > 2.5: f = 2
		($S as Sprite2D).texture = Art.t("floor_spikes_anim_f%d" % f)
		if f == 3 and tick <= 0.0:
			for a: Actor in game.actors():
				if a.position.distance_squared_to(position) < 90 and not a.airborne():
					tick = 0.5
					game.hurt(a, {"dmg": 12.0, "hearts": 1, "dir": Vector2.ZERO, "kb": 0.0, "src": null, "trap": true})


class WallDeco extends Node2D:
	## Torch, banner, goo or a lava/water fountain.
	var kind := "torch"
	var t := randf() * 5.0
	var light: PointLight2D

	func setup(k: String, p: Vector2, col: Color) -> void:
		kind = k
		position = p
		z_index = -14
		if k in ["torch", "red", "blue"]:
			light = PointLight2D.new()
			light.texture = Art.glow
			light.color = col if k == "torch" else (Color("ff7a3a") if k == "red" else Color("58b8ff"))
			light.texture_scale = 1.5
			light.energy = 0.8
			light.position = Vector2(0, 6)
			add_child(light)

	func _process(d: float) -> void:
		t += d
		if light:
			light.energy = 0.75 + sin(t * 9.0) * 0.05 + sin(t * 23.0) * 0.05
			queue_redraw()

	func _draw() -> void:
		var f := int(t * 7.0) % 3
		match kind:
			"torch":
				draw_texture(Art.t("wall_torch_anim_f%d" % (int(t * 9.0) % 8)), Vector2(-8, -17))
			"red", "blue":
				draw_texture(Art.t("wall_fountain_mid_%s_anim_f%d" % [kind, f]), Vector2(-8, -8))
				draw_texture(Art.t("wall_fountain_basin_%s_anim_f%d" % [kind, f]), Vector2(-8, 8))
			"goo":
				draw_texture(Art.t("wall_goo"), Vector2(-8, -8))
				draw_texture(Art.t("wall_goo_base"), Vector2(-8, 8))
			_:
				draw_texture(Art.t("wall_banner_" + kind.trim_suffix("_flag")), Vector2(-8, -8))


class Chest extends Node2D:
	var game: Game
	var kind := "wood" ## wood, gold, mimic
	var opened := false
	var frame := 0
	var pop := 0.0

	func setup(g: Game, p: Vector2, k: String) -> void:
		game = g
		position = p
		kind = k
		g.usables.append(self)

	func can_use(_p: Player) -> bool:
		return not opened

	func prompt() -> Array:
		return ["Open", "", Art.CREAM]

	func use(by: Player) -> void:
		if opened:
			return
		opened = true
		if kind == "mimic":
			game.usables.erase(self)
			var m := game.spawn_enemy("mimic", position)
			m.stagger = 0.35
			game.fx.text(position + Vector2(0, -22), "MIMIC!", Art.RED, 16)
			Sfx.play("roar", 0.5, 1.9)
			Juice.shake(0.4)
			queue_free()
			return
		Sfx.play("latch")
		Sfx.play("chest", 0.7)
		var tw := create_tween()
		for f in [1, 2]:
			tw.tween_callback(func() -> void: frame = f)
			tw.tween_interval(0.12)
		tw.tween_callback(_burst.bind(by))

	func _burst(by: Player) -> void:
		Juice.shake(0.25)
		Juice.zoom_punch = 0.03
		pop = 1.0
		game.fx.ring(position + Vector2(0, -6), Art.GOLD, 40)
		game.fx.sparks(position + Vector2(0, -8), Art.GOLD, 22, 120)
		Sfx.play("coins_big")
		var luck := 0.06 * game.danger + (0.1 if by.slot.relics.has("clover") else 0.0)
		game.drop_coins(position, game.rng.randi_range(8, 14) * (2 if kind == "gold" else 1))
		if kind == "gold":
			game.drop(position, "relic", {"id": Relics.roll(game.rng)})
			game.drop(position, "weapon", Weapons.roll(luck + 0.15, game.rng, 2))
		else:
			var r := game.rng.randf()
			if r < 0.5: game.drop(position, "weapon", Weapons.roll(luck, game.rng, 1))
			elif r < 0.75: game.drop(position, "relic", {"id": Relics.roll(game.rng)})
			else: game.drop(position, "potion", {"id": ["red", "yellow", "blue", "green"][game.rng.randi() % 4]})
		if game.rng.randf() < 0.4: game.drop(position, "heart", {})

	func _process(d: float) -> void:
		pop = maxf(pop - d * 4.0, 0.0)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, 1), 0, Vector2(1, 0.4))
		draw_circle(Vector2.ZERO, 8, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO, 0, Vector2(1.0 + pop * 0.25, 1.0 + pop * 0.35))
		var n := "chest_empty_open_anim_f%d" if frame == 2 else "chest_full_open_anim_f%d"
		draw_texture(Art.t(n % frame), Vector2(-8, -14), Color(1.35, 1.15, 0.6) if kind == "gold" else Color.WHITE)


class Exit extends Node2D:
	## Stairs between levels, or the vault door that ends the heist.
	## Step into the circle and press a button to lock in. Nothing happens until everyone still standing has locked in,
	## and anybody can back out before that.
	var game: Game
	var final := false
	var open := false
	var count := 0.0
	var progress := 0.0
	var radius := 34.0
	var t := 0.0
	var light := PointLight2D.new()

	func setup(g: Game, p: Vector2, is_final: bool) -> void:
		game = g
		position = p
		final = is_final
		radius = 44.0 if final else 34.0
		z_index = -13
		light.texture = Art.glow
		light.color = Color("ffe9a8")
		light.energy = 0.0
		light.texture_scale = 2.0
		add_child(light)

	func activate() -> void:
		open = true
		create_tween().tween_property(light, "energy", 0.55, 0.6)
		game.fx.ring(position, Color("ffe9a8"), 70)
		Sfx.play("gate_open")
		_sweep(150.0)

	## Keep loot out of the circle, so the use button never has two meanings in here.
	func _sweep(power: float) -> void:
		for k in game.pickups:
			var away := k.position - position
			if k.wants_button() and away.length() < radius + 12.0 and (k.z <= 0.0 or power > 100.0):
				if away.length() < 1.0: away = Vector2.from_angle(randf() * TAU)
				k.vel = away.normalized() * power
				if power > 100.0:
					k.vz = 110.0
					k.z = maxf(k.z, 1.0)

	func holds(p: Player) -> bool:
		return open and p.position.distance_to(position) < radius

	func wait() -> float:
		return 3.0 if final and game.living().size() > 1 else 0.7

	func ready_count() -> int:
		return game.living().filter(func(p: Player) -> bool: return p.locked).size()

	func use(by: Player) -> void:
		by.lock_in(position)

	func _physics_process(d: float) -> void:
		t += d
		queue_redraw()
		if not open or game.phase == Game.Phase.OVER:
			return
		_sweep(70.0)
		var crew := game.living()
		var all_in: bool = not crew.is_empty() and crew.all(func(p: Player) -> bool: return p.locked)
		# At the vault there's one last breath before the door shuts, in case somebody has second thoughts.
		var secs := wait()
		var before := count
		count = count + d if all_in else 0.0
		if all_in and int(before * 2.0) < int(count * 2.0):
			Sfx.play("tick", 0.8, 0.8 + count * 0.25, 0.0)
		progress = clampf(count / secs, 0.0, 1.0)
		if progress >= 1.0:
			open = false
			game.exit_reached(final)

	func _draw() -> void:
		if not final and open:
			draw_texture_rect(Art.t("floor_stairs"), Rect2(-16, -16, 32, 32), false)
			draw_rect(Rect2(-16, -16, 32, 32), Color("ffe9a8", 0.5), false, 1.0)
		if not open and progress <= 0.0:
			return
		var col := Color("ffe9a8")
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		draw_circle(Vector2.ZERO, radius, Color(col, 0.05 + 0.04 * pulse))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(col, 0.35 + 0.25 * pulse), 1.5)
		if progress > 0.0:
			draw_arc(Vector2.ZERO, radius, -PI / 2, -PI / 2 + TAU * progress, 48, Color.WHITE, 3.0)
		var crew := game.living() # one stone per hero, lit when they have locked in
		for i in crew.size():
			var q := Vector2.from_angle(-PI / 2 + (i - (crew.size() - 1) / 2.0) * 0.32) * (radius + 7.0)
			draw_circle(q, 4.0, Art.INK)
			draw_circle(q, 3.0, crew[i].slot.color() if crew[i].locked else Color(crew[i].slot.color(), 0.22))

class VaultDoor extends Node2D:
	## Drawn in two halves: the lower part behind heroes, the upper part over the wall tops.
	var exit_node: Exit
	var top := false

	func _process(_d: float) -> void:
		queue_redraw()

	func _piece(n: String, at: Vector2, mod := Color.WHITE) -> void:
		var tx := Art.t(n)
		var r := Rect2(at, tx.get_size())
		var clip := Rect2(-100, -200, 200, 184) if top else Rect2(-100, -16, 200, 100)
		var c := r.intersection(clip)
		if c.has_area():
			draw_texture_rect_region(tx, c, Rect2(c.position - at, c.size), mod)

	func _draw() -> void:
		var is_open: bool = is_instance_valid(exit_node) and (exit_node.open or exit_node.progress >= 1.0)
		if is_open:
			draw_rect(Rect2(-16, -32, 32, 16) if top else Rect2(-16, -16, 32, 16), Color("fff3c4"))
		_piece("doors_leaf_open" if is_open else "doors_leaf_closed", Vector2(-16, -32))
		_piece("doors_frame_top", Vector2(-16, -48))
		_piece("doors_frame_left", Vector2(-32, -32))
		_piece("doors_frame_right", Vector2(16, -32))


class Merchant extends Node2D:
	var t := 0.0

	func _process(d: float) -> void:
		t += d
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.4))
		draw_circle(Vector2.ZERO, 8, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO)
		var f := Art.t("doc_idle_anim_f%d" % (int(t * 5) % 4))
		draw_texture(f, Vector2(-8, -f.get_height()))


class Pillar extends Node2D:
	## Blocks everything. Good for breaking line of sight, or for baiting a charge.
	func setup(g: Game, c: Vector2i, tint: Color) -> void:
		position = g.dungeon.pos_of(c) + Vector2(0, 7)
		g.dungeon.block(c, true)
		var s := Sprite2D.new()
		s.texture = Art.t("column")
		s.offset = Vector2(0, -20)
		s.modulate = tint
		add_child(s)


class FloorTorch extends Node2D:
	var t := randf() * 5.0
	var light := PointLight2D.new()

	func setup(p: Vector2, col: Color) -> void:
		position = p + Vector2(0, 5)
		light.texture = Art.glow
		light.color = col
		light.texture_scale = 1.5
		light.energy = 0.7
		light.position = Vector2(0, -14)
		add_child(light)

	func _process(d: float) -> void:
		t += d
		light.energy = 0.68 + sin(t * 9.0) * 0.05 + sin(t * 23.0) * 0.04
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.4))
		draw_circle(Vector2.ZERO, 5, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO)
		draw_texture(Art.t("floor_torch_anim_f%d" % (int(t * 9.0) % 8)), Vector2(-8, -27))


class Campfire extends Node2D:
	## The quiet room before the boss. Sit close and it patches everyone up, up to two hearts each.
	var game: Game
	var t := 0.0
	var tick := 0.0
	var given := {}
	var light := PointLight2D.new()

	func setup(g: Game, p: Vector2) -> void:
		game = g
		position = p
		light.texture = Art.glow
		light.color = Color("ffb066")
		light.texture_scale = 2.6
		light.position = Vector2(0, -6)
		add_child(light)

	func _physics_process(d: float) -> void:
		t += d
		tick -= d
		light.energy = 0.95 + sin(t * 8.0) * 0.07 + sin(t * 21.0) * 0.05
		if randf() < d * 9.0: game.fx.embers(position, Color("ffb04a"))
		if tick <= 0.0:
			tick = 0.7
			for p: Player in game.living():
				if p.position.distance_to(position) < 44.0 and p.slot.hp < p.slot.max_hp and given.get(p, 0) < 4:
					given[p] = given.get(p, 0) + 1
					p.heal(1)
					Sfx.play("potion", 0.15, 1.6)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, 2), 0, Vector2(1, 0.45))
		draw_arc(Vector2.ZERO, 44, 0, TAU, 40, Color(1, 0.75, 0.4, 0.16), 1.5)
		draw_set_transform(Vector2.ZERO)
		for k: float in [-0.45, 0.45]:
			draw_set_transform(Vector2(0, 1), k)
			draw_rect(Rect2(-9, -2, 18, 5), Art.INK)
			draw_rect(Rect2(-8, -1, 16, 3), Color("93431f"))
		draw_set_transform(Vector2(0, -2), 0, Vector2(1.7, 1.7))
		draw_texture(Art.t("fire_anim_f%d" % (int(t * 10.0) % 8)), Vector2(-8, -14))
		draw_set_transform(Vector2.ZERO)


class Shrine extends Node2D:
	## Risk and reward: a heart for a relic. Once per hero.
	var game: Game
	var used := {}
	var t := 0.0

	func setup(g: Game, p: Vector2) -> void:
		game = g
		position = p
		g.usables.append(self)
		var l := PointLight2D.new()
		l.texture = Art.glow
		l.color = Color("ff5a5a")
		l.texture_scale = 1.6
		l.energy = 0.8
		add_child(l)

	func can_use(p: Player) -> bool:
		return not used.has(p) and p.slot.max_hp > 4

	func prompt() -> Array:
		return ["Blood Shrine", "Lose 1 heart for good, gain a relic", Color("ff7a7a")]

	func use(p: Player) -> void:
		used[p] = true
		p.slot.max_hp -= 2
		p.slot.hp = mini(p.slot.hp, p.slot.max_hp)
		p.hp = p.slot.hp
		game.fx.blood(p.position, Vector2.ZERO, Color("c8283a"), 24, 110)
		game.fx.ring(position, Color("ff5a5a"), 50)
		Juice.shake(0.35)
		Sfx.play("bell", 0.6, 0.8)
		game.drop(position + Vector2(0, 14), "relic", {"id": Relics.roll(game.rng)})

	func _process(d: float) -> void:
		t += d
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, 1), 0, Vector2(1, 0.4))
		draw_circle(Vector2.ZERO, 13, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(-10, -9, 20, 11), Art.INK)
		draw_rect(Rect2(-9, -8, 18, 9), Color("5a3a44"))
		draw_rect(Rect2(-9, -8, 18, 3), Color("8a5a62"))
		draw_texture_rect(Art.t("icon_skullking"), Rect2(-10, -26 + sin(t * 2.0) * 1.5, 20, 16), false)


class Altar extends Node2D:
	## Opt-in fight: three waves and a champion, for a golden chest.
	var game: Game
	var room: DungeonGen.Room
	var used := false
	var t := 0.0

	func setup(g: Game, p: Vector2, r: DungeonGen.Room) -> void:
		game = g
		position = p
		room = r
		g.usables.append(self)

	func can_use(_p: Player) -> bool:
		return not used and game.active == null

	func prompt() -> Array:
		return ["Ring for a fight", "3 waves and a champion. Golden chest.", Art.GOLD]

	func use(p: Player) -> void:
		used = true
		Sfx.play("bell", 0.9)
		game.start_fight(room, p)

	func _process(d: float) -> void:
		t += d
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, 1), 0, Vector2(1, 0.4))
		draw_circle(Vector2.ZERO, 11, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(-8, -8, 16, 10), Art.INK)
		draw_rect(Rect2(-7, -7, 14, 8), Color("6b5a48"))
		var sway := sin(t * 2.5) * 0.12 if not used else 0.0
		draw_set_transform(Vector2(0, -24), sway)
		draw_rect(Rect2(-1, 0, 2, 4), Art.INK)
		draw_colored_polygon(PackedVector2Array([Vector2(-4, 4), Vector2(4, 4), Vector2(6, 13), Vector2(-6, 13)]), Art.INK)
		draw_colored_polygon(PackedVector2Array([Vector2(-3, 5), Vector2(3, 5), Vector2(5, 12), Vector2(-5, 12)]), Art.GOLD if not used else Color("8a7a50"))
		draw_set_transform(Vector2.ZERO)


class Marker extends Node2D:
	## Painted at a doorway so you know what kind of room you're choosing.
	var icon := ""
	var tint := Color.WHITE

	func setup(p: Vector2, i: String, c: Color) -> void:
		position = p
		icon = i
		tint = c
		z_index = -14

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 9, Color(tint, 0.10))
		draw_arc(Vector2.ZERO, 9, 0, TAU, 24, Color(tint, 0.35), 1.0)
		var tx := Art.t(icon)
		draw_texture(tx, -tx.get_size() / 2, Color(1, 1, 1, 0.75))


class Zone extends Node2D:
	## A patch of ground that hurts or heals. Healing doesn't take sides: rivals can stand in it too.
	var game: Game
	var kind := "poison" ## poison or heal
	var radius := 40.0
	var life := 4.0
	var hostile := false
	var src: Actor
	var dmg := 7.0
	var tick := 0.0
	var t := 0.0

	func _ready() -> void:
		z_index = -12
		material = Art.unshaded

	func _physics_process(d: float) -> void:
		t += d
		life -= d
		tick -= d
		if not is_instance_valid(src): src = null
		if life <= 0.0:
			queue_free()
			return
		var c := Color("8fdc5a") if kind == "poison" else Color("ffe9a8")
		if randf() < d * radius * 0.5:
			game.fx.embers(position + Vector2.from_angle(randf() * TAU) * randf() * radius * 0.9, c)
		if tick <= 0.0:
			tick = 0.6
			if kind == "heal":
				for p: Player in game.living():
					if p.position.distance_to(position) < radius and p.slot.hp < p.slot.max_hp: p.heal(1)
				for e: Enemy in game.enemies.duplicate():
					if e.position.distance_to(position) < radius:
						game.hurt(e, {"dmg": dmg, "dir": Vector2.ZERO, "kb": 0.0, "src": src, "crit": 0.0, "ranged": true, "quiet": true})
			else:
				for a: Actor in game.targets(src, hostile):
					if a.position.distance_to(position) < radius:
						game.hurt(a, {"dmg": dmg, "hearts": 1, "dir": Vector2.ZERO, "kb": 0.0, "src": src, "elem": "poison", "crit": 0.0, "ranged": true, "quiet": true})
		queue_redraw()

	func _draw() -> void:
		var a := clampf(life * 2.0, 0, 1) * clampf(t * 5.0, 0, 1)
		var c := Color("8fdc5a") if kind == "poison" else Color("ffe9a8")
		draw_circle(Vector2.ZERO, radius, Color(c, 0.13 * a))
		draw_circle(Vector2.ZERO, radius * (0.75 + 0.05 * sin(t * 3.0)), Color(c, 0.09 * a))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 40, Color(c, 0.6 * a), 1.0)
		if kind == "heal":
			draw_texture_rect(Art.t("icon_cross"), Rect2(-10, -8, 20, 16), false, Color(1, 1, 1, 0.5 * a))
