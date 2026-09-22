# Assets to Copy — Midnight Prowl Web Port

**Read this before writing asset code.** These files already exist in the original Godot
project. Copy them into the web project with the folder layout below and use **only**
these. When an asset is absent, draw a procedural Canvas shape instead (the original does
this via `VisualFactory`) so the game always runs. Do **not** download or generate new
art/audio unless explicitly asked.

Original project root (source): the Godot repo's `assets/` folder.
Copy destination (web): `public/assets/` (served statically by Vite).

---

## 0. Copy rules (important)

- **Skip every `*.import` file.** Those are Godot import sidecars — irrelevant to the web.
  Copy only the real media (`.png`, `.ogg`) and the `.tres` sprite-frame data if you can
  read it; otherwise treat `.tres` as "animation frame list" and rebuild from the numbered
  PNGs (see Freddy below).
- **Skip `.gdkeep` files** (empty folder markers).
- **Audio format:** source is `.ogg`. Keep the `.ogg` for Chrome/Firefox and **add an
  `.mp3` or `.m4a` sibling** for Safari/iOS, which historically has spotty OGG support.
  Load with a source list and let the framework pick a supported one.
- **Preserve exact base filenames** (minus `.import`). The managers/spec reference assets
  by these names.
- Keep pixel art crisp: set image smoothing off / `image-rendering: pixelated` and use
  nearest-neighbor scaling in the framework.

---

## 1. Sprites → `public/assets/sprites/`

Source: `assets/sprites/`. Subfolders and what they hold:

| Source folder | Copy to | Contents / usage |
|---|---|---|
| `sprites/freddy/` | `sprites/freddy/` | Player animation frames. `idle_0..idle_9.png` = 10-frame idle loop; `box_0..box_3.png` = box/crouch or alt pose frames. Rebuild sprite animations from these numbered frames. |
| `sprites/characters/` | `sprites/characters/` | `felicia_idle.png` (love-game character) + `.tres` frame data for Freddy/Felicia. Rebuild frame lists from the `.tres` if readable, else from numbered PNGs. |
| `sprites/felicia/` | `sprites/felicia/` | Felicia (love game) frames. |
| `sprites/entities/` | `sprites/entities/` | Gameplay objects & enemies (see full list below). |
| `sprites/enemies/` | `sprites/enemies/` | Enemy sprites (may be empty — fall back procedurally). |
| `sprites/environments/` | `sprites/environments/` | Backgrounds / room/hub environment art. |
| `sprites/ui/` | `sprites/ui/` | UI graphics (buttons, joystick, icons) if present. |

### Entities inventory (`sprites/entities/`) — copy these exact PNGs
```
bat.png, bird.png, bone.png, cat_pose_wash.png, fish.png, fish_alt.png,
food_bowl.png, gem_blue.png, gem_yellow.png, ghost.png, mouse.png, mouse_alt.png,
pumpkin.png, slime.png, spider.png, spider_alt.png
```
Mapping hints for the AI coder:
- `mouse.png` / `mouse_alt.png` → Cheese Room mice.
- `fish.png` / `fish_alt.png` → Fishbowl Room fish. Eel hazard has **no dedicated sprite** →
  draw procedurally (elongated body) and use `eel_zap.ogg`.
- `spider.png` / `spider_alt.png` → spider hazard. `bird.png` → Birdcage Room bird.
- `food_bowl.png`, `bone.png` → Dogfood Room. `pumpkin.png`, `ghost.png`, `bat.png`,
  `slime.png`, `gem_*.png`, `cat_pose_wash.png` → decorative / collectible / alt-theme
  items; use where relevant, else keep as optional.
- Dog, broom, and the trash cans in the hub have **no dedicated sprite** in this list →
  the original draws them procedurally. Do the same.

---

## 2. Audio → `public/assets/audio/`

### SFX (`assets/audio/sfx/` → `public/assets/audio/sfx/`) — copy these, add mp3/m4a siblings
```
achievement.ogg  broom_sweep.ogg  catch_mouse.ogg  dog_bark.ogg  eel_zap.ogg
hurt.ogg  jump.ogg  land.ogg  meow_death.ogg  powerup.ogg  splash.ogg
ui_click.ogg  ui_confirm.ogg  vase_break.ogg
```
Usage map: `jump/land` (movement), `catch_mouse` (catch), `hurt`/`meow_death` (damage/death),
`broom_sweep` (magic broom), `dog_bark` (dog), `eel_zap` (eel), `splash` (fishbowl entry),
`vase_break` (vase/birdcage break), `powerup`/`achievement` (rewards),
`ui_click`/`ui_confirm` (menus). Pool concurrent SFX at **8**.

### Music (`assets/audio/music/`)
The music folder currently holds only a `.gdkeep` — **no music files ship in the repo.**
The original references these track keys: `title`, `alleyway`, `minigame`, `love`,
`game_over`. Implement the crossfade + track-key system now, and load whatever music files
are dropped into `public/assets/audio/music/` later (title_theme, alleyway, minigame,
love, game_over). If a track is missing, run silent — do not block the game.

---

## 3. Fonts → `public/assets/fonts/`
Source `assets/fonts/` holds only a `.gdkeep` (no bundled font). Use a web font that fits
the retro-jazzy vibe (e.g. a pixel/retro font via `@font-face`), or a system fallback. Not
a blocker.

---

## 4. Icons → `public/assets/icons/` (optional)
Source `android/icons/` has `icon_background.svg` + `icon_foreground.svg`, and the repo
root has `icon.svg`. Use `icon.svg` as the favicon / PWA icon for the web build.

---

## 5. What is intentionally procedural (no asset — draw it)
The original guarantees the game runs with zero art by drawing these as Canvas shapes.
Replicate the fallback for **every** entity, and specifically for the ones with no sprite:
**dog, magic broom, eel, trash cans, mice-holes, generic particles, life icons.** Match the
original's simple colored shapes (e.g. Freddy cyan body, brown dog, gray spider, gold gems).

---

## 6. Quick copy script (adjust paths, run once)

PowerShell, from the original repo root, copying into a sibling web project's `public/`:
```powershell
$src = ".\assets"
$dst = "..\midnight-prowl-web\public\assets"
robocopy $src $dst /E /XF *.import *.gdkeep
```
Then, for Safari support, batch-transcode OGG → M4A/MP3 (e.g. with ffmpeg) into the same
folders, keeping identical base names.
