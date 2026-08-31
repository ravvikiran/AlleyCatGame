# Tech Stack — Midnight Prowl

Every technology used in this project, why it was chosen, and its tradeoffs. For how the
pieces fit together, see `ARCHITECTURE.md`.

---

## At a glance

| Technology | Version | Used for |
|------------|---------|----------|
| Godot Engine | 4.6 (Mobile renderer) | Game engine: rendering, physics, audio, input, Android export |
| GDScript | Godot 4.x dialect | All game logic |
| CharacterBody2D (custom physics) | Godot built-in | Player + enemy movement |
| FileAccess + JSON | Godot built-in | Local save + leaderboard persistence |
| AudioStreamPlayer + Audio buses | Godot built-in | Music crossfade + pooled SFX |
| CanvasItem 2D renderer | Godot built-in | Sprite + procedural `_draw()` rendering |
| Input Map + touch events | Godot built-in | Keyboard (dev) + touch (mobile) input |

There are **no external package dependencies** — everything ships with Godot. Art/audio
are CC0 asset packs (Kenney) plus a free cat sprite pack, classified into `assets/`
(see `docs/ASSET_CLASSIFICATION.md`).

---

## Detailed rationale

### Godot Engine 4.6
**What:** The engine that renders the game, runs 2D physics, mixes audio, handles input,
and exports the Android APK. Uses the **Mobile** rendering method for performance on
phones.
**Why over alternatives:** Free and MIT-licensed (no per-install royalty like Unity), a
tiny APK footprint, first-class 2D support, and native one-click Android export. Its
scene-tree model maps naturally onto game states, which this project leans on heavily.
**Tradeoffs:** Smaller asset store and community than Unity/Unreal; fewer third-party
plugins; GDScript is less universally known than C#.

### GDScript
**What:** The Python-like scripting language for all game logic; used with static typing
throughout this codebase.
**Why:** Tightest integration with Godot's node/signal system, no compile step so
iteration is instant, and performance is more than enough for a 2D arcade game.
**Tradeoffs:** Slower than C++/C# for heavy computation (irrelevant here); weaker
refactoring tooling than mainstream languages.

### Custom CharacterBody2D physics
**What:** Freddy and enemies move via hand-written velocity/gravity/state code rather than
a rigidbody simulation.
**Why:** A crisp, responsive platformer "feel" needs deterministic, tunable movement.
Constants like jump velocity, run boost, and swim drag are hand-tuned in `freddy.gd`.
**Tradeoffs:** More code to own; collision responses are implemented manually instead of
being simulated.

### FileAccess + JSON persistence
**What:** `SaveManager` writes a human-readable `midnight_prowl_save.json` (plus a
leaderboard + player-profile JSON) to `user://`.
**Why:** Cross-platform, no Android-specific storage API, and trivial to inspect/debug.
Backward compatibility is handled by deep-merging loaded data over `DEFAULT_DATA`.
**Tradeoffs:** No built-in schema/migration system (done manually); unencrypted and
editable, so not tamper-proof.

### AudioStreamPlayer + Audio buses
**What:** `AudioManager` crossfades music between two players and cycles a pool of 8 SFX
players; routes through `Music` and `SFX` buses.
**Why:** Built into the engine; bus routing gives independent volume control for free;
pooling allows overlapping sound effects.
**Tradeoffs:** Fixed pool size (8) can clip the oldest sound during dense effect bursts;
raise `SFX_POOL_SIZE` if needed. Background music tracks are not yet bundled — drop
`.ogg` files into `assets/audio/music/{key}.ogg` and they load automatically.

### CanvasItem 2D renderer
**What:** Draws all sprites and the procedural fallback shapes (via `_draw()`).
**Why:** Hardware-accelerated 2D with viewport scaling that adapts to many screen sizes;
`default_texture_filter=0` (nearest) keeps pixel art crisp.
**Tradeoffs:** 2D only — exactly what this game needs.

### Input Map + touch events
**What:** `project.godot` defines actions (move, jump, action) mapped to keyboard keys;
`TouchController` translates on-screen touch regions into the same signals.
**Why:** One abstraction serves both desktop testing (keyboard) and shipping (touch).
**Tradeoffs:** Touch regions are computed manually and recalculated on viewport resize.

---

## Asset pipeline

- Raw packs live in `assetszip/` (Kenney CC0 packs + a free cat sprite pack).
- They are sliced/renamed into `assets/` following the `AssetLoader` naming convention.
- Each imported file has a generated `.import` with lossless, no-mipmap, nearest-filter
  settings for crisp pixel art. Full mapping: `docs/ASSET_CLASSIFICATION.md`.
- Any missing asset falls back to a procedural `_draw()` shape via `VisualFactory`, so
  the game runs regardless.

---

## Build & run

1. Install **Godot 4.6**.
2. Import `project.godot` in the Godot project manager.
3. Press **F5** to run on desktop (keyboard: arrows/WASD move, Space jump, E action).
4. For Android: install the Android export template + SDK, configure a debug keystore,
   then **Project → Export → Android**. Orientation and stretch are preconfigured.

Save file (delete to reset progress):
`user://midnight_prowl_save.json`
→ on Windows: `%APPDATA%\Godot\app_userdata\Midnight Prowl\`

---

## Testing

Script-based flow tests in `tests/` (`test_runner.gd`, `test_game_flow.gd`) assert the
state loop, score events, and the Felicia window lifecycle. There is no CI; run them from
within Godot. Consider these the executable spec for intended transitions.
