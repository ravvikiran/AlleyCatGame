# Midnight Prowl — Web Edition

> A stray cat's quest for love under the city lights. Prowl the alley, drop into five
> minigames, dodge hazards, and win the heart of Felicia in this retro-modern platformer —
> now in the browser.

This folder is the **handoff package** for rebuilding the original Godot game *Midnight
Prowl* as a web game. It contains everything an AI coding agent (or a human) needs to
start: the kickoff prompt, the full spec, and the exact asset inventory. It is **not** the
web game itself — it's the brief for building it.

---

## What's in this folder

| File | Purpose |
|---|---|
| `AI_CODER_PROMPT.md` | Paste-ready prompt to kick off an AI coder. Start here. |
| `WEB_PORT_SPEC.md` | Authoritative feature + mechanics spec. Tuning tables, managers, save schema, design tokens. The source of truth. |
| `ASSETS_TO_COPY.md` | The real asset files to copy from the original repo, folder mapping, and web-format guidance. |
| `README.md` | This file. |

## How to use it

1. Open `AI_CODER_PROMPT.md`, copy the prompt block.
2. Attach `WEB_PORT_SPEC.md` and `ASSETS_TO_COPY.md` to the AI coder's context.
3. Copy the assets per `ASSETS_TO_COPY.md` into the new web project's `public/assets/`.
4. Let the agent build in vertical slices, verifying the build after each.

---

## The game at a glance (what must be reproduced)

- **Core loop:** Title → (first run: Registration → Tutorial) → Alley Hub → random
  Minigame → Hub → Love Game → +1 life & difficulty up → … → Game Over. Start with 9 lives.
- **Five minigames:** Cheese, Vase, Dogfood, Fishbowl, Birdcage — sharing a base with a
  time-bonus, an optional Magic Broom, and an optional Running Dog hazard.
- **Four difficulty tiers:** Kitten → House Cat → Tomcat → Alley Cat, each with its own
  parameter table (see the spec — copy the numbers verbatim).
- **Progression:** combos with milestones, 25+ achievements, a date-seeded daily challenge,
  play streaks, per-session + all-time stats, and a local leaderboard.
- **Game juice:** screen shake, particles, white/color flashes, freeze-frame, slow-mo,
  scene transitions, and haptics — all respecting a reduce-motion preference.
- **Design system:** one semantic color set, one type scale, a 4/8 spacing rhythm,
  150–300ms motion, instant button feedback, visible focus rings, ≥44px touch targets,
  WCAG-AA contrast.

## Target stack (proposed)

- **TypeScript** + **Phaser 3** (or PixiJS + custom loop), built with **Vite**.
- Web Audio (pooled SFX, music crossfade), Web Vibration API for haptics.
- **No backend** — single-player, all state in localStorage/IndexedDB as JSON.
- Static hosting (GitHub Pages / Netlify / any static host).

## Controls

- **Desktop:** Arrows/WASD to move, Space to jump, E for the room action. Full keyboard
  menu navigation with a visible focus ring.
- **Touch:** on-screen virtual joystick + Jump + Action buttons.

## Docs the AI coder will generate for the web repo

`README.md`, `ARCHITECTURE.md`, `TECH_STACK.md`, `ASSETS.md`, `CONTRIBUTING.md`, and a
**parity checklist** mapping every original feature to its web implementation.

---

## Attribution & licensing

The original is a single-player game with local, unencrypted JSON save/leaderboard (fine
for local play; add server validation for competitive online play). Bundled assets must be
CC0 / CC-BY / MIT — keep a Credits screen listing CC-BY authors. See the original repo's
`docs/FREE_ASSET_SOURCES.md` for sourcing and licensing details, and copy that guidance
into the web project's `ASSETS.md`.
