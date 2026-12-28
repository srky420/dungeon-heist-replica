class_name Game
extends Node2D
## Runs a heist: builds floors, starts and ends room fights, resolves every hit, and stages the finale.

enum Phase { EXPLORE, FINALE, OVER }

const VIEW := Vector2(640, 360)
const MIN_ZOOM := 0.95
const FINALE_TIME := 60.0

var phase := Phase.EXPLORE
var pvp := false
var floor_num := 1
var theme := {}
var rng := RandomNumberGenerator.new()
var dungeon: Dungeon
var world: Node2D
var fx := Fx.new()
var hud: Hud
var cam := Camera2D.new()
var post: ShaderMaterial
var players: Array[Player] = []
var enemies: Array[Enemy] = []
var props: Array = []
var chests: Array = []
var pickups: Array[Pickup] = []
var gates := {} ## room id -> Array[Props.Gate]
var exit: Props.Exit
var exit_door_pos := Vector2.ZERO
var active: DungeonGen.Room
var waves: Array = []
var pending := 0
var boss: Boss
var room_calm := true
var input_locked := false
var finale_t := 0.0
var truce_t := 0.0
var _modulate := CanvasModulate.new()
var _kill_streak := 0
var _kill_t := 0.0
var _lost := {}
var _changing := false


func _ready() -> void:
	Juice.reset()
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	add_child(_modulate)
	add_child(fx)
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	add_child(cam)
	cam.make_current()
	var cl := CanvasLayer.new()
	cl.layer = 5
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = preload("res://shaders/post.gdshader")
	rect.material = post
	cl.add_child(rect)
	add_child(cl)
	hud = Hud.new()
	hud.game = self
	var hl := CanvasLayer.new()
	hl.layer = 10
	hl.add_child(hud)
	add_child(hl)
	load_floor(Session.floor_num)


# --- building a floor ----------------------------------------------------------------

func load_floor(n: int) -> void:
	floor_num = n
	Session.floor_num = n
	theme = Bestiary.FLOORS[n]
	rng.seed = Session.floor_seed() + 1
	_modulate.color = Color(theme.amb)
	if world:
		world.queue_free()
		dungeon.queue_free()
	fx.clear()
	for a: Array in [players, enemies, props, chests, pickups, waves]:
		a.clear()
	gates.clear()
	_lost.clear()
	active = null
	boss = null
	pending = 0
	room_calm = true
	phase = Phase.EXPLORE
	pvp = Session.betrayal_anytime
	dungeon = Dungeon.new()
	add_child(dungeon)
	dungeon.build(DungeonGen.new().generate(Session.floor_seed(), n, Session.plan()), theme)
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	_decorate()
	var start: Vector2 = dungeon.pos_of(dungeon.gen.rooms[0].center())
	var i := 0
	for s: Session.Slot in Session.players():
		if not s.alive:
			s.alive = true
			s.hp = maxi(s.max_hp / 2, 2)
		if Session.length < 2: # short heists skip most healing, so rest up on the stairs
			s.hp = s.max_hp
			if s.potion == "": s.potion = "red"
		if s.weapons.is_empty(): # left everything upstairs: scrounge something, or the run is unwinnable
			s.weapons = [Weapons.make("rusty_sword", 0)]
			s.active = 0
		var p := Player.new()
		p.position = start + Vector2.from_angle(PI * 0.75 + i * TAU / 4) * 18.0
		p.setup(self, s)
		world.add_child(p)
		players.append(p)
		i += 1
	cam.position = start
	cam.zoom = Vector2(1.5, 1.5)
	cam.reset_physics_interpolation()
	Sfx.music(0.0)
	hud.banner(theme.n, "FLOOR %d OF %d" % [n, Session.FLOORS] if Session.length > 0 else "STRAIGHT TO THE LAST BOSS", Art.GOLD, 2.4)
	hud.fade(false)


func _decorate() -> void:
	var g := dungeon.gen
	for r in g.rooms:
		if r.type in ["combat", "elite", "boss"]:
			gates[r.id] = []
			for c: Array in r.gates:
				var gate := Props.Gate.new()
				gate.setup(self, c)
				world.add_child(gate)
				gates[r.id].append(gate)
		_wall_deco(r)
		match r.type:
			"treasure":
				var c := Props.Chest.new()
				c.setup(self, dungeon.pos_of(r.center()), "gold")
				world.add_child(c)
				_crates(r, 5)
			"shop": _shop(r)
			"start": _crates(r, 2)
			"boss":
				exit = Props.Exit.new()
				if floor_num == Session.FLOORS:
					exit_door_pos = _door_spot(r)
					exit.setup(self, exit_door_pos + Vector2(0, 46), true)
					for top in [false, true]:
						var v := Props.VaultDoor.new()
						v.exit_node = exit
						v.top = top
						v.position = exit_door_pos
						v.z_index = 6 if top else -13
						world.add_child(v)
				else:
					exit.setup(self, dungeon.pos_of(r.center()), false)
				world.add_child(exit)
			_:
				_crates(r, rng.randi_range(2, 6))
				if rng.randf() < 0.35 and floor_num > 0:
					_spikes(r)
	for i in g.region.size(): # torches along corridors
		if g.region[i] >= 100 and rng.randf() < 0.035:
			var c := Vector2i(i % g.w, i / g.w)
			if not g.at(c + Vector2i.UP):
				_deco("torch", c + Vector2i.UP)


func _deco(kind: String, c: Vector2i) -> void:
	var d := Props.WallDeco.new()
	d.setup(kind, dungeon.pos_of(c), Color(theme.light))
	world.add_child(d)


func _wall_deco(r: DungeonGen.Room) -> void:
	var y := r.rect.position.y - 1
	var x := r.rect.position.x + 2
	var k := 0
	while x < r.rect.end.x - 2:
		var c := Vector2i(x, y)
		var clear := true
		for dx in [-1, 0, 1]:
			clear = clear and not dungeon.gen.at(c + Vector2i(dx, 0)) and dungeon.gen.at(c + Vector2i(dx, 1))
		if clear:
			var kinds: Array = [["goo", "red", "torch", "yellow"], ["goo", "blue", "torch", "green"], ["blue", "goo", "torch", "blue"], ["red", "red", "torch", "yellow"]][floor_num % 4]
			_deco("torch" if k % 2 == 0 else kinds[rng.randi() % kinds.size()], c)
		k += 1
		x += 4


func _crates(r: DungeonGen.Room, n: int) -> void:
	for i in n:
		var inner := r.rect
		var c := Vector2i(rng.randi_range(inner.position.x, inner.end.x - 1), rng.randi_range(inner.position.y + 1, inner.end.y - 1))
		if rng.randf() < 0.75: c.x = [inner.position.x, inner.end.x - 1][rng.randi() % 2]
		else: c.y = inner.end.y - 1
		var near_gate := false
		for g: Array in r.gates:
			for q: Vector2i in g:
				near_gate = near_gate or (q - c).length_squared() < 12
		if near_gate or dungeon.solid(c) or c.distance_to(r.center()) < 4:
			continue
		var b := Props.Crate.new()
		b.setup(self, c)
		world.add_child(b)
		props.append(b)


func _spikes(r: DungeonGen.Room) -> void:
	var c := dungeon.cell(dungeon.random_spot(r, rng, 3))
	var phase0 := rng.randf() * 2.0
	for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		if not dungeon.solid(c + o):
			var s := Props.Spikes.new()
			s.setup(self, dungeon.pos_of(c + o), phase0)
			world.add_child(s)


func _shop(r: DungeonGen.Room) -> void:
	var c := dungeon.pos_of(r.center())
	var m := Props.Merchant.new()
	m.position = c + Vector2(0, -34)
	world.add_child(m)
	var w := Weapons.roll(0.15 * floor_num, rng, 1)
	var rid := Relics.roll(rng)
	var stock := [["weapon", w, 18 + 14 * w.rarity + 6 * floor_num], ["relic", {"id": rid}, 22 + 10 * int(Relics.LIST[rid].r)], ["potion", {"id": "red"}, 12],
		["potion", {"id": ["yellow", "blue", "green"][rng.randi() % 3]}, 14]]
	for i in 4:
		var p := _pickup(stock[i][0], stock[i][1], c + Vector2(-54 + i * 36, 8))
		p.price = stock[i][2]
		world.add_child(p)


func _door_spot(r: DungeonGen.Room) -> Vector2:
	for ox: int in [12, 6, 18]:
		var x := r.rect.position.x + ox
		var ok := true
		for g: Array in r.gates:
			for q: Vector2i in g:
				ok = ok and not (q.y < r.rect.position.y and absi(q.x - x) < 5)
		if ok:
			return Vector2(x * 16 + 8, r.rect.position.y * 16)
	return Vector2((r.rect.position.x + 12) * 16 + 8, r.rect.position.y * 16)


# --- who is where ----------------------------------------------------------------------

func living() -> Array:
	return players.filter(func(p: Player) -> bool: return p.slot.alive and not p.gone)


func team_size() -> int:
	return Session.players().size()


func actors() -> Array:
	var out := [] # untyped on purpose: holds players and enemies
	out.append_array(living())
	out.append_array(enemies.filter(func(e: Enemy) -> bool: return not e.dead))
	return out


func projectiles() -> Array:
	return world.get_children().filter(func(n: Node) -> bool: return n is Projectile and not n.is_queued_for_deletion())


## Everyone `src` is allowed to hurt right now.
func targets(src: Actor, hostile: bool) -> Array:
	if hostile:
		return living()
	var out := []
	for e in enemies:
		if not e.dead:
			out.append(e)
	if pvp:
		for p: Player in living():
			if p != src:
				out.append(p)
	return out


func nearest_target(p: Player, reach: float) -> Actor:
	var best: Actor = null
	var bd := reach
	for a: Actor in targets(p, false):
		var dd := a.position.distance_to(p.position)
		if a is Player and phase != Phase.FINALE:
			continue # auto-aim never picks a friend for you before the finale
		if dd < bd and dungeon.sees(p.position, a.position):
			bd = dd
			best = a
	return best


func nearest_foe(pr: Projectile, reach: float) -> Actor:
	var best: Actor = null
	var bd := reach
	for a: Actor in targets(pr.src, pr.hostile):
		var dd := a.center().distance_to(pr.position)
		if dd < bd:
			bd = dd
			best = a
	return best


func nearest_player(p: Vector2) -> Player:
	var best: Player = null
	var bd := 1e9
	for q: Player in living():
		var dd := q.position.distance_to(p)
		if dd < bd:
			bd = dd
			best = q
	return best


## Only a few monsters may swing at once, so crowds feel dangerous but fair.
func may_attack(e: Enemy) -> bool:
	var busy := 0
	for o in enemies:
		if o != e and o.state in ["wind", "act"]:
			busy += 1
	return busy < 2 + living().size()


func interactable(p: Player) -> Node2D:
	var best: Node2D = null
	var bd := 22.0
	if phase != Phase.FINALE:
		for q in players:
			if q != p and not q.slot.alive and q.position.distance_to(p.position) < bd:
				bd = q.position.distance_to(p.position)
				best = q
		if best: # a friend on the floor always beats loot lying on top of them
			return best
	for c: Props.Chest in chests:
		var dd := c.position.distance_to(p.position)
		if not c.opened and dd < bd:
			bd = dd
			best = c
	for k in pickups:
		var dd := k.position.distance_to(p.position)
		if k.wants_button() and k.age > 0.3 and dd < bd:
			bd = dd
			best = k
	return best


# --- main loop -----------------------------------------------------------------------------

func _physics_process(d: float) -> void:
	_kill_t -= d
	_camera(d)
	for p: Player in living():
		var reg := dungeon.region_at(p.position)
		dungeon.reveal(reg)
		if reg >= 0 and reg < 100:
			var r := dungeon.gen.rooms[reg]
			r.visited = true
			if active == null and not r.cleared and r.type in ["combat", "elite", "boss"] and phase == Phase.EXPLORE:
				if Rect2(r.rect.grow(-1)).has_point(p.position / 16.0):
					_start_fight(r, p)
			_lost.erase(p)
	if active: # nobody may end up on the wrong side of a closed gate
		var arena := Rect2(active.rect).grow(0.6)
		for a: Actor in actors():
			if not arena.has_point(a.position / 16.0):
				a.position = dungeon.random_spot(active, rng, 2)
				a.reset_physics_interpolation()
	if active and pending == 0 and not (active.type == "boss"):
		var alive := enemies.filter(func(e: Enemy) -> bool: return not e.dead).size()
		if not waves.is_empty() and alive <= 1:
			_next_wave()
		elif waves.is_empty() and alive == 0:
			_room_clear()
	if active == null and phase == Phase.EXPLORE:
		room_calm = enemies.is_empty() # loose mimics count as trouble too
	if phase == Phase.FINALE:
		_finale(d)


func _process(_d: float) -> void:
	cam.offset = Juice.shake_offset()
	var size := get_viewport_rect().size
	post.set_shader_parameter("shock_uv", (get_canvas_transform() * Juice.shock_pos) / size)
	post.set_shader_parameter("shock_r", Juice.shock_r)
	post.set_shader_parameter("shock_s", Juice.shock_s)
	post.set_shader_parameter("split", Juice.split)
	post.set_shader_parameter("hurt", Juice.hurt)
	post.set_shader_parameter("impact", 1.0 if Juice.impact > 0 else 0.0)
	post.set_shader_parameter("gray", Juice.gray)


func _camera(d: float) -> void:
	var l := living()
	if l.is_empty():
		l = players
	if l.is_empty():
		return
	var box := Rect2(l[0].position, Vector2.ZERO)
	for p: Player in l:
		box = box.expand(p.position)
	var c := box.get_center() + Vector2(0, -8)
	if l.size() == 1:
		c += (l[0] as Player).aim * 14.0
	var z := minf(VIEW.x / (box.size.x + 190.0), VIEW.y / (box.size.y + 140.0))
	z = clampf(z, MIN_ZOOM, 1.2 if boss else 1.5)
	cam.position = cam.position.lerp(c, 1.0 - exp(-d * 7.0))
	cam.zoom = cam.zoom.lerp(Vector2(z, z), 1.0 - exp(-d * 3.0))
	if Juice.zoom_punch > 0.001:
		cam.zoom += Vector2.ONE * Juice.zoom_punch * minf(d * 12.0, 1.0)


## One shared screen: heroes can't walk out of view, and anyone left behind is pulled along.
func keep_on_screen(p: Player) -> void:
	if living().size() < 2:
		return
	var half := VIEW / MIN_ZOOM / 2.0 - Vector2(14, 16)
	var rel := p.position - cam.position
	var cl := rel.clamp(-half, half)
	if cl != rel:
		if not dungeon.solid_at(cam.position + cl):
			p.position = cam.position + cl
		if (rel - cl).length() > 24.0:
			_lost[p] = float(_lost.get(p, 0.0)) + get_physics_process_delta_time()
			if _lost[p] > 1.2:
				for q: Player in living():
					if q != p and (q.position - cam.position).abs() <= half:
						_teleport(p, q.position)
						break


func _teleport(p: Player, to: Vector2) -> void:
	fx.sparks(p.center(), p.slot.color(), 14, 90)
	p.position = dungeon.pos_of(dungeon.nearest_free(dungeon.cell(to + Vector2.from_angle(randf() * TAU) * 14.0)))
	p.reset_physics_interpolation()
	fx.sparks(p.center(), p.slot.color(), 14, 90)
	Sfx.play("teleport", 0.4)
	_lost.erase(p)


# --- room fights ------------------------------------------------------------------------------

func _start_fight(r: DungeonGen.Room, by: Player) -> void:
	active = r
	room_calm = false
	var inside := Rect2(r.rect)
	for p in players:
		if p != by and not p.gone and not inside.has_point(p.position / 16.0):
			_teleport(p, by.position)
	for e in enemies: # a mimic chased us in: don't lock it outside, or the room could never be cleared
		if not e.dead and not inside.has_point(e.position / 16.0):
			e.position = dungeon.random_spot(r, rng, 3)
			e.reset_physics_interpolation()
	if living().any(func(p: Player) -> bool: return not p.armed()):
		for k in pickups: # never lock someone in empty-handed with their weapon on the far side of the gate
			if k.tossed_by and not inside.has_point(k.position / 16.0):
				k.position = by.position + Vector2.from_angle(randf() * TAU) * 10.0
				k.vel = Vector2.ZERO
				k.reset_physics_interpolation()
	for g: Props.Gate in gates[r.id]:
		g.set_closed(true)
	Sfx.play("gate", 0.9)
	Juice.shake(0.25)
	Sfx.music(1.0)
	for p in players:
		p.shielded = p.relic("shield") > 0
	if r.type == "boss":
		boss = Boss.new()
		boss.position = dungeon.pos_of(r.center()) + Vector2(0, -24)
		boss.setup(self, theme.boss)
		boss.room = r.id
		world.add_child(boss)
		enemies.append(boss)
		Sfx.play("roar")
		Juice.shake(0.8)
		Juice.shockwave(boss.center(), 1.2)
		fx.ring(boss.center(), Art.RED, 120, 9, 0.7)
		hud.banner(boss.e.n, ["", "GUARDS THE STAIRS", "WANTS YOUR GOLD BACK", "NOBODY LEAVES THE VAULT"][floor_num], Art.RED, 2.0)
		return
	var budget := (6.5 + 2.0 * r.depth + 3.5 * (floor_num - 1)) * (0.65 + 0.35 * team_size())
	waves = []
	if r.type == "elite":
		hud.banner("CHAMPION", "", Art.GOLD, 1.2)
		var pool: Array = theme.pool.filter(func(x: String) -> bool: return Bestiary.E[x].cost >= 2)
		waves.append([[pool[rng.randi() % pool.size()], true]])
		if team_size() > 2: waves[0].append([pool[rng.randi() % pool.size()], true])
		budget *= 0.55
	var n := 2 if budget < 14 else 3
	for i in n:
		var left := budget / n
		var wave := []
		while left > 0.5 and wave.size() < 14:
			var id: String = theme.pool[rng.randi() % theme.pool.size()]
			if Bestiary.E[id].cost > left + 1.0:
				id = theme.pool[0]
			left -= Bestiary.E[id].cost
			wave.append([id, rng.randf() < 0.03 * floor_num])
		waves.append(wave)
	_next_wave()


func _next_wave() -> void:
	var w: Array = waves.pop_front()
	for i in w.size():
		var p := dungeon.random_spot(active, rng, 2)
		for t in 8:
			var np := nearest_player(p)
			if np and np.position.distance_to(p) > 62.0:
				break
			p = dungeon.random_spot(active, rng, 2)
		telegraph_spawn(w[i][0], p, active.id, 0.55 + i * 0.09, w[i][1])


func telegraph_spawn(id: String, p: Vector2, room: int, secs: float, elite := false) -> void:
	pending += 1
	if active and not active.rect.has_point(dungeon.cell(p)):
		p = dungeon.random_spot(active, rng, 2)
	fx.warn(p, 11.0 if not elite else 17.0, secs, Color("b45aff") if not elite else Art.GOLD)
	var this_world := world
	var tw := world.create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(func() -> void:
		if this_world != world or phase == Phase.OVER:
			return
		pending -= 1
		var e := spawn_enemy(id, p, elite)
		e.room = room
		e.squash = Vector2(0.4, 1.7)
		e.flash = 1.0
		fx.dust(p, 6)
		fx.sparks(p, Color("b45aff"), 8, 70)
		Sfx.play("teleport", 0.18, 0.7))


func spawn_enemy(id: String, p: Vector2, elite := false) -> Enemy:
	var e := Enemy.new()
	e.position = p
	e.setup(self, id, elite)
	world.add_child(e)
	enemies.append(e)
	return e


func _room_clear() -> void:
	var r := active
	r.cleared = true
	active = null
	room_calm = true
	for g: Props.Gate in gates[r.id]:
		g.set_closed(false)
	Sfx.play("gate_open", 0.8)
	Sfx.music(0.0)
	hud.banner("CLEAR", "", Art.CREAM, 0.9)
	var c := dungeon.pos_of(dungeon.nearest_free(r.center() + Vector2i(0, 2)))
	if r.type == "elite" or rng.randf() < 0.5:
		var ch := Props.Chest.new()
		ch.setup(self, c, "gold" if r.type == "elite" else ("mimic" if rng.randf() < 0.18 else "wood"))
		world.add_child(ch)
		fx.ring(c, Art.GOLD, 34)
		fx.dust(c, 8)
	else:
		drop_coins(c, rng.randi_range(4, 8))
	if rng.randf() < 0.5:
		drop(c, "heart", {})


# --- damage: every hit in the game goes through here --------------------------------------------------

func hurt(a: Actor, info: Dictionary) -> bool:
	if not Net.is_authority() or phase == Phase.OVER:
		return false
	var src: Actor = info.get("src")
	if a is Player:
		var hearts: int = info.get("hearts", 1)
		if src is Player: # blades that delete monsters are toned down against people
			hearts = clampi(roundi(float(info.dmg) * (src as Player).damage_mult() / 14.0), 1, 4)
		var ok := (a as Player).take_hit(info, hearts)
		if ok:
			if info.get("elem", "") == "ice": a.chill = 1.4
			if src is Enemy and (a as Player).relic("thorns") > 0 and not (src as Enemy).dead:
				hurt(src, {"dmg": 14.0 * (a as Player).relic("thorns"), "dir": -Vector2(info.dir), "kb": 120.0, "src": null})
			if src is Player:
				src.hold = 0.05
		return ok
	var e := a as Enemy
	if e.dead:
		return false
	var dmg: float = info.dmg
	var crit := false
	var dir: Vector2 = info.get("dir", Vector2.ZERO)
	var by := src as Player
	if by:
		dmg *= by.damage_mult()
		crit = randf() < float(info.get("crit", 0.0)) + 0.1 * by.relic("clover")
		if crit: dmg *= 2.0
		by.hit_count += 1
		by.slot.damage += dmg
		if by.relic("storm") > 0 and by.hit_count % 5 == 0:
			_storm(e, by)
		if randf() < float(info.get("leech", 0.0)):
			by.heal(1)
	dmg *= randf_range(0.9, 1.1)
	e.hp -= dmg
	var elem: String = info.get("elem", "")
	if by and elem == "":
		if by.relic("ring_fire") > 0: elem = "fire"
		elif by.relic("ring_ice") > 0: elem = "ice"
	if elem != "":
		e.apply_elem(elem, src)
	var at: Vector2 = info.get("at", e.center())
	var heavy: bool = info.get("heavy", false) or crit
	fx.text(e.position + Vector2(0, -e.spr.texture.get_height() - 2), str(roundi(dmg)), Color("ffd24a") if crit else Art.CREAM, 16 if crit else 8)
	fx.star(at, Color.WHITE, 22.0 if heavy else 15.0)
	fx.sparks(at, Color("fff0c8"), 9 if heavy else 5, 150, dir)
	fx.blood(e.position, dir, Color(e.e.blood), 9 if heavy else 5, 110)
	if e.hp <= 0.0:
		_kill(e, by, dir, float(info.get("kb", 150.0)) * (1.3 if crit else 1.0))
		return true
	e.on_hurt(dir, float(info.get("kb", 0.0)), float(info.get("stun", 0.0)))
	Sfx.play("heavy" if heavy else "hit", 0.7)
	if by:
		var ps := 0.055 if heavy else 0.03
		if not e is Boss: # a boss that froze on every hit could never act
			e.hold = ps
		if not info.get("ranged", false): by.hold = ps * 0.8
		Juice.shake(0.2 if heavy else 0.09, dir * 0.5)
		if heavy: Juice.stop(0.035)
	return true


func dot(a: Actor, amount: float) -> void:
	if a is Player or phase == Phase.OVER:
		return
	var e := a as Enemy
	if e.dead:
		return
	e.hp -= amount
	e.flash = 0.5
	e.hpbar = 1.0
	fx.text(e.position + Vector2(0, -20), str(int(amount)), Color("ff9a3a") if e.burn > 0 else Color("8fdc5a"), 8, 0.45)
	if e.hp <= 0.0:
		_kill(e, e.dot_src as Player if is_instance_valid(e.dot_src) else null, Vector2.ZERO, 90.0)


func _kill(e: Enemy, by: Player, dir: Vector2, power: float) -> void:
	e.die(dir, power)
	enemies.erase(e)
	var last := active != null and active.type != "boss" and enemies.is_empty() and waves.is_empty() and pending == 0
	if not e is Boss:
		Juice.stop(0.055 if not e.elite else 0.1, last or e.elite)
		Juice.shake(0.28 if not e.elite else 0.6, dir * 0.8)
		Juice.zoom_punch = maxf(Juice.zoom_punch, 0.02)
		if last or e.elite:
			Juice.slowmo(0.45, 0.25)
			Juice.zoom_punch = 0.08
			Juice.shockwave(e.center(), 0.7)
			Sfx.play("explosion", 0.35, 1.4)
	else:
		Juice.stop(0.18, true)
		Juice.shake(0.7, dir)
		for p in projectiles():
			if p.hostile: p.queue_free()
	if by:
		by.slot.kills += 1
		Juice.rumble(by.slot.pad(), 0.3, 0.3, 0.1)
		if by.relic("fang") > 0 and randf() < 0.1 * by.relic("fang"): by.heal(1)
		if by.relic("bombs") > 0 and randf() < 0.25:
			call_deferred("explode", e.position, 34.0, 26.0, 1, by, false, Color("ffb04a"))
		_kill_streak = _kill_streak + 1 if _kill_t > 0.0 else 1
		_kill_t = 0.8
		if _kill_streak >= 2:
			fx.streak(e.position + Vector2(0, -34), ["DOUBLE!", "TRIPLE!", "RAMPAGE!", "CARNAGE!"][mini(_kill_streak - 2, 3)] if _kill_streak < 6 else "%d KILLS!" % _kill_streak)
	var g: int = roundi(e.e.gold * (3.0 if e.elite else 1.0) * (0.8 + 0.2 * team_size()))
	if by and by.weapon().greed > 0 and not e is Boss: g += by.weapon().greed
	if not e is Boss:
		drop_coins(e.position, g, dir)
		if randf() < 0.035: drop(e.position, "heart", {})
		if e.elite: drop(e.position, "weapon", Weapons.roll(0.1 * floor_num, rng, 1))
	if e.e.has("split"):
		for i in 3:
			var s := spawn_enemy(e.e.split, dungeon.pos_of(dungeon.nearest_free(dungeon.cell(e.position + Vector2.from_angle(i * TAU / 3) * 9.0))))
			s.knock = Vector2.from_angle(i * TAU / 3) * 170.0
			s.room = e.room


func _storm(from: Enemy, by: Player) -> void:
	var n := 0
	for o: Enemy in enemies.duplicate():
		if o != from and not o.dead and o.position.distance_to(from.position) < 85.0 and n < 4:
			n += 1
			fx.bolt(from.center(), o.center())
			hurt(o, {"dmg": 16.0 / by.damage_mult(), "dir": (o.position - from.position).normalized(), "kb": 60.0, "src": by, "crit": 0.0, "ranged": true})
	if n > 0:
		Sfx.play("zap", 0.5)


func explode(p: Vector2, r: float, dmg: float, hearts: int, src: Actor, hostile: bool, col := Color("ffb04a")) -> void:
	var big := r > 28.0
	fx.ring(p, col.lightened(0.5), r * 1.25, 7 if big else 4, 0.35)
	fx.sparks(p, col, 34 if big else 12, 200 if big else 110)
	fx.star(p, Color.WHITE, r * 1.1)
	fx.dust(p, 14 if big else 4)
	for i in (10 if big else 3):
		fx.stain(p + Vector2.from_angle(randf() * TAU) * randf() * r * 0.6, randf_range(2, 5), Color("2a2226"))
	Juice.shake(0.5 if big else 0.12)
	Sfx.play("explosion" if big else "fireball", 0.75 if big else 0.4)
	if big: Juice.shockwave(p, 0.6)
	if not is_instance_valid(src):
		src = null
	for a: Actor in targets(src, hostile):
		var c := a.center().distance_to(p)
		if c < r + a.radius and not a.airborne():
			hurt(a, {"dmg": dmg, "hearts": hearts, "dir": (a.center() - p).normalized(), "kb": 230.0 if big else 120.0, "src": src, "crit": 0.0, "ranged": true})
	if hostile and big: # goblin bombs don't care whose side anyone is on
		for e: Enemy in enemies.duplicate():
			if not e is Boss and e.position.distance_to(p) < r:
				hurt(e, {"dmg": 30.0, "dir": (e.position - p).normalized(), "kb": 230.0, "src": null})
	smash_props(p, r, Vector2.UP)


func lob_bomb(by: Enemy, to: Vector2) -> void:
	if dungeon.solid_at(to):
		to = dungeon.pos_of(dungeon.nearest_free(dungeon.cell(to)))
	var p := Projectile.new()
	p.game = self
	p.net_id = Net.new_id()
	p.look = "bomb"
	p.src = by
	p.hostile = true
	p.position = by.center()
	p.bomb_from = by.position
	p.bomb_to = to
	p.life = 0.95
	p.boom = 32.0
	p.hearts = by.e.dmg
	world.add_child(p)
	fx.warn(to, 32.0, 0.95)
	Sfx.play("swing", 0.5, 0.7)


func smash_props(p: Vector2, r: float, dir: Vector2) -> bool:
	var any := false
	for c in props.duplicate():
		if c.center().distance_to(p) < r + 7.0:
			c.smash(dir)
			any = true
	return any


# --- loot --------------------------------------------------------------------------------------------------

func _pickup(kind: String, data: Dictionary, p: Vector2) -> Pickup:
	var k := Pickup.new()
	k.game = self
	k.net_id = Net.new_id()
	k.kind = kind
	k.data = data
	k.position = p
	pickups.append(k)
	return k


func drop(p: Vector2, kind: String, data: Dictionary) -> void:
	var k := _pickup(kind, data, p)
	k.vel = Vector2.from_angle(randf() * TAU) * randf_range(60, 120)
	k.vz = randf_range(110, 160)
	world.add_child.call_deferred(k)


func drop_coins(p: Vector2, total: int, dir := Vector2.ZERO) -> void:
	while total > 0:
		var v := 5 if total > 14 or (total >= 5 and randf() < 0.15) else 1
		total -= v
		var k := _pickup("coin", {}, p)
		k.value = v
		k.vel = (Vector2.from_angle(randf() * TAU) + dir * 0.7) * randf_range(25, 105)
		k.vz = randf_range(70, 170)
		world.add_child.call_deferred(k)


func toss_weapon(p: Player, w: Dictionary, dir: Vector2, reach: float, friend: Player) -> void:
	var k := _pickup("weapon", w, p.position)
	k.vel = dir * reach / 0.42 # drag and bounces eat the rest
	k.vz = 130.0
	k.tossed_by = p
	k.gift_to = friend
	world.add_child(k)


func collect(k: Pickup, p: Player) -> void:
	if not pickups.has(k):
		return
	var s := p.slot
	if k.price > 0:
		if s.gold < k.price:
			Sfx.play("ui_error", 0.6)
			fx.text(p.position + Vector2(0, -28), "NOT ENOUGH GOLD", Art.RED)
			return
		s.gold -= k.price
		k.price = 0
		Sfx.play("coins", 0.8)
	match k.kind:
		"coin":
			var v := k.value
			if p.relic("magnet") > 0 and randf() < 0.25 * p.relic("magnet"): v *= 2
			s.gold += v
			s.looted += v
			Sfx.play("coin", 0.3, 1.0 + minf(k.value * 0.05, 0.3), 0.12)
			fx.sparks(k.position + Vector2(0, -4), Art.GOLD, 3, 45)
		"heart":
			p.heal(2)
			Sfx.play("potion", 0.4, 1.3)
			fx.text(p.position + Vector2(0, -28), "+1", Color("ff6a7a"))
		"potion":
			var old := s.potion
			s.potion = k.data.id
			if old != "": drop(p.position, "potion", {"id": old})
			Sfx.play("glass", 0.3, 1.5)
		"weapon":
			if s.weapons.size() < 2:
				s.weapons.append(k.data)
				s.active = s.weapons.size() - 1
			else:
				drop(p.position, "weapon", p.weapon())
				s.weapons[s.active] = k.data
			p.refresh_weapon()
			Sfx.play("equip2")
			fx.text(p.position + Vector2(0, -28), k.data.name, Weapons.RCOL[k.rarity], 8, 1.0)
			fx.ring(p.center(), Weapons.RCOL[k.rarity], 30)
		"relic":
			var id: String = k.data.id
			s.relics[id] = s.relics.get(id, 0) + 1
			if id == "heart":
				s.max_hp += 2
				p.heal(2)
			elif id == "dagger":
				s.max_hp = maxi(s.max_hp - 2, 2)
				s.hp = mini(s.hp, s.max_hp)
			elif id == "shield": p.shielded = true
			Sfx.play("relic", 0.6)
			fx.ring(p.center(), Weapons.RCOL[k.rarity], 38)
			fx.sparks(p.center(), Weapons.RCOL[k.rarity], 20, 110)
			fx.text(p.position + Vector2(0, -30), Relics.LIST[id].n, Weapons.RCOL[k.rarity], 8, 1.3)
	pickups.erase(k)
	k.queue_free()


# --- death, stairs and the finale -------------------------------------------------------------------------------

func player_down(p: Player, info: Dictionary) -> void:
	var dir: Vector2 = info.get("dir", Vector2.ZERO)
	var killer := info.get("src") as Player
	p.go_down(dir)
	# The big one: impact frame, long freeze, slow motion, then everything falls apart.
	Juice.stop(0.16, true)
	Juice.slowmo(0.9, 0.22)
	Juice.impact_frame(0.11)
	Juice.shake(0.95, dir)
	Juice.zoom_punch = 0.13
	Juice.shockwave(p.center(), 1.3)
	Juice.split = 2.0
	Juice.rumble(p.slot.pad(), 1.0, 1.0, 0.5)
	fx.ring(p.center(), p.slot.color(), 80, 9, 0.5)
	fx.sparks(p.center(), p.slot.color(), 40, 220)
	Sfx.play("explosion", 0.8, 1.1)
	Sfx.play("bell", 0.6, 0.7)
	var spill := p.slot.gold if killer or phase == Phase.FINALE else p.slot.gold / 4
	p.slot.gold -= spill
	drop_coins(p.position, spill)
	if killer:
		killer.slot.betrayals += 1
		hud.banner("BETRAYAL", "%s CUT DOWN %s" % [killer.slot.label(), p.slot.label()], killer.slot.color(), 1.8)
	else:
		hud.banner("%s IS DOWN" % p.slot.label(), "HOLD INTERACT TO REVIVE" if living().size() > 0 and phase == Phase.EXPLORE else "", p.slot.color(), 1.5)
	if living().is_empty():
		_wipe("wipe")


func _wipe(why: String) -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	Juice.gray_to = 0.85
	Sfx.music(0.0)
	_finish(why, [], 2.4)


func boss_dead(b: Boss) -> void:
	boss = null
	var r := dungeon.gen.rooms[b.room]
	r.cleared = true
	active = null
	room_calm = true
	waves.clear()
	for e: Enemy in enemies.duplicate():
		if not e.dead:
			_kill(e, null, (e.position - b.position).normalized(), 260.0)
	drop_coins(b.position, roundi(b.e.gold * (0.5 + 0.5 * team_size())))
	drop(b.position, "heart", {})
	drop(b.position, "heart", {})
	Sfx.music(0.0)
	if floor_num < Session.FLOORS:
		for g: Props.Gate in gates[r.id]:
			g.set_closed(false)
		for i in (team_size() if Session.length == 1 else 1): # short heists have fewer chests, so guardians pay better
			drop(b.position, "weapon", Weapons.roll(0.15 * floor_num, rng, 2))
			drop(b.position, "relic", {"id": Relics.roll(rng)})
		hud.banner("GUARDIAN SLAIN", "GRAB YOUR LOOT. THE STAIRS ARE OPENING.", Art.GOLD, 2.6)
		var this_exit := exit
		var tw := this_exit.create_tween()
		tw.tween_interval(5.0)
		tw.tween_callback(this_exit.activate)
	else:
		phase = Phase.FINALE
		pvp = false
		truce_t = 6.0
		finale_t = FINALE_TIME
		for p in players:
			if not p.slot.alive:
				p.get_up(1.0)
			p.heal(99)
			p.special_cd = 0.0
		if players.size() > 1:
			hud.banner("THE VAULT IS YOURS", "GRAB THE GOLD. THE TRUCE ENDS SOON.", Art.GOLD, 3.0)
		else:
			hud.banner("THE VAULT IS YOURS", "GRAB THE GOLD AND GET OUT", Art.GOLD, 3.0)


func pot() -> int:
	var n := 0
	for p: Player in living():
		n += p.slot.gold
	return n


func _finale(d: float) -> void:
	if truce_t > 0.0:
		var before := truce_t
		truce_t -= d
		if truce_t < 3.0 and int(before) != int(truce_t):
			Sfx.play("tick", 1.0, 0.8, 0.0)
		if truce_t <= 0.0:
			pvp = true
			exit.activate()
			Sfx.play("bell", 1.0, 0.6)
			Sfx.music(1.0)
			Juice.shake(0.6)
			Juice.impact_frame(0.08)
			Juice.shockwave(exit.position, 1.2)
			if living().size() > 1:
				hud.banner("SPLIT OR STEAL", "THE TRUCE IS OVER", Art.RED, 2.6)
		return
	finale_t -= d
	var stress := clampf(1.0 - finale_t / FINALE_TIME, 0.0, 1.0)
	if randf() < d * (0.5 + stress * 5.0):
		var q := cam.position + Vector2(randf_range(-250, 250), randf_range(-130, 130))
		if not dungeon.solid_at(q): fx.dust(q, 3)
	Juice.trauma = maxf(Juice.trauma, stress * 0.32)
	if fmod(finale_t, 9.0) < d:
		Sfx.play("rumble", 0.5 + stress * 0.5)
	if finale_t <= 0.0:
		for p: Player in living():
			p.go_down(Vector2.ZERO)
		Juice.shake(1.0)
		Sfx.play("explosion")
		_wipe("buried")


func exit_reached(final: bool) -> void:
	if not final:
		if _changing:
			return
		_changing = true
		input_locked = true
		Sfx.play("gate_open")
		hud.fade(true)
		await get_tree().create_timer(0.7).timeout
		input_locked = false
		_changing = false
		load_floor(floor_num + 1)
		return
	phase = Phase.OVER
	var won := living()
	for p: Player in won:
		p.gone = true
		create_tween().tween_property(p, "position", exit_door_pos + Vector2(0, -2), 0.7)
		create_tween().tween_property(p, "modulate:a", 0.0, 0.8)
	Sfx.play("revive", 0.8)
	Juice.slowmo(0.6, 0.4)
	_finish("escaped", won.map(func(p: Player) -> int: return p.slot.index), 1.7)


func _finish(outcome: String, winners: Array, delay: float) -> void:
	var total := 0
	for i: int in winners:
		total += Session.slots[i].gold
	Session.result = {"outcome": outcome, "winners": winners, "pot": total, "share": total / maxi(winners.size(), 1), "floor": floor_num}
	for i: int in winners:
		Session.slots[i].banked += Session.result.share
		Session.slots[i].wins += 1
	await get_tree().create_timer(delay, true, false, true).timeout
	hud.fade(true)
	await get_tree().create_timer(0.7, true, false, true).timeout
	Juice.reset()
	Sfx.music(0.0)
	get_tree().change_scene_to_file("res://scenes/results.tscn")
