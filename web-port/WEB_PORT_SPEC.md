# Midnight Prowl — Web Edition Specification

The authoritative description of the web game. Numbers marked **[src]** are copied from the
Godot source (`scripts/...`) and must not be changed without a playtest reason. Items marked
**[web]** are deliberate changes for the web build, with the reason given.

Stack: **TypeScript (strict) + Phaser 3 + Vite**, HTML/CSS for menus and HUD. No backend.
Target: every modern browser on phone, tablet, laptop and desktop.

---

## 0. Critical finding: the original levels cannot be completed

The Godot rules are complete, but its level geometry blocks progress (verified by reading every
scene and by a headless probe):

| Place | Problem in the Godot scenes |
|---|---|
| Alley hub | Windows sit 570+ px above the street; max jump is **138 px**; nothing to climb. The `trash_cans` difficulty value is used by no scene. |
| Kennel (dogfood), Aquarium (fishbowl), Love Game | **No floor at all**; Freddy falls forever. |
| Library (vase) | Plants are on a bookcase with **no collision**, ~490 px up. |
| Aviary (birdcage) | The bird flies 190–310 px from the top; unreachable from the floor. |
| Cheese maze | Only the bottom row of holes is reachable; after a teleport Freddy falls straight out. |

**[web]** The web build keeps every rule and number but uses the level layouts in §6, designed so
every goal is reachable with the original jump physics. Max reach: standing jump **103 px**,
running jump **138 px** (v²/2g with g = 980).

---

## 1. World, screen and loop

- Design space **1920 × 1080**, landscape. Canvas scales to fit with letterboxing (Phaser `FIT`,
  centred). Bars use the background colour `#050514`.
- Fixed simulation step **1/60 s** (accumulator), independent of render rate. Max 5 steps/frame.
- Gameplay logic is plain TypeScript with no Phaser imports (`src/sim/`), so it is unit-testable in
  Node. Phaser scenes only render sim state and forward input.
- Core loop **[src]**: Title → (first visit: Registration → Tutorial) → Hub → enter an open
  window → random minigame → complete → Hub with Felicia's window open → Love Game → +1 life and
  difficulty up → Hub … until lives = 0 → Game Over → Title.
- Lives: start **9** **[src]**. A life is lost only by `die()`. Damage (`hurt`) never costs a life.
- On losing a life with lives left: back to the Hub. On lives = 0: Game Over.
- The Hub never loses a life directly in the original (dog and thrown objects only hurt) **[src]**.

## 2. Freddy (player)

All **[src]** (`scripts/player/freddy.gd`):

| Constant | Value |
|---|---|
| Hitbox | 40 × 60, origin at centre |
| Gravity | 980 px/s², max fall 600 px/s |
| Walk / run speed | 200 / 350 px/s; becomes RUN after 0.3 s of continuous movement |
| Standing jump | vy = −450 |
| Running jump | vy = −520 and vx = dir × 350 × 1.4 (= 490) |
| Air control | vx moves toward dir × 200 at 200 px/s² rising, 150 px/s² falling |
| Swim | max 250 px/s, acceleration 400 px/s², drag × 0.92 per 1/60 s step with no input |
| Hurt | 0.5 s knockback vx = ∓200 (away from facing), vy = −300; then 1.5 s invulnerable, blinking 0.1 s on/off |
| Death | vy = −200, 1.0 s, then lose a life |
| Action | `startAction(d)`: frozen in place for d seconds |
| Landing | fall speed > 400: dust + small shake + light haptic; > 200: small dust |

States: idle, walk, run, jump, fall, swim, action, hurt, dead.
**[web]** One-way platforms: Freddy passes up through them and lands on them when falling; holding
**Down** (or joystick y > 0.7) for 0.15 s drops through. Clothesline "hanging/climbing" from the
original never activated (`near_hangable` is never set), so it is replaced by one-way platforms.

## 3. Scoring, combo, difficulty

Points **[src]**: mouse catch 100 (+ combo bonus), minigame complete 500, Love Game 1000
(× 2 if the gift was delivered **or** still held), time bonus 10 per whole second left of a 120 s
room limit, daily challenge reward added as points.

Combo **[src]** (`combo_manager.gd`): window 4.0 s, warning when ≤ 1.5 s left.
Multiplier by count: 1:1.0, 2:1.2, 3:1.5, 4:1.8, 5:2.0, 6:2.3, 7:2.6, 8:3.0, 9:3.5, 10:4.0,
above 10: min(4.0 + 0.2 × (n − 10), 5.0). Bonus per catch = floor((mult − 1) × 50).
Milestones: 3 "Nice!", 5 "Super!", 7 "Amazing!", 10 "INCREDIBLE!", 15 "UNSTOPPABLE!", 20 "LEGENDARY!".
Only mouse catches register combos in the original **[src]**.
**[web]** The floating "+N" shows the points actually awarded (original showed 100 × mult).

Difficulty tiers **[src]**: Kitten, House Cat, Tomcat, Alley Cat. Advances on a Love Game win,
capped at Alley Cat; resets on a new game.

```
trash_cans               [6,   5,    4,   3]
dog_speed                [1.0, 1.3,  1.6, 2.0]
dog_freq                 [1.0, 1.2,  1.5, 1.8]
eel_per_fish             [1,   1,    2,   2]
spider_speed             [1.0, 1.3,  1.6, 2.0]
cat_accuracy             [0.5, 0.65, 0.8, 0.95]
mouse_speed              [1.0, 1.2,  1.4, 1.7]   (unused by the original; web: divide mouse move interval by it)
broom_speed              [1.0, 1.1,  1.3, 1.5]
window_open_duration_min [4.0, 3.5,  3.0, 2.5]
window_open_duration_max [8.0, 7.0,  6.0, 5.0]
```

## 4. Hub (alley)

Rules **[src]** (`window_manager.gd`, `hazard_spawner.gd`):
- 12 windows. One opens immediately, then another every random 2–5 s. Each stays open for a random
  `window_open_duration_min..max` s. At least one is always open.
- When a window opens: 40% chance it throws an object (boot, telephone or rolling pin) that falls
  from window bottom with gravity 600; touching Freddy = hurt; removed below y 1200.
- Touching a **closed** window: Freddy bounces (vy = −200). Entering an **open** window requires
  falling (vy > 0) while overlapping it. Entry closes it. Felicia's window → Love Game, otherwise
  a random minigame (uniform over the 5).
- Felicia's window (after any minigame win): one random window turns pink and stays open.
- Dog: every 5 / dog_freq s (if none on screen), runs from a random side along the street at
  300 × dog_speed px/s, barks on spawn; touching Freddy = hurt. Removed off-screen.
- Enemy cat: every random 4–8 s pops out of a random trash can; if Freddy stands on that can
  (within 50 px of its top) he is hurt.

Layout **[web]** (all y = platform top; one-way unless noted):
- Street floor, solid, y 900 (draw street to the bottom). Spawn (960, 870).
- Trash cans: `trash_cans[tier]` cans, 60 × 80, solid, tops y 820, spread evenly x 220–1700.
- Fence: x 0–1920, y 730.
- Window columns x 760, 1060, 1360, 1660; rows with window centre y 560, 380, 200; window 80 × 60.
- Sill under each window: 180 wide, top = window centre + 80 (640, 460, 280).
- Clotheslines between columns (x 910, 1210, 1510 centres, 200 wide) at y 550 and 370.
- To enter: stand on a sill and jump; Freddy rises through the window and enters on the way down.

## 5. Shared minigame rules

All rooms **[src]** (`minigame_room_base.gd`): objective count, 120 s time limit, flawless flag
(no hurt and no death in the room).
On completion: +500, + time bonus, record stats (room name, time, flawless), level-up effect,
success haptic, Felicia's window activates, back to the Hub.
- **Magic broom** (if the room has one): starts (1600, 500); speed 180 × broom_speed. Freddy leaves
  a paw print every 40 px moved while on the floor (max 20, oldest removed). The broom sweeps the
  oldest print first (within 20 px = cleaned, broom sweep sound); with no prints it chases Freddy at
  70% speed. Touching Freddy (when not invulnerable) shoves him (±400, −200), away from the broom.
  **[web]** The broom moves only horizontally along the floor it starts on (the original flew).
- **Running dog** (if the room has one): starts x −80 on the room floor, 250 px/s, reverses at
  x −80 / 2000; touching Freddy = **death**.

## 6. The five rooms and the Love Game

### Cheese Maze (cheese_room) — catch 4 mice. Broom: yes. Running dog: yes. Action button: yes.
**[src]** 16 holes in a 4 × 4 grid at origin (600, 100) + offsets x 100/250/400/550,
y 100/220/340/460 (so x 700–1150, y 200–560). Adjacency: up/down/left/right neighbours.
4 mice start in distinct random holes; each moves to a random adjacent hole every 1.5 s
(**[web]** ÷ mouse_speed), every 0.75 s while Freddy's hole is within 150 px of it. Freddy is "in"
a hole when within 60 px of its centre. **Action** teleports him to a random adjacent hole. A mouse
in Freddy's hole is caught (after a teleport or after a mouse move): catch sound, combo, points,
sparkle, haptic, stats.
Floor solid y 590. Cheese block drawn x 500–1400, y 100–580. Spawn (300, 560).
**[web]** While in a hole Freddy is held there (no gravity) until he moves or jumps out, so he can
travel hole to hole. Standing under a bottom-row hole puts him in it.

### Library (vase_room) — collect 3 plants. Broom: yes. Dog: no. Action: no.
**[src]** Spider at ceiling y 20 tracks Freddy's x at 120 × spider_speed px/s. When within 10 px of
his x it drops at 500 × spider_speed px/s; if he gets more than 60 px away in x, or it reaches
y 600, it climbs at 200 px/s back to the ceiling and tracks again. Touch = **death**.
Collecting a plant (overlap) = 1 objective.
Layout **[web]**: floor solid y 610; spawn (300, 580); bookcase x 1280–1520 drawn y 100–610; shelves
(one-way, 240 wide) at y 515, 420, 325, 230, 130; plants at (1320, 120), (1400, 120), (1480, 120)
standing on the top shelf.

### Kennel (dogfood_room) — drink from 6 bowls. Broom: no. Dog: no. Action: yes.
**[src]** 4 rows, Freddy y on row = 520, 400, 280, 160 (bottom to top). Bowls: rows 0–1 have two,
rows 2–3 one, at x = 400 + b × 500 ± random 50. A sleeping dog sits 60 px right of each bowl.
Awake meter (per dog): if Freddy is on its row within 80 px, it fills at
lerp(0.3, 1.0, 1 − distance/80) per s, else drains 0.2 per s. Above 0.8 = waking warning; at 1.0
it attacks = **death**. **Action** within 80 px of an unconsumed bowl on his row: drink for 1.5 s
(frozen), then the bowl is consumed = 1 objective.
Layout **[web]**: floors at Freddy row y + 30 → 550 (solid), 430, 310, 190 (one-way, full width).
Spawn (300, 520). Jump up a row with a running jump; Down drops a row. (Original teleported up two
rows on jump; replaced by real platforms.)

### Aquarium (fishbowl_room) — eat 12 fish. Broom: no. Dog: no. Action: no.
**[src]** Room phase: jump into the fishbowl (circle r 80 at (960, 450)) → splash, swim mode.
Underwater bounds x 300–1620, y 100–800. Air 30 s, drains 1 per s, refills at the surface
(y ≤ 120). Air 0 = **death**. 12 fish, speed 80–150, bounce off bounds, 1% chance per step to turn.
Eating (within 40 px) = 1 objective and spawns `eel_per_fish` eels at speed 120 + 20 × tier,
bouncing. Eel within 35 px = zap sound + **death**. HUD shows an air meter underwater.
Layout **[web]**: floor solid y 580; spawn (300, 550); table one-way x 760–1160 y 500.

### Aviary (birdcage_room) — catch the bird. Broom: yes. Dog: yes. Action: no.
**[src]** Push phase: walking into the cage moves it 150 px/s. If the cage x goes past 1200 or
below 700 it falls and breaks (break sound), freeing the bird at (cage x, 300). Chase: bird moves
200 px/s horizontally, y = 250 + sin(t × 2 × 2π) × 60, reverses at x 120 / 1800 and every random
1.5–3 s. Catch within 50 px.
Layout **[web]**: floor solid y 590; spawn (300, 560); crate step solid x 620–680 top 530; table
one-way x 750–1150 top 470; cage 60 × 70 on the table starting x 950. Pushing requires Freddy to be
on the table, beside the cage, moving into it. Side shelves (one-way) x 250–550 and 1350–1650 at
y 380 so the bird band is reachable.

### Love Game (love_game) — reach Felicia.
**[src]** 7 rows × 8 hearts; heart x = 200 + col × 200. Each heart is broken with probability
0.2 + 0.05 × tier; the bottom row is always solid. One enemy cat per row 1–5 moves toward
lerp(cat x, Freddy x, cat_accuracy) at 150 px/s, clamped to x 200–1800. Cupids shoot an arrow every
3 s from x 50 or 1870 at y 100–400, 45° downward, 300 px/s. An arrow touching a heart (40 px)
toggles it solid/broken and is consumed; touching Freddy (30 px) knocks him down one row. A cat
touching Freddy (45 px) knocks him down a row. Knocked down while on the bottom row = fail →
back to the Hub (no life lost). Freddy starts with a gift; **Action** drops it where he stands. A
cat touching the dropped gift (50 px) is removed for 5 s and the gift counts as delivered.
Felicia stands at the top centre; Freddy within 60 px of her on the top row = win:
1000 × (2 if delivered or still held), +1 life, difficulty +1, love-win stats.
Layout **[web]**: row platform top y = 780 − row × **100** (original 120; 100 keeps a standing jump
viable). Hearts are one-way platforms 160 wide; broken hearts are drawn cracked and are not solid.
Row 0 is a solid full-width floor. Freddy starts (960, 750). Felicia at (960, 780 − 6×100 − 30).

## 7. Tutorial

11 steps **[src]**, copy kept, tap/Enter/A advances read-only steps; practice steps advance on
their goal; Skip button (also confirms Enter) always available. Steps: Welcome, Moving Around (move
200 px), Standing Jump, Running Jump, Ledges (**[web]** replaces "Climbing & Hanging": land on the
ledge), Entering Windows (enter the practice window), Minigame Rooms (list), Action Button (press
it), Watch Out for Hazards, The Love Game, You're Ready. Completing or skipping sets
`tutorial_completed` and goes to the Hub. Highlights sit on the real on-screen controls. Prompt
verbs follow the last input device ("Tap" / "Press Enter" / "Press A").

## 8. Progression (persisted)

Achievements (24) **[src]**, unlocked when `stat ≥ target`, banner on unlock:
first_catch (mice 1), mouse_hunter (25), cat_supreme (100), mouse_legend (500), combo_starter
(best combo 3), combo_master (5), combo_king (10), house_cat_rank (highest difficulty 1),
tomcat_rank (2), alley_cat_rank (3), survivor (flawless rooms 1), untouchable (5), first_love (love
wins 1), romantic (10), score_1000 (high score 1000), score_5000, score_10000, dedicated (games 10),
veteran (50), daily_visitor (streak 3), week_warrior (7), month_master (30), speed_demon (room
under 30 s, 1), night_owl (play between 00:00 and 04:00, 1). Names/descriptions as in source.

Daily challenge **[src]**: seeded by the local date string `YYYY-MM-DD` (**[web]** FNV-1a hash →
mulberry32 RNG). 7 templates (type, name, min–max target, base reward): catch mice 5–15 (200),
reach combo 3–8 (300), flawless room 1 (500), speed run under 45–90 s (400), score 1000–5000 (250),
survive rooms without dying 2–5 (350), win the Love Game 1 (400). Reward = base + target × 10,
× (1 + (streak − 1) × 0.1) when completed. Progress is per session. Completion: points, level-up
effect, banner, save.
Streak **[src]**: first play = 1; next calendar day = +1; any gap = reset to 1.

Stats **[src]**: session (score, mice, rooms, love wins, deaths, best combo, time, jumps, damage,
flawless, fastest room) merged into all-time totals on Game Over.

Leaderboard (per device) **[src]**: entry {player_id, name, score, difficulty, date}; one best
entry per player; max 100 stored; top 20 shown with medals for 1–3; rank = position.
Profile: name (≥ 2 chars) + optional email (validated); id = email or lowercase name;
"Skip (Play as Guest)" registers `Player_NNNN`.

## 9. Persistence (browser)

- localStorage keys `mp.save`, `mp.save.bak`, `mp.save.corrupt`, `mp.leaderboard`, `mp.profile`.
- Write = serialize → write `*.tmp` key → read back and compare → copy current good value to
  `.bak` → write main → remove tmp. Quota or private-mode failures return `false` and never throw.
- Load: missing → defaults (or `.bak` if the main key vanished). Unparseable → keep a `.corrupt`
  copy, restore `.bak`, else defaults; tell the player once on the Title (restored / starting fresh).
- Merge with defaults by **type**: wrong-typed values are ignored; nested objects merged; ints and
  floats interchangeable.
- Corrupt leaderboard rows are dropped; an unreadable board shows "We couldn't read the saved
  scores" (not "empty").
- Note on the Title footer or Leaderboard: progress is stored in this browser.

## 10. Feel and juice

Shake small 4 px/0.15 s, medium 10/0.3, heavy 16/0.5 **[src]**. White flash 0.08–0.1 s, colour
flash 0.15 s, red damage vignette 0.4 s, freeze-frame 0.04 s (catch) / 0.08 s (death) measured in
real time, slow-motion 0.5 → 1.0 over 0.8 s on level-up. Composite: catch = flash + freeze + small
shake; level-up = gold flash + medium shake + slow-mo; death = heavy shake + red flash + vignette +
freeze; combo pulse = shake min(max(2n, 2), 12) for 0.1 s + gold→orange flash.
- **Never more than 3 full-screen flashes per second** (WCAG 2.3.1).
- Particles: landing dust, catch sparkles, death burst, level-up ring, floating score (+N) and combo
  text, achievement banner (slides in, holds 2.5 s, wraps long names).
- Atmosphere per tier: sky gradient + ambient tint + slowly drifting motes; tier change cross-fades
  over 2 s.
- Haptics via `navigator.vibrate` where available (light 20 ms, medium 40, heavy 80, success
  30+60, death 200), off when the setting is off.
- Audio: pooled SFX (8 voices); music crossfade 1 s per screen (title, alleyway, minigame,
  love_game, game_over). Audio unlocks on the first user gesture. Missing files are skipped silently.

## 11. Reduced motion

On when the saved setting is on **or** (first visit) `prefers-reduced-motion: reduce`. Then: no
shake, no full-screen flashes or vignette, no particles, no title float/pulse/entrance, transitions
become a plain fade, score shows its value without counting, floating text fades in place, ambient
motes freeze, palette changes instantly. Freeze-frame and slow-mo stay (gameplay timing).
Settings `show_particles` and `show_combo_effects` gate decorative bursts and combo flourishes.

## 12. UI and design system

HTML/CSS overlay above the canvas. One token file (`src/ui/tokens.css`):
- Colours: success #4DE666, danger #FF4D4D, warning #FFB333, accent #00FFFF, gold #FFD900,
  info #80CCFF, text #EBF0FF, text-muted #B3B8CC, surface-0 #050514, surface-1 rgba(20,20,38,.85),
  surface-2 rgba(38,38,51,.70). Every text token ≥ 4.5:1 on every surface (measured in the Godot
  build; keep these values).
- Type (CSS px, scaled with `clamp`): 12/14/16/18/20/24/32/48, minimum body 16 px on phones.
- Spacing 4/8/16/24/32/48; radii 8/16; motion 150/200/300 ms, enter ease-out, exit ease-in.
- Buttons: min 48 × 48 CSS px, ≥ 8 px apart, visible 3 px focus ring, pressed scale 0.94.
- HUD (in rooms and Hub): left = score, high score, daily challenge + progress bar, streak; centre =
  combo count, draining timer bar (blinks red when ≤ 1.5 s; solid under reduced motion),
  multiplier; right = lives (count announced for screen readers), difficulty. Text sits on a
  surface-0 75% scrim (needed: room art can be pale gold).
- Touch controls shown only for touch input: joystick bottom-left (follows the thumb inside the left
  35% × bottom 40%), JUMP bottom-right, ACTION above it (only in rooms that use it).
- Keyboard: arrows/WASD move, Space/W/Up jump, E/Shift action, Down/S drop, Esc/P pause,
  Enter confirms. Gamepad: stick/D-pad, A jump, X action, Start pause.

Screens: Title (Freddy, high score, difficulty, player, input-aware start prompt, Leaderboard, How to
Play, daily challenge panel, streak, achievements x/24, save notice), Registration, Tutorial, Hub,
rooms, Love Game, Pause (Resume primary; Restart and Quit-to-Title ask "tap again" within 3 s;
Reduce Motion: ON/OFF), Game Over (score counts up 0.6 s, high score, NEW HIGH / FIRST SCORE badge,
rank, stats card, one motivation line, Share, Leaderboard, "play again" prompt accepting input after
1.2 s), Leaderboard (player chips, table, "(you)" on own row, zebra rows, empty / unreadable states,
Share, Export = download a .txt, Back).

Toasts: one at a time, icon + colour (never colour alone), polite live region (errors assertive),
duration grows with length. Share uses `navigator.share` when available, else clipboard, and says
which happened.

## 13. Accessibility

Real HTML controls with labels; logical focus order and initial focus per screen; Enter/Space
activate; Esc backs out; contrast as above; nothing depends on colour alone; text respects browser
zoom; `lang="en"`; canvas has an `aria-label` and the game state is mirrored in the HUD text.

## 14. Robustness requirements (all found as real bugs in the Godot build)

1. Freeze-frame uses real time (a `dt`-based timer never ends while time scale is 0).
2. A screen-change request during a transition is queued; duplicate identical requests are dropped;
   a queued Game Over can't be overridden.
3. Start / restart / advance actions fire once per press (touch also produces a mouse click).
4. A tap on a button never also triggers "tap anywhere".
5. The combo milestone pop must end at normal scale.
6. Every character has a drawn fallback if its sprite is missing or empty.
7. Registration pre-fills the email box only with a real email id.

## 15. Assets

See `ASSETS_TO_COPY.md`. Every entity also has a procedural fallback, so the game runs with no art.
