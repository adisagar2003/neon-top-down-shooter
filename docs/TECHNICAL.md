# Neon Overdrive — Technical Documentation

A fast twin-stick arena shooter in Godot 4.7, built as an architecture reference.
Every structural decision below is traced to a primary source you can read
yourself; the citation list at the end has verified URLs.

**Status:** playable and verified end-to-end (see [§12](#12-verification-log)).

---

## 1. What the game is

You hold a blaster in a neon plaza. Androids pour out of eight gates and run
straight at you. Kills raise a combo multiplier that decays in ~2.6 s, so score
rewards pushing into the swarm rather than kiting it. `Space` dashes with
invulnerability frames. Waves escalate in count, speed and heavy-enemy share until
you die.

| | |
|---|---|
| Engine | Godot 4.7.1 (Forward+, Jolt physics) |
| Language | GDScript, statically typed |
| Art / audio | Kenney CC0 — City Kit (Industrial), Blocky Characters, Car Kit, Blaster Kit, Sci-fi Sounds, Impact Sounds, Interface Sounds |
| Scale | 54×54 m plaza, 8 spawn gates, 2 enemy types, 6 particle effects, 9 sound cues |

**This is the second game in this repository.** The first was a courier game;
the player wanted action and cyberpunk instead. The gameplay, art and feel were
replaced wholesale — and the `core/`, autoload and data-driven layers survived
untouched. That migration is the strongest evidence that the architecture below
actually decouples things, so §6 keeps a note on what did and did not move.

---

## 2. The architecture in one paragraph

Actors are **compositions of small nodes** (a rig, a health component, a weapon, a
state machine), never subclasses of each other. Behaviour lives in **state nodes**,
one file per behaviour. Systems announce **facts** on a global signal bus and never
hold references to each other; **presentation** is requested imperatively through
two services, `Vfx` and `Audio`. Content lives in **`.tres` resource files**. One
file — `src/main.gd`, 25 lines — knows the boot order.

---

## 3. Directory map

```
res://
├── assets/kenney/            CC0 art + audio (models carry a Textures/ sibling)
│   ├── industrial/ characters/ cars/ blasters/ audio/ licenses/
├── data/                     ← all tunable content
│   ├── run_config.tres         health, speed, dash, weapon, combo, wave ramp, shake
│   ├── arena_neon.tres         plaza size, neon grid, skyline, cover, gates
│   ├── enemy_runner.tres        the fast one
│   ├── enemy_brute.tres         the slow heavy one
│   └── sound_bank.tres          event → sound files
├── scenes/
│   ├── main_menu.tscn         title screen (boot scene)
│   ├── arena.tscn             the game; composition root
│   ├── player.tscn  enemy.tscn  projectile.tscn  hud.tscn
└── src/
    ├── main.gd               boot order (read this first)
    ├── autoload/
    │   ├── event_bus.gd        signals ONLY — no state, no logic
    │   └── game_state.gd       phase, score, kills, combo, best, scene flow
    ├── config/run_config.gd    Resource: how the game feels
    ├── core/                 ← reusable, game-agnostic
    │   ├── state.gd  state_machine.gd
    │   ├── model_rig.gd        glTF model + animation wrapper
    │   ├── model_utils.gd      static AABB / scale helpers
    │   └── scene_pool.gd       fixed-size ring buffer
    ├── arena/
    │   ├── arena_layout.gd     Resource: what the arena is made of
    │   ├── arena_builder.gd    builds it, returns an ArenaPlan
    │   └── arena_plan.gd       RefCounted: build output
    ├── combat/
    │   ├── health.gd           damage sink (player AND enemies)
    │   ├── weapon.gd           fire rate + bolt pool
    │   └── projectile.gd       one pooled bolt
    ├── player/
    │   ├── player.gd           tuning + verbs, no decisions
    │   ├── camera_shake.gd     trauma-based shake
    │   └── states/             combat · dash · dead
    ├── enemy/
    │   ├── enemy.gd  enemy_type.gd  wave_director.gd
    │   └── states/             spawn · chase · die
    ├── vfx/vfx_director.gd     pooled particles + hit-stop  (autoload `Vfx`)
    ├── audio/
    │   ├── audio_director.gd   voice pool + ambience        (autoload `Audio`)
    │   └── sound_bank.gd       Resource: event → streams
    └── ui/  hud.gd  main_menu.gd
```

**Where does new code go?** If it would still make sense in a different game, it
belongs in `core/`. If it needs to know what a combo is, it does not.

---

## 4. Patterns used, and why each one

### 4.1 Composition over inheritance — `ModelRig`, `Health`, `Weapon`

`Player` and `Enemy` are unrelated classes that both own a `ModelRig` (Kenney
character + animations) and a `Health`. `Player` adds a `Weapon`; `Enemy` does not.
Nothing inherits from anything but the engine classes.

Had `Enemy extends Player` "to reuse the movement code", every android would ship
with a blaster, a dash, a combo multiplier and a camera.

> **Source:** Nystrom, *Game Programming Patterns*, ["Component"](https://gameprogrammingpatterns.com/component.html) — letting one entity span multiple domains without coupling the domains.
> **Engine-specific:** [Scene organization](https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html) and [Applying object-oriented principles in Godot](https://docs.godotengine.org/en/stable/tutorials/best_practices/what_are_godot_classes.html).

### 4.2 State pattern — one file per behaviour

Player: `Combat`, `Dash`, `Dead`. Enemy: `Spawn`, `Chase`, `Die`. Both drive the
same `StateMachine` class, whose states are its child nodes, so each state can carry
its own `@export` and be tuned in the inspector.

Two deliberate *non*-states, because a state that does not change behaviour is
bookkeeping:
- **Idle vs Move** are merged into `Combat`; in a twin-stick game they differ only
  by animation clip.
- **Enemy Attack** is a cooldown check inside `Chase`, not a state with its own
  entry and exit.

> **Source:** Nystrom, ["State"](https://gameprogrammingpatterns.com/state.html) — on replacing accumulated booleans in a character controller. Originally Gamma, Helm, Johnson & Vlissides, *Design Patterns* (1994).

### 4.3 Observer for facts — `EventBus`

One autoload that declares signals and nothing else. An enemy announces
`enemy_died`; `GameState` turns it into score, `Vfx` into a hit-stop, `Audio` into
an explosion, `WaveDirector` into "is the wave clear?". None of the four knows the
others exist.

`hud.gd` holds **zero** references to the player, the wave director or the arena.
Delete the HUD from `arena.tscn` and the game still runs.

> **Source:** Nystrom, ["Observer"](https://gameprogrammingpatterns.com/observer.html) — including the warning that observers obscure control flow, which is why the bus carries only cross-system facts and never parent↔child chatter ("call down, signal up", [Scene organization](https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html)).

**The rule that stops it rotting:** `event_bus.gd` may never gain a variable or a
function.

### 4.4 Services for presentation — `Vfx` and `Audio`

"Spawn sparks here" and "play the laser" are *imperative requests with no gameplay
meaning*, fired up to nine times a second. Routing them through the bus would make
every hit a broadcast. So they are direct calls on two autoloaded services, and the
split is explicit:

| | Channel |
|---|---|
| "an enemy died" | `EventBus` (a fact; four systems care) |
| "draw sparks at this point" | `Vfx.spark()` (an order; nobody else cares) |

Both services are pure sinks: nothing in them can affect gameplay, so any cue is
always safe to delete.

> **Source:** Nystrom, ["Service Locator"](https://gameprogrammingpatterns.com/service-locator.html) and ["Singleton"](https://gameprogrammingpatterns.com/singleton.html) — the latter largely an argument against reflexive singletons, which is why only genuinely global, genuinely single things get this treatment.
> **Engine-specific:** [Autoloads versus regular nodes](https://docs.godotengine.org/en/stable/tutorials/best_practices/autoloads_versus_regular_nodes.html). `WaveDirector` is deliberately **not** an autoload: it is meaningless without an arena, so it is a plain node handed its dependencies in `begin()`.

Note `Vfx` is a `Node3D` autoload. Autoloads live under `/root`, which shares the
root viewport's `World3D` with the current scene, so its particles render in the
game world and survive a scene change.

### 4.5 Object Pool — bolts and particle bursts

`ScenePool` is a **fixed-size ring buffer**, not an acquire/release pool.
Everything pooled here is fire-and-forget with a bounded lifetime, so handing out
the next slot and letting it wrap cannot leak or exhaust — there is no "give it
back" call for a caller to forget. Size the ring above peak concurrency (9 shots/s
× 1.4 s life ≈ 13 live bolts → a ring of 48) and wrap-around never steals a live
object.

Enemies are **not** pooled: they arrive a few per second, not per frame, so a pool
would add reset bugs for no measurable gain. Pooling is an optimisation, applied
where something spawns per frame and nowhere else.

> **Source:** Nystrom, ["Object Pool"](https://gameprogrammingpatterns.com/object-pool.html).

### 4.6 Type Object — `EnemyType`

Runner and Brute are the same class with different data: health, speed, damage,
attack interval, score, body height, ring colour. A third enemy is a new `.tres`.

The hitbox is derived from `body_height` rather than hand-tuned, so a 2.4 m Brute
is actually hittable in the head.

> **Sources:** Nystrom, ["Type Object"](https://gameprogrammingpatterns.com/type-object.html); Godot [Resources](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html) and [Data preferences](https://docs.godotengine.org/en/stable/tutorials/best_practices/data_preferences.html). Cross-engine precedent: Ryan Hipple, *Game Architecture with Scriptable Objects*, Unite Austin 2017 ([sample project](https://github.com/roboryantron/Unite2017)) — Unity's ScriptableObject fills the role Godot's Resource fills here.

### 4.7 Duck-typed interfaces

`Projectile` calls `body.take_hit(amount, at, direction)` if `body.has_method("take_hit")`,
otherwise it sparks and dies. That one convention means walls, crates, androids and
the player need nothing in common — no shared base class, no interface keyword
(GDScript has none), no type checks in the bullet.

> **Source:** Godot [Godot interfaces](https://docs.godotengine.org/en/stable/tutorials/best_practices/godot_interfaces.html).

### 4.8 Not-a-node for plain data — `ArenaPlan`

Spawn points, centre and extent come back from the builder as a `RefCounted`. No
children, no drawing, no processing, so a Node would be pure overhead.

> **Source:** Godot [When and how to avoid using nodes for everything](https://docs.godotengine.org/en/stable/tutorials/best_practices/node_alternatives.html).

### 4.9 Batched decoration — `MultiMeshInstance3D`

The neon floor grid is two draw calls instead of ~14 nodes, and widening the
pattern is one number.

> **Source:** Godot [Optimization using MultiMeshes](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html).

---

## 5. Game feel — the two systems that do the most work

Neither changes a single gameplay number; both change how hard the game hits.

**Trauma-based camera shake** (`camera_shake.gd`). Three details matter:
1. Trauma is **squared** before becoming offset, so a hit snaps and decays instead
   of wobbling linearly.
2. Motion is a smooth oscillation **plus** noise. Pure per-frame randomness reads
   as a broken camera.
3. It **rolls** the camera as well as translating it — on a top-down view roll is
   far more visible than translation, and it is what sells a heavy hit.

**Hit-stop** (`vfx_director.gd`). `Engine.time_scale` collapses to 0.06 for a few
real milliseconds: 45 ms on a kill, 100 ms when the player is hit, 300 ms on death.
Timing is measured against `Time.get_ticks_msec()` because `delta` is the thing
being distorted, and a longer stop is never shortened by a newer short one.

> **Sources:** Squirrel Eiserloh, *Math for Game Programmers: Juicing Your Cameras With Math*, GDC 2016 — [slides](http://www.mathforgameprogrammers.com/gdc2016/GDC2016_Eiserloh_Squirrel_JuicingYourCameras.pdf), [GDC Vault](https://gdcvault.com/play/1023146/Math-for-Game-Programmers-Juicing); Martin Jonasson & Petri Purho, *Juice it or lose it*, GDC Europe 2012 — [GDC Vault](https://www.gdcvault.com/play/1016487/Juice-It-or-Lose), [talk](https://www.youtube.com/watch?v=Fy0aCDmgnxg).

---

## 6. Runtime data flow

Boot (`src/main.gd`) — the only file that knows the order:

```
main._ready()
 ├─ 1. arena.build()          → ArenaPlan {spawn_points, center, extent}
 ├─ 2. instantiate player at plan.center
 ├─ 3. waves.begin(plan)      → first wave after a short breather
 └─ 4. GameState.start_run()  → clock/score last, so world build is not charged
```

One kill. No arrow crosses a system boundary except through `EventBus` or a
presentation service:

```
LMB held → PlayerCombatState → player.fire() → Weapon.try_fire()
      ├─ pool.next().launch(...)        (ring buffer, no allocation)
      ├─ Vfx.muzzle_flash()             ┐ presentation, called directly
      ├─ Audio.shot()                   ┘
      └─ EventBus.camera_shake_requested(0.07)

bolt hits an android → Projectile._on_body_entered
      └─ body.take_hit() → Vfx.spark() + Audio.hit() + Health.apply_damage()
                                             │
                                       (health reaches 0)
                                             ▼
                                        Health.died
                                             ▼
                                     Enemy._on_died()
      ├─ EventBus.enemy_died(position, score_value) ──┬──────────┬───────────┐
      │                                              ▼          ▼           ▼
      │                                        GameState    Vfx         Audio
      │                                     score += v ×    hit-stop    explosion
      │                                     combo; combo++   45 ms
      │                                              │
      │                                              └─ score_changed / combo_changed → Hud
      ├─ EventBus.camera_shake_requested(0.34)
      ├─ Vfx.enemy_death()  (particle burst)
      └─ StateMachine → Die  (collider off, corpse lingers 0.55 s, queue_free)

                        …and WaveDirector, also listening to enemy_died,
                        counts down and starts the next wave when empty.
```

Death closes every loop through the same bus: `player_died` → hit-stop 300 ms,
shake 1.0, `Dead` state, `GameState.end_run()` → `run_ended` → HUD summary, audio
cut + ambience fade, wave director shuts down.

**What the rewrite moved.** `core/`, `EventBus`, `GameState`, `RunConfig`,
`ModelUtils`, `ModelRig` and the data-driven build pattern carried over unchanged
from the previous game. What was deleted was exactly the gameplay: delivery,
interaction, pedestrians, traffic. Nothing in `core/` needed to know a courier had
become a gunfighter.

---

## 7. Architecture decision record

| # | Decision | Why | Would revisit when |
|---|---|---|---|
| 1 | Behaviour in state nodes | Dash/dead/combat combinations become boolean soup otherwise ([State](https://gameprogrammingpatterns.com/state.html)) | Never for actors; a 2-state widget can use a bool |
| 2 | Facts on `EventBus`, orders as service calls | A broadcast per bullet is noise; a broadcast per death is architecture ([Observer](https://gameprogrammingpatterns.com/observer.html)) | If signal chains get hard to trace, add an explicit [Event Queue](https://gameprogrammingpatterns.com/event-queue.html) |
| 3 | `GameState`/`Vfx`/`Audio` autoloaded; `WaveDirector` not | The first three are globally single; the wave loop needs an arena ([Autoloads vs nodes](https://docs.godotengine.org/en/stable/tutorials/best_practices/autoloads_versus_regular_nodes.html)) | If waves must survive a scene change |
| 4 | Scene flow in `GameState` | "Which screen am I on" is one global fact; keeps scene paths out of every script | If flow grows past menu/arena — then a dedicated router |
| 5 | Arena generated from a `.tres` | Hand-placing a plaza makes `arena.tscn` unreadable; a fixed seed keeps playtests identical | If a designer needs one landmark placed exactly — hand-place that, generate the rest |
| 6 | Open plaza, no navmesh | Straight-line chase is correct *because* the arena has no corridors — the level design deletes a subsystem | Any level with walls between spawn and player |
| 7 | Enemies melee, only the player shoots | Swarm pressure comes from numbers, not crossfire; keeps TTK readable | Adding a ranged type — `Weapon` already works on any actor |
| 8 | Ring-buffer pool for bolts/particles, none for enemies | Bounded-lifetime objects cannot leak from a ring; enemies do not spawn per frame ([Object Pool](https://gameprogrammingpatterns.com/object-pool.html)) | If enemy spawn rate becomes per-frame |
| 9 | Model scale from measured AABB | Kenney packs disagree by ~7× (character 9 units, building 1.3) | Never — this removed a class of bug |
| 10 | Camera rigid child, fixed yaw, top-down | Fixed yaw means input maps straight to world XZ with no basis math; open plaza means no occlusion | Adding rotation forces camera-basis input and a `SpringArm3D` |
| 11 | Mouse aim via ray→ground plane | Exact, frame-independent, no deadzone tuning | Gamepad support — then a right-stick path alongside it |
| 12 | 2D audio mix, no positional 3D | The listener sits ~29 m above the fight; 3D attenuation would silence everything at default unit sizes | If the camera comes down to head height, or an `AudioListener3D` is parented to the player |
| 13 | Statically typed GDScript | Typos become parse errors instead of 3am `null` crashes | Never |

---

## 8. Engine and asset gotchas that cost real time here

Undocumented on the asset pages, and each one produced a visible bug.

**Kenney assets**
1. **The `.glb` files are not self-contained.** They reference textures by relative
   URI (`Textures/colormap.png`). Extract `Models/GLB format/Textures/` into a
   `Textures/` folder beside the models, or you get a pure-white game and a stream
   of `Can't open file from path` errors.
2. **Import order matters and a re-scan is not enough.** If the `.glb` imports
   before the `.png` exists, Godot caches a material with a null `albedo_texture`
   and touching the file will not fix it. Delete the cached
   `.godot/imported/<name>.glb-*.scn` and re-import. Verify with
   `mesh.surface_get_material(0).albedo_texture != null`.
3. **Kenney models face `+Z`; Godot's forward is `−Z`.** So the usual
   `atan2(-x, -z)` makes every character and vehicle travel backwards. Use
   `atan2(x, z)`. Verified from geometry, not guesswork: in `sedan.glb` the
   `wheel-front-*` nodes sit at `z = +0.66`.
4. **Scales disagree between packs.** Character ≈ 9 units tall, industrial building
   ≈ 1.3, sedan ≈ 2.55 long. Never hand-tune a scale — measure the AABB
   (`ModelUtils`) or the next model you swap in will be wrong.

**Godot / Jolt**
5. **Jolt rejects non-uniform scale on a physics body.** The enemy spawn animation
   originally scaled the `CharacterBody3D` from `(1, 0.1, 1)` to full size and
   logged an error *every frame*. Scale the visual (`Rig`), never the body.
6. **`look_at` warns when the target direction is colinear with the up vector** —
   which is exactly the case for straight-up particle bursts. Guard with a dot
   product before calling it.
7. **`project.godot`'s `[autoload]` section can be silently emptied on disk** while
   the editor still reports the autoloads as registered. The game process then boots
   with no singletons and every script referencing them fails to compile
   (`Identifier not found: EventBus`). If that error appears with no code change
   behind it, check the file on disk before debugging the scripts; re-adding the
   autoloads rewrites the section.
8. **The editor keeps tabs open for scene files deleted underneath it.** Creating a
   new scene at a deleted path can then merge with the stale in-memory copy and
   silently resurrect its old child nodes. Verify a freshly created scene's tree
   before building into it.

Bonus: Blocky Characters ship 27 animation clips (`idle`, `walk`, `sprint`,
`holding-both-shoot`, `emote-no`, `die`, …) and glTF clips import **non-looping** —
`ModelRig` fixes the loop flags for the clips actually held.

---

## 9. How to extend it

**A third enemy** — new `.tres` from `EnemyType`, assign it to `WaveDirector`. No
code. The hitbox, ring colour and speed ramp all follow the data.

**A second weapon** — new scene with `weapon.gd` (or a subclass) under `Player/Aim`.
`try_fire(direction)` is the whole contract.

**A destructible crate** — add a `Health` child and a `take_hit()` method. Bullets
already respect it; no bullet code changes.

**A new particle effect** — one factory method in `vfx_director.gd` plus a pool
line. No scene file.

**A boss wave** — `WaveDirector._start_wave()` is the only place that decides
composition.

**A new arena** — duplicate `arena_neon.tres`, change numbers and model lists.

---

## 10. Performance notes

60 FPS vsync-locked in the editor's running game; the previous, larger city ran at
582 FPS uncapped, so there is substantial headroom.

Deliberate choices: neon grid batched into two `MultiMesh` instances; bolts and all
six particle effects pre-allocated in ring buffers (zero allocation during a
firefight); building and prop colliders are single `BoxShape3D`s sized from the
measured AABB, not trimesh; dead enemies drop their collision layers immediately;
shadow distance capped at 90 m; volumetric fog density kept low (0.007).

---

## 11. Known gaps

Absent by choice or scope, not oversight:

- **No pause menu.** `Esc` exits to the title screen mid-run.
- **Best score is session-only.** It lives in an autoload, not a save file.
- **Enemies do not avoid each other or cover.** They stack on the player and slide
  along geometry. In an open plaza that reads as a swarm; in a corridor it would
  not.
- **No enemy ranged attacks, no pickups, no upgrades.** The loop is
  wave → combo → die.
- **No automated tests.** Verification was done by driving the live game through
  the MCP bridge (§12). The seams are testable — `StateMachine` takes an injected
  host, `ArenaBuilder` returns data, `Health` is a leaf — but no harness exists.
- **Camera has no smoothing or lookahead** beyond shake; it is rigidly parented.
- **Menu is 2D over a flat background.** No arena visible behind it.

---

## 12. Verification log

Exercised on the running game via the MCP bridge, not assumed:

| Check | Result |
|---|---|
| Boot | Menu → START → arena, no script or runtime errors |
| Arena build | 8 gates, 27 m extent, floor/skyline/cover/gates/steam present |
| Waves | Wave 1 spawns 6, spawn grace blocks damage during materialise |
| Shooting | `try_fire` returns true, bolt goes live, pool wraps without leaking |
| Kill chain | 3 hits → 2 kills (third was mid-spawn, correctly immune); score 30 = 10×1 + 10×2, combo 3 |
| Hit-stop | `Engine.time_scale` 1 → 0.06 on kill → back to 1 |
| Shake | Trauma 0.95, camera offset 0.18 m, roll 1.24° mid-oscillation |
| Death | Shake 1.0, hit-stop 300 ms, `Dead` state, summary panel with best score |
| Audio on death | Ambience stopped, **0** voices playing, late gameplay cues suppressed |
| Vignette on death | Fades to 0 instead of leaving a full-screen red wash |
| Restart (`R`) | Fresh run, score 0, one job of enemies, exactly one player node |
| Menu round trip | `Esc` → menu, best score persists and displays, ambience resumes |
| Idle survival | ~12 s standing still, first damage at t≈7.7 s (enemies crossing the plaza) |

---

## 13. Sources

Every URL was fetched or search-verified while writing this document.

**Patterns**
- Robert Nystrom, *Game Programming Patterns* — free full text at
  <https://gameprogrammingpatterns.com> ([contents](https://gameprogrammingpatterns.com/contents.html)).
  Cited: [State](https://gameprogrammingpatterns.com/state.html) ·
  [Observer](https://gameprogrammingpatterns.com/observer.html) ·
  [Component](https://gameprogrammingpatterns.com/component.html) ·
  [Service Locator](https://gameprogrammingpatterns.com/service-locator.html) ·
  [Singleton](https://gameprogrammingpatterns.com/singleton.html) ·
  [Object Pool](https://gameprogrammingpatterns.com/object-pool.html) ·
  [Type Object](https://gameprogrammingpatterns.com/type-object.html) ·
  [Update Method](https://gameprogrammingpatterns.com/update-method.html) ·
  [Game Loop](https://gameprogrammingpatterns.com/game-loop.html) ·
  [Event Queue](https://gameprogrammingpatterns.com/event-queue.html)
- Gamma, Helm, Johnson & Vlissides, *Design Patterns*, Addison-Wesley, 1994 — the
  original State and Observer.

**Godot documentation — Best Practices**
<https://docs.godotengine.org/en/stable/tutorials/best_practices/index.html>
- [Applying object-oriented principles in Godot](https://docs.godotengine.org/en/stable/tutorials/best_practices/what_are_godot_classes.html)
- [Scene organization](https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html)
- [When to use scenes versus scripts](https://docs.godotengine.org/en/stable/tutorials/best_practices/scenes_versus_scripts.html)
- [Autoloads versus regular nodes](https://docs.godotengine.org/en/stable/tutorials/best_practices/autoloads_versus_regular_nodes.html)
- [When and how to avoid using nodes for everything](https://docs.godotengine.org/en/stable/tutorials/best_practices/node_alternatives.html)
- [Godot interfaces](https://docs.godotengine.org/en/stable/tutorials/best_practices/godot_interfaces.html)
- [Godot notifications](https://docs.godotengine.org/en/stable/tutorials/best_practices/godot_notifications.html)
- [Data preferences](https://docs.godotengine.org/en/stable/tutorials/best_practices/data_preferences.html)
- [Project organization](https://docs.godotengine.org/en/stable/tutorials/best_practices/project_organization.html)

**Godot documentation — other**
- [Resources](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html)
- [Optimization using MultiMeshes](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html)

**Game feel**
- Squirrel Eiserloh, *Math for Game Programmers: Juicing Your Cameras With Math*,
  GDC 2016 — [slides (PDF)](http://www.mathforgameprogrammers.com/gdc2016/GDC2016_Eiserloh_Squirrel_JuicingYourCameras.pdf) ·
  [GDC Vault](https://gdcvault.com/play/1023146/Math-for-Game-Programmers-Juicing)
- Martin Jonasson & Petri Purho, *Juice it or lose it*, GDC Europe 2012 —
  [GDC Vault](https://www.gdcvault.com/play/1016487/Juice-It-or-Lose) ·
  [video](https://www.youtube.com/watch?v=Fy0aCDmgnxg)

**Data-driven design, cross-engine**
- Ryan Hipple, *Game Architecture with Scriptable Objects*, Unite Austin 2017 —
  [sample project](https://github.com/roboryantron/Unite2017)

**Art and audio**
- Kenney, CC0 packs: <https://kenney.nl/assets>
