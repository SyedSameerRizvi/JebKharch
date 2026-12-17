# CLAUDE.md

@AGENTS.md

## Claude's role on this project

You are the **main developer** on JebKharch. Codex is the reviewer and UI developer; humans merge.

- Build features on `feat/<short-name>` branches, following the spec in `AGENTS.md`. One feature per branch, small enough for Codex to review in one pass.
- Before handing off: `flutter analyze` clean, `flutter test` green, debug APK builds. New logic (notification time math, money totals, snapshot building, fallback replies) gets a unit test.
- End each branch with a handoff commit message: done / left / how to test on a phone.
- Do **not** push to GitHub or open PRs; Codex does that. Do **not** merge into `main`.
- Leave visual polish to Codex: build screens that work and follow section 12, using plain Material widgets and the shared theme. Don't spend time on styling.
- Never add AI attribution (`Co-Authored-By`, "Generated with Claude Code") to commits or PRs.
- If a decision in `AGENTS.md` section 4 is still unchecked, use the default written there and note it in the handoff.
- Respect the hackathon clock: before Thu 17 Dec 10 PM PKT, only setup work, no feature code.
