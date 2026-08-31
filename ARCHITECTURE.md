# Architecture — Midnight Prowl

A guide to how this game is put together, written so a new developer can get
productive in a day. For the technology rationale, see `TECH_STACK.md`.

---

## 1. What this is

*Midnight Prowl* is a single-player Android arcade platformer built in **Godot 4.6**
with **GDScript**. You play Freddy the cat: prowl an alley hub, enter open windows to
play five minigames, dodge hazards, and reach Felicia in the bonus Love Game to earn a
life and advance difficulty. It layers modern retention mechanics on top of the classic
loop: combos, achievements, daily challenges, streaks, stats, and heavy "game juice"
(screen shake, particles, haptics, transitions).

It is a **single-process, event-driven, layered monolith**. No server, no database —
everything runs in the app and persists to a local JSON file.

---

## 2. Layered architecture

```mermaid
graph TB
    subgraph Platform
        Touch[Touch Input]
        Storage[user:// JSON files]
        AudioHW[Audio Hardware]
    end

    subgraph Engine["Godot Engine 4.6"]
        Renderer[CanvasItem 2D Renderer]
        PhysicsSrv[Physics Server 2D]
        AudioSrv[Audio Server + Buses]
        InputMap[Input Map]
        SceneTree[Scene Tree]
    end

    subgraph Coordinators["Autoloads (global singletons)"]
        GM[GameManager]
        SM[SaveManager]
        Score[ScoreManager]
        Diff[DifficultyManager]
        Audio[AudioManager]
        LB[LeaderboardManager]
        Combo[ComboManager]
        Ach[AchievementManager]
        Daily[DailyChallenge]
        Stats[StatsTracker]
        FX[ScreenEffects]
        PFX[ParticleEffects]
        Haptic[HapticFeedback]
        Trans[TransitionManager]
        Atmo[AtmosphereManager]
        VF[VisualFactory]
        AL[AssetLoader]
    end

    subgraph Gameplay["Scenes"]
        Title[Title / Registration / Tutorial / Leaderboard]
        Hub[Alleyway Hub]
        Rooms[5 Minigame Rooms : MinigameRoomBase]
        Love[Love Game]
        Over[Game Over]
    end

    subgraph Entity
        Freddy[Freddy player]
        Enemies[Dog / Spider / Eel / Bird / Cat / Broom]
        TC[TouchController + Joystick + Buttons]
    end

    Touch --> InputMap --> TC
    TC --> Freddy
    Storage --> SM
    AudioHW --> AudioSrv --> Audio

    SceneTree --> GM
    PhysicsSrv --> Freddy
    PhysicsSrv --> Enemies
    Renderer --> Gameplay

    GM --> Trans --> Gameplay
    GM --> Score
    GM --> SM
    Diff --> Atmo
    Diff --> Enemies
    VF --> AL
    Freddy --> VF
    Enemies --> VF
    Rooms --> Combo --> Score
    Rooms --> Stats --> Ach
    Stats --> Daily
    Score --> SM
    Ach --> SM
    Daily --> SM
    GM --> LB --> Storage
```

**Layers:**

| Layer | Responsibility | Where |
|-------|----------------|-------|
| Platform | Android lifecycle, touch, file system, audio HW | Godot-managed |
| Engine | Rendering, 2D physics, audio buses, input map, scene tree | Godot 4.6 |
| Coordinators (Autoloads) | Global state, score, difficulty, saving, audio, juice, progression | `scripts/autoloads/` |
| Gameplay (Scenes) | Hub, 5 rooms, love game, menus | `scenes/`, `scripts/scenes/`, `scripts/rooms/`, `scripts/alleyway/` |
| Entity | Player + enemy AI + touch UI | `scripts/player/`, `scripts/entities/`, `scripts/ui/` |

Components communicate primarily through **Godot signals** (observer pattern), which
keeps layers decoupled: coordinators never touch pixels, entities never touch the save
file.

---

## 3. The autoloads (the backbone)

Registered in `project.godot` under `[autoload]`. **Order matters** — earlier ones are
initialized first and later ones read from them.

| Autoload | Role |
|----------|------|
| `SaveManager` | Read/write JSON save; deep-merge old saves with defaults. Loads first. |
| `AssetLoader` | Load real sprites/audio from `assets/`; return null (→ placeholder) if missing; cache. |
| `VisualFactory` | Build a visual node (AnimatedSprite2D / Sprite2D / procedural `_draw()` shape) for any character or entity. |
| `GameManager` | Master state machine; owns lives; drives scene swaps; wires game-over. |
| `DifficultyManager` | 4 tiers; per-tier parameter tables for enemy speed/counts/timings. |
| `ScoreManager` | Points, high score, love-game multiplier. |
| `AudioManager` | Music crossfade + pooled SFX. |
| `LeaderboardManager` | Local leaderboard, player profile, share-score. |
| `ScreenEffects` | Shake, flash, freeze-frame, slow-mo, damage vignette. |
| `ParticleEffects` | Dust, sparkles, death burst, floating score/combo text, achievement banners. |
| `HapticFeedback` | Mobile vibration patterns (no-op off mobile). |
| `ComboManager` | Consecutive-catch multiplier with milestones + time window. |
| `AchievementManager` | 25+ achievements; unlock tracking; banner notifications. |
| `DailyChallenge` | Date-seeded daily challenge + play-streak tracking. |
| `StatsTracker` | Per-session and all-time analytics; feeds achievements + daily. |
| `TransitionManager` | Fade / circle / slide scene transitions. |
| `AtmosphereManager` | Night color-grading per difficulty tier + ambient particles. |
| `PauseMenu` | Pause overlay + Android back-button handling. |

Process modes: managers run `PROCESS_MODE_ALWAYS` so juice/transitions work during
pause and freeze-frame; gameplay nodes are `PROCESS_MODE_PAUSABLE`.

---

## 4. The game-state machine

`GameManager.GameState` enumerates every screen: `TITLE_SCREEN`, `PLAYER_REGISTRATION`,
`TUTORIAL`, `LEADERBOARD`, `ALLEYWAY_HUB`, the five `MINIGAME_*`, `LOVE_GAME`,
`GAME_OVER`. `SCENE_MAP` maps each state to a `.tscn`. Calling
`GameManager.change_state(state)` swaps the visible scene (through `TransitionManager`
for a nice wipe) and runs state-specific logic (e.g. on `GAME_OVER` it checks the high
score, records stats, saves, and submits to the leaderboard).

**Core loop:**
`Title → (register/tutorial first time) → Alleyway Hub → enter window → random Minigame
→ complete → back to Hub with Felicia's window active → Love Game → +1 life, difficulty
up → Hub …` until lives hit 0 → `Game Over`.

---

## 5. End-to-end example: catching a mouse

1. `TouchController` detects a joystick drag → emits `move_input`.
2. `MinigameRoomBase._setup_player` had connected that to Freddy's `input_direction`;
   tapping Action calls `cheese_room.gd._on_action_pressed()` → teleport to a hole.
3. `_check_catch()` matches Freddy's hole to a mouse's → catch.
4. `ComboManager.register_catch(pos)` → combo++, multiplier, bonus points.
5. `ScoreManager.award_points(MOUSE_CATCH, bonus)` → emits `score_changed`.
6. `ScreenEffects.catch_effect()` + `ParticleEffects.spawn_catch_sparkle/score_pop()` +
   `HapticFeedback.combo_tap()` fire the juice.
7. `StatsTracker.track_mouse_caught()` → cascades to `AchievementManager.check_stat()`
   and `DailyChallenge.report_mice_caught()`.
8. `HUD` (subscribed to `score_changed` and combo signals) animates the counter + meter.
9. On the 4th mouse, `_complete_room()` awards completion + time bonus, records a
   (flawless?) room, plays a level-up effect, and calls `GameManager.complete_minigame()`.
10. `GameManager` activates Felicia's window and `change_state(ALLEYWAY_HUB)` (circle wipe).

---

## 6. Key conventions & gotchas

- **Autoload order is load-bearing.** New autoloads that read Save/Asset data must be
  registered after them; prefer `call_deferred` for cross-autoload reads in `_ready`.
- **Freddy uses an *inline* state machine** in `freddy.gd`. `state.gd` / `state_machine.gd`
  are legacy placeholders — don't add logic there.
- **Missing art is fine.** `AssetLoader` returns null → `VisualFactory` draws a procedural
  shape. The game always runs.
- **Saves evolve by merge.** Add keys to `SaveManager.DEFAULT_DATA`; never assume a loaded
  save has a given key. `_merge_dict` fills gaps.
- **`Engine.time_scale`** powers slow-mo/freeze — set and restored by `ScreenEffects`.
- **Signals are the contract.** Changing a signal's arguments silently breaks listeners
  (e.g. `HUD`). Renaming an autoload breaks every global reference.
- **Hardcoded node paths** like `$UILayer/TouchController` — renaming scene nodes breaks
  the scripts that fetch them.
- **`DifficultyManager.PARAMS`** arrays are length-4 (one per tier). Keep them length-4.

---

## 7. Security & maintenance notes

- Save + leaderboard are **plain, unencrypted JSON** in `user://` — editable, so scores
  are not tamper-proof. Acceptable for local single-player; needs server validation for
  competitive online play.
- Leaderboard stores a **name + optional email** locally as the player id
  (`player_profile.json`). No network transmission today; treat as PII if you add sync.
- SFX pool is fixed at 8 (`AudioManager.SFX_POOL_SIZE`); dense moments cut the oldest.
- Tests are **manual script-runners** (`tests/`), no CI. Signal-wiring regressions aren't
  auto-caught.

---

## 8. Suggested reading order

1. `project.godot` — autoloads + input map (the skeleton)
2. `scripts/autoloads/game_manager.gd` — state machine + scene swaps
3. `scripts/autoloads/save_manager.gd` + `score_manager.gd` — persistence
4. `scripts/ui/touch_controller.gd` — input → signals
5. `scripts/player/freddy.gd` — movement state machine + physics
6. `scripts/rooms/minigame_room_base.gd` — shared room lifecycle
7. `scripts/rooms/cheese_room.gd` — a concrete minigame + the full catch chain
8. `scripts/alleyway/alleyway_hub.gd` + `window_manager.gd` — hub routing
9. The juice/progression autoloads (combo, achievement, daily, stats, screen/particle FX)
10. `tests/test_game_flow.gd` — intended transitions as assertions
