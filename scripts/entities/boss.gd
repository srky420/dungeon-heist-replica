class_name Boss
extends Enemy
## Floor guardians. Each cycles through a list of attack patterns and speeds up at half health.

var pat := -1
var pt := 0.0
var tick := 0.0
var count := 0
var angry := false


func setup(g: Game, id_: String, _elite := false) -> void:
	super.setup(g, id_, false)
	max_hp = float(e.hp) * (0.3 + 0.7 * game.team_size()) * float(Session.plan().boss)
	hp = max_hp
	radius = 13.0
	kb_mult = 0.06
	scale = Vector2(1.25, 1.25) if id == "big_demon" else Vector2(1.1, 1.1)
	state = "intro"


func is_boss() -> bool:
	return true


func center() -> Vector2:
	return position + Vector2(0, -14)


func on_hurt(dir: Vector2, kb: float, _stun: float) -> void:
	super.on_hurt(dir, kb, 0.0)
	stagger = 0.0
	flash = 0.75
	squash = Vector2(0.92, 1.08)
	if not angry and hp < max_hp * 0.5:
		angry = true
		base_tint = Color(1.0, 0.55, 0.45, 0.45)
		Sfx.play("roar", 1.0, 1.15)
		Juice.shake(0.7)
		Juice.shockwave(center(), 1.0)
		game.fx.ring(center(), Color("ff5a3a"), 90, 8)


func _brain(d: float) -> void:
	pt += d
	tick -= d
	var rate := 1.3 if angry else 1.0
	match state:
		"intro":
			vel = Vector2.ZERO
			if pt > 1.6: _next()
		"walk":
			vel = vel.lerp(_toward(target.position, d) * spd() * rate, minf(d * 5.0, 1.0))
			if pt > 1.3 / rate:
				_begin(e.pats[pat])
		"slam_w":
			vel = Vector2.ZERO
			if pt > 0.7 / rate:
				squash = Vector2(1.4, 0.65)
				slam(50.0, true)
				_volley(10 if angry else 7, 95.0, randf())
				count -= 1
				if count > 0: _begin("slam", false)
				else: _next()
		"charge_w":
			vel = Vector2.ZERO
			face_left = atk_dir.x < 0
			if pt > 0.65 / rate:
				_go2("charge")
				has_hit = {}
				Sfx.play("roar", 0.5, 1.5)
		"charge":
			vel = atk_dir * 260.0 * rate
			_contact(17.0)
			if randf() < 0.6: game.fx.dust(position, 2)
			game.smash_props(position, 18.0, atk_dir)
			var m := game.dungeon.move(position, vel * d, 7.0)
			if m[1] or m[2] or pt > 1.0:
				vel = Vector2.ZERO
				if m[1] or m[2]:
					Juice.shake(0.6, atk_dir)
					Sfx.play("boom", 0.8)
					game.fx.dust(position, 16)
					knock = -atk_dir * 1200.0 * kb_mult
				count -= 1
				if count > 0: _begin("charge", false)
				else: _next(0.5)
		"ring":
			vel = Vector2.ZERO
			if tick <= 0.0 and count > 0:
				tick = 0.55 / rate
				count -= 1
				squash = Vector2(1.25, 0.8)
				_volley(16 if angry else 12, 88.0, count * 0.13)
				Sfx.play("fireball", 0.8, 0.7)
				Juice.shake(0.15)
			elif count <= 0 and pt > 0.4: _next()
		"spiral":
			vel = Vector2.ZERO
			if tick <= 0.0:
				tick = 0.09
				for i in 3:
					_shot(Vector2.from_angle(pt * 2.1 + i * TAU / 3), 92.0)
				Sfx.play("fireball", 0.25, 1.3)
			if pt > (3.6 if angry else 2.6): _next()
		"bombs":
			vel = Vector2.ZERO
			if tick <= 0.0 and count > 0:
				tick = 0.28
				count -= 1
				var p := game.living()
				if not p.is_empty():
					game.lob_bomb(self, (p.pick_random() as Player).position + Vector2.from_angle(randf() * TAU) * randf_range(0, 40))
				squash = Vector2(0.85, 1.2)
			elif count <= 0: _next()
		"leap":
			vel = Vector2.ZERO
			if pt > 0.45:
				if jump == 0.0:
					jump_from = position
					Sfx.play("dash", 0.8, 0.5)
				jump = minf(jump + d / 0.6, 1.0)
				position = jump_from.lerp(jump_to, jump)
				body.position.y = -sin(jump * PI) * 80.0
				if jump >= 1.0:
					jump = 0.0
					body.position.y = 0.0
					squash = Vector2(1.6, 0.5)
					slam(46.0, true)
					Juice.shockwave(position, 1.0)
					count -= 1
					if count > 0: _begin("leap", false)
					else: _next(0.4)


func _go2(s: String) -> void:
	go(s)
	pt = 0.0


func _next(rest := 0.0) -> void:
	pat = (pat + 1) % (e.pats as Array).size()
	_go2("walk")
	pt = -rest


func _begin(p: String, first := true) -> void:
	tick = 0.0
	atk_dir = (target.position - position).normalized()
	match p:
		"slam":
			if first: count = 2 if angry else 1
			game.fx.warn(position, 50.0, 0.7 / (1.3 if angry else 1.0))
			squash = Vector2(0.8, 1.3)
			_go2("slam_w")
		"charge":
			if first: count = 3 if angry else 2
			game.fx.line(position, position + atk_dir * 210.0, Color("ff4a3a"), 20.0, 0.6, true)
			_go2("charge_w")
		"summon":
			Sfx.play("roar", 0.6, 1.2)
			for i in (2 + game.team_size() + (1 if angry else 0)):
				game.telegraph_spawn(e.add, game.dungeon.random_spot(game.dungeon.gen.rooms[room], game.rng, 3), room, 0.7)
			_next(0.3)
		"ring":
			count = 5 if angry else 3
			_go2("ring")
		"bombs":
			count = 9 if angry else 6
			_go2("bombs")
		"leap":
			if first: count = 3 if angry else 2
			jump = 0.0
			jump_to = target.position
			game.fx.warn(jump_to, 46.0, 1.05)
			_go2("leap")
		"spiral":
			_go2("spiral")


func _volley(n: int, speed: float, off: float) -> void:
	for i in n:
		_shot(Vector2.from_angle(off + i * TAU / n), speed)


func _shot(dir: Vector2, speed: float) -> void:
	var p := _fire(dir, speed)
	p.hearts = 1
	p.position = center() + dir * 14.0
	p.size = 4.5
	p.col = {"big_zombie": Color("a8e05a"), "ogre": Color("ffb03a")}.get(id, Color("ff6a3a"))


## Bosses get a drawn-out, screen-filling death.
func die(dir: Vector2, power: float) -> void:
	if dead:
		return
	super.die(dir, power)
	launch = 1.5
	spin = 0.0
	knock = Vector2.ZERO


func _tick_launch(d: float) -> void:
	launch -= d
	tick -= d
	body.position = Vector2(randf_range(-2, 2), minf(body.position.y + d * 60.0, 0.0))
	mat.set_shader_parameter("flash", 1.0 if int(launch * 16.0) % 2 == 0 else 0.0)
	queue_redraw()
	if tick <= 0.0:
		tick = 0.13
		var q := center() + Vector2(randf_range(-16, 16), randf_range(-14, 14))
		game.fx.star(q, Color.WHITE, 26)
		game.fx.sparks(q, Color("ffb05a"), 12, 170)
		game.fx.blood(q, Vector2.ZERO, Color(e.blood), 8, 140)
		Sfx.play("kill", 0.7, 0.8)
		Juice.shake(0.25)
	if launch <= 0.0:
		for i in 3:
			game.fx.shatter(spr.texture, position, face_left, Vector2.from_angle(randf() * TAU) * 0.3, 210.0, 1 if i == 0 else 3)
		game.fx.blood(position, Vector2.ZERO, Color(e.blood), 120, 230.0)
		for r in [50.0, 90.0, 140.0]:
			game.fx.ring(center(), Color("fff0c0"), r, 9, 0.3 + r * 0.004)
		game.fx.sparks(center(), Color("ffcf4a"), 70, 260)
		Juice.impact_frame(0.09)
		Juice.shake(1.0)
		Juice.shockwave(center(), 1.6)
		Juice.slowmo(1.0, 0.25)
		Juice.zoom_punch = 0.12
		Sfx.play("explosion", 1.0, 0.8)
		Sfx.play("boom", 1.0, 0.8)
		game.boss_dead(self)
		queue_free()
