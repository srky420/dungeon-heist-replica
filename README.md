# Dungeon Heist

Rob a dungeon together, level by level, then decide at the vault door: split the gold, or take it.
Godot 4.6, 1 to 4 players on one screen, with bots for empty seats. Gold, levels, perks and unlocks are saved between heists.

Open the project and press F5.

## Controls

| Action | Keyboard + mouse | Second keyboard player | Controller |
|---|---|---|---|
| Move | WASD | Arrows | Left stick / D-pad |
| Aim | Mouse | Automatic | Right stick, or automatic |
| Attack (hold; bows charge) | Left click | . | X / RT |
| Dash (dodges everything, crosses pits) | Space | , | A |
| Special | Right click | / | B / LT |
| Use, open, buy, lock in, hold to revive | E | Enter | Y |
| Back out of the circle | Esc | Backspace | B |
| Potion | Q | ; | LB |
| Swap weapon. **At the vault: betray** | F | ' | RB |
| Drop / throw weapon | G | L | R3 (click right stick) |
| Pause and options | Esc | | Start |

Crew room: move with your own keys or stick, E / Enter / A to choose, Esc / Backspace / B to go back.
B or pad X adds a bot. L or pad RB changes the heist length. T or pad Y switches betrayal between "only at the vault door" and "any time".

## A heist

| Length | What you get |
|---|---|
| Vault only | Straight to a last boss and the betrayal, with gear and gold handed out. Pays half. |
| Short | Three levels, three bosses. |
| Long | Five levels, five bosses. |

Each level is one of seven places with its own monsters and boss. The way to the boss always runs: an easy fight, a harder one, then a quiet camp with a fire and a shop. Side rooms are optional: treasure, a shrine that trades hearts for a relic, or a challenge with waves and a champion.

**Stairs and the vault use a button.** Step into the circle, press use, and your hero locks in and stops moving. Back out whenever you like. Nothing happens until everyone still standing has locked in.

**Between levels everyone makes a deal**: FAIR helps you, GENEROUS helps the whole crew, SELFISH helps you more at your friends' expense.

## The vault

1. The last boss dies and everyone is revived and healed. There is a truce: nobody can be hurt.
2. In the circle you can **split it** (lock in) or **betray** (swap button).
3. If everyone locks in, a three-second count starts, and the pot is shared out with a trust bonus. The bonus grows every heist you all split, and one betrayal resets it.
4. One betrayal ends the truce for everybody. Whoever walks out shares what is left. The dead drop everything, and come back as ghosts who can shove people around.
5. If the 90 second collapse timer runs out, nobody gets anything.

## Between heists

- **Gold** you carry out is banked with your crew member (ACE, BLAZE, CROW...). The store sells one-heist supplies, new heroes and starting weapons.
- **XP** is shared by the crew and kept even if the heist fails. Each level gives one perk point. Points can be moved freely.
- **Perk paths:** Guardian (tank), Mender (healer), Slayer (damage), Trickster (speed and gold). The last perk of each needs five points in its path.
- **Roles:** the hero you pick sets your role. Knights draw monsters, clerics heal friends by fighting, dwarves snowball, rangers hit hard from far away, wizards freeze (heavy hits on frozen monsters SHATTER), lizards hurt whatever is busy with someone else.

The save file is `user://save.json` (Project > Open User Data Folder in Godot). Delete it to start over.

## Where to change things

| To change | Edit |
|---|---|
| Combat speed presets | `scripts/data/pace.gd` (players can also pick one in the pause menu) |
| Screen shake, freeze, slow motion | `scripts/core/juice.gd` |
| Perks and XP needed per level | `scripts/data/perks.gd` |
| Store prices and supplies | `scripts/data/store.gd`, hero prices in `scripts/data/heroes.gd` |
| Deals between levels | `scripts/data/deals.gd` |
| Heroes, roles, hearts, specials | `scripts/data/heroes.gd` |
| Weapons | `scripts/data/weapons.gd` |
| Relics and potions | `scripts/data/relics.gd` |
| Monsters, bosses and the seven places | `scripts/data/bestiary.gd` |
| Room shapes (drawn as text, easy to add your own) | `scripts/data/rooms.gd` |
| How rooms are joined into a level | `scripts/world/dungeon_gen.gd` |
| Heist lengths, boss health, trust bonus | `scripts/core/session.gd` |
| Fight size, waves, vault timer | `scripts/game.gd` |

The scenes are deliberately thin: nearly everything is built in code from the tables above, so the editor's scene tree looks empty until you run the game.
