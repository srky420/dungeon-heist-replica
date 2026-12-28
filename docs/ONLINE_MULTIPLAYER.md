# Adding online multiplayer

Not built yet. The game is local only today. This is what is already in place and what is left.

## Already in place

- **Placeholders to fill in.** `Net.host()`, `Net.join()` and `Net.leave()` exist and return `ERR_UNAVAILABLE`. `NetSource` in `input_source.gd` is an empty input source for a remote player.
- **Input is separate from heroes.** `Player` reads one `InputFrame` per tick (6 bytes, with `pack()` and `unpack()`). It cannot tell a pad from a bot from a packet.
- **One referee.** All damage goes through `Game.hurt()`, which refuses to run without `Net.is_authority()`.
- **Levels come from a seed.** `Session.run_seed` plus the level number rebuilds the same route and map everywhere.
- **Builds travel light.** `Session.Slot.loadout()` packs a player's hero, level, perks, weapon and supplies into one small dictionary, and `apply_loadout()` unpacks it.
- **Menus work per player.** The crew room and the deal screen already treat every player separately, so a remote player only needs to send their choices.
- **IDs.** Players, enemies, projectiles and pickups get a `net_id` when created.
- **Slots know their peer.** `Session.Slot.peer_id` is there for mapping players to connections.
- **Clock effects can be switched off.** Hit-stop and slow motion only run when `Net.allows_time_effects()` is true.

## Plan: the host runs the game, clients send input and show results

1. Fill in `host()` and `join()` using `ENetMultiplayerPeer` (or Steam through GodotSteam, which avoids port forwarding).
2. Create a slot with device `"net"` for each remote player and hand their packets to `NetSource.receive()`.
3. Sync the crew room: loadouts, ready flags, betrayal mode, heist length and the seed.
4. The host sends snapshots about 20 times a second: position, state, aim and hearts per `net_id`. Clients interpolate between them.
5. Send one-off events reliably: spawn, hit, death, pickup, gate, lock-in, deal, betrayal, level change. Clients play the effects from these.
6. Guard the remaining authority-only code: `start_fight`, `collect`, `drop`, `toss_weapon`, `break_truce`, `exit_reached`, and enemy `_physics_process`.
7. Move local heroes immediately on their own machine and correct them gently from snapshots.
8. Give each online player their own camera instead of the shared one (`keep_on_screen`).
9. Everyone saves their own crew member at home. The host sends the result of the heist, and each machine applies it to its own save.

Known gap: loot and effects use a mix of the seeded generator and Godot's global `randf()`. That is fine with a host in charge, because clients never roll dice themselves.
