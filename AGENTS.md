# AGENTS.md: printqueue-ios

This file guides any coding agent working in this repository (Claude Code, Warp, Antigravity, Orca). Claude Code reads it through the `CLAUDE.md` symlink. Global rules: `~/.agents/AGENTS.md`.

## Memory & LLM Wiki Protocol

The LLM Wiki is the private GitHub repo `strongbinarycoder/brain`, cloned at `~/brain` (pages in `~/brain/wiki/`, schema in `~/brain/AGENTS.md`; `CLAUDE.md` there is the same file). It is the source of truth for project state: what is live, decisions, open items, lessons.

- Before a non-trivial task, read `~/brain/wiki/index.md` and the relevant domain page (the project page, plus any concept page the index points to). When the wiki and the code or live state disagree, check the code or live state and fix the wrong one.
- This repo's page: `~/brain/wiki/projects/printqueue.md`.
- At the end of a session in which an architectural decision, a bug's root cause, or a hardware or deployment change happened: rewrite the relevant page to the current state, append a dated entry to `~/brain/wiki/log.md`, update `index.md` and `hot.md` when their summary changes, then commit in `~/brain` and `git push` to the private repo.
- Never put secrets, keys, tokens, card or account numbers in the wiki.
