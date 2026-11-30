# Kickoff prompt: Midnight Prowl web edition

Paste the block below into an AI coding agent together with `WEB_PORT_SPEC.md` and
`ASSETS_TO_COPY.md`. (A reference build following this prompt already exists in the sibling folder
`MidnightProwlWeb/`; use it as the starting point if you have it.)

---

You are a senior game and frontend engineer. Build **Midnight Prowl**, a 2D arcade platformer,
as a web game that runs in every modern browser on phones, tablets, laptops and desktops.
`WEB_PORT_SPEC.md` is the source of truth. Numbers marked [src] come from the original game and
must be used as given; items marked [web] are deliberate changes, already decided.

Rules:
- Stack: TypeScript (strict), Phaser 3 for rendering/audio, Vite, HTML/CSS for menus and HUD.
  No backend. No extra UI frameworks.
- Put all gameplay rules in plain TypeScript (`src/sim/`) with no Phaser imports, stepped at a fixed
  1/60 s, so they can be unit-tested in Node. Phaser only renders and forwards input.
- Use only the assets in `ASSETS_TO_COPY.md`; draw a fallback for anything missing.
- Persistence in localStorage exactly as spec §9 (atomic write, backup, corrupt copy, typed merge,
  one notice to the player). Never throw on storage errors.
- Respect reduced motion (§11), the 3-flashes-per-second limit, contrast and target sizes (§12–13).
- Implement every item in §14; each was a real bug in the original.
- Do not invent features. If something is ambiguous, pick the reading closest to the spec and list
  it in your report.

Build in slices. After each slice run `npm run typecheck`, `npm test` and `npm run build`; all must
pass before you continue:
1. Scaffold, tokens, save/load with tests (corrupt, missing, wrong types, quota), Title +
   Registration + Leaderboard screens.
2. Sim core: Freddy physics, platforms (solid and one-way), fixed step; tests for jump heights
   (103 / 138 px), run threshold, hurt, death, invulnerability.
3. Scoring, combo, difficulty, stats, achievements, daily challenge (seeded) with tests.
4. Hub + window rules + hazards; test that every window row is reachable by scripted input.
5. Each room and the Love Game, each with a scripted-input test proving the objective can be
   completed and its failure condition triggers.
6. Juice, audio, reduced motion, HUD, touch/keyboard/gamepad input, pause, Game Over, tutorial.
7. Browser tests (Playwright) at 390×844 (phone, landscape and portrait), 1366×768 and 1920×1080:
   the page loads with no console errors, Enter starts a game, the touch controls appear only for
   touch, reduced motion disables shake.

Report at the end: what is done, test results, every deviation from the spec, and what needs a
human playtest.
