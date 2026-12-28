extends Node
## PLACEHOLDER for online multiplayer. Every game is LOCAL today; see docs/ONLINE_MULTIPLAYER.md for the plan.
##
## Rules the rest of the code already follows, so that online can be added without rewriting it:
##  1. Players only ever read an InputFrame. They don't care if it came from a pad, a bot or a network packet.
##  2. Only the authority decides damage, deaths, loot and phase changes (Net.is_authority()).
##  3. Levels are rebuilt from a seed, so a client needs one integer and not the whole map.
##  4. Every actor, projectile and pickup gets a net_id when it spawns.
##  5. A player's build travels as one small dictionary: Session.Slot.loadout().

signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)

enum Mode { LOCAL, HOST, CLIENT }

const PORT := 24680
var mode := Mode.LOCAL
var _next_id := 1


## Not built yet. Should start an ENet (or Steam) server and switch to Mode.HOST.
func host(_port := PORT) -> Error:
	return ERR_UNAVAILABLE


## Not built yet. Should connect to a host and switch to Mode.CLIENT.
func join(_address: String, _port := PORT) -> Error:
	return ERR_UNAVAILABLE


## Not built yet. Should close the connection and go back to Mode.LOCAL.
func leave() -> void:
	mode = Mode.LOCAL


func status() -> String:
	return "COUCH CO-OP AND BOTS NOW.  ONLINE LATER." if mode == Mode.LOCAL else ("HOSTING" if mode == Mode.HOST else "CONNECTED")


func is_authority() -> bool:
	return mode != Mode.CLIENT


## Hit-stop and slow motion change the global clock, which is only safe when nobody else shares it.
func allows_time_effects() -> bool:
	return mode == Mode.LOCAL


func new_id() -> int:
	_next_id += 1
	return _next_id
