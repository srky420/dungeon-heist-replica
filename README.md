# Dungeon Heist

Rob three procedurally generated floors together, then decide at the vault door: split the gold, or take it.
Godot 4.6, 1 to 4 players on one screen, with bots for empty seats.

Open the project and press F5.

## Controls

| Action | Keyboard + mouse | Second keyboard player | Controller |
|---|---|---|---|
| Move | WASD | Arrows | Left stick / D-pad |
| Aim | Mouse | Automatic | Right stick, or automatic |
| Attack (hold; bows charge) | Left click | . | X / RT |
| Dash (dodges everything) | Space | , | A |
| Special | Right click | / | B / LT |
| Use, open, buy, hold to revive | E | Enter | Y |
| Potion | Q | ; | LB |
| Swap weapon | F | ' | RB |
| Drop / throw weapon | G | L | R3 (click right stick) |
| Pause and options | Esc | | Start |

Lobby: B or pad X adds a bot. T or pad Y switches betrayal between "only at the vault door" and "any time". L or pad RB changes the heist length.

| Heist length | What you get |
|---|---|
| Vault only | Straight to the last boss and the betrayal, with gear and gold handed out. For testing. |
| Short (default) | Three small floors. |
| Full | Three big floors. |

## Trading weapons

Dropping throws your weapon the way you're aiming, and a friend in that direction gets it at their feet. Anyone can pick it up. With no weapon you can move, dash, drink and revive, but not attack or use your special. Throw one at a bot and it will take it.

## The finale

1. The last boss dies, everyone is revived and healed, and a short truce lets you grab the gold.
2. The truce ends, the door opens, and heroes can hurt each other.
3. The door only counts down while every living hero stands in the light.
4. Whoever walks out splits the gold they carry evenly. The dead drop everything.
5. If the 60 second collapse timer runs out, nobody gets anything.

## Where to change things

| To change | Edit |
|---|---|
| Weapon damage, speed, reach, new weapons | `scripts/data/weapons.gd` |
| Enemy and boss stats, which floor they appear on | `scripts/data/bestiary.gd` |
| Heroes, hearts, starting weapons, specials' cooldowns | `scripts/data/heroes.gd` |
| Relics and potions (names, rarity) | `scripts/data/relics.gd` |
| Shake, freeze, slow motion | `scripts/core/juice.gd`, and `hurt`, `_kill`, `player_down` in `scripts/game.gd` |
| Room sizes, room count, layouts | `scripts/world/dungeon_gen.gd` |
| Heist lengths and boss health for each | `PLANS` in `scripts/core/session.gd` |
| Fight size, waves, rewards, finale timer | `scripts/game.gd` |

The scenes are deliberately thin: nearly everything is built in code from the tables above, so the editor's scene tree looks empty until you run the game.
