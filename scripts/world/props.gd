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
				draw_rect(Rect2(-2, 0, 4, 8), Art.INK)
				draw_rect(Rect2(-1, 1, 2, 6), Color("93431f"))
				var h := [6, 8, 7][f] as int
				draw_rect(Rect2(-3, -h + 1, 6, h), Color("da4e38"))
				draw_rect(Rect2(-2, -h + 2, 4, h - 1), Color("f39949"))
				draw_rect(Rect2(-1, -h + 4, 2, h - 3), Color("fff5c0"))
			"red", "blue":
				draw_texture(Art.t("wall_fountain_mid_%s_anim_f%d" % [kind, f]), Vector2(-8, -8))
				draw_texture(Art.t("wall_fountain_basin_%s_anim_f%d" % [kind, f]), Vector2(-8, 8))
			"goo":
				draw_texture(Art.t("wall_goo"), Vector2(-8, -8))
				draw_texture(Art.t("wall_goo_base"), Vector2(-8, 8))
			_:
				draw_texture(Art.t("wall_banner_" + kind), Vector2(-8, -8))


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
		g.chests.append(self)

	func prompt() -> Array:
		return [] if opened else ["Open", "", Art.CREAM]

	func open(by: Player) -> void:
		if opened:
			return
		opened = true
		if kind == "mimic":
			game.chests.erase(self)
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
		var luck := 0.06 * game.floor_num + (0.1 if by.slot.relics.has("clover") else 0.0)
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
	## Stairs between floors, or the vault door that ends the heist.
	var game: Game
	var final := false
	var open := false
	var progress := 0.0
	var radius := 26.0
	var inside := 0
	var need := 0
	var t := 0.0
	var light := PointLight2D.new()

	func setup(g: Game, p: Vector2, is_final: bool) -> void:
		game = g
		position = p
		final = is_final
		radius = 40.0 if final else 22.0
		z_index = -13
		light.texture = Art.glow
		light.color = Color("ffe9a8")
		light.energy = 0.0
		light.texture_scale = 2.0
		add_child(light)

	func activate() -> void:
		open = true
		create_tween().tween_property(light, "energy", 1.3, 0.6)
		game.fx.ring(position, Color("ffe9a8"), 70)
		Sfx.play("gate_open")

	func _physics_process(d: float) -> void:
		t += d
		queue_redraw()
		if not open or game.phase == Game.Phase.OVER:
			return
		inside = 0
		need = 0
		for p: Player in game.living():
			need += 1
			if p.position.distance_to(position) < radius:
				inside += 1
		# Stairs: anyone can call the lift. Vault door: everybody still breathing has to be in the light.
		var ok := (inside == need and need > 0) if final else inside > 0
		var secs := (5.0 if need > 1 else 1.2) if final else 2.4
		var before := progress
		progress = clampf(progress + (d / secs if ok else -d * 1.5), 0.0, 1.0)
		if int(before * 6.0) < int(progress * 6.0):
			Sfx.play("tick", 0.8, 0.8 + progress * 0.7, 0.0)
		if progress >= 1.0:
			open = false
			game.exit_reached(final)

	func _draw() -> void:
		if final:
			pass # the door itself is drawn by VaultDoor
		elif open:
			draw_texture_rect(Art.t("floor_ladder"), Rect2(-12, -12, 24, 24), false)
		if not open and progress <= 0.0:
			return
		var col := Color("ffe9a8")
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 40, Color(col, 0.35 + 0.3 * pulse), 1.5)
		draw_circle(Vector2.ZERO, radius, Color(col, 0.07 + 0.05 * pulse))
		if progress > 0.0:
			draw_arc(Vector2.ZERO, radius, -PI / 2, -PI / 2 + TAU * progress, 48, Color.WHITE, 3.0)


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
