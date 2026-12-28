class_name Game
extends Node2D
## Runs a heist: builds floors, starts and ends room fights, resolves every hit, and stages the finale.

enum Phase { EXPLORE, FINALE, OVER }

const VIEW := Vector2(640, 360)
const MIN_ZOOM := 0.95
const FINALE_TIME := 90.0

var phase := Phase.EXPLORE
var pvp := false
var floor_num := 1
var danger := 1 ## how hard this level hits; usually the floor number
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
var usables: Array = [] ## chests, shrines, altars: anything with can_use(), prompt() and use()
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
var truce := false ## the crew is in the vault and nobody has betrayed anybody yet
var traitor: Player
var angel_used := false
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
	danger = Session.danger()
	theme = Session.theme()
	rng.seed = Session.floor_seed() + 1
	_modulate.color = Color(theme.amb)
	if world:
		world.queue_free()
		dungeon.queue_free()
	fx.clear()
	for a: Array in [players, enemies, props, usables, pickups, waves]:
		a.clear()
	gates.clear()
	_lost.clear()
	active = null
	boss = null
	pending = 0
	room_calm = true
	phase = Phase.EXPLORE
	truce = false
	traitor = null
	angel_used = false
	pvp = Session.betrayal_anytime
	dungeon = Dungeon.new()
	add_child(dungeon)
	dungeon.build(DungeonGen.new().generate(Session.floor_seed(), Session.plan(), Session.is_last_floor()), theme)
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
		s.hp = mini(s.hp + 2, s.max_hp) # the stairs are a breather
		if Session.players().size() == 1: # nobody to pick you up, so you get one free save per level
			s.second_wind = mini(s.second_wind + 1, 2)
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
	Sfx.track(theme.music, true)
	Sfx.music(0.0)
	var sub := "LEVEL %d OF %d" % [n, Session.floors()] if Session.floors() > 1 else "STRAIGHT TO THE LAST BOSS"
	if Session.curse > 0: sub += "   -   SOMEBODY'S GREED WOKE IT UP"
	hud.banner(theme.n, sub, Art.GOLD, 2.6)
	hud.fade(false)


func _decorate() -> void:
	var g := dungeon.gen
	var stone := Color(theme.stone[4]).lerp(Color.WHITE, 0.55)
	for d: Array in g.decor:
		var room: DungeonGen.Room = g.rooms[d[2]]
		match d[0]:
			"pillar":
				var o := Props.Pillar.new()
				o.setup(self, d[1], stone)
				world.add_child(o)
			"torch":
				var o := Props.FloorTorch.new()
				o.setup(dungeon.pos_of(d[1]), Color(theme.light))
				world.add_child(o)
			"crate": _crate(d[1])
			"spikes":
				var o := Props.Spikes.new()
				o.setup(self, dungeon.pos_of(d[1]), room.id * 0.7 + (d[1].x / 3) * 0.6)
				world.add_child(o)
	for r in g.rooms:
		var c := dungeon.pos_of(r.center())
		if r.locks():
			gates[r.id] = []
			for q: Array in r.gates:
				var gate := Props.Gate.new()
				gate.setup(self, q)
				world.add_child(gate)
				gates[r.id].append(gate)
		_wall_deco(r)
		match r.type:
			"treasure":
				var o := Props.Chest.new()
				o.setup(self, c, "gold")
				world.add_child(o)
			"shrine":
				var o := Props.Shrine.new()
				o.setup(self, c)
				world.add_child(o)
			"challenge":
				var o := Props.Altar.new()
				o.setup(self, dungeon.pos_of(dungeon.nearest_free(r.center())), r)
				world.add_child(o)
			"camp":
				var o := Props.Campfire.new()
				o.setup(self, c + Vector2(44, 6))
				world.add_child(o)
				_shop(c + Vector2(-44, -26))
			"fight": _loose_crates(r, rng.randi_range(1, 4))
			"boss":
				exit = Props.Exit.new()
				if Session.is_last_floor():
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
					exit.setup(self, c, false)
				world.add_child(exit)
		_mark(r)
	for i in g.region.size(): # a few torches along the halls
		if g.region[i] >= 100 and rng.randf() < 0.05:
			var q := Vector2i(i % g.w, i / g.w)
			if g.val(q + Vector2i.UP) == DungeonGen.ROCK and g.val(q + Vector2i(0, -2)) == DungeonGen.ROCK:
				_deco("torch", q + Vector2i.UP)


## An icon on the floor outside every special room: detours should be a choice, not a surprise.
func _mark(r: DungeonGen.Room) -> void:
	var m: Array = {"treasure": ["loot_yellow", Art.GOLD], "shrine": ["icon_skullking", Color("ff7a7a")], "challenge": ["icon_dagger", Color("d17bff")],
		"camp": ["fire_anim_f0", Color("ffb066")], "boss": ["icon_skull", Art.RED]}.get(r.type, [])
	if m.is_empty():
		return
	for q: Array in r.gates:
		var mid: Vector2i = q[q.size() / 2]
		var out := mid - r.center()
		var step := Vector2i(signi(out.x), 0) if absi(mid.x - r.center().x) >= r.rect.size.x / 2 else Vector2i(0, signi(out.y))
		var k := Props.Marker.new()
		k.setup(dungeon.pos_of(mid + step), m[0], m[1])
		world.add_child(k)


func _deco(kind: String, c: Vector2i) -> void:
	var d := Props.WallDeco.new()
	d.setup(kind, dungeon.pos_of(c), Color(theme.light))
	world.add_child(d)


func _wall_deco(r: DungeonGen.Room) -> void:
	var y := r.rect.position.y - 1
	var k := 0
	for x in range(r.rect.position.x + 2, r.rect.end.x - 2, 4):
		var c := Vector2i(x, y)
		var clear := true
		for dx in [-1, 0, 1]:
			clear = clear and dungeon.gen.val(c + Vector2i(dx, 0)) == DungeonGen.ROCK and dungeon.gen.at(c + Vector2i(dx, 1))
		if clear:
			var kinds: Array = theme.deco
			_deco("torch" if k % 2 == 0 else kinds[rng.randi() % kinds.size()], c)
		k += 1


func _crate(c: Vector2i) -> void:
	if dungeon.solid(c):
		return
	var b := Props.Crate.new()
	b.setup(self, c)
	world.add_child(b)
	props.append(b)


func _loose_crates(r: DungeonGen.Room, n: int) -> void:
	for i in n:
		var c := Vector2i(rng.randi_range(r.rect.position.x, r.rect.end.x - 1), rng.randi_range(r.rect.position.y + 1, r.rect.end.y - 1))
		if rng.randf() < 0.7: c.x = [r.rect.position.x, r.rect.end.x - 1][rng.randi() % 2]
		else: c.y = r.rect.end.y - 1
		var near_gate := false
		for g: Array in r.gates:
			for q: Vector2i in g: near_gate = near_gate or (q - c).length_squared() < 14
		if not near_gate and not dungeon.gen.stairs.has(c) and dungeon.gen.val(c + Vector2i.UP) != DungeonGen.LEDGE:
			_crate(c)


func _shop(c: Vector2) -> void:
	var m := Props.Merchant.new()
	m.position = c + Vector2(0, -16)
	world.add_child(m)
	var w := Weapons.roll(0.15 * danger, rng, 1)
	var rid := Relics.roll(rng)
	var stock := [["weapon", w, 18 + 14 * w.rarity + 6 * danger], ["relic", {"id": rid}, 22 + 10 * int(Relics.LIST[rid].r)], ["potion", {"id": ["red", "yellow", "blue", "green"][rng.randi() % 4]}, 12]]
	for i in 3:
		var p := _pickup(stock[i][0], stock[i][1], c + Vector2(-30 + i * 30, 14))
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


## Monsters chase whoever is closest, but a tank (or a loudmouth) looks a lot closer than they are.
func pick_target(e: Enemy) -> Player:
	var best: Player = null
	var bd := 1e9
	for q: Player in living():
		var dd := q.position.distance_to(e.position)
		if q.passive("tank"): dd *= 0.55
		if q.perk("loud") > 0: dd *= 0.6
		if q.spin_t > 0.0 and q.passive("tank"): dd *= 0.2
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
	return busy < maxi(2, roundi((2 + living().size()) * Pace.v("crowd")))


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
	for c: Node2D in usables:
		var dd := c.position.distance_to(p.position)
		if dd < bd and c.can_use(p):
			bd = dd
			best = c
	if exit and exit.holds(p): # in the circle the button always means the circle; loot gets pushed out of it
		return exit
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
			if active == null and not r.cleared and r.type in ["fight", "boss"] and phase == Phase.EXPLORE:
				if Rect2(r.rect.grow(-1)).has_point(p.position / 16.0):
					start_fight(r, p)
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
	z = clampf(z, MIN_ZOOM, 1.25 if boss else 1.5)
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

func start_fight(r: DungeonGen.Room, by: Player) -> void:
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
	Juice.shake(0.2)
	Sfx.music(1.0)
	for p in players:
		p.unlock()
		p.shielded = p.relic("shield") > 0
	if r.type == "boss":
		boss = Boss.new()
		boss.position = dungeon.pos_of(r.center()) + Vector2(0, -8)
		boss.setup(self, theme.boss)
		boss.room = r.id
		world.add_child(boss)
		enemies.append(boss)
		Sfx.play("roar")
		Sfx.track("boss")
		Juice.shake(0.6)
		Juice.shockwave(boss.center(), 1.2)
		fx.ring(boss.center(), Art.RED, 120, 9, 0.7)
		hud.banner(boss.e.n, boss.e.t, Art.RED, 2.2)
		return
	waves = _plan_waves(r)
	if r.type == "challenge":
		hud.banner("CHALLENGE", "3 WAVES AND A CHAMPION", Color("d17bff"), 1.6)
	_next_wave()


## Fights teach, then test. The first room of a level introduces its monsters a type at a time;
## later rooms mix fighters in front, shooters behind and something that makes you change your plan.
func _plan_waves(r: DungeonGen.Room) -> Array:
	var team := 0.65 + 0.35 * team_size()
	var tier := r.tier + (1 if r.type == "challenge" else 0)
	var budget := (5.0 + 2.5 * tier + 1.6 * danger) * team
	var front: Array = theme.front
	var back: Array = theme.back
	var twist: Array = theme.twist
	var out := []
	match tier:
		1:
			out.append(_wave(budget * 0.45, [front[0]]))
			out.append(_wave(budget * 0.6, [front[-1], back[0]]))
		2:
			out.append(_wave(budget * 0.5, front + back))
			out.append(_wave(budget * 0.6, front + twist))
		_:
			out.append(_wave(budget * 0.4, front + back))
			out.append(_wave(budget * 0.45, front + back + twist))
			var last := _wave(budget * 0.3, front)
			var champ: Array = front + twist
			for i in (1 if team_size() < 3 else 2): last.append([champ[rng.randi() % champ.size()], true])
			out.append(last)
	return out


## Fill a budget from the list, making sure every kind shows up at least once if it can.
func _wave(budget: float, ids: Array) -> Array:
	var out := []
	var left := budget
	for id: String in ids:
		if Bestiary.E[id].cost <= left + 0.5 and not out.any(func(x: Array) -> bool: return x[0] == id):
			out.append([id, false])
			left -= Bestiary.E[id].cost
	while left > 0.5 and out.size() < 14:
		var id: String = ids[rng.randi() % ids.size()]
		if Bestiary.E[id].cost > left + 1.0: id = theme.front[0]
		left -= Bestiary.E[id].cost
		out.append([id, danger > 1 and rng.randf() < 0.025 * danger])
	return out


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
	if r.type == "challenge" or rng.randf() < 0.55:
		var ch := Props.Chest.new()
		ch.setup(self, c, "gold" if r.type == "challenge" else ("mimic" if rng.randf() < 0.18 else "wood"))
		world.add_child(ch)
		fx.ring(c, Art.GOLD, 34)
		fx.dust(c, 8)
	else:
		drop_coins(c, rng.randi_range(4, 8))
	if rng.randf() < 0.5:
		drop(c, "heart", {})
	_after_fight()


## Field Kits and Shared Prayers patch the crew up when the dust settles.
func _after_fight() -> void:
	var n: int = Session.crew.get("mercy", 0)
	for p: Player in living(): n += p.perk("kit")
	if n > 0:
		for p: Player in living(): p.heal(n)


# --- experience -----------------------------------------------------------------------

func give_xp(n: int, at: Vector2) -> void:
	for s: Session.Slot in Session.add_xp(n):
		for p in players:
			if p.slot == s:
				fx.ring(p.center(), Art.GOLD, 60, 7, 0.6)
				fx.sparks(p.center(), Art.GOLD, 30, 150)
				fx.text(p.position + Vector2(0, -36), "LEVEL %d!" % Session.live_level(s), Art.GOLD, 16, 1.6)
				if s.alive: p.heal(2)
		Sfx.play("relic", 0.8, 1.1)


# --- damage: every hit in the game goes through here --------------------------------------------------

func hurt(a: Actor, info: Dictionary) -> bool:
	if not Net.is_authority() or phase == Phase.OVER:
		return false
	var src: Actor = info.get("src")
	if a is Player:
		var v := a as Player
		var hearts: int = info.get("hearts", 1)
		if src is Player: # blades that delete monsters are toned down against people
			var k := src as Player
			hearts = clampi(roundi(float(info.dmg) * k.damage_mult() * (1.0 + 0.2 * k.perk("backstab")) / 14.0), 1, 4)
		var ok := v.take_hit(info, hearts)
		if ok:
			if info.get("elem", "") == "ice": v.chill = 1.4
			if src is Player:
				src.hold = 0.05
				v.last_by = src as Player
			var bite := v.relic("thorns") + v.perk("payback")
			if src is Enemy and bite > 0 and not (src as Enemy).dead:
				hurt(src, {"dmg": 14.0 * bite, "dir": -Vector2(info.dir), "kb": 160.0, "stun": 0.3 * v.perk("payback"), "src": null})
		return ok
	var e := a as Enemy
	if e.dead:
		return false
	var dmg: float = info.dmg
	var crit := false
	var dir: Vector2 = info.get("dir", Vector2.ZERO)
	var elem: String = info.get("elem", "")
	var by := src as Player
	var heavy: bool = info.get("heavy", false)
	if e.guarding(dir) and not info.get("quiet", false):
		if heavy or float(info.get("stun", 0.0)) > 0.0: # a big swing smashes the shield down
			e.stagger = 0.9
			fx.text(e.position + Vector2(0, -26), "GUARD BROKEN", Color("9fd8ff"))
			Sfx.play("glass", 0.5, 0.7)
		else:
			dmg *= 0.2
			fx.sparks(e.center(), Color("bfe6ff"), 8, 120, -dir)
			Sfx.play("clang", 0.6)
	if by:
		e.last_by = by
		dmg *= by.damage_mult()
		dmg *= _role_bonus(e, by, info)
		crit = randf() < float(info.get("crit", 0.0)) + 0.1 * by.relic("clover") + 0.04 * by.perk("keen")
		if crit: dmg *= 2.0
		by.hit_count += 1
		by.slot.damage += dmg
		if by.relic("storm") > 0 and by.hit_count % 5 == 0:
			_storm(e, by)
		if randf() < float(info.get("leech", 0.0)):
			by.heal(1)
		if by.passive("mercy") and not info.get("quiet", false): _mercy(by)
		if elem == "":
			if by.relic("ring_fire") > 0: elem = "fire"
			elif by.relic("ring_ice") > 0: elem = "ice"
		if by.passive("chill") and elem != "ice" and randf() < 0.22:
			if e.chill > 0.0 and not e is Boss: e.frozen = 0.9
			else: e.chill = 2.4
	dmg = _combo(e, by, dmg, elem, heavy or info.get("melee", false) and dmg > 24.0)
	dmg *= randf_range(0.92, 1.08)
	e.hp -= dmg
	if elem != "":
		e.apply_elem(elem, src)
	heavy = heavy or crit
	var at: Vector2 = info.get("at", e.center())
	fx.text(e.position + Vector2(0, -e.spr.texture.get_height() - 2), str(roundi(dmg)), Color("ffd24a") if crit else Art.CREAM, 16 if crit else 8)
	if not info.get("quiet", false):
		fx.star(at, Color.WHITE, 22.0 if heavy else 15.0)
		fx.sparks(at, Color("fff0c8"), 9 if heavy else 5, 150, dir)
		fx.blood(e.position, dir, Color(e.e.blood), 9 if heavy else 5, 110)
	if e.hp <= 0.0:
		_kill(e, by, dir, float(info.get("kb", 150.0)) * (1.3 if crit else 1.0))
		return true
	if info.get("quiet", false):
		e.flash = 0.4
		e.hpbar = 1.0
		return true
	e.on_hurt(dir, float(info.get("kb", 0.0)), float(info.get("stun", 0.0)))
	Sfx.play("heavy" if heavy else "hit", 0.7)
	if by:
		var ps := 0.055 if heavy else 0.03
		if not e is Boss: # a boss that froze on every hit could never act
			e.hold = ps
			if heavy and by.slot.device != "bot":
				Juice.shake(0.18, dir * 0.5)
				Juice.stop(0.03)
		if not info.get("ranged", false): by.hold = ps * 0.8
	return true


## What each role does better than anyone else.
func _role_bonus(e: Enemy, by: Player, info: Dictionary) -> float:
	var m := 1.0
	var busy := e.target != by and is_instance_valid(e.target)
	if by.passive("far") and e.position.distance_to(by.position) > 105.0: m += 0.35
	if by.passive("ambush") and busy: m += 0.5 # rogues love it when the tank has their attention
	if by.perk("execute") > 0 and e.hp < e.max_hp * 0.35: m += 0.2 * by.perk("execute")
	if by.perk("backstab") > 0 and is_instance_valid(e.target) and e.target:
		if Vector2(info.get("dir", Vector2.ZERO)).dot((e.target.position - e.position).normalized()) > 0.3: m += 0.2 * by.perk("backstab")
	return m


## Healers patch up whoever needs it most, just by fighting.
func _mercy(by: Player) -> void:
	by.mercy += 1
	if by.mercy < 12:
		return
	var worst: Player = null
	var low := 1.0
	for p: Player in living():
		var f := float(p.slot.hp) / p.slot.max_hp
		if f < low and p.position.distance_to(by.position) < 170.0:
			low = f
			worst = p
	if worst:
		by.mercy = 0
		worst.heal(1)
		fx.bolt(by.center(), worst.center(), Color("ffe9a8"))
		fx.text(worst.position + Vector2(0, -28), "+", Color("7ee08a"), 16)
		Sfx.play("potion", 0.25, 1.5)


## Combos: one hero sets it up, another cashes it in.
##   frozen + a heavy blow = SHATTER.   fire + poison = TOXIC BLAST.
func _combo(e: Enemy, by: Player, dmg: float, elem: String, hard: bool) -> float:
	if e.frozen > 0.0 and hard:
		e.frozen = 0.0
		fx.text(e.position + Vector2(0, -34), "SHATTER!", Color("bfeeff"), 16, 1.0)
		fx.sparks(e.center(), Color("bfeeff"), 30, 200)
		fx.ring(e.center(), Color("bfeeff"), 44, 6)
		Sfx.play("glass", 0.9)
		for o: Enemy in enemies.duplicate():
			if o != e and not o.dead and o.position.distance_to(e.position) < 44.0:
				o.chill = 2.0
				hurt.call_deferred(o, {"dmg": 16.0, "dir": (o.position - e.position).normalized(), "kb": 120.0, "src": by, "crit": 0.0, "ranged": true})
		return dmg * 1.6 + 18.0
	if (elem == "poison" and e.burn > 0.0) or (elem == "fire" and e.poison > 0.0):
		e.burn = 0.0
		e.poison = 0.0
		fx.text(e.position + Vector2(0, -34), "TOXIC BLAST!", Color("c5ff5a"), 16, 1.0)
		explode.call_deferred(e.position, 40.0, 28.0, 1, by, false, Color("b6f04a"))
	return dmg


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
		Juice.stop(0.045 if not e.elite else 0.1, last or e.elite)
		Juice.shake(0.22 if not e.elite else 0.5, dir * 0.6)
		if last or e.elite:
			Juice.slowmo(0.45, 0.25)
			Juice.zoom_punch = 0.05
			Juice.shockwave(e.center(), 0.7)
			Sfx.play("explosion", 0.35, 1.4)
	else:
		Juice.stop(0.18, true)
		Juice.shake(0.6, dir)
		for p in projectiles():
			if p.hostile: p.queue_free()
	give_xp(ceili(int(e.e.cost) * (4.0 if not e.elite else 9.0) / (0.65 + 0.35 * team_size())) if not e is Boss else int(e.e.cost) * 4, e.position)
	if by:
		by.slot.kills += 1
		Juice.rumble(by.slot.pad(), 0.25, 0.25, 0.1)
		if by.passive("fury"):
			by.fury = mini(by.fury + 1, 5)
			by.fury_t = 5.0
		if by.perk("blood") > 0: by.blood_t = 4.0
		if by.relic("fang") > 0 and randf() < 0.1 * by.relic("fang"): by.heal(1)
		if by.relic("bombs") > 0 and randf() < 0.25:
			call_deferred("explode", e.position, 34.0, 26.0, 1, by, false, Color("ffb04a"))
		_kill_streak = _kill_streak + 1 if _kill_t > 0.0 else 1
		_kill_t = 0.8
		if _kill_streak >= 2 and not e.fell:
			fx.streak(e.position + Vector2(0, -34), ["DOUBLE!", "TRIPLE!", "RAMPAGE!", "CARNAGE!"][mini(_kill_streak - 2, 3)] if _kill_streak < 6 else "%d KILLS!" % _kill_streak)
	var g: int = roundi(e.e.gold * (3.0 if e.elite else 1.0) * (0.8 + 0.2 * team_size()))
	if by and by.weapon().greed > 0 and not e is Boss: g += by.weapon().greed
	var at := e.safe_pos if e.fell else e.position
	if not e is Boss:
		drop_coins(at, g, dir)
		if randf() < 0.035: drop(at, "heart", {})
		if e.elite: drop(at, "weapon", Weapons.roll(0.1 * danger, rng, 1))
	if e.e.get("spore", false) and not e.fell:
		zone("poison", e.position, 26.0 if not e.elite else 38.0, 2.6, null, 5.0, true)
	if e.e.has("split") and not e.fell:
		for i in 3:
			var s := spawn_enemy(e.e.split, dungeon.pos_of(dungeon.nearest_free(dungeon.cell(e.position + Vector2.from_angle(i * TAU / 3) * 9.0))))
			s.knock = Vector2.from_angle(i * TAU / 3) * 170.0
			s.room = e.room


# --- pits, patches and pockets -----------------------------------------------------------------

## Over the edge. Monsters are gone for good; heroes climb out bruised and embarrassed.
func fall(a: Actor) -> void:
	if a is Boss:
		a.position = a.safe_pos
		return
	Sfx.play("swing", 0.7, 0.45)
	fx.dust(a.position, 8)
	if a is Player:
		var p := a as Player
		var pushed := p.last_by if is_instance_valid(p.last_by) and pvp else null
		fx.text(p.position + Vector2(0, -20), "WHOOPS!" if pushed == null else "SHOVED!", Art.CREAM, 16, 1.0)
		p.position = p.safe_pos
		p.vel = Vector2.ZERO
		p.knock = Vector2.ZERO
		p.dash_t = 0.0
		p.dash_hits = false
		p.reset_physics_interpolation()
		p.invuln = 0.0
		p.take_hit({"dir": Vector2.ZERO, "kb": 0.0, "src": pushed}, 1 if pushed == null else 2)
		p.invuln = 1.2
		p.last_by = null
		return
	var e := a as Enemy
	if e.dead:
		return
	e.fell = true
	fx.text(e.position + Vector2(0, -16), "DOWN YOU GO", Art.GOLD, 8, 0.9)
	_kill(e, e.last_by if is_instance_valid(e.last_by) else null, Vector2.ZERO, 0.0)


func zone(kind: String, p: Vector2, r: float, secs: float, src: Actor, dmg: float, hostile := false) -> void:
	var z := Props.Zone.new()
	z.game = self
	z.kind = kind
	z.position = p
	z.radius = r
	z.life = secs
	z.src = src
	z.dmg = dmg
	z.hostile = hostile
	world.add_child.call_deferred(z)


## A warned explosion that only cares about heroes. Bosses use it for falling rocks and roots.
func delayed_blast(p: Vector2, r: float, secs: float, hearts: int, src: Enemy, col: Color) -> void:
	if dungeon.opaque_at(p):
		return
	fx.warn(p, r, secs, col)
	var this_world := world
	var tw := world.create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(func() -> void:
		if this_world != world or phase != Phase.EXPLORE: return
		fx.ring(p, col.lightened(0.4), r * 1.2, 5, 0.3)
		fx.dust(p, 8)
		fx.sparks(p, col, 12, 130)
		for i in 4: fx.stain(p + Vector2.from_angle(randf() * TAU) * randf() * r * 0.5, randf_range(2, 4), Color(theme.stone[1]))
		Sfx.play("boom", 0.4, 1.5)
		for q: Player in living():
			if q.position.distance_to(p) < r + 3.0:
				hurt(q, {"dmg": 10.0, "hearts": hearts, "dir": (q.position - p).normalized(), "kb": 190.0, "src": src if is_instance_valid(src) else null})
		smash_props(p, r, Vector2.UP))


## Lift some gold. A thief hero keeps it; a monster knocks it onto the floor.
func pickpocket(a: Actor, amount: int, from: Vector2, thief: Player = null) -> void:
	if a is Player:
		var s := (a as Player).slot
		var n := mini(s.gold, amount if thief == null else maxi(8, s.gold / 5))
		if n <= 0: return
		s.gold -= n
		if thief: thief.slot.gold += n
		else: drop_coins(a.position, n, (from - a.position).normalized())
		fx.text(a.position + Vector2(0, -30), "-%d" % n, Art.GOLD, 16, 1.0)
		Sfx.play("coins", 0.7)
	elif thief:
		drop_coins(a.position, 2, (from - a.position).normalized())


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
	p.life = 0.95 / Pace.v("shot")
	p.boom = 32.0
	p.hearts = by.e.dmg
	world.add_child(p)
	fx.warn(to, 32.0, p.life)
	Sfx.play("swing", 0.5, 0.7)


## A hero's bomb: same arc as the goblins', kinder target list.
func lob(by: Player, to: Vector2, dmg: float, r: float) -> void:
	var p := Projectile.new()
	p.game = self
	p.net_id = Net.new_id()
	p.look = "bomb"
	p.src = by
	p.position = by.center()
	p.bomb_from = by.position
	p.bomb_to = to
	p.life = 0.75
	p.boom = r
	p.dmg = dmg
	world.add_child(p)
	fx.warn(to, r, 0.75, by.slot.color())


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
			if randf() < 0.25 * p.relic("magnet") + 0.1 * p.perk("magpie"): v *= 2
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
			Deals.give_relic(s, id)
			p.hp = s.hp
			if id == "shield": p.shielded = true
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
	Juice.stop(0.14, true)
	Juice.slowmo(0.8, 0.25)
	Juice.impact_frame(0.09)
	Juice.shake(0.8, dir)
	Juice.zoom_punch = 0.08
	Juice.shockwave(p.center(), 1.3)
	Juice.split = 1.2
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
		hud.banner("CUT DOWN", "%s TOOK OUT %s" % [killer.slot.name, p.slot.name], killer.slot.color(), 1.8)
	else:
		hud.banner("%s IS DOWN" % p.slot.name, "HOLD INTERACT TO REVIVE" if living().size() > 0 and phase == Phase.EXPLORE else "", p.slot.color(), 1.5)
	if phase == Phase.EXPLORE and not angel_used and living().any(func(q: Player) -> bool: return q.perk("angel") > 0):
		angel_used = true
		var tw := p.create_tween()
		tw.tween_interval(1.4)
		tw.tween_callback(func() -> void:
			if phase == Phase.EXPLORE and not p.slot.alive:
				p.get_up(0.6)
				fx.text(p.position + Vector2(0, -36), "GUARDIAN ANGEL", Color("7ee08a"), 16, 1.4))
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
	give_xp(30 + 20 * danger, b.position)
	if not Session.is_last_floor():
		Sfx.track(theme.music, true)
		for g: Props.Gate in gates[r.id]:
			g.set_closed(false)
		for i in team_size(): # something for everyone, and something to trade
			drop(b.position, "weapon", Weapons.roll(0.12 * danger, rng, 1 if danger < 3 else 2))
		hud.banner("GUARDIAN SLAIN", "GRAB YOUR LOOT, THEN MEET AT THE STAIRS", Art.GOLD, 2.6)
		var this_exit := exit
		var tw := this_exit.create_tween()
		tw.tween_interval(2.0)
		tw.tween_callback(this_exit.activate)
	else:
		phase = Phase.FINALE
		truce = players.size() > 1 and not Session.betrayal_anytime
		pvp = Session.betrayal_anytime
		truce_t = 3.0
		finale_t = FINALE_TIME
		Sfx.track("camp")
		for p in players:
			if not p.slot.alive:
				p.get_up(1.0)
			p.heal(99)
			p.special_cd = 0.0
		if truce:
			hud.banner("THE VAULT IS YOURS", "MEET AT THE DOOR. SPLIT IT... OR DON'T.", Art.GOLD, 3.2)
		else:
			hud.banner("THE VAULT IS YOURS", "GRAB THE GOLD AND GET OUT", Art.GOLD, 3.0)


func pot() -> int:
	var n := 0
	for p: Player in living():
		n += p.slot.gold
	return n


func can_betray(p: Player) -> bool:
	return truce and phase == Phase.FINALE and exit.holds(p) and living().size() > 1


## Somebody pressed the button. From here on it's everyone for themselves.
func break_truce(p: Player) -> void:
	if not truce:
		return
	truce = false
	pvp = true
	traitor = p
	p.locked = false
	p.invuln = 0.6
	Sfx.track("boss")
	Sfx.music(1.0)
	Sfx.play("bell", 1.0, 0.6)
	Sfx.play("boom", 0.7)
	Juice.stop(0.12, true)
	Juice.slowmo(0.7, 0.3)
	Juice.impact_frame(0.09)
	Juice.shake(0.6)
	Juice.shockwave(p.center(), 1.4)
	fx.ring(p.center(), p.slot.color(), 90, 9, 0.6)
	hud.banner("BETRAYAL", "%s BROKE THE TRUCE" % p.slot.name, Art.RED, 2.4)
	for q: Player in living(): # everyone who trusted them takes a moment to let go of the door
		if q != p and q.locked:
			var tw := q.create_tween()
			tw.tween_interval(0.45)
			tw.tween_callback(q.unlock)


func _finale(d: float) -> void:
	if truce_t > 0.0:
		truce_t -= d
		if truce_t <= 0.0:
			exit.activate()
		return
	finale_t -= d
	var stress := clampf(1.0 - finale_t / FINALE_TIME, 0.0, 1.0)
	if randf() < d * (0.3 + stress * 5.0):
		var q := cam.position + Vector2(randf_range(-250, 250), randf_range(-130, 130))
		if not dungeon.solid_at(q): fx.dust(q, 3)
	if finale_t < 20.0: Juice.trauma = maxf(Juice.trauma, 0.35 * (1.0 - finale_t / 20.0))
	if fmod(finale_t, 12.0) < d and finale_t < 60.0:
		Sfx.play("rumble", 0.4 + stress * 0.5)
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
		var pick := DealPicker.new() # fair, generous or selfish
		pick.game = self
		hud.add_child(pick)
		await pick.done
		pick.queue_free()
		input_locked = false
		_changing = false
		load_floor(floor_num + 1)
		return
	phase = Phase.OVER
	give_xp(100, exit.position)
	var won := living()
	for p: Player in won:
		p.gone = true
		create_tween().tween_property(p, "position", exit_door_pos + Vector2(0, -2), 0.7)
		create_tween().tween_property(p, "modulate:a", 0.0, 0.8)
	Sfx.play("revive", 0.8)
	Sfx.track("camp")
	Juice.slowmo(0.6, 0.4)
	_finish("escaped", won.map(func(p: Player) -> int: return p.slot.index), 1.7)


func _finish(outcome: String, winners: Array, delay: float) -> void:
	Session.settle(outcome, winners, floor_num)
	Session.result["traitor"] = traitor.slot.index if is_instance_valid(traitor) and traitor else -1
	await get_tree().create_timer(delay, true, false, true).timeout
	hud.fade(true)
	await get_tree().create_timer(0.7, true, false, true).timeout
	Juice.reset()
	Sfx.track("camp")
	get_tree().change_scene_to_file("res://scenes/results.tscn")
