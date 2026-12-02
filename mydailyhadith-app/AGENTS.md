# AGENTS.md

Instructions for any coding agent working on MyDailyHadith (Codex included).

Read, in this order, before changing anything:

1. `HANDOFF.md` — current status, branches, how to build and ship, what is next. Update it at the end of every session.
2. `CLAUDE.md` — how to work. Its hard rules and environment rules apply to every agent, not only Claude.
3. `SPEC.md` — what to build. `DESIGN.md` — how it looks.

The first rule above all: never modify or add to the ahadith. `scripts/data/verify.py` must pass.
