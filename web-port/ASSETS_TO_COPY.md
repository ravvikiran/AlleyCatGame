# Assets for the web build

Copy from the Godot repo's `assets/` into the web project's `public/assets/`, keeping folder and
file names. Skip `*.import`, `*.tres` (Godot-only) and `.gdkeep`. Pixel art: render with
nearest-neighbour filtering (`pixelArt: true` in Phaser, `image-rendering: pixelated` in CSS).

| Folder | Files (actual sizes) | Used for |
|---|---|---|
| `sprites/freddy/` | `idle_0..9.png` (32×32), `box_0..3.png` (32×32) | Freddy idle animation (10 frames, 8 fps); box frames unused |
| `sprites/felicia/` | `idle_0..9.png` (32×32) | Felicia in the Love Game and title |
| `sprites/characters/` | `felicia_idle.png` | spare still of Felicia |
| `sprites/entities/` | `mouse, mouse_alt, spider, spider_alt, fish, fish_alt, bird, bone, food_bowl (58×42), gem_blue, gem_yellow, bat, ghost, pumpkin, slime, cat_pose_wash` (21×21 unless noted) | mice, spider, fish, bird, bowls; the rest are decorative |
| `sprites/environments/` | `background (231×189), window_frame (110×90), window_frame_dark, crate, planks, shelf, potted_plant (100×130), sleeping_cat (72×44), water, water_surface, cloud, bush, log, pillar_mid/top, ground_*, mushroom_*, cat_bed_*, cat_tree` | backgrounds, windows, shelves, plants, sleeping dogs (use sleeping_cat tinted), aquarium |
| `sprites/ui/` | `heart_full, heart_half, heart_empty, key` (21×21) | lives icons, Love Game hearts |
| `tilesets/` | `platformer_tiles.png` | optional platform skin |
| `audio/sfx/` | `achievement, broom_sweep, catch_mouse, dog_bark, eel_zap, hurt, jump, land, meow_death, powerup, splash, ui_click, ui_confirm, vase_break` (.ogg) | sound effects |
| `audio/music/` | **empty in the repo** | music keys exist (title, alleyway, minigame, love_game, game_over); play silence until files are added |

Rules:
- Every entity and character has a procedural (drawn) fallback, so a missing or broken file never
  makes something invisible. The Godot build hit exactly that bug with Freddy.
- OGG plays in Chrome, Firefox, Edge and current Safari. Older Safari (before 17) may be silent;
  add `.m4a` siblings with the same base name if older iPhones matter.
- No dog, broom, eel, enemy cat, cupid or trash-can sprites exist: draw them.
- Emoji used in UI text render with the device's own fonts in HTML, so no emoji font is needed.
