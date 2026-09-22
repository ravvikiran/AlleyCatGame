# Midnight Prowl — Web Port Specification

The complete, authoritative description of the game to re-implement for the browser.
Where numbers are given, copy them **verbatim** — they are the game's tuning, not
suggestions. Original engine: Godot 4.6 + GDScript. Target: HTML5 Canvas/WebGL + TypeScript.

---

## 1. Concept & core loop

Single-player 2D arcade platformer. You play **Freddy**, a stray cat, prowling a night
city. Enter open windows to play one of five minigames, dodge hazards, and reach
**Felicia** in a bonus "Love Game" to earn a life and advance difficulty.

**Core loop:**
`Title → (first run: Registration → Tutorial) → Alleyway Hub → enter open window →
random Minigame → complete → back to Hub with Felicia's window active → Love Game →
+1 life & difficulty up → Hub …` until lives hit 0 → **Game Over**.

- Starting lives: **9**. Lose all → Game Over.
- Portrait-oriented on mobile; also playable on desktop. Original design canvas is
  **1920×1080**, `keep_height` scaling. Use a responsive canvas that letterboxes/scales.

---

## 2. Screens / states (state machine)

Recreate a `GameManager` state machine with these states, each mapped to a scene/screen:
`TITLE_SCREEN, PLAYER_REGISTRATION, TUTORIAL, LEADERBOARD, ALLEYWAY_HUB,
MINIGAME_CHEESE, MINIGAME_VASE, MINIGAME_DOGFOOD, MINIGAME_FISHBOWL, MINIGAME_BIRDCAGE,
LOVE_GAME, GAME_OVER`.

`changeState(state)` swaps the visible screen through a transition and runs
state-specific logic (e.g. on GAME_OVER: check high score, record stats, save, submit to
local leaderboard). On entering the hub after a minigame, Felicia's window becomes active.

Transition types per destination (mirror these): Game Over & Title → fade black;
Hub → circle-close (retro iris); Love Game → fade white; entering a minigame → slide-left.
Default duration ~0.35s.

---

## 3. The managers (global singletons) — recreate as TS modules + event bus

**Initialization order matters** (save/asset first; progression managers read from them).

| Manager | Responsibility |
|---|---|
| `SaveManager` | Read/write JSON save to localStorage/IndexedDB; deep-merge old saves with defaults. Loads first. |
| `AssetLoader` | Load real sprites/audio; return null when missing (→ procedural fallback); cache. |
| `VisualFactory` | Build a visual for any character/entity: use loaded sprite, else draw a procedural Canvas shape. **The game must always run with zero assets.** |
| `UITheme` | Design tokens (colors, type scale, spacing, motion durations), StyleBox/CSS helpers, button press-feedback + focus ring, `reduceMotion()`. |
| `GameManager` | Master state machine; owns lives; drives screen swaps; wires game-over. |
| `DifficultyManager` | 4 tiers; per-tier parameter tables (see §6). |
| `ScoreManager` | Points, high score, love-game multiplier, time bonus. |
| `AudioManager` | Music crossfade + pooled SFX (pool size **8**; dense moments cut oldest). |
| `LeaderboardManager` | Local leaderboard, player profile (name + optional email as id), share/export score. |
| `ScreenEffects` | Shake, white/color flash, freeze-frame (hitstop), slow-mo, damage vignette. Shake+flashes gated by reduce-motion / shake setting. |
| `ParticleEffects` | Dust, sparkles, death burst, floating score/combo text, achievement banners. |
| `HapticFeedback` | Vibration via the Web Vibration API where supported; no-op otherwise. |
| `ComboManager` | Consecutive-catch multiplier with milestones + time window. |
| `AchievementManager` | 25+ achievements; unlock tracking; banner notifications. |
| `DailyChallenge` | Date-seeded daily challenge + play-streak tracking. |
| `StatsTracker` | Per-session and all-time analytics; feeds achievements + daily. |
| `TransitionManager` | Fade / circle / slide screen transitions. |
| `AtmosphereManager` | Night color-grading per difficulty tier + ambient particles. |
| `PauseMenu` | Pause overlay; also hosts the Reduce Motion toggle; handles system back where applicable. |

Communication is via events (observer pattern). Changing an event's payload silently
breaks listeners — keep payloads stable, mirror the original signal names where practical.

---

## 4. Player character (Freddy)

Side-view platformer controller with an inline state machine (idle / run / jump / fall /
hurt / dead). Physics: gravity, run acceleration, jump with a short input buffer
(~0.05s press window in the source), coyote-time-style forgiveness is welcome.
Inputs: move (keyboard arrows/WASD + on-screen virtual joystick on touch), jump (Space /
on-screen button), action (E / on-screen button, room-specific). Freddy has an
`isInvulnerable` window after being hurt. On death → `GameManager.loseLife()`.

**Touch controls:** virtual joystick + Jump + Action buttons, semi-transparent, opacity
from settings. On desktop, keyboard replaces them.

---

## 5. The five minigames (shared base + specifics)

All rooms extend a **MinigameRoomBase** with: an objective count, a time limit used for a
**time bonus**, an optional **Magic Broom** hazard, and an optional **Running Dog** hazard.
On completing all objectives: award completion points + time bonus, record whether the
room was **flawless** (no damage taken), play a level-up juice effect, then return to the
hub via `completeMinigame()`.

**Magic Broom AI:** prioritizes sweeping up Freddy's paw-prints (Freddy leaves a print
every ~40px while moving on the floor, capped at 20 prints); when no prints remain it
chases Freddy at 70% speed. On hit, it shoves Freddy with an impulse (≈ (400, −200),
direction based on side). Base speed 180 × `broom_speed` tier multiplier.

**Running Dog:** patrols horizontally across the floor at 250 px/s, reversing at screen
edges; contact kills Freddy.

The five rooms (give each its own objective/mechanic; names map to states):
1. **Cheese Room** (`MINIGAME_CHEESE`) — catch mice by teleporting between holes (the
   action button teleports Freddy to a hole; catch when Freddy's hole matches a mouse's).
   Objective: catch 4 mice. This is the reference implementation for the full catch-chain.
2. **Vase Room** (`MINIGAME_VASE`) — knock/avoid vases (breakable hazards; glass-break SFX).
3. **Dogfood Room** (`MINIGAME_DOGFOOD`) — dog-food bowl objective with the Running Dog active.
4. **Fishbowl Room** (`MINIGAME_FISHBOWL`) — catch fish; **eels** appear as hazards, count
   scaling with `eel_per_fish` per tier; water splash SFX on entry.
5. **Birdcage Room** (`MINIGAME_BIRDCAGE`) — bird/cage objective; glass/cage break SFX.

**Catch chain (reference — cheese room), reproduce exactly:**
1. Input → move/teleport → `checkCatch()` matches Freddy to a mouse → catch.
2. `ComboManager.registerCatch(pos)` → combo++, multiplier, bonus points.
3. `ScoreManager.awardPoints(MOUSE_CATCH, bonus)` → emits `scoreChanged`.
4. `ScreenEffects.catchEffect()` + `ParticleEffects.spawnCatchSparkle/scorePop()` +
   `HapticFeedback.comboTap()`.
5. `StatsTracker.trackMouseCaught()` → cascades to `AchievementManager.checkStat()` and
   `DailyChallenge.reportMiceCaught()`.
6. HUD (subscribed to `scoreChanged` + combo events) animates the counter + combo meter.
7. On the final objective, `completeRoom()` awards completion + time bonus, records a
   (flawless?) room, plays level-up, and calls `GameManager.completeMinigame()`.

---

## 6. Difficulty — copy these tables verbatim

Four tiers, advanced by winning the Love Game. Ordinal 0→3.

| Tier | 0 = Kitten | 1 = House Cat | 2 = Tomcat | 3 = Alley Cat |
|---|---|---|---|---|

Per-tier parameter arrays (index by tier ordinal):

```
trash_cans:               [6,   5,   4,   3]
dog_speed:                [1.0, 1.3, 1.6, 2.0]
dog_freq:                 [1.0, 1.2, 1.5, 1.8]
eel_per_fish:             [1,   1,   2,   2]
spider_speed:             [1.0, 1.3, 1.6, 2.0]
cat_accuracy:             [0.5, 0.65, 0.8, 0.95]
mouse_speed:              [1.0, 1.2, 1.4, 1.7]
broom_speed:              [1.0, 1.1, 1.3, 1.5]
window_open_duration_min: [4.0, 3.5, 3.0, 2.5]
window_open_duration_max: [8.0, 7.0, 6.0, 5.0]
```

Tier names: `Kitten, House Cat, Tomcat, Alley Cat`. `advanceTier()` clamps at Alley Cat.

---

## 7. Scoring, combos, love game

- Score events: mouse/objective catch, minigame complete, time bonus (proportional to
  time remaining under the room's time limit). Track a running score and a persisted high
  score. The Love Game applies a score **multiplier**.
- **Combo:** consecutive catches within a time window increase a multiplier; milestones
  trigger extra juice (screen pulse, bigger score-pop). The HUD shows a combo counter, a
  draining timer bar, and the current multiplier. Combo color ramps gold → red with count.
- **Love Game:** the bonus reach-Felicia sequence. On win → `+1 life`, `advanceTier()`,
  return to hub. Fade-white transition and romantic music.

---

## 8. Progression systems (all persisted)

- **Achievements:** 25+, tracked from stats (mice caught, flawless rooms, combos, games
  played, etc.). Unlock shows a banner notification. Persist unlocked set + progress.
- **Daily challenge:** date-seeded (same challenge for everyone on a given date), with a
  reward bonus and completion state; feeds off stats. Show teaser on Title + progress on HUD.
- **Play streak:** consecutive days played; grants a small score bonus (`1.0 + (streak-1)*0.1`).
- **Stats:** per-session (mice caught, rooms cleared, love games won, best combo, time
  played, jumps, fastest room time, flawless rooms, difficulty reached) and all-time
  aggregates. Session ends on Game Over and drives the game-over stats screen.
- **Leaderboard:** local only. Player profile = name + optional email (used as id). Top-N
  by score with medals for top 3, current player row highlighted, share + export.

---

## 9. Game juice (must feel identical)

- **ScreenEffects:** `shake(intensity,duration)` with small/medium/heavy presets;
  `flashWhite`, `flashColor`; `damageVignette`; `freezeFrame` (brief time-stop / hitstop);
  `slowMotion(scale,duration)` ramping back to 1.0. Composite helpers: `catchEffect`
  (flash+freeze+small shake), `levelUpEffect` (gold flash + medium shake + slow-mo),
  `comboPulse(level)`, `deathFlash` (heavy shake + red flash + vignette + freeze).
  **Reduce-motion / shake-disabled suppresses shake, flashes, and vignette** but keeps
  freeze/slow-mo (gameplay-critical, not motion-sickness triggers).
- **ParticleEffects:** dust, catch sparkles, death burst, floating score/combo text,
  achievement banners, level-up burst.
- **HapticFeedback:** Web Vibration API patterns (light/medium/heavy/success/comboTap);
  no-op where unsupported. Gated by a haptic setting.
- **AtmosphereManager:** per-tier night palette (twilight → deep night) applied as a
  background gradient + ambient color overlay, tweened over ~2s on tier change, plus
  ambient particles.

---

## 10. Save schema (localStorage/IndexedDB JSON)

Deep-merge loaded data over defaults so old saves gain new keys. Defaults:

```json
{
  "save_version": 2,
  "high_score": 0,
  "highest_difficulty": 0,
  "total_games_played": 0,
  "settings": {
    "music_volume": 0.8,
    "sfx_volume": 1.0,
    "joystick_opacity": 0.6,
    "haptic_enabled": true,
    "screen_shake_enabled": true,
    "show_combo_effects": true,
    "show_particles": true,
    "reduce_motion": false
  },
  "achievements_unlocked": {},
  "achievement_progress": {},
  "daily": { "...": "date-seeded challenge + streak state" },
  "player_profile": { "name": "", "email": "", "id": "" },
  "leaderboard": []
}
```
`getSetting(key)` returns the saved value, else the default, else `false`. Leaderboard and
profile are plain JSON — not tamper-proof (fine for local single-player).

---

## 11. Design tokens (port to CSS variables + a TS theme module)

**Semantic colors** (RGB 0–1 in source; convert to hex/rgb for web):
- success `#4DE666`, danger `#FF4D4D`, warning `#FFB333`, accent (Freddy cyan) `#00FFFF`,
  gold `#FFD900`, info `#80CCFF`.
- text `#EBF0FF`, text-muted `#B3B8CC`, text-strong `#FFFFFF`.
- surface-0 (app bg) `#050514`, surface-1 (panel) `rgba(20,20,38,0.85)`,
  surface-2 (raised/track) `rgba(38,38,51,0.70)`, shadow `rgba(0,0,0,0.80)`.

All text tokens exceed WCAG AA (4.5:1) on surface-0 — lowest is danger at ~6.2:1.

**Type scale (px):** display 48, h1 32, h2 24, h3 20, body-lg 18, body 16, label 14, small 12.

**Spacing (4/8 rhythm):** xs 4, s 8, m 16, l 24, xl 32. Corner radii: s 4, m 8.

**Motion:** fast 150ms, base 200ms, slow 300ms; natural ease-out; all gated by
`reduceMotion()`. Buttons: scale to 0.94 on press (spring back), visible accent focus
ring (3px), auto accessible-name from label with emoji stripped, touch target ≥ 44px.

---

## 12. Accessibility (keep)
Full keyboard/gamepad navigation with a visible focus ring and a sensible initial focus
per screen; accessible names on controls; contrast ≥ 4.5:1 (palette already passes);
touch targets ≥ 44px; prefers-reduced-motion honored + in-game toggle.

---

## 13. Docs to generate for the web project
Regenerate all of these, rewritten for the web stack (base them on the originals):
- `README.md` — what it is, how to run/build/deploy, controls, feature list.
- `ARCHITECTURE.md` — layered architecture, the managers, event flow, an end-to-end
  example (the catch chain), conventions & gotchas.
- `TECH_STACK.md` — framework choice + rationale, build tooling, browser targets.
- `ASSETS.md` — asset folders, naming, the procedural-fallback rule, licensing.
- `CONTRIBUTING.md` — how to add a minigame, an achievement, or an asset.
- A **parity checklist** mapping each original feature → its web implementation.
