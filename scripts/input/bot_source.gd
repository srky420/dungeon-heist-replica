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
var strike_t := randf_range(0.2, 2.6)
var grudge: Player
var last_hp := 0
var room_goal: DungeonGen.Room
var bored := 0.0
var skip_loot := 0.0
var after: Pickup ## loot I've decided to fetch. Sticking to it beats dithering at the edge of its range.


func sample(p: Player) -> InputFrame:
	var f := InputFrame.new()
	var g := p.game
	var d := p.get_physics_process_delta_time()
	if g.phase == Game.Phase.OVER:
		return f
	if not p.slot.alive:
		if g.phase == Game.Phase.FINALE: _haunt(p, g, f)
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
	if p.position.distance_to(to) < 130.0 and g.dungeon.walkable(p.position, to) and g.dungeon.walkable(p.position + Vector2(5, 5), to) and g.dungeon.walkable(p.position - Vector2(5, 5), to):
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
	if not sees or dist > want + 8.0 or not ranged and not g.dungeon.walkable(p.position, foe.position):
		f.move = _walk(p, g, foe.position, d)
	elif dist < want * 0.55 and ranged:
		f.move = -to.normalized()
	else:
		f.move = to.orthogonal().normalized() * strafe * 0.8
	var danger := foe is Enemy and (foe as Enemy).state in ["wind", "slam_w", "leap", "spin"] and dist < 58.0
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
					if not g.dungeon.solid_at(p.position + f.move * 46.0): f.buttons |= InputFrame.DASH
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
	var ahead: Player = leader if leader else g.living()[0]
	if ahead != p and p.position.distance_to(ahead.position) > 190.0: # the camera is shared: don't hold everyone back for loot
		skip_loot = maxf(skip_loot, 3.0)
	bored = maxf(bored - d * 0.06, 0.0)
	for k in g.pickups:
		if skip_loot > 0.0:
			break
		if k.gift_to == p and k.age > 0.6: # someone threw me this
			_go_use(p, g, f, k.position, d)
			return
		if k.tossed_by and k.age < 10.0:
			continue
		if k.kind == "weapon" and k.price == 0 and k.age > 2.5 and k.rarity > p.weapon().rarity and k.position.distance_to(p.position) < (150.0 if k == after else 90.0):
			after = k
			_go_use(p, g, f, k.position, d)
			return
		if k.kind in ["relic", "potion"] and k.price == 0 and k.age > 3.5 and k.position.distance_to(p.position) < (150.0 if k == after else 90.0) and (k.kind == "relic" or p.slot.potion == ""):
			after = k
			_go_use(p, g, f, k.position, d)
			return
	if g.exit and g.exit.open and leader and (leader.locked or g.exit.holds(leader)):
		_board(p, g, f, d)
		return
	if leader:
		var spot := leader.position + Vector2.from_angle(p.slot.index * 2.1) * 26.0
		if p.position.distance_to(spot) > 24.0 and p.position.distance_to(leader.position) > 30.0:
			f.move = _walk(p, g, spot if not g.dungeon.solid_at(spot) else leader.position, d)
		return
	if p != g.living()[0] and g.exit and g.exit.open and g.exit.holds(g.living()[0]):
		_board(p, g, f, d)
		return
	if p != g.living()[0]:
		var q: Player = g.living()[0]
		if p.position.distance_to(q.position) > 30.0:
			f.move = _walk(p, g, q.position, d)
		return
	_explore(p, g, f, d)


## Walk into the exit circle and lock in.
func _board(p: Player, g: Game, f: InputFrame, d: float) -> void:
	if p.locked: return
	var spot := g.exit.position + Vector2.from_angle(p.slot.index * TAU / 4) * 15.0
	if p.position.distance_to(spot) > 9.0 and not (g.exit.holds(p) and randf() < 0.01): f.move = _walk(p, g, spot, d)
	elif p.at_exit() and tapping: f.buttons |= InputFrame.INTERACT
	elif not p.at_exit(): f.move = Vector2.from_angle(randf() * TAU) # something else is underfoot


## Dead at the vault? Go and bother the living.
func _haunt(p: Player, g: Game, f: InputFrame) -> void:
	var q := g.nearest_player(p.position)
	if q == null: return
	var to := q.position - p.position
	if to.length() > 20.0: f.move = to.normalized()
	elif randf() < 0.05: f.buttons |= InputFrame.ATTACK


func _go_use(p: Player, g: Game, f: InputFrame, at: Vector2, d: float) -> void:
	bored += d
	if bored > 6.0: # can't get at it (or something else is in the way): forget about loot for a while
		bored = 0.0
		skip_loot = 12.0
	if p.position.distance_to(at) > 10.0: f.move = _walk(p, g, at, d)
	elif tapping: f.buttons |= InputFrame.INTERACT


## With no human left standing, the first bot leads the way.
func _explore(p: Player, g: Game, f: InputFrame, d: float) -> void:
	for c: Node2D in g.usables:
		if skip_loot <= 0.0 and c.can_use(p) and (not c is Props.Shrine or p.slot.hp > 5) and c.position.distance_to(p.position) < 160.0 and g.dungeon.revealed.has(g.dungeon.region_at(c.position)):
			_go_use(p, g, f, c.position, d)
			return
	if g.exit and g.exit.open:
		_board(p, g, f, d)
		return
	var best: DungeonGen.Room = null
	var bd := 1e9
	if room_goal and g.dungeon.gen.rooms.has(room_goal) and not (room_goal.cleared if room_goal.type in ["fight", "boss"] else room_goal.visited):
		best = room_goal # stick with a decision instead of dithering between two rooms
		bd = 0.0
	for r in g.dungeon.gen.rooms:
		var done := r.cleared if r.type in ["fight", "boss"] else r.visited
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
		if not _ok(grudge, p):
			if g.traitor == p or greed > 0.85: # finish what I started, weakest first
				var low := 999
				for q: Player in g.living():
					if q != p and q.slot.hp < low:
						low = q.slot.hp
						grudge = q
			elif is_instance_valid(g.traitor) and _ok(g.traitor, p):
				grudge = g.traitor
		if _ok(grudge, p):
			_fight(p, g, f, grudge, d)
			return
	else:
		last_hp = p.slot.hp
		if greed > 0.6 and g.can_betray(p): # wait until the others have let their guard down
			if g.living().any(func(q: Player) -> bool: return q != p and q.locked): strike_t -= d
			if strike_t <= 0.0:
				f.buttons |= InputFrame.SWAP if tapping else 0
				return
	var coin: Pickup = null
	var bd := 130.0
	for k in g.pickups:
		if k.kind == "coin" and k.position.distance_to(p.position) < bd:
			bd = k.position.distance_to(p.position)
			coin = k
	if coin and g.finale_t > 15.0 and not p.locked:
		f.move = _walk(p, g, coin.position, d)
	elif g.exit.open:
		_board(p, g, f, d)


func _ok(q: Player, me: Player) -> bool:
	return is_instance_valid(q) and q != me and q.slot.alive and not q.gone
