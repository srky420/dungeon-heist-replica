# Adding online multiplayer

Not built yet. The game is local only today. This is what is already in place and what is left.

## Already in place

- **Input is separate from heroes.** `Player` reads one `InputFrame` per tick (6 bytes, with `pack()` and `unpack()`). It cannot tell a pad from a bot from a packet.
- **One referee.** All damage goes through `Game.hurt()`, which refuses to run without `Net.is_authority()`.
- **Dungeons come from a seed.** `Session.run_seed` plus the floor number rebuilds the same map everywhere.
- **IDs.** Players, enemies, projectiles and pickups get a `net_id` when created.
- **Slots know their peer.** `Session.Slot.peer_id` is there for mapping players to connections.
- **Clock effects can be switched off.** Hit-stop and slow motion only run when `Net.allows_time_effects()` is true.

## Plan: the host runs the game, clients send input and show results

1. In `net.gd`, add `host()` and `join()` using `ENetMultiplayerPeer` (or Steam through GodotSteam, which avoids port forwarding).
2. Add a `NetSource` beside the others in `input_source.gd`. On the host it returns the last `InputFrame` received from that peer.
3. Sync the lobby: slots, heroes, ready flags, betrayal mode, heist length and the seed.
4. The host sends snapshots about 20 times a second: position, state, aim and hearts per `net_id`. Clients interpolate between them.
5. Send one-off events reliably: spawn, hit, death, pickup, gate, phase change. Clients play the effects from these.
6. Guard the remaining authority-only code: `_start_fight`, `_room_clear`, `collect`, `drop`, `toss_weapon`, `exit_reached`, and enemy `_physics_process`.
7. Move local heroes immediately on their own machine and correct them gently from snapshots.
8. Give each online player their own camera instead of the shared one (`keep_on_screen`).

Known gap: loot and effects use a mix of the seeded generator and Godot's global `randf()`. That is fine with a host in charge, because clients never roll dice themselves.
