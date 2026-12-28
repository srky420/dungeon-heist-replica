class_name InputFrame
extends RefCounted
## One tick of intent from one player. Small enough to send over the network every tick.

const ATTACK := 1
const DASH := 2
const SPECIAL := 4
const INTERACT := 8
const POTION := 16
const SWAP := 32
const DROP := 64
const CANCEL := 128

var move := Vector2.ZERO
var aim := Vector2.ZERO ## ZERO means "aim for me"
var buttons := 0


func has(b: int) -> bool:
	return buttons & b != 0


func pack() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(6)
	b.encode_s8(0, int(move.x * 127))
	b.encode_s8(1, int(move.y * 127))
	b.encode_s8(2, int(aim.x * 127))
	b.encode_s8(3, int(aim.y * 127))
	b.encode_u16(4, buttons)
	return b


static func unpack(b: PackedByteArray) -> InputFrame:
	var f := InputFrame.new()
	f.move = Vector2(b.decode_s8(0), b.decode_s8(1)) / 127.0
	f.aim = Vector2(b.decode_s8(2), b.decode_s8(3)) / 127.0
	f.buttons = b.decode_u16(4)
	return f
