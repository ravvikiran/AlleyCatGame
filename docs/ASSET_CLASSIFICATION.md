# Asset Classification Manifest — Midnight Prowl

This document maps the raw downloaded packs in `assetszip/` to the classified,
game-ready assets under `assets/`. All assets are Kenney CC0 or the CatMega free
pack. The game's `AssetLoader` + `VisualFactory` load these by naming convention;
anything missing falls back to procedural placeholders automatically.

---

## How the game finds assets

`AssetLoader` resolves paths relative to `res://assets/`:

| Kind | Expected path | Loader method |
|------|---------------|---------------|
| Character animation | `sprites/characters/{id}.tres` (SpriteFrames) | `load_character_spriteframes` |
| Character still | `sprites/characters/{id}_{state}.png` | `load_character_texture` |
| Entity | `sprites/entities/{id}.png` | `load_entity_texture` |
| Environment | `sprites/environments/{name}.png` | `load_environment_texture` |
| UI | `sprites/ui/{name}.png` | `load_ui_texture` |
| Tileset | `tilesets/{name}.png` | `load_tileset` / manual |
| SFX | `audio/sfx/{key}.ogg` | `load_sfx` |
| Music | `audio/music/{key}.ogg` | `load_music` |

`VisualFactory` auto-scales sources to a consistent on-screen size
(`CHARACTER_TARGET_HEIGHT = 64px`, `ENTITY_TARGET_HEIGHT = 44px`), so the 21×21
Kenney tiles and 32×32 cat frames all render at the right in-game scale.

---

## Characters

| Game character | Source | Classified as | Notes |
|----------------|--------|---------------|-------|
| **Freddy** (player cat) | `CatMegaFree/MochiFree/Idle.png` (320×32) | `sprites/freddy/idle_0..9.png` + `sprites/characters/freddy.tres` | Sliced into 10× 32×32 frames, animated idle @ 12 fps |
| Freddy (extra) | `CatMegaFree/MochiFree/Box3.png` (128×32) | `sprites/freddy/box_0..3.png` | 4-frame strip, reserved for future action anim |
| **Felicia** (love interest) | Recolored Freddy frames | `sprites/felicia/idle_0..9.png` + `sprites/characters/felicia.tres` | Warm pink tint applied per pixel, animated @ 10 fps |
| Cat poses (decor) | `CatMegaFree/PochiFree/FreeSprites.png` | `sprites/characters/felicia_idle.png`, `sprites/entities/cat_pose_wash.png` | Sitting / washing showcase poses |

## Entities (the creatures that "come alive")

All from Kenney Pixel Platformer `Tiles/tile_XXXX.png` (21×21) unless noted.

| Entity | Source tile | Classified as | Used in |
|--------|-------------|---------------|---------|
| Mouse | tile 374 / 375 | `mouse.png`, `mouse_alt.png` | Cheese room |
| Fish | tile 370 / 371 | `fish.png`, `fish_alt.png` | Fishbowl room |
| Bird / dove | tile 434 | `bird.png` | Birdcage room |
| Bat | tile 431 | `bat.png` | Flying hazard |
| Spider | tile 470 / 471 | `spider.png`, `spider_alt.png` | Vase / library room |
| Ghost | tile 435 | `ghost.png` | Spooky hazard |
| Slime | tile 449 | `slime.png` | Monster hazard |
| Pumpkin | tile 476 | `pumpkin.png` | Rolling hazard |
| Bone | tile 393 | `bone.png` | Dogfood room item |
| Food bowl | `PochiFree/FreeSprites.png` | `food_bowl.png` | Dogfood room |
| Gems | tile 366 / 369 | `gem_yellow.png`, `gem_blue.png` | Collectibles |

> **Dog / running dog / magic broom / eel** have no matching pixel source, so they
> keep their procedural `_draw()` visuals (`procedural_dog.gd`, `procedural_broom.gd`).

## Environments

| Piece | Source | Classified as |
|-------|--------|---------------|
| Ground (grass L/M/R) | tiles 1 / 2 / 3 | `ground_grass_left/mid/right.png` |
| Ground (dirt) | tile 22 | `ground_dirt.png` |
| Log / crate / planks | tiles 41 / 42 / 43 | `log.png`, `crate.png`, `planks.png` |
| Water | tiles 10 / 11 | `water_surface.png`, `water.png` |
| Bush / cloud | tiles 46 / 48 | `bush.png`, `cloud.png` |
| Pillars | tiles 425 / 427 | `pillar_top.png`, `pillar_mid.png` |
| Mushrooms | tiles 455 / 456 | `mushroom_brown.png`, `mushroom_red.png` |
| Windows | `CatRoomFree/Furnitures.png` | `window_frame.png`, `window_frame_dark.png` |
| Cat tree / beds | `Furnitures.png` | `cat_tree.png`, `cat_bed_blue.png`, `cat_bed_gray.png` |
| Plant / shelf | `Furnitures.png` | `potted_plant.png`, `shelf.png` |
| Sleeping cat | `PochiFree/FreeSprites.png` | `sleeping_cat.png` |
| Parallax backdrop | `Backgrounds/backgrounds.png` | `background.png` |

## UI

| Element | Source tile | Classified as |
|---------|-------------|---------------|
| Life / love heart | tile 363 | `heart_full.png` |
| Half heart | tile 364 | `heart_half.png` |
| Empty heart | tile 365 | `heart_empty.png` |
| Key | tile 424 | `key.png` |

## Tilesets

| Asset | Source | Notes |
|-------|--------|-------|
| `tilesets/platformer_tiles.png` | `Tilemap/tilemap_packed.png` (630×630) | 30×30 grid of 21×21 tiles — full atlas for TileMap use |

## Audio — SFX mapping

Game key → source pack file (all `.ogg`):

| SFX key | Source |
|---------|--------|
| `jump` | digital-audio `phaseJump1` |
| `land` | impact `footstep_concrete_000` |
| `hurt` | impact `impactGeneric_light_000` |
| `catch_mouse` | digital-audio `pepSound1` |
| `dog_bark` | impact `impactBell_heavy_000` |
| `broom_sweep` | impact `footstep_carpet_000` |
| `vase_break` | impact `impactGlass_heavy_000` |
| `splash` | impact `footstep_snow_000` |
| `meow_death` | digital-audio `lowDown` |
| `eel_zap` | digital-audio `zap1` |

Bonus UI/juice sounds (for the achievement/combo systems):
`ui_click` ← interface `click_001`, `ui_confirm` ← interface `confirmation_001`,
`powerup` ← digital-audio `powerUp1`, `achievement` ← digital-audio `threeTone1`.

> **Music** (`title`, `alleyway`, `minigame`, `love_game`, `game_over`) is not yet
> supplied — none of the packs include background tracks. Drop `.ogg` files into
> `assets/audio/music/{key}.ogg` and they load automatically.

---

## Import settings

All copied PNGs have a generated `.import` with `compress/mode=0` (lossless) and
`mipmaps/generate=false`. The project sets
`rendering/textures/canvas_textures/default_texture_filter=0` (nearest neighbour)
so pixel art stays crisp at any scale.

## Re-running the classification

The extraction was done with PowerShell + `System.Drawing`. Source packs remain in
`assetszip/` untouched, so the sheets can be re-sliced at any time if frame bounds
need adjusting.
