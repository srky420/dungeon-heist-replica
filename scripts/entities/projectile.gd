class_name Projectile
extends Node2D
## Arrows, magic bolts, thrown axes and lobbed bombs.

var game: Game
var net_id := 0
var src: Actor
var hostile := false ## fired by an enemy
var vel := Vector2.ZERO
var dmg := 10.0
var hearts := 1
var kb := 100.0
var life := 2.0
var look := "orb" ## orb arrow axe bomb
var col := Color.WHITE
var size := 4.0
var pierce := 0
var elem := ""
var boom := 0.0
var homing := 0.0
var crit := 0.0
var stun := 0.0
var back := false ## boomerang on its way home
var out_t := 0.0
var bomb_from := Vector2.ZERO
var bomb_to := Vector2.ZERO
var t := 0.0
var _hit := {}
var _glow := Sprite2D.new()


func _ready() -> void:
	z_index = 4
	if look == "orb":
		_glow.texture = Art.glow
		_glow.material = Art.add_mat
		_glow.modulate = Color(col, 0.55)
		_glow.scale = Vector2.ONE * size * 0.075
		add_child(_glow)
		material = Art.unshaded


func _physics_process(d: float) -> void:
	t += d
	if not is_instance_valid(src):
		src = null # the shooter may already be dead
	queue_redraw()
	if look == "bomb":
		_bomb(d)
		return
	life -= d
	if life <= 0.0:
		_end(boom > 0.0)
		return
	if look == "axe":
		_boomerang(d)
	elif homing > 0.0:
		var tg := game.nearest_foe(self, 110.0)
		if tg:
			vel = vel.lerp((tg.center() - position).normalized() * vel.length(), minf(homing * d, 1.0)).normalized() * vel.length()
	if look == "orb" and randf() < d * 30.0:
		game.fx.sparks(position, col, 1, 20.0)
	position += vel * d
	if not back and game.dungeon.opaque_at(position + Vector2(0, 5)):
		var hit_crate := game.smash_props(position, 9.0, vel.normalized())
		if look == "axe":
			_turn()
			Sfx.play("clang", 0.4)
		elif not (hit_crate and pierce > 0):
			game.fx.sparks(position, col, 7, 90.0, -vel.normalized())
			Sfx.play("wood" if look == "arrow" else "fireball", 0.25)
			_end(boom > 0.0)
		return
	for a: Actor in game.targets(src, hostile):
		if _hit.has(a) or a.airborne():
			continue
		if a.center().distance_to(position) < a.radius + size + 2.0:
			_hit[a] = true
			var did := game.hurt(a, {"dmg": dmg, "hearts": hearts, "dir": vel.normalized(), "kb": kb, "src": src, "elem": elem, "crit": crit, "stun": stun, "at": position, "ranged": true})
			if not did and a is Player:
				_hit.erase(a) # rolled through it
				continue
			if boom > 0.0:
				_end(true)
				return
			if look != "axe":
				if pierce <= 0:
					_end(false)
					return
				pierce -= 1


func _boomerang(d: float) -> void:
	out_t += d
	if not back and (out_t > 0.45):
		_turn()
	if back:
		if not is_instance_valid(src) or src.dead:
			_end(false)
			return
		var to := src.center() - position
		vel = vel.lerp(to.normalized() * 330.0, minf(d * 9.0, 1.0))
		if to.length() < 12.0:
			Sfx.play("equip", 0.3, 1.4)
			(src as Player).axe_home()
			queue_free()


func _turn() -> void:
	back = true
	life = 3.0
	_hit.clear()


func _bomb(_d: float) -> void:
	var k := minf(t / life, 1.0)
	position = bomb_from.lerp(bomb_to, k)
	if k >= 1.0:
		game.explode(position, boom, dmg, hearts, src, hostile)
		queue_free()


## A blade can bat enemy shots back where they came from.
func deflect(by: Player, dir: Vector2) -> void:
	hostile = false
	src = by
	vel = dir * maxf(vel.length() * 1.5, 220.0)
	dmg = 26.0
	life = 1.5
	col = by.slot.color()
	_glow.modulate = Color(col, 0.7)
	_hit.clear()
	game.fx.star(position, Color.WHITE, 18.0)
	game.fx.sparks(position, col, 10, 140.0, dir)
	Sfx.play("clang", 0.9, 1.3)
	Juice.stop(0.05)
	Juice.shake(0.15, dir * 0.4)


func _end(explode: bool) -> void:
	if explode and boom > 0.0:
		game.explode(position, boom, dmg * 0.6, hearts, src, hostile, col)
	if look == "axe" and is_instance_valid(src) and src is Player:
		(src as Player).axe_home()
	queue_free()


func _draw() -> void:
	match look:
		"arrow":
			draw_set_transform(Vector2.ZERO, vel.angle() + PI / 2)
			draw_texture(Art.t("weapon_arrow"), Vector2(-3.5, -10))
		"axe":
			draw_set_transform(Vector2.ZERO, t * 22.0)
			draw_texture(Art.t("weapon_throwing_axe"), Vector2(-5, -7))
		"bomb":
			var k := minf(t / life, 1.0)
			draw_set_transform(Vector2(0, 2), 0, Vector2(1, 0.4))
			draw_circle(Vector2.ZERO, 5, Color(0, 0, 0, 0.35))
			draw_set_transform(Vector2(0, -sin(k * PI) * 34.0), t * 6.0)
			draw_texture(Art.t("bomb_f%d" % (1 + int(t * 12) % 2)), Vector2(-8, -8))
		_:
			var s := size + sin(t * 30.0) * 0.6
			draw_circle(Vector2.ZERO, s + 1.2, Color(col.darkened(0.45), 0.9))
			draw_circle(Vector2.ZERO, s, col)
			draw_circle(-vel.normalized() * -0.8, s * 0.55, Color(1, 1, 0.92))
	draw_set_transform(Vector2.ZERO)
