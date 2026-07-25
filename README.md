# Neon Overdrive

A fast twin-stick arena shooter in a cyberpunk city block, built in Godot 4.7 with
Kenney's CC0 art and audio.

Waves of rogue androids pour out of neon gates and run straight at you. Kills build
a combo multiplier that decays in seconds, so the score rewards pushing forward
instead of kiting. Dash through a swarm, keep the grid clear, survive.

## Run it

Open the project in Godot 4.7+ and press <kbd>F5</kbd>. It boots to the title
screen (`scenes/main_menu.tscn`).

## Controls

| Input | Action |
|---|---|
| `W` `A` `S` `D` | Strafe (movement is independent of aim) |
| Mouse | Aim |
| Left mouse (hold) | Fire |
| `Space` | Dash — fast, short, and invulnerable |
| `R` | Restart the run |
| `Esc` | Back to the menu |
| `M` | Mute |

## Tuning it without touching code

| File | Controls |
|---|---|
| `data/run_config.tres` | Health, speed, dash, fire rate, damage, combo window, wave ramp, screen-shake strength |
| `data/arena_neon.tres` | Plaza size, neon grid, skyline models, cover, gate count |
| `data/enemy_runner.tres`, `data/enemy_brute.tres` | Per-enemy health, speed, damage, score, size, ring colour |
| `data/sound_bank.tres` | Which sound files play for which event |

Want a harder game? Raise `enemies_per_wave` and `speed_ramp_per_wave`. Want a
bigger arena? One number in `arena_neon.tres`.

## Architecture

See **[docs/TECHNICAL.md](docs/TECHNICAL.md)** — module map, patterns with primary
sources, decision record, and the engine/asset gotchas that cost real debugging
time here.

Short version: actors are compositions of small nodes, behaviour lives in state
nodes, systems talk through a global signal bus, presentation is called through two
services (`Vfx`, `Audio`), content lives in `.tres` files, and `src/main.gd` is the
one file that knows the boot order.

## Credits

Art and audio by [Kenney](https://kenney.nl/assets) — City Kit (Industrial),
Blocky Characters, Car Kit, Blaster Kit, Sci-fi Sounds, Impact Sounds, Interface
Sounds. All **CC0 1.0** (public domain); per-pack licenses are kept in
`assets/kenney/licenses/`.
