class_name Enemy
extends Actor
## Every normal monster. Data lives in Bestiary; `ai` picks the behaviour. All attacks wind up visibly first.

var id := ""
var e := {}
var state := "chase" ## chase wind act rest
var st := 0.0
var target: Player
var think := 0.0
var path := PackedVector2Array()
var path_t := 0.0
var strafe := 1.0
var atk_dir := Vector2.RIGHT
var atk_cd := 0.6
var has_hit := {}
var elite := false
var wspr: Sprite2D
var hand: Node2D
var jump := 0.0 ## 0..1 while leaping
var jump_from := Vector2.ZERO
var jump_to := Vector2.ZERO
var launch := 0.0 ## the flung-corpse moment before it bursts
var launch_dir := Vector2.ZERO
var spin := 0.0
var room := -1
var dmg_mult := 1.0
var hpbar := 0.0
var fell := false


func setup(g: Game, id_: String, elite_ := false) -> void:
	game = g
	id = id_
	e = Bestiary.E[id_]
	elite = elite_
	net_id = Net.new_id()
	setup_body(e.get("spr", id_)) if id_ != "mimic" else _mimic_body()
	mat.set_shader_parameter("lift", float(e.get("lift", 0.0)))
	max_hp = float(e.hp) * (1.0 + 0.22 * (game.danger - 1)) * (0.8 + 0.2 * game.team_size()) * (1.0 + 0.15 * Session.curse)
	if elite:
		max_hp *= 2.4
		scale = Vector2(1.25, 1.25)
		base_tint = Color(1.0, 0.82, 0.3, 0.55)
	elif e.has("tint"):
		base_tint = Color(Color(e.tint), 0.5)
	hp = max_hp
	radius = 9.0 if float(e.hp) > 85 else (7.0 if spr.texture.get_height() > 18 else 6.0)
	kb_mult = clampf(40.0 / float(e.hp), 0.45, 1.3) * (0.5 if elite else 1.0)
	strafe = 1.0 if randf() < 0.5 else -1.0
	atk_cd = randf_range(0.3, 1.0)
	if e.has("weapon"):
		hand = Node2D.new()
		hand.position = Vector2(0, -6)
		wspr = Sprite2D.new()
		wspr.texture = Art.t("weapon_" + e.weapon)
		wspr.offset = Vector2(3, 0) if e.weapon == "bow" else Vector2(0, -wspr.texture.get_height() / 2.0)
		wspr.scale = Vector2(0.85, 0.85)
		hand.add_child(wspr)
		add_child(hand)


func _mimic_body() -> void:
	setup_body("goblin")
	frames_idle = Art.anim("chest_mimic_open_anim")
	frames_run = frames_idle
	spr.texture = frames_idle[0]


func airborne() -> bool:
	return jump > 0.0 and jump < 0.9


func _physics_process(d: float) -> void:
	if launch > 0.0:
		_tick_launch(d)
		return
	if hold > 0.0:
		hold -= d
		return
	tick_status(d)
	hpbar = maxf(hpbar - d, 0.0)
	atk_cd -= d
	st += d
	think -= d
	if think <= 0.0 or not is_instance_valid(target) or not target.slot.alive:
		think = randf_range(0.5, 0.9)
		target = game.pick_target(self)
	if not target or stagger > 0.0 or frozen > 0.0:
		vel = Vector2.ZERO
		if stagger > 0.0 and state == "wind" and not is_boss():
			state = "chase" # hits interrupt wind-ups
			atk_cd = 0.5
		step(d)
		animate(d, false)
		_pose()
		queue_redraw()
		return
	_brain(d)
	step(d)
	_separate(d)
	if state != "act" and absf(target.position.x - position.x) > 3.0:
		face_left = target.position.x < position.x
	animate(d, vel.length() > 6.0, clampf(vel.length() / 60.0, 0.6, 1.8))
	if state == "wind":
		body.position.x = sin(st * 60.0) * 0.8
		spr.modulate = Color(1.5, 1.2, 1.2) if int(st * 14.0) % 2 == 0 else Color.WHITE
	else:
		body.position.x = 0.0
		spr.modulate = Color.WHITE
	_pose()
	queue_redraw()


func is_boss() -> bool:
	return false


func go(s: String) -> void:
	state = s
	st = 0.0


func spd() -> float:
	return float(e.spd) * speed_mult() * (1.12 if elite else 1.0) * Pace.v("foe")


func _toward(p: Vector2, d: float) -> Vector2:
	if game.dungeon.walkable(position, p):
		return (p - position).normalized()
	path_t -= d
	if path_t <= 0.0 or path.is_empty():
		path_t = 0.45
		path = game.dungeon.path(position, p)
	while path.size() > 1 and position.distance_to(path[0]) < 9.0:
		path.remove_at(0)
	return (path[0] - position).normalized() if not path.is_empty() else Vector2.ZERO


## Shield up: blows from the front bounce off. Go round, hit hard, or wait until it swings.
func guarding(dir: Vector2) -> bool:
	if not e.get("guard", false) or state in ["act", "rest"] or stagger > 0.0 or frozen > 0.0 or not is_instance_valid(target) or not target:
		return false
	return dir.dot((target.position - position).normalized()) < -0.35


func wind() -> float:
	return float(e.wind) * Pace.v("wind")


func _brain(d: float) -> void:
	var to := target.position - position
	var dist := to.length()
	var sees := game.dungeon.sees(position, target.position)
	match state:
		"chase":
			var ranged: bool = e.ai in ["shooter", "archer", "bomber", "summoner", "healer"]
			var reach := float(e.get("reach", 24.0))
			match e.ai:
				"charger": reach = 105.0
				"leaper": reach = 115.0
				"slime": reach = 46.0
				"shooter", "bomber": reach = 135.0
				"archer": reach = 165.0
				"summoner": reach = 240.0
				"healer": reach = 150.0
			var dir := _toward(target.position, d)
			if ranged and sees:
				if dist < 72.0: dir = -to.normalized() * 0.9
				elif dist < 120.0: dir = to.orthogonal().normalized() * strafe * 0.6
				if think < d: strafe = -strafe if randf() < 0.4 else strafe
			elif e.ai == "melee" and atk_cd > 0.0 and dist < 40.0:
				dir = to.orthogonal().normalized() * strafe * 0.5 - to.normalized() * 0.25
			vel = vel.lerp(dir * spd(), minf(d * 8.0, 1.0))
			if atk_cd <= 0.0 and dist < reach and sees and game.may_attack(self):
				atk_dir = to.normalized()
				go("wind")
				_on_wind()
		"wind":
			vel = vel.lerp(Vector2.ZERO, minf(d * 12.0, 1.0))
			if e.ai == "archer" and st < wind() - 0.15:
				atk_dir = (target.center() - center()).normalized()
			if st >= wind():
				has_hit = {}
				go("act")
				_on_act()
		"act":
			_act(d)
		"rest":
			vel = vel.lerp(Vector2.ZERO, minf(d * 6.0, 1.0))
			if st > 0.35:
				go("chase")


func _on_wind() -> void:
	squash = Vector2(1.2, 0.8)
	match e.ai:
		"charger":
			game.fx.line(position, position + atk_dir * 130.0, Color("ff4a3a"), 9.0, wind(), true)
		"archer":
			Sfx.play("bow", 0.4, 0.9)
		"leaper":
			jump_to = target.position + target.vel * 0.25
			if game.dungeon.solid_at(jump_to): jump_to = target.position
			game.fx.warn(jump_to, 26.0, wind() + 0.45)
		"healer":
			game.fx.ring(position, Color("8fffa0"), 24, 2, 0.6)
		"summoner":
			game.fx.ring(position, Color("b45aff"), 30, 3, 0.7)
			Sfx.play("magic", 0.4, 0.7)


func _on_act() -> void:
	match e.ai:
		"melee", "slime":
			squash = Vector2(0.8, 1.25)
			if e.has("weapon"):
				game.fx.slash(center(), atk_dir.angle(), 22.0, 2.0, strafe, Color("ffb0a0"))
			Sfx.play("swing", 0.35, 0.85)
		"charger":
			Sfx.play("dash", 0.6, 0.8)
		"shooter":
			var n: int = e.shots
			for i in n:
				_fire(atk_dir.rotated((i - (n - 1) / 2.0) * 0.28), 118.0)
			Sfx.play("fireball", 0.5, 0.9)
		"healer":
			_mend()
		"archer":
			var p := _fire((target.center() - center()).normalized() if game.dungeon.sees(position, target.position) else atk_dir, 250.0)
			p.look = "arrow"
			p.size = 2.0
			p._glow.visible = false
			Sfx.play("bow", 0.6, 1.2)
		"bomber":
			game.lob_bomb(self, target.position + target.vel * 0.4)
		"leaper":
			jump_from = position
			jump = 0.001
			Sfx.play("dash", 0.6, 0.7)
		"summoner":
			for i in 2:
				game.telegraph_spawn(e.summon, game.dungeon.pos_of(game.dungeon.nearest_free(game.dungeon.cell(position + Vector2.from_angle(randf() * TAU) * 30.0))), room, 0.6)


func _act(d: float) -> void:
	match e.ai:
		"melee", "slime":
			var lunge := float(e.get("lunge", 210.0 if e.ai == "melee" else 165.0)) * lerpf(1.0, Pace.v("foe"), 0.5)
			var secs := float(e.get("lunge_t", 0.15 if e.ai == "melee" else 0.3))
			vel = atk_dir * lunge * (1.0 - st / secs) * (0.55 if chill > 0 else 1.0)
			_contact(17.0 if e.has("weapon") else 9.0)
			if st >= secs: _rest(randf_range(0.7, 1.3))
		"charger":
			vel = atk_dir * 235.0 * (0.6 if chill > 0 else 1.0) * Pace.v("foe")
			if randf() < d * 40.0: game.fx.dust(position, 1)
			_contact(10.0)
			var m := game.dungeon.move(position, vel * d, radius)
			if (m[1] and absf(atk_dir.x) > 0.5) or (m[2] and absf(atk_dir.y) > 0.5):
				stagger = 1.0
				knock = -atk_dir * 90.0
				game.fx.dust(position, 10)
				Juice.shake(0.15)
				Sfx.play("wood", 0.6)
				_rest(1.2)
			elif st > 0.62: _rest(1.1)
		"leaper":
			vel = Vector2.ZERO
			jump = minf(jump + d / 0.45, 1.0)
			position = jump_from.lerp(jump_to, jump)
			body.position.y = -sin(jump * PI) * 42.0
			if jump >= 1.0:
				jump = 0.0
				body.position.y = 0.0
				squash = Vector2(1.5, 0.6)
				slam(26.0)
				_rest(1.3)
		_:
			vel = Vector2.ZERO
			_rest({"shooter": 1.7, "archer": 1.6, "bomber": 2.3, "summoner": 5.5, "healer": 2.6}.get(e.ai, 1.0))


func _rest(cd: float) -> void:
	atk_cd = cd * randf_range(0.85, 1.2) * Pace.v("rest")
	go("rest")


func slam(r: float, big := false) -> void:
	game.fx.ring(position, Color("ffb07a"), r * 1.2, 5)
	game.fx.dust(position, 16 if big else 9)
	Juice.shake(0.5 if big else 0.22)
	Sfx.play("boom", 0.9 if big else 0.45, 1.0 if big else 1.4)
	for p: Player in game.living():
		if p.position.distance_to(position) < r + 4.0:
			game.hurt(p, {"dmg": 10.0, "hearts": e.dmg, "dir": (p.position - position).normalized(), "kb": 220.0, "src": self})
	game.smash_props(position, r, Vector2.UP)


func _contact(r: float) -> void:
	for p: Player in game.living():
		if not has_hit.has(p) and p.position.distance_to(position + atk_dir * r * 0.5) < r + 4.0:
			if game.hurt(p, {"dmg": 10.0, "hearts": e.dmg, "dir": atk_dir, "kb": 190.0, "src": self, "elem": e.get("elem", "")}):
				has_hit[p] = true
				if e.get("thief", false): game.pickpocket(p, 6, position)


func _fire(dir: Vector2, speed: float) -> Projectile:
	var p := Projectile.new()
	p.game = game
	p.net_id = Net.new_id()
	p.src = self
	p.hostile = true
	p.position = center() + dir * 8.0
	p.vel = dir * speed * Pace.v("shot")
	p.hearts = e.dmg
	p.life = 3.4
	p.kb = 110.0
	p.col = Color(e.get("shot", "ff8a3a"))
	p.elem = e.get("elem", "")
	game.world.add_child(p)
	return p


## Patch up the most hurt friend nearby. Kill these first!
func _mend() -> void:
	var worst: Enemy = null
	var low := 0.95
	for o: Enemy in game.enemies:
		if o != self and not o.dead and o.position.distance_to(position) < 130.0 and o.hp / o.max_hp < low:
			low = o.hp / o.max_hp
			worst = o
	if worst:
		worst.hp = minf(worst.hp + worst.max_hp * (0.35 if not worst.is_boss() else 0.03), worst.max_hp)
		worst.hpbar = 2.0
		game.fx.bolt(center(), worst.center(), Color("8fffa0"))
		game.fx.ring(worst.center(), Color("8fffa0"), 22)
		game.fx.text(worst.position + Vector2(0, -24), "HEALED", Color("8fffa0"))
		Sfx.play("potion", 0.35, 0.8)
	else:
		for i in int(e.get("shots", 1)):
			_fire(atk_dir.rotated((i - (int(e.get("shots", 1)) - 1) / 2.0) * 0.28), 110.0)
		Sfx.play("fireball", 0.5, 0.9)


func _separate(d: float) -> void:
	for o: Enemy in game.enemies:
		if o == self or o.launch > 0.0:
			continue
		var v := position - o.position
		var m := radius + o.radius
		if v.length_squared() < m * m and v != Vector2.ZERO:
			var r: Array = game.dungeon.move(position, v.normalized() * d * 45.0, radius)
			position = r[0]


# --- hurt and die -------------------------------------------------------------------

func on_hurt(dir: Vector2, kb: float, stun: float) -> void:
	knock = dir * kb * kb_mult
	stagger = maxf(stagger, 0.16 if not elite else 0.05)
	if stun > 0.0: stagger = maxf(stagger, stun)
	flash_col = Color.WHITE
	flash = 1.0 if not is_boss() else maxf(flash, 0.45) # four people hitting a boss must not white it out
	squash = Vector2(0.72, 1.28)
	hpbar = 2.0


## Dying is two beats: the body is flung, white-hot, then bursts into its own pixels.
func die(dir: Vector2, power: float) -> void:
	if dead:
		return
	dead = true
	launch = 0.13 if not elite else 0.2
	launch_dir = dir if dir != Vector2.ZERO else Vector2.from_angle(randf() * TAU)
	spin = randf_range(9.0, 16.0) * signf(launch_dir.x + 0.01)
	knock = launch_dir * clampf(power, 140.0, 380.0)
	if hand: hand.visible = false
	body.position = Vector2.ZERO
	if fell: launch = 0.4


func _tick_launch(d: float) -> void:
	launch -= d
	if fell: # down the hole it goes
		body.scale = Vector2.ONE * maxf(launch / 0.4, 0.05)
		body.rotation += spin * d
		position += Vector2(0, 14) * d
		queue_redraw()
		if launch <= 0.0: queue_free()
		return
	position = game.dungeon.move(position, knock * d, radius)[0]
	body.rotation += spin * d
	flash = 1.0
	mat.set_shader_parameter("flash", 1.0)
	if randf() < 0.7:
		game.fx.blood(position, -launch_dir, Color(e.blood), 2, 50.0)
	queue_redraw()
	if launch <= 0.0:
		game.fx.shatter(spr.texture, position, face_left, launch_dir, clampf(knock.length() * 0.55, 80.0, 200.0), 1 if spr.texture.get_height() < 20 else 2)
		game.fx.blood(position, launch_dir, Color(e.blood), 20 if not elite else 40, 130.0)
		game.fx.ring(center(), Color(e.blood).lightened(0.4), 22.0 * scale.x, 4, 0.25)
		Sfx.play("kill", 0.75)
		queue_free()


func _pose() -> void:
	if not hand:
		return
	var a := atk_dir.angle() if state in ["wind", "act"] else (target.center() - center()).angle() if target else 0.0
	if e.weapon == "bow":
		hand.rotation = a
		wspr.texture = Art.t("weapon_bow_2" if state == "wind" else "weapon_bow")
		return
	var off := 1.3 * strafe
	if state == "wind": off = -2.0 * strafe * minf(st / 0.2, 1.0) + 1.3 * strafe * (1.0 - minf(st / 0.2, 1.0))
	elif state == "act": off = lerpf(-2.0, 1.3, minf(st / 0.1, 1.0)) * strafe
	hand.rotation = a + off + PI / 2
	hand.z_index = -1 if sin(a) < -0.3 else 0


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.4))
	draw_circle(Vector2.ZERO, radius + 1.5, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO)
	if launch > 0.0:
		return
	if e.get("guard", false) and is_instance_valid(target) and target and guarding(-(target.position - position).normalized()):
		var g := (target.position - position).angle()
		draw_arc(Vector2(0, -7), 11, g - 0.8, g + 0.8, 10, Color(0.75, 0.9, 1.0, 0.7), 2.0)
	if state == "wind" and e.ai == "archer":
		draw_line(Vector2(0, -8), Vector2(0, -8) + atk_dir * 150.0 / scale.x, Color(1, 0.3, 0.2, 0.25 + 0.3 * st / wind()), 1.0)
	var top := -spr.texture.get_height() - 5.0
	if state == "wind" and not is_boss():
		Art.text(self, Vector2(0, top - 1), "!", Color("ff5a4a"), 8, 1)
	if (hpbar > 0.0 or elite) and not is_boss() and hp < max_hp:
		draw_rect(Rect2(-8, top, 16, 3), Art.INK)
		draw_rect(Rect2(-7, top + 1, 14 * hp / max_hp, 1), Color("ff5a4a"))
	if stagger > 0.4:
		for i in 3:
			var q := Vector2.from_angle(Time.get_ticks_msec() * 0.006 + i * TAU / 3) * Vector2(7, 3) + Vector2(0, top + 2)
			draw_rect(Rect2(q, Vector2(2, 2)), Art.GOLD)
