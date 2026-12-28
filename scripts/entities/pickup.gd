class_name Pickup
extends Node2D
## Coins, hearts, potions, weapons and relics on the floor. With a price it becomes a shop item.

var game: Game
var net_id := 0
var kind := "coin"
var data := {}
var value := 1
var price := 0
var vel := Vector2.ZERO
var z := 6.0
var vz := 90.0
var t := randf() * 3.0
var age := 0.0
var rarity := 0
var tossed_by: Player
var gift_to: Player
var _glow := Sprite2D.new()


func _ready() -> void:
	if kind == "weapon": rarity = data.rarity
	elif kind == "relic": rarity = clampi(int(Relics.LIST[data.id].r) + 1, 0, 4)
	if kind in ["weapon", "relic"]:
		_glow.texture = Art.glow
		_glow.material = Art.add_mat
		_glow.modulate = Color(Weapons.RCOL[rarity], 0.28 + rarity * 0.05)
		_glow.scale = Vector2(0.42, 0.42)
		_glow.position = Vector2(0, -8)
		add_child(_glow)
	if price > 0:
		z = 0
		vz = 0


func wants_button() -> bool:
	return kind in ["weapon", "relic", "potion"]


## [verb, detail line, colour]
func prompt() -> Array:
	var cost := "  %dg" % price if price > 0 else ""
	match kind:
		"weapon": return [data.name + cost, Weapons.describe(data), Weapons.RCOL[rarity]]
		"relic": return [Relics.LIST[data.id].n + cost, Relics.LIST[data.id].d, Weapons.RCOL[rarity]]
		"potion": return [Relics.POTIONS[data.id].n + cost, Relics.POTIONS[data.id].d, Relics.POTIONS[data.id].c]
	return []


func _physics_process(d: float) -> void:
	t += d
	age += d
	if vz != 0.0 or z > 0.0:
		vz -= 420.0 * d
		z += vz * d
		if z <= 0.0:
			z = 0.0
			vz = -vz * 0.45 if absf(vz) > 50.0 else 0.0
			vel *= 0.55
	if vel.length_squared() > 1.0:
		var r: Array = game.dungeon.move(position, vel * d, 3.0)
		position = r[0]
		if r[1]: vel.x *= -0.6
		if r[2]: vel.y *= -0.6
		vel *= maxf(1.0 - d * 2.2, 0.0)
	if kind in ["coin", "heart"] and age > 0.45:
		var best: Player = null
		var bd := 1e9
		for p: Player in game.living():
			if kind == "heart" and p.slot.hp >= p.slot.max_hp:
				continue
			var reach: float = (110.0 if p.slot.relics.has("magnet") else 46.0) if game.room_calm else 34.0
			if kind == "coin": reach += 14.0 * p.perk("magpie")
			var dd := p.position.distance_to(position)
			if dd < reach and dd < bd:
				bd = dd
				best = p
		if best:
			position = position.move_toward(best.position, d * (90.0 + 5.0 * maxf(60.0 - bd, 0.0)))
			if bd < 9.0:
				game.collect(self, best)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 1), 0, Vector2(1, 0.4))
	draw_circle(Vector2.ZERO, 3.0 if kind == "coin" else 5.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	var bob := sin(t * 3.0) * 1.5 if kind != "coin" else 0.0
	match kind:
		"coin":
			var f := Art.t("coin_anim_f%d" % (int(t * 9.0) % 4))
			var big := 1.4 if value >= 5 else 1.0
			draw_set_transform(Vector2(0, -z - 3), 0, Vector2(big, big))
			draw_texture(f, -f.get_size() / 2)
		"heart":
			draw_texture(Art.t("heart_drop"), Vector2(-5, -11 - z + bob))
		"potion":
			draw_texture(Art.t(Relics.POTIONS[data.id].spr), Vector2(-8, -15 - z + bob))
		"relic":
			draw_texture(Art.t("icon_" + data.id), Vector2(-5, -13 - z + bob))
		"weapon":
			var w := Art.t("weapon_" + data.id)
			var turn := 0.6 if data.kind != "bow" else 0.0
			if tossed_by and age < 1.1 and z > 1.0: turn += age * 19.0
			draw_set_transform(Vector2(0, -10 - z + bob), turn)
			draw_texture(w, -w.get_size() / 2)
	draw_set_transform(Vector2.ZERO)
	if price > 0:
		Art.text(self, Vector2(0, 12), "%d" % price, Art.GOLD, 8, 1)
