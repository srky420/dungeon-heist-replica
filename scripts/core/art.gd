extends Node
## Every sprite in the game comes through here.
## `Art.t("chest_full_open_anim_f0")` = one frame, `Art.anim("knight_m_run_anim")` = all frames.

# Loaded at runtime, not preloaded: this autoload has to compile before the first import finishes.
var SHEET: Texture2D
var FONT: Font
var FONT_B: Font
var FLASH_SHADER: Shader

const INK := Color("222222")
const VOID := Color("0e0c14")
const GOLD := Color("ffcf4a")
const RED := Color("da4e38")
const CREAM := Color("fff5e1")
const PCOL: Array[Color] = [Color("5fd0e8"), Color("ff7a5c"), Color("8fdc5a"), Color("ffce4f")]

var image: Image
var glow: Texture2D
var add_mat: CanvasItemMaterial
var unshaded: CanvasItemMaterial
var _tex := {}
var _anims := {}

## Small relic icons, drawn to match the tileset palette.
const PAL := {"#": "222222", "r": "da4e38", "R": "8f1f3b", "o": "f39949", "y": "ffcf4a", "w": "fff5e1", "g": "4ba747", "G": "2d5a3a",
	"b": "4e9fd0", "B": "4454a8", "c": "72d6ce", "p": "8b3a62", "t": "c8a48a", "n": "93431f", "N": "5a2b22", "s": "9aa5b1"}
const ICONS := {
	"boots": [".####.....", ".#nn#.....", ".#nn#.....", ".#nn#.....", ".#nn###...", ".#nnnnn#..", ".#yyyyyy#.", ".########."],
	"heart": [".###..###.", "#rrr##rrr#", "#rwrrrrrr#", "#rrrrrrrr#", ".#rrrrrr#.", "..#rrrr#..", "...#RR#...", "....##...."],
	"fang": ["##########", "#rrrrrrrr#", "#RwwRRwwR#", ".#ww##ww#.", ".#ww##ww#.", "..#w##w#..", "..##..##..", ".........."],
	"magnet": [".###..###.", "#ww#..#ww#", "#rr#..#rr#", "#rr#..#rr#", "#rrr##rrr#", "#Rrrrrrrr#", ".#RRrrrR#.", "..######.."],
	"skull": ["..######..", ".#wwwwww#.", "#wwwwwwww#", "#w##ww##w#", "#w#rwwr#w#", "#wwww#www#", ".#w#w#ww#.", "..######.."],
	"feather": [".......##.", ".....##w#.", "....#wwc#.", "...#wwc#..", "..#wwc#...", ".#wcc#....", ".#t##.....", "##........"],
	"clover": ["..##.##...", ".#gg#gg#..", ".#ggggg#..", "..#ggg##..", ".#gg#ggg#.", ".#gg#gg#..", "..##G##...", "....#G#..."],
	"thorns": ["....##....", ".#.#gg#.#.", "..#gggg#..", ".#gG##Gg#.", "##g#rr#g##", ".#gG##Gg#.", "..#gggg#..", ".#.####.#."],
	"ring_fire": ["...####...", "..#oyro#..", "...#rr#...", "..#yyyy#..", ".#y#..#y#.", ".#y#..#y#.", "..#yyyy#..", "...####..."],
	"ring_ice": ["...####...", "..#cwcb#..", "...#bb#...", "..#ssss#..", ".#s#..#s#.", ".#s#..#s#.", "..#ssss#..", "...####..."],
	"storm": ["....####..", "...#yy#...", "..#yy#....", ".#yyyy##..", "..##yyy#..", "...#yy#...", "..#y#.....", "..##......"],
	"dagger": ["........##", ".......#c#", "......#cw#", ".....#cw#.", ".#..#cw#..", ".##rcw#...", "..#n##....", ".#n#.##..."],
	"bombs": ["......#yr.", ".....#.#..", "..####....", ".#sBBB#...", "#sBBBBB#..", "#BBBBBB#..", ".#BBBB#...", "..####...."],
	"cross": ["...####...", "...#ww#...", ".###ww###.", ".#wwwwww#.", ".#wwwwww#.", ".###ww###.", "...#ww#...", "...####..."],
	"flag": [".##.......", "#n####....", "#nrrrr###.", "#nrrrrrr#.", "#nrrrr###.", "#n####....", "#n#.......", "###......."],
	"wing": ["....#####.", "..##wwww#.", ".#wwwccw#.", "#wwccw##..", "#wccw#....", "#wcw#.....", ".#w#......", "..#......."],
	"feast": ["...####...", "..#nnnn#..", ".#noooon#.", ".#noooon#.", "..#nnnn#..", "...#ww#...", "..#w##w#..", "...#..#..."],
	"skullking": ["#y#yy#y#..", "#yyyyyy#..", ".######...", "#wwwwww#..", "#r#ww#r#..", "#wwwwww#..", ".#w##w#...", "..####...."],
	"shield": ["##########", "#bbbyybbb#", "#bbbyybbb#", "#yyyyyyyy#", "#BbbyybbB#", ".#BbyybB#.", "..#BbbB#..", "...####..."],
}


func _ready() -> void:
	SHEET = load("res://assets/art/dungeon_tileset.png")
	FONT = load("res://assets/fonts/silkscreen_400.ttf")
	FONT_B = load("res://assets/fonts/silkscreen_700.ttf")
	FLASH_SHADER = load("res://shaders/flash.gdshader")
	image = SHEET.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	for n: String in AtlasData.R:
		var r: Array = AtlasData.R[n]
		var a := AtlasTexture.new()
		a.atlas = SHEET
		a.region = Rect2(r[0], r[1], r[2], r[3])
		_tex[n] = a
		var i := n.rfind("_f")
		if i > 0 and n.substr(i + 2).is_valid_int():
			var base := n.substr(0, i)
			if not _anims.has(base):
				_anims[base] = []
			_anims[base].append(n)
	for b in _anims:
		_anims[b].sort()
		_anims[b] = _anims[b].map(func(n: String) -> Texture2D: return _tex[n])
	for n: String in ICONS:
		_tex["icon_" + n] = _bake_icon(ICONS[n])
	_tex["heart_drop"] = _tex["icon_heart"]
	glow = _bake_glow()
	add_mat = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	unshaded = CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED


func t(n: String) -> Texture2D:
	return _tex.get(n, _tex["skull"])


func anim(n: String) -> Array:
	return _anims.get(n, [])


## One frame of a character, whatever its pack calls the animation.
func hero_frame(spr: String, run: bool, t: float) -> Texture2D:
	var f := anim(spr + ("_run_anim" if run else "_idle_anim"))
	if f.is_empty(): f = anim(spr + "_anim")
	return f[int(t) % f.size()]


## Draw a character standing on `feet`, scaled.
func hero(ci: CanvasItem, spr: String, feet: Vector2, scale: float, run := false, t := 0.0, mod := Color.WHITE) -> void:
	var f := hero_frame(spr, run, t)
	var s := f.get_size() * scale
	ci.draw_texture_rect(f, Rect2(feet - Vector2(s.x / 2, s.y), s), false, mod)


func flash_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLASH_SHADER
	return m


func _bake_icon(rows: Array) -> Texture2D:
	var im := Image.create_empty(10, 8, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in (rows[y] as String).length():
			var c: String = rows[y][x]
			if PAL.has(c):
				im.set_pixel(x, y, Color(PAL[c]))
	return ImageTexture.create_from_image(im)


func _bake_glow() -> Texture2D:
	var im := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 64.0
			var v := pow(clampf(1.0 - d, 0, 1), 1.7)
			v = lerpf(v, floorf(v * 10.0) / 10.0, 0.45) # faint banding suits the pixel art
			im.set_pixel(x, y, Color(1, 1, 1, v))
	return ImageTexture.create_from_image(im)


## Text with a dark outline, for _draw() code.
func text(ci: CanvasItem, pos: Vector2, s: String, col := CREAM, size := 8, align := 0, outline := 4, bold := false) -> void:
	var f: Font = FONT_B if bold else FONT
	if align != 0:
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		pos.x -= w * (0.5 if align == 1 else 1.0)
	if outline > 0:
		ci.draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0.07, 0.05, 0.1, col.a))
	ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func text_w(s: String, size := 8, bold := false) -> float:
	return (FONT_B if bold else FONT).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func wrap(s: String, width: float, size := 8) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for w in s.split(" "):
		var test := w if line == "" else line + " " + w
		if text_w(test, size) > width and line != "":
			out.append(line)
			line = w
		else:
			line = test
	if line != "": out.append(line)
	return out
