extends Node
## Online multiplayer plugs in here. Today every game is LOCAL; see docs/ONLINE_MULTIPLAYER.md.
##
## Rules the rest of the code already follows, so that online can be added without rewriting it:
##  1. Players only ever read an InputFrame. They don't care if it came from a pad, a bot or a network packet.
##  2. Only the authority decides damage, deaths, loot and phase changes (Net.is_authority()).
##  3. Dungeons are rebuilt from a seed, so a client needs one integer and not the whole map.
##  4. Every actor, projectile and pickup gets a net_id when it spawns.

enum Mode { LOCAL, HOST, CLIENT }

var mode := Mode.LOCAL
var _next_id := 1


func is_authority() -> bool:
	return mode != Mode.CLIENT


## Hit-stop and slow motion change the global clock, which is only safe when nobody else shares it.
func allows_time_effects() -> bool:
	return mode == Mode.LOCAL


func new_id() -> int:
	_next_id += 1
	return _next_id
