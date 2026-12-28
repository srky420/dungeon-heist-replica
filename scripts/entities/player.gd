class_name Player
extends Actor
## A hero. Reads one InputFrame per tick and knows nothing about devices, bots or networks.

var slot: Session.Slot
var cls := {}
var frame := InputFrame.new()
var prev := 0
var aim := Vector2.RIGHT
var hand := Node2D.new()
var wspr := Sprite2D.new()
var invuln := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.RIGHT
var dash_hits := false ## Shadow Strike: the dash itself cuts
var atk_cd := 0.0
var swing_t := 99.0
var swing_len := 0.12
var swing_side := 1.0
var swing_hit := {}
var swing_mult := 1.0
var combo := 0
var combo_t := 0.0
var charge := 0.0
var axe_out := false
var spin_t := 0.0
var spin_tick := 0.0
var special_cd := 0.0
var rage := 0.0
var haste := 0.0
var stone := 0.0
var shielded := false
var hit_count := 0
var revive := 0.0
var step_t := 0.0
var gone := false ## walked out of the vault
var spited := false
var focus: Node2D ## what the interact button would use right now
var shade_t := 0.0
var locked := false ## standing in the exit circle, hands off the controls
var fury := 0 ## fighters: stacks from kills
var fury_t := 0.0
var blood_t := 0.0 ## Bloodlust perk
var mercy := 0 ## healers: hits until the next heal
var steal := false ## this dash picks pockets
var last_boo := 0.0
var grave := Vector2.ZERO


func setup(g: Game, s: Session.Slot) -> void:
	game = g
	slot = s
	net_id = Net.new_id()
	var h: Dictionary = Heroes.LIST[s.hero]
	cls = Heroes.CLASSES[h.cls]
	setup_body(h.spr)
	radius = 5.0
	hp = s.hp
	hand.position = Vector2(0, -7)
	hand.add_child(wspr)
	add_child(hand)
	var l := PointLight2D.new()
	l.texture = Art.glow
	l.texture_scale = 2.6
	l.color = Color(game.theme.light)
	safe_pos = position
	l.energy = 1.0 / pow(game.team_size(), 0.8) # so four torches don't bleach the room
	l.position = Vector2(0, -8)
	add_child(l)
	shielded = s.relics.has("shield")
	refresh_weapon()


func weapon() -> Dictionary:
	return slot.weapons[slot.active] if slot.active < slot.weapons.size() else Weapons.NONE


func armed() -> bool:
	return not slot.weapons.is_empty()


func refresh_weapon() -> void:
	var w := weapon()
	charge = 0.0
	wspr.visible = armed()
	if not armed():
		return
	wspr.texture = Art.t("weapon_" + w.id)
	var hh := wspr.texture.get_height()
	wspr.offset = Vector2(3, 0) if w.kind == "bow" else Vector2(0, -hh / 2.0 - 1)
	wspr.scale = Vector2.ONE * float(w.size)


func airborne() -> bool:
	return dash_t > 0.0


func passive(id: String) -> bool:
	return cls.passive == id


func perk(id: String) -> int:
	return slot.perk(id)


## Seconds between attacks with this weapon, after pace and perks.
func gap(w: Dictionary) -> float:
	return float(w.cd) * Pace.v("atk") / (1.0 + 0.07 * perk("quick"))


# --- the exit circle ----------------------------------------------------------------

func lock_in(at: Vector2) -> void:
	if locked:
		return
	locked = true
	vel = Vector2.ZERO
	knock = Vector2.ZERO
	charge = 0.0
	spin_t = 0.0
	face_left = at.x < position.x
	squash = Vector2(1.25, 0.8)
	Sfx.play("equip", 0.6, 1.2)
	game.fx.ring(center(), slot.color(), 26)


func unlock() -> void:
	if locked:
		locked = false
		Sfx.play("ui_back", 0.5)


func _tick_locked(d: float) -> void:
	vel = Vector2.ZERO
	if pressed(InputFrame.CANCEL) or pressed(InputFrame.DASH) or not game.exit.open:
		unlock()
	elif pressed(InputFrame.SWAP) and game.can_betray(self):
		game.break_truce(self)
	step(d)
	animate(d, false)
	_pose_weapon()
	queue_redraw()


func pressed(b: int) -> bool:
	return frame.has(b) and prev & b == 0


func relic(id: String) -> int:
	return slot.relics.get(id, 0)


func move_speed() -> float:
	return cls.spd * Pace.v("hero") * (1.0 + 0.12 * relic("boots") + 0.05 * perk("swift") + 0.08 * Session.crew.get("wind", 0)) * (1.25 if blood_t > 0 else 1.0) * (1.35 if haste > 0 else 1.0) * speed_mult()


func _physics_process(d: float) -> void:
	if gone:
		return
	prev = frame.buttons
	frame = slot.source.sample(self) if not game.input_locked else InputFrame.new()
	if not slot.alive:
		if game.phase == Game.Phase.FINALE: _tick_ghost(d)
		else: _tick_downed(d)
		return
	if hold > 0.0:
		hold -= d
		return
	tick_status(d)
	for k in ["invuln", "dash_cd", "atk_cd", "combo_t", "rage", "haste", "stone", "fury_t", "blood_t"]:
		set(k, maxf(get(k) - d, 0.0))
	special_cd = maxf(special_cd - d * (2.5 if haste > 0 else 1.0), 0.0)
	swing_t += d
	if fury_t <= 0.0: fury = 0
	if locked:
		_tick_locked(d)
		return
	_aim()
	if pressed(InputFrame.DASH) and dash_cd <= 0.0 and frozen <= 0.0:
		_dash(frame.move if frame.move != Vector2.ZERO else aim, 0.17)
	if dash_t > 0.0:
		dash_t -= d
		vel = dash_dir * (330.0 if dash_hits else 285.0)
		shade_t -= d
		if shade_t <= 0.0:
			shade_t = 0.03
			game.fx.ghost(spr.texture, position, Vector2(-spr.texture.get_width() / 2.0, -spr.texture.get_height()), face_left, slot.color())
		if dash_hits:
			_hit_circle(14.0, weapon().dmg * (1.6 if steal else 2.2), 160.0, dash_dir, swing_hit)
		if dash_t <= 0.0:
			dash_hits = false
			steal = false
			game.fx.dust(position, 3)
	else:
		var want := frame.move * move_speed()
		if spin_t > 0.0: want *= 0.8
		elif charge > 0.0: want *= 0.6
		if stagger > 0.0: want *= 0.3
		vel = vel.move_toward(want, d * 1100.0)
	step(d)
	for o in game.players: # shoulder room
		if o != self and o.slot.alive and not o.gone and dash_t <= 0.0:
			var gap := position - o.position
			if gap.length_squared() < 100.0:
				var push := (gap.normalized() if gap != Vector2.ZERO else Vector2.from_angle(slot.index * 1.6)) * d * 20.0
				position = game.dungeon.move(position, push, radius)[0]
				o.position = game.dungeon.move(o.position, -push, o.radius)[0] # idle friends step aside instead of blocking
	game.keep_on_screen(self)
	_attack(d)
	_special(d)
	_use(d)
	var moving := frame.move.length() > 0.1 and dash_t <= 0.0
	if moving:
		step_t -= d * vel.length()
		if step_t <= 0.0:
			step_t = 26.0
			Sfx.play("step", 0.12, 1.2, 0.2)
			game.fx.dust(position, 1)
	animate(d, moving)
	body.rotation = lerp_angle(body.rotation, clampf(vel.x * 0.0011, -0.12, 0.12), 0.25)
	spr.modulate.a = 0.45 if invuln > 0.0 and dash_t <= 0.0 and int(invuln * 18.0) % 2 == 0 else 1.0
	flash_col = Color.WHITE
	if stone > 0: base_tint = Color(0.6, 0.62, 0.66, 0.9)
	elif rage > 0: base_tint = Color(1.0, 0.75, 0.35, 0.55)
	else: base_tint = Color(1, 1, 1, 0)
	_pose_weapon()
	queue_redraw()


func _aim() -> void:
	if frame.aim != Vector2.ZERO:
		aim = frame.aim.normalized()
	else:
		var w := weapon()
		var reach: float = 170.0 if w.kind in ["bow", "staff", "throw"] else 70.0
		var tg := game.nearest_target(self, reach)
		if tg: aim = (tg.center() - center()).normalized()
		elif frame.move != Vector2.ZERO: aim = frame.move.normalized()
	if absf(aim.x) > 0.05:
		face_left = aim.x < 0


func _dash(dir: Vector2, secs: float) -> void:
	dash_dir = dir.normalized()
	dash_t = secs
	dash_cd = 0.68 * pow(0.7, relic("feather")) * (1.0 - 0.12 * perk("nimble"))
	invuln = maxf(invuln, secs + 0.08)
	squash = Vector2(1.35, 0.7)
	charge = 0.0
	Sfx.play("dash", 0.6)
	game.fx.dust(position, 5)


# --- attacks -----------------------------------------------------------------

## Is the stairs or vault circle what the buttons would act on?
func at_exit() -> bool:
	return is_instance_valid(focus) and focus is Props.Exit


func damage_mult() -> float:
	var m: float = 1.0 + 0.4 * relic("dagger") + 0.08 * perk("sharp") + 0.1 * Session.crew.get("war", 0) + 0.25 * slot.pact + 0.06 * fury
	if relic("skull") > 0:
		m += 0.6 * relic("skull") * (1.0 - float(slot.hp) / slot.max_hp)
	return m * (2.0 if rage > 0 else 1.0) * Pace.v("atk")


func _attack(d: float) -> void:
	var w := weapon()
	if spin_t > 0.0 or frozen > 0.0:
		return
	var held := frame.has(InputFrame.ATTACK) and dash_t <= 0.0
	match w.kind:
		"none":
			if pressed(InputFrame.ATTACK):
				_empty_handed()
		"swing", "thrust":
			if held and atk_cd <= 0.0:
				_start_swing(w)
			if swing_t < swing_len + 0.05 and not dash_hits:
				_swing_hits(w)
		"bow":
			if held and atk_cd <= 0.0:
				if charge == 0.0: Sfx.play("bow", 0.5, 1.2)
				var was := charge
				charge = minf(charge + d / (0.55 * Pace.v("atk") / (1.0 + 0.07 * perk("quick"))), 1.0)
				if was < 1.0 and charge >= 1.0:
					game.fx.star(center() + aim * 12, slot.color(), 10)
					Sfx.play("tick", 0.4, 1.6)
			elif charge > 0.0:
				_loose(w, charge)
				charge = 0.0
				atk_cd = gap(w)
		"staff":
			if held and atk_cd <= 0.0:
				atk_cd = gap(w)
				_shoot(w, aim, 1.0)
				Sfx.play("fireball", 0.6, 1.2 if w.boom > 0 else 1.7)
				knock -= aim * 35.0
		"throw":
			if held and atk_cd <= 0.0 and not axe_out:
				atk_cd = gap(w)
				axe_out = true
				var p := _projectile(w, aim, 1.0)
				p.look = "axe"
				p.vel = aim * 300.0
				p.size = 6.0
				p.life = 3.0
				Sfx.play("swing", 0.7, 0.9)
				game.world.add_child(p)


func _start_swing(w: Dictionary) -> void:
	atk_cd = gap(w)
	swing_len = clampf(gap(w) * 0.34, 0.08, 0.2)
	swing_t = 0.0
	swing_side = -swing_side
	swing_hit = {}
	combo = combo + 1 if combo_t > 0.0 else 1
	combo_t = gap(w) + 0.35
	var heavy := combo % 3 == 0
	swing_mult = 1.5 if heavy else 1.0
	knock += aim * (75.0 if heavy else 45.0)
	squash = Vector2(1.12, 0.9)
	var elem_col := {"fire": Color("ff8a3a"), "ice": Color("8fe6ff"), "poison": Color("8fdc5a")}.get(w.elem, slot.color()) as Color
	var c: Color = Weapons.RCOL[w.rarity] if w.rarity >= 3 and w.elem == "" else elem_col
	if w.kind == "thrust":
		game.fx.thrust(center() + aim * 4, aim.angle(), w.rng, c)
	else:
		game.fx.slash(center(), aim.angle(), w.rng * (1.1 if heavy else 1.0), deg_to_rad(w.arc), swing_side, c)
	Sfx.play("swing", 0.55, (0.8 if heavy else 1.0) * clampf(0.38 / w.cd, 0.6, 1.4))


func _swing_hits(w: Dictionary) -> void:
	var reach: float = w.rng * (1.1 if swing_mult > 1.0 else 1.0)
	var half := deg_to_rad(w.arc) * 0.5 + 0.15
	for a: Actor in game.targets(self, false):
		if swing_hit.has(a) or a.airborne():
			continue
		var to := a.center() - center()
		if to.length() > reach + a.radius or (to.length() > 10.0 and absf(aim.angle_to(to)) > half + a.radius / maxf(to.length(), 1.0)):
			continue
		if not game.dungeon.sees(position, a.position):
			continue
		swing_hit[a] = true
		_melee_hit(a, w, w.dmg * swing_mult, w.kb * (1.5 if swing_mult > 1.0 else 1.0), to.normalized().lerp(aim, 0.5).normalized())
	for p: Projectile in game.projectiles():
		if p.hostile and p.look != "bomb" and p.position.distance_to(center()) < reach + 6.0 and absf(aim.angle_to(p.position - center())) < half + 0.3:
			p.deflect(self, aim)
	game.smash_props(center() + aim * reach * 0.65, 13.0, aim)


func _melee_hit(a: Actor, w: Dictionary, dmg: float, kb: float, dir: Vector2) -> void:
	game.hurt(a, {"melee": true, "dmg": dmg, "dir": dir, "kb": kb, "src": self, "elem": w.elem, "crit": w.crit, "stun": w.stun, "leech": w.leech, "greed": w.greed, "heavy": swing_mult > 1.0 or w.dmg > 30.0, "at": a.center() - dir * a.radius})


func _hit_circle(r: float, dmg: float, kb: float, dir: Vector2, memory: Dictionary) -> void:
	for a: Actor in game.targets(self, false):
		if memory.has(a) or a.center().distance_to(center()) > r + a.radius or not game.dungeon.sees(position, a.position):
			continue
		memory[a] = true
		_melee_hit(a, weapon(), dmg, kb, dir if dir != Vector2.ZERO else (a.center() - center()).normalized())
		if steal: game.pickpocket(a, 0, position, self)


func _projectile(w: Dictionary, dir: Vector2, mult: float) -> Projectile:
	var p := Projectile.new()
	p.game = game
	p.net_id = Net.new_id()
	p.src = self
	p.position = center() + dir * 9.0
	p.vel = dir * 260.0
	p.dmg = w.dmg * mult
	p.kb = w.kb
	p.elem = w.elem
	p.crit = w.crit
	p.boom = w.boom
	p.homing = w.homing
	p.stun = w.stun
	p.life = w.rng / 200.0
	return p


func _shoot(w: Dictionary, dir: Vector2, mult: float) -> void:
	var p := _projectile(w, dir, mult)
	p.col = {"fire": Color("ff8a3a"), "ice": Color("8fe6ff"), "poison": Color("8fdc5a")}.get(w.elem, slot.color())
	p.size = 4.0 * w.size
	p.vel = dir * (210.0 if w.homing > 0 else 250.0)
	game.world.add_child(p)
	game.fx.sparks(p.position, p.col, 5, 80, dir)


func _loose(w: Dictionary, power: float) -> void:
	var p := _projectile(w, aim, 0.5 + power * 1.1)
	p.look = "arrow"
	p.col = Art.CREAM
	p.size = 3.0
	p.vel = aim * (230.0 + 230.0 * power)
	p.pierce = 2 if power >= 1.0 else 0
	p.kb = w.kb * (0.5 + power)
	game.world.add_child(p)
	squash = Vector2(0.88, 1.12)
	knock -= aim * 50.0 * power
	Sfx.play("swing", 0.6, 1.5)
	Sfx.play("bow", 0.8, 0.9)
	if power >= 1.0:
		Juice.shake(0.08, -aim * 0.4)


func axe_home() -> void:
	axe_out = false


# --- specials ------------------------------------------------------------------

func _special(d: float) -> void:
	if spin_t > 0.0:
		spin_t -= d
		spin_tick -= d
		if spin_tick <= 0.0:
			spin_tick = 0.16
			swing_side = 1.0
			game.fx.slash(center(), randf() * TAU, 36.0, TAU * 0.9, 1.0, slot.color())
			_hit_circle(36.0, weapon().dmg * 0.75, 130.0, Vector2.ZERO, {})
			game.smash_props(center(), 34.0, aim)
			for p: Projectile in game.projectiles():
				if p.hostile and p.look != "bomb" and p.position.distance_to(center()) < 38.0:
					p.deflect(self, (p.position - center()).normalized())
			Sfx.play("swing", 0.7, 0.9)
	if not pressed(InputFrame.SPECIAL) or special_cd > 0.0 or frozen > 0.0:
		return
	if not armed():
		_empty_handed()
		return
	special_cd = cls.cd * (1.0 - 0.1 * perk("focus"))
	Sfx.play("special", 0.45, 1.1)
	game.fx.ring(center(), slot.color(), 26, 3, 0.25)
	var w := weapon()
	match Heroes.LIST[slot.hero].cls:
		"knight":
			spin_t = 0.8
			spin_tick = 0.0
			invuln = maxf(invuln, 0.3)
		"elf":
			for i in 9:
				var p := _projectile(w, aim.rotated((i - 4) * 0.16), 0.0)
				p.dmg = maxf(w.dmg, 14.0) * 0.9
				p.look = "arrow"
				p.size = 3.0
				p.vel = p.vel.normalized() * 380.0
				p.life = 1.2
				p.boom = 0.0
				game.world.add_child(p)
			knock -= aim * 160.0
			Sfx.play("bow", 1.0, 0.7)
			Juice.shake(0.25, -aim * 0.6)
		"dwarf":
			squash = Vector2(1.5, 0.6)
			game.fx.ring(position, Color("ffcf8a"), 62, 7, 0.4)
			game.fx.dust(position, 22)
			Juice.shake(0.55)
			Juice.shockwave(position, 0.8)
			Juice.stop(0.06, true)
			Sfx.play("boom", 0.8)
			for a: Actor in game.targets(self, false):
				if a.position.distance_to(position) < 60.0 + a.radius and not a.airborne():
					game.hurt(a, {"dmg": w.dmg * 1.4, "hearts": 2, "dir": (a.position - position).normalized(), "kb": 280.0, "src": self, "stun": 1.1, "crit": 0.0, "elem": ""})
			game.smash_props(position, 56.0, Vector2.UP)
		"wizard":
			game.fx.ring(position, Color("8fe6ff"), 74, 8, 0.45)
			game.fx.sparks(center(), Color("8fe6ff"), 40, 230)
			Juice.shake(0.3)
			Sfx.play("glass", 0.8)
			for a: Actor in game.targets(self, false):
				if a.position.distance_to(position) < 72.0 + a.radius:
					game.hurt(a, {"dmg": 14.0, "hearts": 1, "dir": (a.position - position).normalized(), "kb": 60.0, "src": self, "elem": "ice", "crit": 0.0})
					a.frozen = 0.8 if a is Player or a is Boss else 2.0
		"cleric":
			game.zone("heal", position, 48.0, 5.0, self, w.dmg * 0.5)
			game.fx.ring(position, Color("ffe9a8"), 56, 6, 0.5)
			Sfx.play("revive", 0.5, 1.2)
		"doctor":
			var at := position + aim * 46.0
			if game.dungeon.opaque_at(at): at = position + aim * 14.0
			game.zone("poison", at, 44.0, 5.0, self, maxf(w.dmg * 0.45, 8.0))
			game.fx.ring(at, Color("8fdc5a"), 50, 6, 0.5)
			Sfx.play("glass", 0.8, 0.7)
		"pumpkin":
			for i in 3:
				game.lob(self, position + aim.rotated((i - 1) * 0.42) * (62.0 + 12.0 * (i % 2)), maxf(w.dmg * 1.4, 26.0), 34.0)
			Sfx.play("swing", 0.8, 0.6)
		"lizard", "bandit":
			swing_hit = {}
			_dash(aim, 0.24)
			steal = Heroes.LIST[slot.hero].cls == "bandit"
			dash_hits = true
			invuln = 0.4
			Sfx.play("teleport", 0.4, 1.4)


# --- items ----------------------------------------------------------------------

func _use(d: float) -> void:
	focus = game.interactable(self)
	if at_exit() and pressed(InputFrame.SWAP) and game.can_betray(self):
		game.break_truce(self)
		return
	if pressed(InputFrame.SWAP) and slot.weapons.size() > 1 and not axe_out:
		slot.active = 1 - slot.active
		refresh_weapon()
		atk_cd = 0.12
		Sfx.play("equip", 0.5)
		game.fx.text(position + Vector2(0, -28), weapon().name, Weapons.RCOL[weapon().rarity])
	if pressed(InputFrame.DROP):
		_toss()
	if pressed(InputFrame.POTION) and slot.potion != "":
		_drink()
	if focus is Player:
		var ally := focus as Player
		if frame.has(InputFrame.INTERACT):
			ally.revive += d / 1.5 * (1.0 + 0.4 * perk("medic")) * (2.0 if passive("mercy") else 1.0)
			if ally.revive >= 1.0:
				ally.get_up(0.5 + 0.2 * perk("medic"))
	elif focus and pressed(InputFrame.INTERACT):
		if focus is Pickup: game.collect(focus, self)
		else: focus.use(self)


func _empty_handed() -> void:
	game.fx.text(position + Vector2(0, -28), "NO WEAPON", Art.RED)
	Sfx.play("ui_error", 0.4)


## Toss the held weapon where you're aiming. A friend standing roughly that way gets it at their feet.
func _toss() -> void:
	if not armed():
		_empty_handed()
		return
	if axe_out or spin_t > 0.0 or dash_t > 0.0 or frozen > 0.0:
		return
	var w := weapon()
	var dir := aim
	var reach := 52.0
	var friend: Player = null
	var bd := 135.0
	for p: Player in game.living():
		var to := p.position - position
		if p != self and to.length() < bd and absf(aim.angle_to(to)) < 0.6 and game.dungeon.sees(position, p.position):
			bd = to.length()
			friend = p
			dir = to.normalized()
			reach = maxf(bd - 8.0, 6.0)
	slot.weapons.remove_at(slot.active)
	slot.active = 0
	swing_t = 99.0
	refresh_weapon()
	game.toss_weapon(self, w, dir, reach, friend)
	squash = Vector2(1.2, 0.85)
	Sfx.play("swing", 0.5, 0.8)


func _drink() -> void:
	var id := slot.potion
	if id == "red" and slot.hp >= slot.max_hp:
		return
	slot.potion = ""
	match id:
		"red":
			heal(4)
			if perk("alchemist") > 0: # pour some out for the crew
				for q: Player in game.living():
					if q != self and q.position.distance_to(position) < 90.0:
						q.heal(2 * perk("alchemist"))
		"yellow": rage = 8.0
		"blue": haste = 8.0
		"green": stone = 6.0
	var c: Color = Relics.POTIONS[id].c
	Sfx.play("potion", 0.5)
	game.fx.ring(center(), c, 30)
	game.fx.sparks(center(), c, 16, 90)
	game.fx.text(position + Vector2(0, -28), {"red": "HEALED", "yellow": "RAGE!", "blue": "HASTE!", "green": "STONE SKIN"}[id], c)


func heal(n: int) -> void:
	slot.hp = mini(slot.hp + n, slot.max_hp)
	hp = slot.hp
	game.fx.sparks(center(), Color("ff6a7a"), 8, 60)


# --- getting hurt -----------------------------------------------------------------

## Returns false if the hit did not land.
func take_hit(info: Dictionary, hearts: int) -> bool:
	if not slot.alive or gone or invuln > 0.0 or dash_t > 0.0:
		return false
	var dir: Vector2 = info.get("dir", Vector2.ZERO)
	if perk("thick") > 0 and randf() < 0.1 * perk("thick"):
		invuln = 0.5
		game.fx.text(position + Vector2(0, -28), "SHRUGGED OFF", Color("5fb0ff"))
		Sfx.play("clang", 0.6, 0.8)
		return true
	if passive("tank") and hearts > 1:
		hearts -= 1
	if shielded:
		shielded = false
		invuln = 0.8
		game.fx.ring(center(), Color("5cb8ff"), 30)
		game.fx.text(position + Vector2(0, -28), "BLOCKED", Color("5cb8ff"))
		Sfx.play("clang")
		return true
	if stone > 0.0:
		hearts = 0
		knock = Vector2.ZERO
	else:
		knock = dir * minf(float(info.get("kb", 120.0)), 260.0)
	if hearts >= slot.hp and slot.second_wind > 0:
		slot.second_wind -= 1
		hearts = slot.hp - 1
		game.fx.ring(center(), Art.GOLD, 60, 8)
		game.fx.text(position + Vector2(0, -34), "SECOND WIND!", Art.GOLD, 16, 1.2)
		Sfx.play("revive", 0.7)
		blood_t = 3.0
	slot.hp -= hearts
	hp = slot.hp
	locked = false
	invuln = 0.38 if info.get("src") is Player else 0.85
	stagger = 0.12
	charge = 0.0
	flash = 1.0
	squash = Vector2(0.7, 1.3)
	game.fx.blood(position, dir, Color("c8283a"), 10)
	game.fx.star(center(), Color("ff5a4a"), 20)
	Sfx.play("heavy", 0.8)
	Juice.shake(0.4, dir * 0.5)
	Juice.stop(0.07, true)
	Juice.split = 0.8
	if slot.device != "bot":
		Juice.hurt = 0.55
	Juice.rumble(slot.pad(), 0.4, 0.8, 0.22)
	if slot.hp <= 0:
		game.player_down(self, info)
	return true


func go_down(dir: Vector2) -> void:
	slot.alive = false
	locked = false
	grave = position
	last_boo = 1.0
	slot.downs += 1
	revive = 0.0
	vel = Vector2.ZERO
	knock = Vector2.ZERO
	spin_t = 0.0
	dash_t = 0.0
	dash_hits = false
	axe_out = false
	burn = 0.0
	poison = 0.0
	frozen = 0.0
	chill = 0.0
	body.visible = false
	hand.visible = false
	game.fx.shatter(spr.texture, position, face_left, dir, 170.0, 1)
	game.fx.blood(position, dir, Color("c8283a"), 45, 170.0)


func _tick_downed(d: float) -> void:
	revive = maxf(revive - d * 0.15, 0.0)
	queue_redraw()


## At the vault the dead don't leave. They float about and shove whoever is still counting gold.
func _tick_ghost(d: float) -> void:
	last_boo = maxf(last_boo - d, 0.0)
	anim_t += d * 6.0
	position += frame.move * 105.0 * d
	var half := Game.VIEW / game.cam.zoom.x / 2.0 - Vector2(12, 12)
	position = game.cam.position + (position - game.cam.position).clamp(-half, half)
	if frame.move.x != 0.0: face_left = frame.move.x < 0
	if pressed(InputFrame.ATTACK) and last_boo <= 0.0:
		last_boo = 2.6
		game.fx.ring(center(), Color("bfe6ff"), 40, 5, 0.35)
		game.fx.text(position + Vector2(0, -26), "BOO!", Color("bfe6ff"), 16, 0.9)
		Sfx.play("magic", 0.5, 0.5)
		for p: Player in game.living():
			var to := p.position - position
			if to.length() < 40.0 and p.dash_t <= 0.0:
				if p.locked: # each ghost can pull somebody off the door once, not forever
					if spited: continue
					spited = true
					p.unlock()
				p.knock = (to.normalized() if to != Vector2.ZERO else Vector2.RIGHT) * 260.0
				p.chill = 0.7
				p.squash = Vector2(0.7, 1.3)
	queue_redraw()


func get_up(frac: float) -> void:
	if slot.alive:
		return
	slot.alive = true
	slot.hp = maxi(2, int(slot.max_hp * frac))
	hp = slot.hp
	revive = 0.0
	invuln = 1.6
	body.visible = true
	hand.visible = true
	refresh_weapon()
	Sfx.play("revive", 0.6)
	game.fx.ring(position, slot.color(), 44)
	game.fx.sparks(center(), slot.color(), 24, 130)


# --- looks ---------------------------------------------------------------------------

func _pose_weapon() -> void:
	var w := weapon()
	if not armed():
		return
	wspr.visible = not (w.kind == "throw" and axe_out)
	hand.z_index = -1 if aim.y < -0.35 and swing_t > swing_len else 0
	var a := aim.angle()
	hand.scale = body.scale
	if spin_t > 0.0:
		hand.rotation = anim_t * 6.0
		return
	match w.kind:
		"bow":
			hand.rotation = a
			wspr.flip_v = false
			wspr.position = Vector2(4 - charge * 2.0, 0)
			wspr.texture = Art.t("weapon_bow_2" if charge > 0.35 else "weapon_bow")
		"staff", "thrust":
			var push := 0.0
			if swing_t < swing_len and w.kind == "thrust": push = sin(swing_t / swing_len * PI) * 15.0
			if w.kind == "staff": push = -6.0 * clampf(atk_cd / w.cd, 0, 1) - 6.0
			hand.rotation = a + PI / 2
			wspr.position = Vector2(0, -push)
		"throw":
			hand.rotation = a + PI / 2 - 1.2 * swing_side
			wspr.position = Vector2.ZERO
		_:
			var arc := deg_to_rad(w.arc) * 0.5
			var off := arc * swing_side
			if swing_t < swing_len:
				var k := 1.0 - pow(1.0 - swing_t / swing_len, 3.0)
				off = lerpf(-arc, arc, k) * swing_side
			hand.rotation = a + off + PI / 2
			wspr.position = Vector2(0, -2)


func _draw() -> void:
	var c := slot.color()
	if not slot.alive:
		if gone: return
		if game.phase == Game.Phase.FINALE:
			draw_texture(Art.t("icon_skull"), grave - position + Vector2(-5, -8))
			var f := Art.hero_frame(Heroes.LIST[slot.hero].spr, false, anim_t)
			draw_set_transform(Vector2(0, -4 + sin(anim_t * 0.6) * 2.0), 0, Vector2(-1 if face_left else 1, 1))
			draw_texture(f, Vector2(-f.get_width() / 2.0, -f.get_height()), Color(0.7, 0.9, 1.0, 0.5 if last_boo <= 0.0 else 0.25))
			draw_set_transform(Vector2.ZERO)
			return
		draw_set_transform(Vector2(0, 1), 0, Vector2(1, 0.45))
		draw_arc(Vector2.ZERO, 14, 0, TAU, 28, Color(c, 0.5), 1.5)
		if revive > 0: draw_arc(Vector2.ZERO, 14, -PI / 2, -PI / 2 + TAU * revive, 28, Color.WHITE, 3.0)
		draw_set_transform(Vector2.ZERO)
		draw_texture(Art.t("icon_skull"), Vector2(-5, -8))
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.45))
	draw_circle(Vector2.ZERO, 8, Color(0, 0, 0, 0.4))
	draw_arc(Vector2.ZERO, 9, 0, TAU, 24, Color(c, 0.85), 1.6)
	draw_set_transform(Vector2.ZERO)
	if frame.aim == Vector2.ZERO or slot.device.begins_with("pad"):
		var q := Vector2(0, -7) + aim * 23.0
		draw_rect(Rect2(q - Vector2(1, 1), Vector2(2, 2)), Color(c, 0.8))
	if charge > 0.05:
		draw_rect(Rect2(-8, -27, 16, 3), Art.INK)
		draw_rect(Rect2(-7, -26, 14 * charge, 1), Color.WHITE if charge >= 1.0 else c)
	if locked:
		var bob := sin(Time.get_ticks_msec() * 0.006)
		var at := Vector2(0, -spr.texture.get_height() - 4 + bob) # a little padlock
		draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 8)), Art.INK)
		draw_arc(at - Vector2(0, 4), 3.0, PI, TAU, 8, Art.INK, 4.0)
		draw_arc(at - Vector2(0, 4), 3.0, PI, TAU, 8, c.lightened(0.3), 1.6)
		draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 6)), c.lightened(0.3))
		draw_rect(Rect2(at - Vector2(0.5, 2), Vector2(1, 2)), Art.INK)
		draw_arc(Vector2(0, 0), 12, 0, TAU, 28, c, 1.5)
	elif not armed():
		Art.text(self, Vector2(0, -27), "UNARMED", Color(1, 0.45, 0.4, 0.65 + 0.35 * sin(anim_t)), 8, 1)
	if shielded:
		draw_arc(Vector2(0, -9), 12, 0, TAU, 24, Color(0.36, 0.72, 1.0, 0.35), 1.0)
