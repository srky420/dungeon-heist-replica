class_name BotSource
extends InputSource
## A computer-controlled partner. Fights beside you, picks you up, and might stab you at the door.

var path := PackedVector2Array()
var path_t := 0.0
var goal := Vector2.ZERO
var strafe := 1.0
var strafe_t := 0.0
var react := 0.0
var tapping := false
var greed := randf() ## above 0.6 = will turn on the team
var strike_t := randf_range(0.5, 5.5)
var grudge: Player
var last_hp := 0
var room_goal: DungeonGen.Room
var bored := 0.0
var skip_loot := 0.0


func sample(p: Player) -> InputFrame:
	var f := InputFrame.new()
	var g := p.game
	var d := p.get_physics_process_delta_time()
	if g.phase == Game.Phase.OVER or not p.slot.alive:
		return f
	strafe_t -= d
	react -= d
	if strafe_t <= 0.0:
		strafe_t = randf_range(0.6, 1.6)
		strafe = -strafe
	if p.slot.hp <= p.slot.max_hp / 2 and p.slot.potion == "red" or p.slot.potion != "" and p.slot.potion != "red" and g.boss:
		f.buttons |= InputFrame.POTION if randf() < 0.1 else 0
	if g.phase == Game.Phase.FINALE:
		_finale(p, g, f, d)
	elif not g.room_calm and not g.enemies.is_empty():
		var foe: Actor = null
		var bd := 1e9
		for e: Enemy in g.enemies:
			var dd := e.position.distance_to(p.position)
			if not e.dead and dd < bd:
				bd = dd
				foe = e
		var fallen := _fallen(p, g)
		if fallen and bd > 60.0:
			_revive(p, g, f, fallen, d)
		elif foe:
			_fight(p, g, f, foe, d)
	else:
		_calm(p, g, f, d)
	_dodge(p, g, f)
	tapping = not tapping
	return f


func _walk(p: Player, g: Game, to: Vector2, d: float) -> Vector2:
	if p.position.distance_to(to) < 130.0 and g.dungeon.sees(p.position, to) and g.dungeon.sees(p.position + Vector2(5, 5), to) and g.dungeon.sees(p.position - Vector2(5, 5), to):
		path.clear()
		return (to - p.position).normalized()
	path_t -= d
	if path_t <= 0.0 or path.is_empty() or goal.distance_to(to) > 40.0:
		path_t = 0.6
		goal = to
		path = g.dungeon.path(p.position, to)
	while path.size() > 1 and p.position.distance_to(path[0]) < 7.0:
		path.remove_at(0)
	return (path[0] - p.position).normalized() if not path.is_empty() else Vector2.ZERO


func _fight(p: Player, g: Game, f: InputFrame, foe: Actor, d: float) -> void:
	var w := p.weapon()
	var ranged: bool = w.kind in ["bow", "staff", "throw"]
	var to := foe.center() - p.center()
	var dist := to.length()
	var sees := g.dungeon.sees(p.position, foe.position)
	var want: float = 95.0 if ranged else w.rng * 0.85 + foe.radius
	f.aim = to.normalized()
	if not sees or dist > want + 8.0:
		f.move = _walk(p, g, foe.position, d)
	elif dist < want * 0.55 and ranged:
		f.move = -to.normalized()
	else:
		f.move = to.orthogonal().normalized() * strafe * 0.8
	var danger := foe is Enemy and (foe as Enemy).state in ["wind", "slam_w", "leap"] and dist < 58.0
	if danger and not ranged:
		f.move = -to.normalized()
	if foe is Player and (foe as Player).swing_t < 0.1 and dist < 40.0 and randf() < 0.05:
		f.buttons |= InputFrame.DASH
	if sees and dist < (150.0 if ranged else want + 6.0):
		match w.kind:
			"bow":
				if p.charge < 0.98: f.buttons |= InputFrame.ATTACK
			_: f.buttons |= InputFrame.ATTACK
		if p.special_cd <= 0.0 and dist < 60.0 and randf() < 0.04:
			f.buttons |= InputFrame.SPECIAL


func _dodge(p: Player, g: Game, f: InputFrame) -> void:
	if react > 0.0 or p.dash_cd > 0.0:
		return
	for pr: Projectile in g.projectiles():
		if (pr.hostile or (g.pvp and pr.src != p)) and pr.look != "bomb":
			var rel := p.center() - pr.position
			if rel.length() < 38.0 and pr.vel.dot(rel) > 0.0:
				react = randf_range(0.3, 1.2)
				if randf() < 0.6:
					f.move = pr.vel.orthogonal().normalized() * strafe
					f.buttons |= InputFrame.DASH
				return


func _fallen(p: Player, g: Game) -> Player:
	for q in g.players:
		if q != p and not q.slot.alive:
			return q
	return null


func _revive(p: Player, g: Game, f: InputFrame, q: Player, d: float) -> void:
	if p.position.distance_to(q.position) > 14.0:
		f.move = _walk(p, g, q.position, d)
	else:
		f.buttons |= InputFrame.INTERACT


func _calm(p: Player, g: Game, f: InputFrame, d: float) -> void:
	var fallen := _fallen(p, g)
	if fallen:
		_revive(p, g, f, fallen, d)
		return
	var leader: Player = null
	for q: Player in g.living():
		if q.slot.device != "bot":
			leader = q
			break
	# Grab better gear, but leave the chests for humans to open.
	skip_loot -= d
	bored = maxf(bored - d * 0.3, 0.0)
	for k in g.pickups:
		if skip_loot > 0.0:
			break
		if k.gift_to == p and k.age > 0.6: # someone threw me this
			_go_use(p, g, f, k.position, d)
			return
		if k.tossed_by and k.age < 10.0:
			continue
		if k.kind == "weapon" and k.price == 0 and k.age > 2.5 and k.rarity > p.weapon().rarity and k.position.distance_to(p.position) < 90.0:
			_go_use(p, g, f, k.position, d)
			return
		if k.kind in ["relic", "potion"] and k.price == 0 and k.age > 3.5 and k.position.distance_to(p.position) < 90.0 and (k.kind == "relic" or p.slot.potion == ""):
			_go_use(p, g, f, k.position, d)
			return
	if leader:
		var spot := leader.position + Vector2.from_angle(p.slot.index * 2.1) * 26.0
		if p.position.distance_to(spot) > 24.0 and p.position.distance_to(leader.position) > 30.0:
			f.move = _walk(p, g, spot if not g.dungeon.solid_at(spot) else leader.position, d)
		return
	if p != g.living()[0]:
		var q: Player = g.living()[0]
		if p.position.distance_to(q.position) > 30.0:
			f.move = _walk(p, g, q.position, d)
		return
	_explore(p, g, f, d)


func _go_use(p: Player, g: Game, f: InputFrame, at: Vector2, d: float) -> void:
	bored += d
	if bored > 6.0: # can't get at it (or something else is in the way): forget about loot for a while
		bored = 0.0
		skip_loot = 12.0
	if p.position.distance_to(at) > 10.0: f.move = _walk(p, g, at, d)
	elif tapping: f.buttons |= InputFrame.INTERACT


## With no human left standing, the first bot leads the way.
func _explore(p: Player, g: Game, f: InputFrame, d: float) -> void:
	for c: Props.Chest in g.chests:
		if skip_loot <= 0.0 and not c.opened and c.position.distance_to(p.position) < 160.0:
			_go_use(p, g, f, c.position, d)
			return
	if g.exit and g.exit.open:
		f.move = _walk(p, g, g.exit.position, d) if p.position.distance_to(g.exit.position) > 8.0 else Vector2.ZERO
		return
	var best: DungeonGen.Room = null
	var bd := 1e9
	if room_goal and g.dungeon.gen.rooms.has(room_goal) and not (room_goal.cleared if room_goal.type in ["combat", "elite", "boss"] else room_goal.visited):
		best = room_goal # stick with a decision instead of dithering between two rooms
		bd = 0.0
	for r in g.dungeon.gen.rooms:
		var done := r.cleared if r.type in ["combat", "elite", "boss"] else r.visited
		if done:
			continue
		var dd := p.position.distance_to(g.dungeon.pos_of(r.center())) + (5000.0 if r.type == "boss" else 0.0)
		if dd < bd:
			bd = dd
			best = r
	room_goal = best
	if best:
		f.move = _walk(p, g, g.dungeon.pos_of(g.dungeon.nearest_free(best.center())), d)


func _finale(p: Player, g: Game, f: InputFrame, d: float) -> void:
	if g.pvp:
		if p.slot.hp < last_hp: # someone cut me: remember who was closest
			var nd := 90.0
			for q: Player in g.living():
				if q != p and q.position.distance_to(p.position) < nd:
					nd = q.position.distance_to(p.position)
					grudge = q
		last_hp = p.slot.hp
		if greed > 0.6 and g.living().size() > 1:
			strike_t -= d
			if strike_t <= 0.0 and not _ok(grudge, p):
				var low := 999
				for q: Player in g.living():
					if q != p and q.slot.hp < low:
						low = q.slot.hp
						grudge = q
		if _ok(grudge, p):
			_fight(p, g, f, grudge, d)
			return
	else:
		last_hp = p.slot.hp
	var coin: Pickup = null
	var bd := 130.0
	for k in g.pickups:
		if k.kind == "coin" and k.position.distance_to(p.position) < bd:
			bd = k.position.distance_to(p.position)
			coin = k
	if coin and g.finale_t > 15.0:
		f.move = _walk(p, g, coin.position, d)
	elif p.position.distance_to(g.exit.position) > 18.0 + p.slot.index * 4.0:
		f.move = _walk(p, g, g.exit.position, d)


func _ok(q: Player, me: Player) -> bool:
	return is_instance_valid(q) and q != me and q.slot.alive and not q.gone
