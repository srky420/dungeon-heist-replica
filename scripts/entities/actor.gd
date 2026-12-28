class_name Actor
extends Node2D
## Shared by players and enemies: body sprite, health, knockback, status effects, hit flash and squash.
## `position` is always at the feet.

var game: Game
var net_id := 0
var hp := 1.0
var max_hp := 1.0
var radius := 6.0
var vel := Vector2.ZERO
var knock := Vector2.ZERO
var kb_mult := 1.0
var dead := false
var face_left := false
var stagger := 0.0
var hold := 0.0 ## private hit-stop: this actor alone freezes for a moment
var burn := 0.0
var poison := 0.0
var chill := 0.0
var frozen := 0.0
var dot_t := 0.0
var dot_src: Actor
var spr := Sprite2D.new()
var body := Node2D.new() ## squashes and leans; the weapon hangs off it too
var mat: ShaderMaterial
var flash := 0.0
var flash_col := Color.WHITE
var squash := Vector2.ONE
var anim_t := randf() * 4.0
var frames_idle: Array = []
var frames_run: Array = []
var base_tint := Color(1, 1, 1, 0)
var safe_pos := Vector2.ZERO ## last solid ground, for climbing out of pits
var last_by: Player ## who hit this last, so pit kills count


func setup_body(prefix: String) -> void:
	frames_idle = Art.anim(prefix + "_idle_anim")
	frames_run = Art.anim(prefix + "_run_anim")
	if frames_idle.is_empty():
		frames_idle = Art.anim(prefix + "_anim")
		frames_run = frames_idle
	mat = Art.flash_mat()
	spr.material = mat
	spr.texture = frames_idle[0]
	spr.offset = Vector2(0, -spr.texture.get_height() / 2.0)
	body.add_child(spr)
	add_child(body)


func center() -> Vector2:
	return position + Vector2(0, -8)


func airborne() -> bool:
	return false


func speed_mult() -> float:
	return (0.0 if frozen > 0 else 1.0) * (0.55 if chill > 0 else 1.0)


func animate(d: float, moving: bool, rate := 1.0) -> void:
	if frozen <= 0:
		anim_t += d * (11.0 if moving else 6.0) * rate
	var fr := frames_run if moving else frames_idle
	spr.texture = fr[int(anim_t) % fr.size()]
	spr.flip_h = face_left
	squash = squash.lerp(Vector2.ONE, minf(d * 13.0, 1.0))
	body.scale = squash
	flash = maxf(flash - d * 9.0, 0.0)
	mat.set_shader_parameter("flash", flash)
	mat.set_shader_parameter("flash_color", flash_col)
	var tint := base_tint
	if frozen > 0: tint = Color(0.45, 0.85, 1.0, 0.95)
	elif chill > 0: tint = Color(0.6, 0.85, 1.0, 0.7)
	elif burn > 0: tint = Color(1.0, 0.6, 0.35, 0.6)
	elif poison > 0: tint = Color(0.6, 1.0, 0.45, 0.6)
	mat.set_shader_parameter("tint", tint)


## Movement shared by everyone: own velocity plus knockback, sliding along walls.
func step(d: float) -> Array:
	var fly := airborne() or knock.length() > 65.0 # dashes and hard shoves carry over pits
	var r: Array = game.dungeon.move(position, (vel + knock) * d, radius, fly)
	position = r[0]
	if r[1] or r[2]: _round_corner(r, d)
	if game.dungeon.pit_at(position):
		if not fly:
			game.fall(self)
			return r
	elif not fly and not game.dungeon.solid_at(position):
		safe_pos = position
	if knock.length() > 170.0 and (r[1] or r[2]):
		game.fx.dust(position, 4)
	if r[1]: knock.x *= -0.4
	if r[2]: knock.y *= -0.4
	knock = knock.move_toward(Vector2.ZERO, d * (260.0 + knock.length() * 5.0))
	return r


## Caught on the edge of a doorway? Slide toward the middle of the gap instead of sticking to it.
func _round_corner(r: Array, d: float) -> void:
	if knock.length() > 65.0: return
	var mid := game.dungeon.pos_of(game.dungeon.cell(position))
	if r[1] and absf(vel.x) > absf(vel.y) * 1.4 and not game.dungeon.solid_at(position + Vector2(signf(vel.x) * 12.0, 0)):
		position = game.dungeon.move(position, Vector2(0, clampf(mid.y - position.y, -80.0 * d, 80.0 * d)), radius)[0]
	elif r[2] and absf(vel.y) > absf(vel.x) * 1.4 and not game.dungeon.solid_at(position + Vector2(0, signf(vel.y) * 12.0)):
		position = game.dungeon.move(position, Vector2(clampf(mid.x - position.x, -80.0 * d, 80.0 * d), 0), radius)[0]


func tick_status(d: float) -> void:
	stagger = maxf(stagger - d, 0.0)
	chill = maxf(chill - d, 0.0)
	frozen = maxf(frozen - d, 0.0)
	burn = maxf(burn - d, 0.0)
	poison = maxf(poison - d, 0.0)
	if burn > 0 and randf() < d * 14.0:
		game.fx.embers(position, Color("ff9a3a"))
	if poison > 0 and randf() < d * 8.0:
		game.fx.embers(position, Color("8fdc5a"))
	if burn > 0 or poison > 0:
		dot_t -= d
		if dot_t <= 0:
			dot_t = 0.5
			game.dot(self, 4.0 if burn > 0 else 3.0)


func apply_elem(e: String, src: Actor) -> void:
	dot_src = src
	match e:
		"fire": burn = 2.6
		"poison": poison = 4.0
		"ice": chill = 2.2
