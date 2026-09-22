# AI Coder Kickoff Prompt — Midnight Prowl (Web Edition)

> Paste the block below into your AI coding agent to start the project. It references
> two companion files in this folder that you should attach alongside it:
> `WEB_PORT_SPEC.md` (full mechanics + feature spec) and `ASSETS_TO_COPY.md`
> (the real asset inventory and how to use it). Do not let the agent invent assets or
> mechanics — everything it needs is described in those two files.

---

## The prompt

You are a senior game and frontend engineer. Build **Midnight Prowl**, a 2D arcade
platformer, as a **web game** that runs in the browser on desktop and mobile. This is a
**faithful re-implementation of an existing Godot 4 game** — not a redesign. Preserve
every mechanic, system, and feature described in the attached `WEB_PORT_SPEC.md`.

### Non-negotiable constraints
- **Reimplement every feature listed in `WEB_PORT_SPEC.md`.** Nothing gets dropped:
  the five minigames, the alley hub, the love game, combos, achievements (25+), daily
  challenge + streaks, per-session and all-time stats, local leaderboard, four
  difficulty tiers, and the full "game juice" layer (screen shake, particles, flashes,
  freeze-frame, slow-mo, transitions, haptics on supported devices).
- **Use only the assets described in `ASSETS_TO_COPY.md`.** Those files exist and must
  be copied into the web project's asset folders with the exact names given. When an
  asset is missing, fall back to a procedurally-drawn Canvas shape (the original does
  the same via a "VisualFactory" — replicate that behavior so the game always runs).
  **Do not download or generate new art/audio unless I explicitly ask.**
- Persist all progress to the browser (localStorage or IndexedDB) as JSON, mirroring the
  original's save schema in `WEB_PORT_SPEC.md`. Merge old saves with defaults on load.
- **Preserve the tuning tables verbatim** — the difficulty parameters, scoring values,
  and combo windows in `WEB_PORT_SPEC.md` are the design; copy the numbers exactly.
- Respect **prefers-reduced-motion** (and an in-game toggle): when on, suppress screen
  shake and full-screen flashes, keep gameplay feedback. This is a real feature in the
  source; keep it.

### Recommended stack (pick and justify, then stick to it)
- **Rendering/engine:** an HTML5 Canvas/WebGL 2D game framework. Prefer **Phaser 3**
  (mature, batteries-included: scenes, physics, tweens, audio, input) or **PixiJS +
  a small custom loop** if you want lighter rendering. Choose one and document why.
- **Language:** **TypeScript**, strict mode.
- **Build:** **Vite**. Target evergreen browsers; ship a production build to static
  hosting (any static host / GitHub Pages / Netlify).
- **Audio:** the framework's Web Audio wrapper, with a pooled SFX player (the original
  pools 8 concurrent SFX — replicate) and music crossfade.
- **No backend.** Single-player, everything local. The leaderboard is local-only, exactly
  like the source.
- Do **not** add UI dependencies beyond the game framework unless justified. The original
  builds its UI in code; you may use the framework's built-in text/container/graphics.

### Architecture to mirror
The original is a layered monolith coordinated by ~19 global singletons ("autoloads").
Recreate them as TypeScript modules/singletons with the same responsibilities and the
same signal/event flow (use an event emitter or a small pub/sub bus in place of Godot
signals). `WEB_PORT_SPEC.md` lists each manager, its role, and the initialization order
(order matters — save/asset managers load first). Keep the same separation: coordinators
never touch pixels, entities never touch the save file.

### Design system (already exists — carry it over)
The source has a finished design-token system you must port to CSS variables + a shared
TS theme module:
- One semantic color set: success / danger / warning / accent / gold / info, text tiers,
  surface levels. Exact values are in `WEB_PORT_SPEC.md` (§ Design tokens).
- One type scale (8 steps) and a 4/8px spacing rhythm.
- Motion durations 150–300ms with a shared easing, reduced-motion aware.
- Buttons get instant (<100ms) press feedback and a visible focus ring; touch targets
  ≥ 44px. Keep this.

### Order of work (build in vertical slices, verify each)
1. Project scaffold (Vite + TS + framework), asset pipeline, and the manager/event-bus
   skeleton with the save system and a working title screen. Run the build; it must load.
2. The player character controller + one minigame (start with the "cheese room") end to
   end, including scoring, combo, stats, and juice, so the full catch-chain works.
3. The alley hub + window routing + scene/state machine + transitions.
4. Remaining four minigames, then the love game and difficulty advancement.
5. Progression systems: achievements, daily challenge, streaks, leaderboard, game-over
   stats screen.
6. Polish pass: states (empty/loading/error/success), accessibility, reduced-motion,
   responsive layout for mobile portrait + desktop.

After each slice: run the type-check and build, fix what broke, and give me a short
summary of what's playable and what's measurably different from the previous slice.

### Deliverables
- A running web game matching the spec.
- **All README/docs regenerated for the web project** (see `WEB_PORT_SPEC.md` § Docs to
  generate): `README.md`, `ARCHITECTURE.md`, `TECH_STACK.md`, `ASSETS.md`, and a
  `CONTRIBUTING.md`. Base them on the originals but rewritten for the web stack.
- A short "parity checklist" mapping every original feature to its web implementation so
  I can confirm nothing was dropped.

Read `WEB_PORT_SPEC.md` and `ASSETS_TO_COPY.md` fully before writing code. If anything in
the spec is ambiguous, prefer matching the original's described behavior over inventing
new behavior, and call out the ambiguity in your summary.
